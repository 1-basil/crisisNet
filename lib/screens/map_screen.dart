import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../models/alert_model.dart';
import '../providers/app_provider.dart';
import '../theme/alert_labels.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/base_map.dart';
import '../widgets/common.dart';
import 'alert_detail_screen.dart';

/// Alerts on a map that needs no network. Circles show the real reach of each
/// hazard.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _map = MapController();
  final _pages = PageController(viewportFraction: 0.88);
  String? _selectedId;

  @override
  void dispose() {
    _map.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _focus(DisasterAlert alert) {
    setState(() => _selectedId = alert.id);
    // Zoom so that the whole affected circle is roughly in view.
    final zoom = switch (alert.radiusKm) {
      >= 200 => 5.0,
      >= 90 => 6.5,
      >= 40 => 7.5,
      _ => 9.0,
    };
    _map.move(LatLng(alert.latitude, alert.longitude), zoom);
  }

  void _selectFromMap(List<DisasterAlert> alerts, DisasterAlert alert) {
    final page = alerts.indexWhere((a) => a.id == alert.id);
    if (page < 0) return;
    setState(() => _selectedId = alert.id);
    _pages.jumpToPage(page);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final c = context.colors;
    final here = app.hasLocation ? LatLng(app.latitude!, app.longitude!) : null;

    final alerts = app.allAlerts.where((a) => !a.isTest).toList();
    if (here != null) {
      alerts.sort(
        (a, b) => a
            .distanceFrom(here.latitude, here.longitude)
            .compareTo(b.distanceFrom(here.latitude, here.longitude)),
      );
    }
    // The worst are drawn last, on top.
    final layered = [...alerts]
      ..sort((a, b) => a.severityRank.compareTo(b.severityRank));

    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: here ?? const LatLng(15, 30),
            initialZoom: here == null ? 1.6 : 6.5,
            minZoom: 1.5,
            maxZoom: 10,
            backgroundColor: c.raised,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            const BaseMapLayer(),
            CircleLayer(
              circles: [
                for (final alert in layered)
                  CircleMarker(
                    point: LatLng(alert.latitude, alert.longitude),
                    radius: alert.radiusKm * 1000,
                    useRadiusInMeter: true,
                    color: c.severity(alert.severity).withValues(alpha: 0.08),
                    borderColor: c
                        .severity(alert.severity)
                        .withValues(alpha: 0.4),
                    borderStrokeWidth: 1,
                  ),
                if (here != null)
                  CircleMarker(
                    point: here,
                    radius: app.alertRadiusKm * 1000,
                    useRadiusInMeter: true,
                    color: c.accent.withValues(alpha: 0.08),
                    borderColor: c.accent,
                    borderStrokeWidth: 1.5,
                  ),
              ],
            ),
            MarkerLayer(
              markers: [
                if (here != null)
                  Marker(
                    point: here,
                    width: 16,
                    height: 16,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.surface, width: 3),
                      ),
                    ),
                  ),
                for (final alert in layered)
                  Marker(
                    point: LatLng(alert.latitude, alert.longitude),
                    width: 40,
                    height: 40,
                    child: Semantics(
                      button: true,
                      label: alert.title,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _selectFromMap(alerts, alert),
                        child: Center(
                          child: _Pin(
                            alert: alert,
                            selected: alert.id == _selectedId,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (here != null)
                      IconButton(
                        tooltip: 'Centre on me',
                        onPressed: () => _map.move(here, 6.5),
                        style: IconButton.styleFrom(
                          backgroundColor: c.surface,
                          fixedSize: const Size(48, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(color: c.line),
                          ),
                        ),
                        icon: const Icon(Icons.my_location_outlined),
                      ),
                  ],
                ),
              ),
              if (alerts.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: MediaQuery.textScalerOf(context).scale(76) + 12,
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: alerts.length,
                    onPageChanged: (i) => _focus(alerts[i]),
                    itemBuilder: (context, i) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: _MapCard(alert: alerts[i], here: here),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Pin extends StatelessWidget {
  final DisasterAlert alert;
  final bool selected;
  const _Pin({required this.alert, required this.selected});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = c.severity(alert.severity);
    // Minor events are dots, so the serious ones stand out from afar.
    if (alert.severityRank < 2 && !selected) {
      return Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: c.surface, width: 2),
        ),
      );
    }
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: selected ? c.ink : c.surface, width: 2),
      ),
      child: Icon(alertIcon(alert.alertType), color: c.onSeverity, size: 18),
    );
  }
}

class _MapCard extends StatelessWidget {
  final DisasterAlert alert;
  final LatLng? here;
  const _MapCard({required this.alert, required this.here});

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: InkWell(
      onTap: () => Navigator.push(context, AlertDetailScreen.route(alert)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            SeverityMark(alert),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alert.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall,
                  ),
                  Text(
                    '${severityLabel(alert.severity)}, '
                    '${timeAgo(alert.timestamp)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall,
                  ),
                ],
              ),
            ),
            if (here != null) ...[
              const SizedBox(width: 12),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RangeLabel(
                    km: alert.distanceFrom(here!.latitude, here!.longitude),
                    bearing: alert.bearingFrom(here!.latitude, here!.longitude),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
