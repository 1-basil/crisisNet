import 'package:flutter/material.dart';

import '../models/alert_model.dart';
import '../theme/alert_labels.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'common.dart';

/// One alert in the feed. The right column always reads the same way: how
/// far, and in which direction.
class AlertRow extends StatelessWidget {
  final DisasterAlert alert;
  final double? latitude, longitude;
  final VoidCallback onTap;
  final VoidCallback? onDismissed;

  const AlertRow({
    super.key,
    required this.alert,
    required this.latitude,
    required this.longitude,
    required this.onTap,
    this.onDismissed,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = context.text;
    final located = latitude != null && longitude != null && !alert.isTest;

    final row = InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SeverityMark(alert),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alert.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium!.copyWith(
                      color: alert.isRead ? c.secondary : c.ink,
                      fontWeight: alert.isRead
                          ? FontWeight.w400
                          : FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: severityLabel(alert.severity),
                          style: TextStyle(
                            color: c.severity(alert.severity),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        TextSpan(
                          text:
                              '  ${sourceName(alert.source)}'
                              '  ${timeAgo(alert.timestamp)}',
                        ),
                      ],
                    ),
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            if (located) ...[
              const SizedBox(width: 12),
              RangeLabel(
                km: alert.distanceFrom(latitude!, longitude!),
                bearing: alert.bearingFrom(latitude!, longitude!),
              ),
            ],
          ],
        ),
      ),
    );

    if (onDismissed == null) return row;
    return Dismissible(
      key: ValueKey(alert.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismissed!(),
      background: Container(
        color: c.raised,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Text('Remove', style: text.titleSmall),
      ),
      child: row,
    );
  }
}
