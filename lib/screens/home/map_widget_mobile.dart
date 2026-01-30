import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../config/app_theme.dart';
import '../../models/alert_model.dart';

/// Build OSM map widget with flutter_map (works on all platforms)
Widget buildMapWidget({
  required double latitude,
  required double longitude,
  required VoidCallback onMapReady,
  List<DisasterAlert> alerts = const [],
}) {
  // Create markers for alerts
  final markers = <Marker>[
    // User location marker
    Marker(
      point: LatLng(latitude, longitude),
      width: 40,
      height: 40,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.accentBlue,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: AppTheme.accentBlue.withValues(alpha: 0.5),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: const Icon(Icons.my_location, color: Colors.white, size: 20),
      ),
    ),
    // Alert markers
    ...alerts.map(
      (alert) => Marker(
        point: LatLng(alert.latitude, alert.longitude),
        width: 50,
        height: 50,
        child: _AlertMarker(alert: alert),
      ),
    ),
  ];

  // Trigger map ready callback after build
  WidgetsBinding.instance.addPostFrameCallback((_) => onMapReady());

  return FlutterMap(
    options: MapOptions(
      initialCenter: LatLng(latitude, longitude),
      initialZoom: 10.0,
      minZoom: 3.0,
      maxZoom: 18.0,
    ),
    children: [
      // OpenStreetMap tile layer (dark theme)
      TileLayer(
        urlTemplate:
            'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
        subdomains: const ['a', 'b', 'c', 'd'],
        userAgentPackageName: 'com.example.crisisnet',
        retinaMode: true,
      ),
      // Markers layer
      MarkerLayer(markers: markers),
      // Circle layer for alert radius
      CircleLayer(
        circles: alerts.map((alert) {
          // Clamp visual radius between 100m and 5km for better UI
          final visualRadiusKm = alert.radiusKm.clamp(0.1, 5.0);
          final severityColor = AppTheme.getSeverityColor(alert.severity);

          return CircleMarker(
            point: LatLng(alert.latitude, alert.longitude),
            radius: visualRadiusKm * 1000, // Convert km to meters
            useRadiusInMeter: true,
            color: severityColor.withValues(alpha: 0.1),
            borderColor: severityColor.withValues(alpha: 0.3),
            borderStrokeWidth: 1.5,
          );
        }).toList(),
      ),
      // Attribution
      const RichAttributionWidget(
        attributions: [
          TextSourceAttribution(
            'OpenStreetMap contributors',
            textStyle: TextStyle(color: AppTheme.textMuted, fontSize: 10),
          ),
          TextSourceAttribution(
            'CARTO',
            textStyle: TextStyle(color: AppTheme.textMuted, fontSize: 10),
          ),
        ],
      ),
    ],
  );
}

/// Alert marker widget
class _AlertMarker extends StatelessWidget {
  final DisasterAlert alert;

  const _AlertMarker({required this.alert});

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.getSeverityColor(alert.severity);
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.6),
            blurRadius: 8,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Icon(
        AppTheme.getAlertIcon(alert.alertType),
        color: Colors.white,
        size: 24,
      ),
    );
  }
}
