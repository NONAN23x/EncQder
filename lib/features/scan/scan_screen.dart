import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_theme.dart';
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
    this.haptics = true,
    this.idleTimeout = const Duration(minutes: 2),
  });

  final bool haptics;
  final Duration idleTimeout;
  final bool active;
  final VoidCallback onIdle;
  final Future<void> Function(String data, QrKind kind, QrOrigin origin) onSave;

  /// Overrides the Android camera implementation for tests or alternate hosts.
  final ScannerBoundary? scanner;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  final _zoomLevel = ValueNotifier<int>(0);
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
    if (oldWidget.active != widget.active ||
        oldWidget.idleTimeout != widget.idleTimeout) {
      _syncCamera();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() => _lifecycleState = state);
    _syncCamera();
  }

  void _syncCamera() {
    _idleTimer?.cancel();
    if (_shouldRunCamera) {
      _idleTimer = Timer(widget.idleTimeout, widget.onIdle);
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
        _zoom = 0;
        _zoomLevel.value = 0;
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
    _idleTimer = Timer(widget.idleTimeout, widget.onIdle);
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
          if (!mounted) return;
          _markInteraction();
          if (widget.haptics) unawaited(HapticFeedback.selectionClick());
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
      if (widget.haptics) unawaited(HapticFeedback.selectionClick());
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
    _zoomLevel.dispose();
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
            initialValue: _mode,
            icon: Icon(switch (_mode) {
              ScanMode.normal => Icons.tune_rounded,
              ScanMode.private => Icons.lock_rounded,
              ScanMode.batch => Icons.layers_rounded,
            }),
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
                      final level = (_zoom * 100).round();
                      if (_zoomLevel.value == level) return;
                      _zoomLevel.value = level;
                      unawaited(_control(camera.zoom(level / 100)));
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
                          duration: Ui.motion(context),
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
            Positioned(
              top: 12,
              left: 0,
              right: 0,
              child: Center(
                child: ValueListenableBuilder<int>(
                  valueListenable: _zoomLevel,
                  builder: (context, level, _) => level == 0
                      ? const SizedBox.shrink()
                      : Chip(label: Text('Zoom $level%')),
                ),
              ),
            ),
            if (_processing) const ColoredBox(color: Colors.black87),
            Positioned(
              left: Ui.gutter,
              right: Ui.gutter,
              bottom: 16,
              child: Row(
                children: [
                  if (_scanner case final MobileScannerBoundary camera)
                    IconButton.filledTonal(
                      tooltip: 'Toggle flashlight',
                      onPressed: _processing
                          ? null
                          : () => _control(camera.torch()),
                      icon: const Icon(Icons.flashlight_on_rounded),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _processing ? null : () => _process(),
                      icon: const Icon(Icons.photo_library_rounded),
                      label: const Text(
                        'Scan from gallery',
                        textAlign: TextAlign.center,
                      ),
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
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 128),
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
              if (permissionDenied)
                TextButton.icon(
                  onPressed: () async {
                    try {
                      await const MethodChannel(
                        'encqder/android',
                      ).invokeMethod<void>('appSettings');
                    } on PlatformException {
                      if (context.mounted) onRetry();
                    }
                  },
                  icon: const Icon(Icons.settings_rounded),
                  label: const Text('Open settings'),
                ),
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
    final brackets = Path();
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final arm = (cutout.width * .2).clamp(0.0, 52.0);
    final radius = arm * .55;
    for (final dx in [-1.0, 1.0]) {
      for (final dy in [-1.0, 1.0]) {
        final x = dx > 0 ? cutout.left : cutout.right;
        final y = dy > 0 ? cutout.top : cutout.bottom;
        brackets
          ..moveTo(x + dx * arm, y)
          ..lineTo(x + dx * radius, y)
          ..quadraticBezierTo(x, y, x, y + dy * radius)
          ..lineTo(x, y + dy * arm);
      }
    }
    canvas.drawPath(
      brackets,
      pen
        ..strokeWidth = 6
        ..color = Colors.black45,
    );
    canvas.drawPath(
      brackets,
      pen
        ..strokeWidth = 4
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_ScannerOverlayPainter oldDelegate) =>
      oldDelegate.cutout != cutout;
}
