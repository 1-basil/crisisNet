import 'dart:math';

import 'package:flutter/material.dart';

import '../models/alert_model.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

/// Every alert plotted around the phone by true bearing and distance, north
/// up. Distance is logarithmic, so the next town and the next continent both
/// fit. Needs no map tiles, so it works offline.
class RangeChart extends StatelessWidget {
  final double latitude, longitude;
  final double watchRadiusKm;
  final List<DisasterAlert> alerts;
  final ValueChanged<DisasterAlert>? onTap;

  const RangeChart({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.watchRadiusKm,
    required this.alerts,
    this.onTap,
  });

  /// Half the way around the earth, the furthest anything can be.
  static const _maxKm = 20015.0;

  /// 0 at the centre, 1 at the edge.
  static double scale(double km) => log(1 + km / 30) / log(1 + _maxKm / 30);

  Offset _position(DisasterAlert alert, Offset centre, double radius) {
    final r = scale(alert.distanceFrom(latitude, longitude)) * radius;
    final angle = alert.bearingFrom(latitude, longitude) * pi / 180;
    return centre + Offset(sin(angle) * r, -cos(angle) * r);
  }

  @override
  Widget build(BuildContext context) {
    // Least severe first, so the worst are drawn on top.
    final ordered = [...alerts]
      ..sort((a, b) => a.severityRank.compareTo(b.severityRank));

    return Semantics(
      label:
          'Range chart, ${plural(alerts.length, 'alert')} plotted by '
          'direction and distance from you',
      image: true,
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, box) {
            final centre = box.biggest.center(Offset.zero);
            final radius = box.biggest.shortestSide / 2 - 12;
            final points = [
              for (final alert in ordered)
                (alert, _position(alert, centre, radius)),
            ];
            return GestureDetector(
              onTapUp: onTap == null
                  ? null
                  : (details) {
                      (DisasterAlert, Offset)? hit;
                      var best = 24.0;
                      for (final point in points.reversed) {
                        final d = (point.$2 - details.localPosition).distance;
                        if (d < best) {
                          best = d;
                          hit = point;
                        }
                      }
                      if (hit != null) onTap!(hit.$1);
                    },
              child: CustomPaint(
                painter: _RangePainter(
                  points: [
                    for (final (alert, offset) in points)
                      (alert.severityRank, alert.severity, offset),
                  ],
                  watchRadius: scale(watchRadiusKm) * radius,
                  radius: radius,
                  colors: context.colors,
                  labelStyle: context.text.labelSmall!,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RangePainter extends CustomPainter {
  final List<(int, String, Offset)> points;
  final double watchRadius, radius;
  final CrisisColors colors;
  final TextStyle labelStyle;

  _RangePainter({
    required this.points,
    required this.watchRadius,
    required this.radius,
    required this.colors,
    required this.labelStyle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = colors.ink.withValues(alpha: 0.14);

    canvas.drawCircle(centre, radius, Paint()..color = colors.background);
    canvas.drawCircle(centre, radius, line);
    canvas.drawCircle(
      centre,
      watchRadius,
      Paint()..color = colors.accent.withValues(alpha: 0.12),
    );

    // Tick every 15 degrees, longer at the compass points.
    for (var i = 0; i < 24; i++) {
      final angle = i * pi / 12;
      final direction = Offset(sin(angle), -cos(angle));
      final length = i % 6 == 0 ? 0.0 : (i % 3 == 0 ? 6.0 : 3.0);
      canvas.drawLine(
        centre + direction * radius,
        centre + direction * (radius - length),
        line,
      );
    }
    for (final (i, name) in ['N', 'E', 'S', 'W'].indexed) {
      final angle = i * pi / 2;
      final at = centre + Offset(sin(angle), -cos(angle)) * radius;
      _label(canvas, name, at, colors.secondary, backdrop: colors.surface);
    }

    for (final km in [1000.0, 10000.0]) {
      final r = RangeChart.scale(km) * radius;
      canvas.drawCircle(centre, r, line);
    }
    canvas.drawCircle(
      centre,
      watchRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = colors.accent,
    );

    for (final (rank, severity, offset) in points) {
      final size = 2.0 + rank * 0.9;
      final color = colors.severity(severity);
      if (rank >= 3) {
        canvas.drawCircle(
          offset,
          size + 1.5,
          Paint()..color = colors.background,
        );
      }
      canvas.drawCircle(
        offset,
        size,
        Paint()..color = rank >= 2 ? color : color.withValues(alpha: 0.55),
      );
    }

    // Labels go last so dots never cover them.
    // They sit south-south-west, clear of the compass letters.
    const labelBearing = 212 * pi / 180;
    final towards = Offset(sin(labelBearing), -cos(labelBearing));
    for (final (km, text) in [(1000.0, '1 000'), (10000.0, '10 000 km')]) {
      final r = RangeChart.scale(km) * radius;
      _label(
        canvas,
        text,
        centre + towards * r,
        colors.muted,
        backdrop: colors.background,
        size: 10,
      );
    }

    // You.
    canvas.drawCircle(centre, 5, Paint()..color = colors.background);
    canvas.drawCircle(centre, 3.5, Paint()..color = colors.accent);
  }

  void _label(
    Canvas canvas,
    String text,
    Offset at,
    Color color, {
    required Color backdrop,
    double size = 12,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: labelStyle.copyWith(color: color, fontSize: size, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = Rect.fromCenter(
      center: at,
      width: painter.width + 6,
      height: painter.height + 2,
    );
    canvas.drawRect(rect, Paint()..color = backdrop);
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
  }

  @override
  bool shouldRepaint(_RangePainter old) =>
      old.colors != colors ||
      old.watchRadius != watchRadius ||
      old.radius != radius ||
      old.points.length != points.length ||
      !Iterable<int>.generate(
        points.length,
      ).every((i) => old.points[i] == points[i]);
}
