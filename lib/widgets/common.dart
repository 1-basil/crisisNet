import 'dart:math';

import 'package:flutter/material.dart';

import '../models/alert_model.dart';
import '../theme/alert_labels.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/geo.dart';

/// A white sheet holding one group of content.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: context.colors.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

/// Rows in a [Panel], split by hairlines.
class RowGroup extends StatelessWidget {
  final List<Widget> children;
  const RowGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const Divider(indent: 16),
          child,
        ],
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 32, bottom: 12),
    child: Semantics(
      header: true,
      child: Text(text, style: context.text.headlineSmall),
    ),
  );
}

/// One line of a [RowGroup]: what it is, its state, and a control.
class InfoRow extends StatelessWidget {
  final String title;
  final String? detail;
  final Color? detailColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  const InfoRow({
    super.key,
    required this.title,
    this.detail,
    this.detailColor,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(title, style: context.text.titleMedium),
                  if (detail != null)
                    Text(
                      detail!,
                      style: context.text.bodySmall!.copyWith(
                        color: detailColor,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 16), trailing!],
          ],
        ),
      ),
    ),
  );
}

class SwitchRow extends StatelessWidget {
  final String title;
  final String? detail;
  final Color? detailColor;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const SwitchRow({
    super.key,
    required this.title,
    this.detail,
    this.detailColor,
    required this.value,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InfoRow(
      title: title,
      detail: detail,
      detailColor: detailColor,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      trailing: Switch(value: value, onChanged: onChanged),
    ),
  );
}

/// The arrow on every alert that points towards it, north up.
class BearingArrow extends StatelessWidget {
  final double bearing;
  final double size;
  final Color? color;

  const BearingArrow(this.bearing, {super.key, this.size = 14, this.color});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: bearing * pi / 180,
      child: Icon(
        Icons.navigation,
        size: size,
        color: color ?? context.colors.secondary,
      ),
    ),
  );
}

/// The type of hazard on its severity colour.
class SeverityMark extends StatelessWidget {
  final DisasterAlert alert;
  final double size;

  const SeverityMark(this.alert, {super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = c.severity(alert.severity);
    // Only the two levels that call for action get a solid block.
    final solid = alert.severityRank >= 3;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: solid ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        alertIcon(alert.alertType),
        size: size / 2,
        color: solid ? c.onSeverity : color,
      ),
    );
  }
}

/// `84 km` over an arrow and `NE`.
class RangeLabel extends StatelessWidget {
  final double km;
  final double bearing;

  const RangeLabel({super.key, required this.km, required this.bearing});

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${formatKm(km)} ${compassPoint(bearing)} of you',
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          formatKm(km),
          style: context.text.titleMedium!.copyWith(
            fontFamily: AppTheme.condensed,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BearingArrow(bearing),
            const SizedBox(width: 4),
            Text(compassPoint(bearing), style: context.text.bodySmall),
          ],
        ),
      ],
    ),
  );
}

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
