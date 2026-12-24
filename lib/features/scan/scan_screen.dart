import 'dart:async';
import 'package:flutter/services.dart';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../domain/qr_models.dart';
import '../../domain/qr_payload_codec.dart';
import 'scan_result_sheet.dart';
import 'scanner_boundary.dart';

enum ScanMode { normal, private, batch }

class ScanScreen extends StatefulWidget {
  const ScanScreen({
    super.key,
    required this.active,
    required this.onIdle,
    required this.onSave,
    this.scanner,
  });

  final bool active;
  final VoidCallback onIdle;
  final Future<void> Function(String data, QrKind kind, QrOrigin origin) onSave;

  /// Overrides the Android camera implementation for tests or alternate hosts.
  final ScannerBoundary? scanner;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  static const _idleTimeout = Duration(minutes: 2);
  static const _imageTypes = XTypeGroup(
    label: 'QR code images',
    extensions: ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'],
    mimeTypes: ['image/*'],
  );

  late final ScannerBoundary _scanner;
  late AppLifecycleState _lifecycleState;
  Future<void> _cameraOperation = Future<void>.value();
  Timer? _idleTimer;
  bool _processing = false;
  bool _cameraStarted = false;
  ScanMode _mode = ScanMode.normal;
  final _batch = <String>{};
  double _zoom = 0, _initialZoom = 0;
  String? _cameraError;

  bool get _shouldRunCamera =>
      widget.active &&
      _lifecycleState == AppLifecycleState.resumed &&
      !_processing;

  @override
  void initState() {
    super.initState();
    _lifecycleState =
        WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    _scanner = widget.scanner ?? MobileScannerBoundary();
    WidgetsBinding.instance.addObserver(this);
    _syncCamera();
  }

