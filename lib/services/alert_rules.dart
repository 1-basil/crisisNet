import '../models/alert_model.dart';
import '../utils/geo.dart';

enum MergeResult {
  /// Already known, or less trustworthy than what we have.
  ignore,

  /// New details for a known alert. Update it without making noise.
  update,

  /// A new alert, or a known one that got more serious.
  raise,
}

/// Decides what to do with [incoming] given the stored copy, if any.
MergeResult mergeAlert(DisasterAlert? existing, DisasterAlert incoming) {
  if (existing == null) return MergeResult.raise;

  final worse = incoming.severityRank > existing.severityRank;

  // Nearby phones are not trusted to change what an official feed said.
  if (incoming.isFromMesh) {
    return existing.isFromMesh && worse
        ? MergeResult.raise
        : MergeResult.ignore;
  }

  if (worse) return MergeResult.raise;
  final changed =
      existing.isFromMesh ||
      existing.contentHash != incoming.contentHash ||
      existing.title != incoming.title ||
      existing.description != incoming.description ||
      existing.expiresAt != incoming.expiresAt;
  return changed ? MergeResult.update : MergeResult.ignore;
}

/// USGS and GDACS both report large quakes under their own ids.
bool isSameEarthquake(DisasterAlert a, DisasterAlert b) =>
    a.alertType == 'earthquake' &&
    b.alertType == 'earthquake' &&
    a.source != b.source &&
    a.timestamp.difference(b.timestamp).abs() < const Duration(minutes: 10) &&
    distanceKm(a.latitude, a.longitude, b.latitude, b.longitude) < 100;

/// Whether an alert should sound, given where the person is.
///
/// Without a position we cannot tell what is close, so only the most severe
/// events get through instead of every tremor on earth.
bool shouldNotify(
  DisasterAlert alert, {
  required double? latitude,
  required double? longitude,
  required double watchRadiusKm,
  DateTime? now,
}) {
  if (alert.isTest) return true;
  final age = (now ?? DateTime.now()).difference(alert.timestamp);
  final ongoing = alert.expiresAt != null && alert.alertType != 'earthquake'
      ? !alert.isExpired
      : age < const Duration(hours: 24);
  if (!ongoing) return false;
  if (latitude == null || longitude == null) {
    return alert.severity == 'critical';
  }
  return alert.isNear(latitude, longitude, watchRadiusKm);
}
