import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' as selector;
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/app_theme.dart';
import '../../domain/qr_models.dart';
import 'collapsible_payload_text.dart';
import 'qr_display.dart';
import 'qr_export.dart';
import 'qr_image_service.dart';
import 'qr_style.dart';

class QrShareSheet extends StatefulWidget {
  const QrShareSheet({super.key, required this.item, this.onSave});
  final Future<void> Function()? onSave;

  final QrItem item;

  @override
  State<QrShareSheet> createState() => _QrShareSheetState();
}

class _QrShareSheetState extends State<QrShareSheet> {
  bool _busy = false;
  static const _sizes = [512, 1024, 2048],
      _inks = [0, 0x163e66, 0x0d5141, 0x57285b],
      _papers = [0xffffff, 0xfff5db, 0xe8f6ff];
  bool _changed = false;
  late final _matrix = QrStyle.prepare(widget.item.data);
  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final values = await SharedPreferencesAsync().getStringList('qrStyle');
      if (!mounted || _changed || values == null || values.length != 4) return;
      final [size, ink, paper, svg] = values.map(int.parse).toList();
      if (!_sizes.contains(size) ||
          !_inks.contains(ink) ||
          !_papers.contains(paper)) {
        return;
      }
      setState(() {
        _size = size;
        _ink = ink;
        _paper = paper;
        _svg = svg == 1;
      });
    } catch (_) {
      /* Preferences are optional. */
    }
  }

  Future<void> _remember() async {
    try {
      await SharedPreferencesAsync().setStringList('qrStyle', [
        '$_size',
        '$_ink',
        '$_paper',
        _svg ? '1' : '0',
      ]);
    } catch (_) {
      /* Export works without preferences. */
    }
  }

  void _change(VoidCallback update) {
    _changed = true;
    setState(update);
    _remember();
  }

  int _size = 1024, _ink = 0, _paper = 0xffffff;
  bool _svg = false;
  Uint8List? _logo;
  QrExport get _style =>
      QrExport(size: _size, ink: _ink, paper: _paper, logo: _logo);
  Widget _preview() => FutureBuilder<QrImage>(
    future: _matrix,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text('This content is too long for one QR image.');
      }
      if (!snapshot.hasData) return const SizedBox(height: 192);
      final code = snapshot.requireData;
      final decoration = PrettyQrDecoration(
        shape: PrettyQrSquaresSymbol(color: Color(0xff000000 | _ink)),
        background: Color(0xff000000 | _paper),
        quietZone: const PrettyQrQuietZone.modules(4),
        image: _logo == null
            ? null
            : PrettyQrDecorationImage(image: MemoryImage(_logo!), scale: .15),
      );
      return Center(
        child: GestureDetector(
          onTap: () => showFullscreenQr(
            context,
            widget.item.data,
            image: code,
            decoration: decoration,
          ),
          child: Semantics(
            button: true,
            label: 'Open full-screen QR code',
            child: SizedBox.square(
              dimension: 192,
              child: PrettyQrView(qrImage: code, decoration: decoration),
            ),
          ),
        ),
      );
    },
  );
  Future<void> _chooseLogo() async {
    if (_logo != null) {
      setState(() => _logo = null);
      return;
    }
    try {
      final picked = await selector.openFile(
        acceptedTypeGroups: const [
          selector.XTypeGroup(
            label: 'PNG',
            extensions: ['png'],
            mimeTypes: ['image/png'],
          ),
        ],
      );
      if (picked == null) return;
      if (await picked.length() > 2 * 1024 * 1024) {
        throw const FormatException('Choose a PNG under 2 MiB.');
      }
      final bytes = await picked.readAsBytes();
      final header = ByteData.sublistView(bytes);
      if (bytes.length < 24 ||
          header.getUint32(0) != 0x89504e47 ||
          header.getUint32(16) > 2048 ||
          header.getUint32(20) > 2048) {
        throw const FormatException('Choose a PNG up to 2048 × 2048.');
      }
      if (mounted) setState(() => _logo = bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Choose a PNG up to 2048 × 2048 and 2 MiB.'),
          ),
        );
      }
    }
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await operation();
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('QR action failed: $error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() => _run(() async {
    final file = await QrImageService.createPng(
      context,
      data: widget.item.data,
      style: _style,
      verify: true,
      svg: _svg,
      fileName: 'encqder_${widget.item.id}',
    );
    try {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: widget.item.label),
      );
    } finally {
      if (await file.exists()) await file.delete();
    }
  });

  Future<void> _save() => _run(() async {
    final hasAccess = await Gal.hasAccess(toAlbum: true);
    if (!hasAccess && !await Gal.requestAccess(toAlbum: true)) {
      throw StateError('Gallery access was not granted.');
    }
    if (!mounted) return;
    final file = await QrImageService.createPng(
      context,
      data: widget.item.data,
      style: _style,
      verify: true,
      svg: _svg,
      fileName: 'encqder_${widget.item.id}',
    );
    try {
      await Gal.putImage(file.path, album: 'EncQder');
    } finally {
      if (await file.exists()) await file.delete();
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved to the EncQder gallery album.')),
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: Ui.page(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.onSave == null ? 'Export QR code' : 'Preview',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            _preview(),
            if (widget.onSave != null) ...[
              const SizedBox(height: 12),
              CollapsiblePayloadText(data: widget.item.data),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy ? null : () => _run(widget.onSave!),
                icon: const Icon(Icons.bookmark_add_rounded),
                label: const Text('Save'),
              ),
            ],
            ExpansionTile(
              title: const Text('Customize'),
              tilePadding: EdgeInsets.zero,
              initiallyExpanded: widget.onSave == null,
              children: [
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final size in _sizes)
                      ChoiceChip(
                        label: Text('$size px'),
                        selected: _size == size,
                        onSelected: _busy
                            ? null
                            : (_) => _change(() => _size = size),
                      ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final ink in _inks)
                      ChoiceChip(
                        label: Icon(
                          Icons.circle,
                          color: Color(0xff000000 | ink),
                          semanticLabel: switch (ink) {
                            0 => 'Black',
                            0x163e66 => 'Navy',
                            0x0d5141 => 'Green',
                            _ => 'Purple',
                          },
                        ),
                        selected: _ink == ink,
                        onSelected: _busy
                            ? null
                            : (_) => _change(() => _ink = ink),
                      ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final paper in _papers)
                      ChoiceChip(
                        label: Text(switch (paper) {
                          0xffffff => 'White',
                          0xfff5db => 'Cream',
                          _ => 'Sky',
                        }),
                        avatar: Icon(
                          Icons.square,
                          color: Color(0xff000000 | paper),
                        ),
                        selected: _paper == paper,
                        onSelected: _busy
                            ? null
                            : (_) => _change(() => _paper = paper),
                      ),
                  ],
                ),
                Wrap(
                  children: [
                    TextButton.icon(
                      onPressed: _busy ? null : _chooseLogo,
                      icon: const Icon(Icons.image_outlined),
                      label: Text(
                        _logo == null ? 'Add PNG logo' : 'Remove logo',
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('SVG'),
                      selected: _svg,
                      onSelected: _busy ? null : (v) => _change(() => _svg = v),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _change(() {
                          _size = 1024;
                          _ink = 0;
                          _paper = 0xffffff;
                          _logo = null;
                          _svg = false;
                        }),
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: const Text('Reset style'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: _busy ? null : _share,
              icon: const Icon(Icons.share_rounded),
              label: Text(_svg ? 'Share SVG' : 'Share image'),
            ),
            const SizedBox(height: 12),
            if (!_svg)
              OutlinedButton.icon(
                onPressed: _busy ? null : _save,
                icon: const Icon(Icons.save_alt_rounded),
                label: const Text('Save to gallery'),
              ),
            if (_busy) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }
}