  @override
  void didUpdateWidget(ScanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!widget.active) {
      _mode = ScanMode.normal;
      _batch.clear();
    }
    if (oldWidget.active != widget.active) _syncCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() => _lifecycleState = state);
    _syncCamera();
  }

  void _syncCamera() {
    _idleTimer?.cancel();
    if (_shouldRunCamera) {
      _idleTimer = Timer(_idleTimeout, widget.onIdle);
    }

    _cameraOperation = _cameraOperation.then((_) => _applyCameraState());
  }

  Future<void> _applyCameraState() async {
    if (!mounted) return;
    try {
      if (_shouldRunCamera && !_cameraStarted) {
        await _scanner.start();
        if (!mounted) return;
        _cameraStarted = true;
        if (_cameraError != null) setState(() => _cameraError = null);
      } else if (!_shouldRunCamera && _cameraStarted) {
        await _scanner.stop();
        if (!mounted) return;
        _cameraStarted = false;
      }
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _cameraError = error is ScannerException
            ? error.errorCode
            : error.toString(),
      );
    }
  }

  void _retryCamera() {
    setState(() => _cameraError = null);
    _syncCamera();
  }

  void _markInteraction() {
    if (!_shouldRunCamera) return;
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleTimeout, widget.onIdle);
  }

  Future<void> _showResult(ScanCapture capture) async {
    if (!mounted || !_shouldRunCamera) return;
    if (_mode == ScanMode.batch) {
      for (final value in [capture.data, ...capture.others]) {
        if (!mounted || !_shouldRunCamera || _mode != ScanMode.batch) break;
        if (_batch.contains(value)) continue;
        setState(() => _batch.add(value));
        try {
          await widget.onSave(
            value,
            QrPayloadCodec.classify(value).kind,
            QrOrigin.scanned,
          );
          unawaited(HapticFeedback.selectionClick());
        } catch (_) {
          if (mounted) {
            setState(() => _batch.remove(value));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Code was not saved.')),
            );
          }
        }
      }
      return;
    }
    await _process(capture: capture);
  }

  Future<void> _process({ScanCapture? capture, String? path}) async {
    if (_processing || !widget.active) return;
    setState(() => _processing = true);
    _syncCamera();
    try {
      await _cameraOperation;
      if (!mounted || !widget.active) return;
      String? data = capture?.data;
      if (capture == null) {
        path ??= (await openFile(
          acceptedTypeGroups: const [_imageTypes],
        ))?.path;
        if (path == null || !mounted) return;
        data = await _scanner.analyzeImage(path);
        if (!mounted || !widget.active) return;
        if (data == null || data.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No QR code was found in that image.'),
            ),
          );
          return;
        }
      } else if (capture.others.isNotEmpty) {
        data = await showModalBottomSheet<String>(
          context: context,
          builder: (context) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                const ListTile(title: Text('Choose a QR code')),
                for (final value in [capture.data, ...capture.others])
                  ListTile(
                    title: Text(
                      QrPayloadCodec.summary(value),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.pop(context, value),
                  ),
              ],
            ),
          ),
        );
      }
      if (!mounted || data == null || !widget.active) return;
      unawaited(HapticFeedback.selectionClick());
      final payload = QrPayloadCodec.classify(data);
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => ScanResultSheet(
          private: _mode == ScanMode.private,
          payload: payload,
          onSave: () =>
              widget.onSave(payload.rawData, payload.kind, QrOrigin.scanned),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not scan this code.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _processing = false);
        _syncCamera();
      }
    }
  }

  Future<void> _control(Future<void> operation) async {
    try {
      await operation;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Camera control unavailable.')),
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _idleTimer?.cancel();
    _batch.clear();
    unawaited(_cameraOperation.then((_) => _scanner.dispose()));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (_mode) {
          ScanMode.normal => 'Scan QR',
          ScanMode.private => 'Private scan',
          ScanMode.batch => 'Saved · ${_batch.length}',
        }),
        actions: [
          PopupMenuButton<ScanMode>(
            tooltip: 'Scan mode',
            enabled: !_processing,
            onSelected: (mode) => setState(() {
              _mode = mode;
              _batch.clear();
            }),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: ScanMode.normal,
                child: Text('Review each scan'),
              ),
              PopupMenuItem(
                value: ScanMode.private,
                child: Text('Private · disable saving'),
              ),
              PopupMenuItem(
                value: ScanMode.batch,
                child: Text('Batch · automatically save scans'),
              ),
            ],
          ),
        ],
      ),
      body: Listener(
        onPointerDown: (_) => _markInteraction(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final size = constraints.biggest;
                final side = (size.width * 0.72).clamp(0.0, size.height * .76);
                final scanWindow = Rect.fromCenter(
                  center: Offset(size.width / 2, size.height * 0.42),
                  width: side,
                  height: side,
                );
                if (!widget.active ||
                    _lifecycleState != AppLifecycleState.resumed) {
                  return const ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: Text(
                        'Camera paused',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  );
                }
                if (_cameraError case final error?) {
                  return _CameraErrorView(
                    errorCode: error,
                    onRetry: _retryCamera,
                  );
                }
                return GestureDetector(
                  onScaleStart: (_) => _initialZoom = _zoom,
                  onScaleUpdate: (d) {
                    if (d.pointerCount < 2) return;
                    if (_scanner case final MobileScannerBoundary camera) {
                      _zoom = (_initialZoom + (d.scale - 1) * .4).clamp(
                        0.0,
                        1.0,
                      );
                      unawaited(_control(camera.zoom(_zoom)));
                    }
                  },
                  child: _scanner.buildPreview(
                    scanWindow: scanWindow,
                    onDetect: _showResult,
                    errorBuilder: (context, errorCode) => _CameraErrorView(
                      errorCode: errorCode,
                      onRetry: _retryCamera,
                    ),
                    overlayBuilder: (context, constraints) =>
                        TweenAnimationBuilder<double>(
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeOutCubic,
                          tween: Tween(begin: 12, end: 0),
                          builder: (_, inset, _) => SizedBox.expand(
                            child: CustomPaint(
                              painter: _ScannerOverlayPainter(
                                scanWindow.deflate(inset),
                              ),
                            ),
                          ),
                        ),
                  ),
                );
              },
            ),
            if (_processing) const ColoredBox(color: Colors.black87),
            Positioned(
              left: 24,
              right: 24,
              bottom: 24,
              child: Row(
                children: [
                  if (_scanner case final MobileScannerBoundary camera)
                    IconButton.filledTonal(
                      tooltip: 'Toggle flashlight',
                      onPressed: _processing
                          ? null
                          : () => _control(camera.torch()),
                      icon: const Icon(Icons.flashlight_on_outlined),
                    ),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _processing ? null : () => _process(),
                      icon: const Icon(Icons.photo_library_rounded),
                      label: const Text('Scan from gallery'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraErrorView extends StatelessWidget {
  const _CameraErrorView({required this.errorCode, required this.onRetry});

  final String errorCode;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final permissionDenied = errorCode == 'permissionDenied';
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                permissionDenied
                    ? Icons.no_photography_rounded
                    : Icons.camera_alt_outlined,
                size: 56,
              ),
              const SizedBox(height: 16),
              Text(
                permissionDenied
                    ? 'Camera permission needed'
                    : 'Camera unavailable',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                permissionDenied
                    ? 'Allow camera access in Android settings, then retry.'
                    : 'EncQder could not start the camera ($errorCode).',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry camera'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  _ScannerOverlayPainter(this.cutout);

  final Rect cutout;

  @override
  void paint(Canvas canvas, Size size) {
    final overlay = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(cutout, const Radius.circular(28)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      overlay,
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(cutout, const Radius.circular(28)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_ScannerOverlayPainter oldDelegate) =>
      oldDelegate.cutout != cutout;
}
