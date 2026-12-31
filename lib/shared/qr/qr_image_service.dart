import 'dart:io';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';

import 'qr_export.dart';
import 'qr_style.dart';

abstract final class QrImageService {
  static Future<File> createPng(
    BuildContext context, {
    required String data,
    required String fileName,
    QrExport style = const QrExport(),
    bool svg = false,
    bool verify = false,
  }) async {
    final matrix = await QrStyle.prepare(data);
    final result = await Isolate.run(
      () => style.render(matrix, includeSvg: svg),
    );
    final directory = await getTemporaryDirectory();
    final safe = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final png = File('${directory.path}/$safe.png');
    await png.writeAsBytes(result.png, flush: true);
    try {
      if (verify) {
        final scanner = MobileScannerController(autoStart: false);
        try {
          final scan = await scanner.analyzeImage(
            png.path,
            formats: const [BarcodeFormat.qrCode],
          );
          if (scan?.barcodes.any((b) => b.rawValue == data) != true) {
            throw const FormatException(
              'Cannot verify this code. Try a larger size or remove the logo.',
            );
          }
        } finally {
          await scanner.dispose();
        }
      }
      if (!svg) return png;
      return await File(
        '${directory.path}/$safe.svg',
      ).writeAsString(result.svg, flush: true);
    } catch (_) {
      if (await png.exists()) await png.delete();
      rethrow;
    } finally {
      if (svg && await png.exists()) await png.delete();
    }
  }
}
