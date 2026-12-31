import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../domain/qr_models.dart';
import '../../domain/qr_payload_codec.dart';

class HistoryCard extends StatelessWidget {
  const HistoryCard({
    super.key,
    required this.item,
    required this.formattedDate,
    required this.onTap,
    this.onLongPress,
    this.selected = false,
  });

  final QrItem item;
  final String formattedDate;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final label = item.label.isEmpty ? _fallbackLabel(item.kind) : item.label;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: selected ? colors.secondaryContainer : colors.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        selected: selected,
        label: '$label, ${_kindLabel(item.kind)}, $formattedDate',
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.all(Ui.inset),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(Ui.small),
                  ),
                  child: Icon(
                    selected
                        ? Icons.check_rounded
                        : item.kind == QrKind.text &&
                              QrPayloadCodec.parseAllowedWebUri(item.data) !=
                                  null
                        ? Icons.link_rounded
                        : _kindIcon(item.kind),
                    color: colors.onPrimaryContainer,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        QrPayloadCodec.summary(item.data),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_originLabel(item.origin)} · $formattedDate',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ExcludeSemantics(
                  child: Icon(
                    item.pinned ? Icons.push_pin : Icons.chevron_right_rounded,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static IconData _kindIcon(QrKind kind) => switch (kind) {
    QrKind.text => Icons.text_fields_rounded,
    QrKind.wifi => Icons.wifi_rounded,
    QrKind.upi => Icons.currency_rupee_rounded,
  };

  static String _kindLabel(QrKind kind) => switch (kind) {
    QrKind.text => 'Text',
    QrKind.wifi => 'Wi-Fi',
    QrKind.upi => 'UPI',
  };

  static String _originLabel(QrOrigin origin) => switch (origin) {
    QrOrigin.generated => 'Created',
    QrOrigin.scanned => 'Scanned',
    QrOrigin.imported => 'Imported',
  };

  static String _fallbackLabel(QrKind kind) => switch (kind) {
    QrKind.text => 'QR code',
    QrKind.wifi => 'Wi-Fi code',
    QrKind.upi => 'UPI code',
  };
}
