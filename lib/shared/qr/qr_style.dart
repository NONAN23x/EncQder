import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

abstract final class QrStyle {
  // Only the latest preview is reused. Release it on dismissal.
  static (String, QrImage)? _last;
  static int _revision = 0;
  static void clear() {
    _last = null;
    _revision++;
  }

  static Future<QrImage> prepare(String data) async {
    if (data.length < 180 || _last?.$1 == data) return encode(data);
    final revision = ++_revision;
    final image = await Isolate.run(() => encode(data));
    if (revision == _revision) _last = (data, image);
    return image;
  }

  static QrImage encode(String data) {
    if (_last case (final key, final image) when key == data) return image;
    Object? lastError;
    for (final level in const [
      QrErrorCorrectLevel.H,
      QrErrorCorrectLevel.Q,
      QrErrorCorrectLevel.M,
      QrErrorCorrectLevel.L,
    ]) {
      try {
        final encoded = QrCode.fromData(data: data, errorCorrectLevel: level);
        // `QrCode.fromData` defers its final capacity check until an image is
        // materialized. Force that work here so the next correction level is
        // actually attempted for long payloads.
        final image = QrImage(encoded);
        _revision++;
        _last = (data, image);
        return image;
      } catch (error) {
        lastError = error;
      }
    }
    throw ArgumentError('Payload is too large: $lastError');
  }

  static PrettyQrDecoration decoration(BuildContext _) {
    return const PrettyQrDecoration(
      // Keep the conservative square fallback until styled modules are
      // verified by decoder tests on the supported Android API matrix.
      shape: PrettyQrSquaresSymbol(color: Colors.black),
      background: Colors.white,
      quietZone: PrettyQrQuietZone.modules(4),
    );
  }
}
