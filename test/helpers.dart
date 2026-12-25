import 'package:crisisnet/models/alert_model.dart';

DisasterAlert alert({
  String? id,
  String title = 'River over its banks at Bantwal',
  String description = 'Water is entering low streets near the bridge.',
  String severity = 'high',
  String type = 'flood',
  String source = AlertSources.manual,
  double lat = 12.89,
  double lng = 75.03,
  double radiusKm = 10,
  Duration age = const Duration(minutes: 20),
  Duration? endsIn = const Duration(days: 1),
  String? sourceId,
  int hops = 0,
  bool read = false,
  Map<String, dynamic>? metadata,
}) {
  final now = DateTime.now();
  return DisasterAlert(
    id: id,
    title: title,
    description: description,
    severity: severity,
    alertType: type,
    source: source,
    latitude: lat,
    longitude: lng,
    radiusKm: radiusKm,
    timestamp: now.subtract(age),
    expiresAt: endsIn == null ? null : now.add(endsIn),
    sourceId: sourceId,
    hopCount: hops,
    isRead: read,
    metadata: metadata,
  );
}

/// Mangaluru, India.
const homeLat = 12.9141, homeLng = 74.8560;
