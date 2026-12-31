import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import '../../app/app_theme.dart';
import 'qr_style.dart';

class QrDisplay extends StatefulWidget {
  const QrDisplay({super.key, required this.data, this.size = 200});

  final String data;
  final double size;

  @override
  State<QrDisplay> createState() => _QrDisplayState();
}

class _QrDisplayState extends State<QrDisplay> {
  late Future<QrImage> _image = QrStyle.prepare(widget.data);
  @override
  void didUpdateWidget(QrDisplay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data.length >= 180 && widget.data != oldWidget.data) {
      _image = QrStyle.prepare(widget.data);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    if (widget.data.length < 180) {
      try {
        return _render(QrStyle.encode(widget.data));
      } on ArgumentError {
        return _error(size);
      }
    }
    return FutureBuilder<QrImage>(
      future: _image,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return SizedBox.square(
            dimension: size,
            child: const Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) return _error(size);
        return _render(snapshot.requireData);
      },
    );
  }

  Widget _error(double size) {
    return Semantics(
      label: 'QR code could not be rendered because the payload is too large',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(Ui.card),
        ),
        child: Icon(
          Icons.qr_code_2_rounded,
          size: size * 0.4,
          color: Theme.of(context).colorScheme.onErrorContainer,
        ),
      ),
    );
  }

  Widget _render(QrImage encoded) {
    final size = widget.size;
    return Semantics(
      button: true,
      image: true,
      label: 'Open full-screen QR code',
      hint: 'Double tap to enlarge for scanning',
      child: GestureDetector(
        onTap: () => showFullscreenQr(context, widget.data, image: encoded),
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(Ui.card),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: PrettyQrView(
            qrImage: encoded,
            decoration: QrStyle.decoration(context),
          ),
        ),
      ),
    );
  }
}

Future<void> showFullscreenQr(
  BuildContext context,
  String data, {
  QrImage? image,
  PrettyQrDecoration? decoration,
}) async {
  const android = MethodChannel('encqder/android');
  Future<void> brightness(bool on) async {
    try {
      await android.invokeMethod<void>('bright', on);
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  brightness(true);
  try {
    await showGeneralDialog<void>(
      context: context,
      transitionDuration: Ui.motion(context),
      barrierDismissible: true,
      barrierLabel: 'Dismiss full-screen QR code',
      barrierColor: Colors.black87,
      pageBuilder: (dialogContext, _, _) {
        final screen = MediaQuery.sizeOf(dialogContext);
        // On phones in portrait this reaches edge to edge; in landscape it stays
        // fully visible instead of extending below the screen.
        final codeSize = screen.shortestSide;
        final encoded = image ?? QrStyle.encode(data);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(dialogContext).pop(),
          child: Semantics(
            button: true,
            label: 'Full-screen QR code',
            hint: 'Tap anywhere to dismiss',
            child: Center(
              child: SizedBox(
                width: codeSize,
                height: codeSize,
                child: PrettyQrView(
                  qrImage: encoded,
                  decoration: decoration ?? QrStyle.decoration(dialogContext),
                ),
              ),
            ),
          ),
        );
      },
    );
  } finally {
    await brightness(false);
  }
}
