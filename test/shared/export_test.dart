import 'dart:io';
import 'package:encqder/shared/qr/qr_export.dart';
import 'package:encqder/shared/qr/qr_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('render PNG and SVG from the same grid', () async {
    final temp = await Directory.systemTemp.createTemp('enc-decoder-');
    addTearDown(() => temp.delete(recursive: true));
    final variants = [
      const QrExport(size: 512),
      const QrExport(ink: 0x163e66, paper: 0xfff5db),
      QrExport(
        ink: 0x0d5141,
        paper: 0xe8f6ff,
        logo: img.encodePng(img.Image(width: 32, height: 32)),
      ),
    ];
    for (final style in variants) {
      const data = 'https://example.org/qr-check';
      final output = style.render(QrStyle.encode(data));
      expect(img.decodePng(output.png)?.width, style.size);
      expect(output.svg, contains('<path'));
      if (Platform.environment['CHECK_QR'] == '1') {
        final png = File('${temp.path}/qr.png');
        final svg = File('${temp.path}/qr.svg');
        await png.writeAsBytes(output.png);
        await svg.writeAsString(output.svg);
        for (final vector in [false, true]) {
          if (vector) {
            expect(
              (await Process.run('rsvg-convert', [
                '-o',
                png.path,
                svg.path,
              ])).exitCode,
              0,
            );
          }
          final result = await Process.run('zbarimg', [
            '--quiet',
            '--raw',
            png.path,
          ]);
          expect(result.stdout, '$data\n');
        }
      }
    }
  });
}
