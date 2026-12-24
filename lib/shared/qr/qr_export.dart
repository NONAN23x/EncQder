import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pretty_qr_code/pretty_qr_code.dart';

/// One module grid for PNG and SVG. Center whole pixels inside a four-module margin.
class QrExport {
  const QrExport({
    this.size = 1024,
    this.ink = 0x000000,
    this.paper = 0xffffff,
    this.logo,
  });
  final int size, ink, paper;
  final Uint8List? logo;

  static img.ColorRgb8 _rgb(int c) =>
      img.ColorRgb8(c >> 16, (c >> 8) & 255, c & 255);
  static String _hex(int c) => c.toRadixString(16).padLeft(6, '0');

  ({Uint8List png, String svg}) render(QrImage code, {bool includeSvg = true}) {
    final count = code.moduleCount;
    final step = size ~/ (count + 8);
    final start = (size - count * step) ~/ 2;
    final canvas = img.Image(width: size, height: size);
    final color = _rgb(ink);
    img.fill(canvas, color: _rgb(paper));
    final svg = !includeSvg
        ? null
        : StringBuffer(
            '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 $size $size" width="$size" height="$size"><rect width="100%" height="100%" fill="#${_hex(paper)}"/><path fill="#${_hex(ink)}" d="',
          );
    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        if (!code.isDark(row, col)) continue;
        final x = start + col * step, y = start + row * step;
        img.fillRect(
          canvas,
          x1: x,
          y1: y,
          x2: x + step - 1,
          y2: y + step - 1,
          color: color,
        );
        svg?.write('M$x ${y}h${step}v${step}h-${step}z');
      }
    }
    svg?.write('"/>');
    if (logo case final bytes?) {
      if (code.errorCorrectLevel != QrErrorCorrectLevel.H) {
        throw const FormatException('Remove the logo for this long code.');
      }
      final decoder = img.PngDecoder();
      final info = decoder.startDecode(bytes);
      if (info == null || info.width > 2048 || info.height > 2048) {
        throw const FormatException('Choose a PNG up to 2048 × 2048.');
      }
      final image = decoder.decodeFrame(0);
      if (image == null) throw const FormatException('Cannot read this logo.');
      final side = (step * count * .15).round();
      final thumb = img.copyResize(
        image,
        width: side,
        height: side,
        maintainAspect: true,
        backgroundColor: _rgb(paper),
      );
      final offset = (size - side) ~/ 2;
      img.fillRect(
        canvas,
        x1: offset - 2,
        y1: offset - 2,
        x2: offset + side + 1,
        y2: offset + side + 1,
        color: _rgb(paper),
      );
      img.compositeImage(canvas, thumb, dstX: offset, dstY: offset);
      svg?.write(
        '<rect x="${offset - 2}" y="${offset - 2}" width="${side + 4}" height="${side + 4}" fill="#${_hex(paper)}"/><image x="$offset" y="$offset" width="$side" height="$side" xlink:href="data:image/png;base64,${base64Encode(img.encodePng(thumb))}"/>',
      );
    }
    svg?.write('</svg>');
    return (png: img.encodePng(canvas, level: 2), svg: svg?.toString() ?? '');
  }
}
