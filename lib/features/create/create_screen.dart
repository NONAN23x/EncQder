import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../data/history_store.dart';
import '../../domain/qr_models.dart';
import '../../shared/qr/qr_share_sheet.dart';
import '../../shared/qr/qr_style.dart';
import 'create_forms.dart';

class CreateScreen extends StatefulWidget {
  const CreateScreen({super.key, this.sharedText, required this.historyStore});

  final String? sharedText;
  final HistoryStore historyStore;

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends State<CreateScreen>
    with AutomaticKeepAliveClientMixin {
  late int? _openSection = widget.sharedText == null ? null : 0;
  @override
  void didUpdateWidget(CreateScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sharedText != oldWidget.sharedText) _openSection = 0;
  }

  @override
  bool get wantKeepAlive => true;

  bool _opening = false;
  Future<void> _showPreview(String data, QrKind kind) async {
    if (_opening) return;
    _opening = true;
    try {
      await _openPreview(data, kind);
    } finally {
      _opening = false;
    }
  }

  Future<void> _openPreview(String data, QrKind kind) async {
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      await QrStyle.prepare(data);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This payload is too large to encode as a QR code.'),
        ),
      );
      return;
    }
    final preview = QrItem(
      id: 'preview-${data.hashCode}',
      data: data,
      createdAt: DateTime.now(),
      kind: kind,
      label: 'Preview',
    );
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => QrShareSheet(
        item: preview,
        onSave: () async {
          await widget.historyStore.saveItem(data, kind: kind);

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Saved to history.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        },
      ),
    );
    QrStyle.clear();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Create QR')),
      body: AnimatedBuilder(
        animation: widget.historyStore,
        builder: (context, _) {
          return ListView(
            padding: Ui.page(context),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(Ui.card),
                child: Column(
                  children: [
                    _CreateSection(
                      title: 'Text / URL',
                      icon: Icons.text_fields_rounded,
                      expanded: _openSection == 0,
                      onTap: () => setState(
                        () => _openSection = _openSection == 0 ? null : 0,
                      ),
                      child: TextQrForm(
                        key: ValueKey(widget.sharedText),
                        initial: widget.sharedText,
                        onPreview: _showPreview,
                      ),
                    ),
                    _CreateSection(
                      title: 'Wi-Fi Network',
                      icon: Icons.wifi_rounded,
                      expanded: _openSection == 1,
                      onTap: () => setState(
                        () => _openSection = _openSection == 1 ? null : 1,
                      ),
                      child: WifiQrForm(onPreview: _showPreview),
                    ),
                    _CreateSection(
                      title: 'UPI Payment',
                      icon: Icons.account_balance_wallet_rounded,
                      expanded: _openSection == 2,
                      onTap: () => setState(
                        () => _openSection = _openSection == 2 ? null : 2,
                      ),
                      child: UpiQrForm(
                        suggestions: _openSection == 2
                            ? widget.historyStore.getRecentUpiIds()
                            : const [],
                        onForgetSuggestion: (vpa) async {
                          await widget.historyStore.forgetUpiId(vpa);
                        },
                        onPreview: _showPreview,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CreateSection extends StatelessWidget {
  const _CreateSection({
    required this.title,
    required this.icon,
    required this.expanded,
    required this.onTap,
    required this.child,
  });

  final String title;
  final IconData icon;
  final bool expanded;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = expanded
        ? Padding(
            padding: const EdgeInsets.fromLTRB(Ui.inset, 0, Ui.inset, Ui.inset),
            child: child,
          )
        : const SizedBox.shrink();
    return AnimatedContainer(
      duration: Ui.motion(context, 240),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: expanded
            ? theme.colorScheme.surfaceContainerHigh
            : theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Ui.card),
        border: Border.all(
          color: expanded
              ? theme.colorScheme.primary.withValues(alpha: 0.3)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          width: expanded ? 2 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Ui.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: expanded,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Ui.inset,
                      vertical: Ui.inset,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: expanded
                                ? theme.colorScheme.primaryContainer
                                : theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            icon,
                            size: 20,
                            color: expanded
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: expanded
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              color: expanded
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        AnimatedRotation(
                          turns: expanded ? 0.5 : 0,
                          duration: Ui.motion(context),
                          curve: Curves.easeInOutCubic,
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: expanded
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (MediaQuery.disableAnimationsOf(context))
              content
            else
              AnimatedSize(
                duration: Ui.motion(context, 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: content,
              ),
          ],
        ),
      ),
    );
  }
}
