import 'dart:async';

import '../models/alert_model.dart';
import '../utils/format.dart';
import '../utils/geo.dart';
import 'alert_rules.dart';
import 'disaster_source_service.dart';
import 'firebase_service.dart';
import 'local_storage_service.dart';
import 'location_service.dart';
import 'mesh_network_service.dart';
import 'notification_service.dart';

/// Brings alerts together from every route, keeps one copy of each, and
/// decides which ones make a sound and which are passed on.
class AlertManager {
  AlertManager({
    required this.storage,
    required this.sources,
    required this.mesh,
    required this.firebase,
    required this.notifications,
    required this.location,
  });

  final LocalStorageService storage;
  final DisasterSourceService sources;
  final MeshNetworkService mesh;
  final FirebaseService firebase;
  final NotificationService notifications;
  final LocationService location;

  final Map<String, DisasterAlert> _alerts = {};
  final _changes = StreamController<void>.broadcast();
  final List<StreamSubscription<Object?>> _subs = [];

  Stream<void> get changes => _changes.stream;

  /// Newest first.
  List<DisasterAlert> get alerts =>
      _alerts.values.toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

  DisasterAlert? byId(String id) => _alerts[id];

  /// Loads what was saved and starts listening. Nothing here waits for the
  /// network, so the saved alerts are on screen straight away.
  Future<void> initialize() async {
    for (final alert in storage.alerts) {
      _alerts[alert.id] = alert;
    }
    await removeExpired();
    await storage.pruneDismissed();
    for (final alert in _alerts.values) {
      if (_isWorthCarrying(alert)) mesh.router.carry(alert);
    }
    _subs.addAll([
      sources.alertStream.listen(ingest),
      firebase.alertsStream.listen(ingest),
      mesh.receivedAlerts.listen((alert) => ingest([alert])),
      location.changes.listen((_) => _announceUnplaced()),
    ]);
    _changes.add(null);
  }

  /// Alerts from the mesh are remembered apart, so dismissing an unverified
  /// copy never hides the official one.
  static String _dismissKey(DisasterAlert alert) =>
      alert.isFromMesh ? 'mesh:${alert.contentHash}' : alert.contentHash;

  Future<void> ingest(List<DisasterAlert> incoming) async {
    final changed = <DisasterAlert>[];
    final raised = <DisasterAlert>[];

    for (final alert in incoming) {
      if (alert.isExpired) continue;
      final existing = _alerts[alert.id];
      if (existing == null &&
          (storage.wasDismissed(_dismissKey(alert)) || _isDuplicate(alert))) {
        continue;
      }
      final result = mergeAlert(existing, alert);
      if (result == MergeResult.ignore) continue;
      final merged = result == MergeResult.update
          ? alert.copyWith(isRead: existing!.isRead)
          : alert;
      _alerts[merged.id] = merged;
      changed.add(merged);
      if (result == MergeResult.raise) raised.add(merged);
    }
    if (changed.isEmpty) return;

    _changes.add(null);
    await storage.saveAlerts(changed);

    await _announce(raised);
  }

  /// Alerts that came in before the phone knew where it was. Once it does,
  /// the close ones still have to sound.
  final Set<String> _unplaced = {};

  Future<void> _announceUnplaced() async {
    if (location.latitude == null || _unplaced.isEmpty) return;
    final waiting = [
      for (final id in _unplaced)
        if (_alerts[id] case final alert? when !alert.isRead) alert,
    ];
    _unplaced.clear();
    await _announce(waiting);
  }

  Future<void> _announce(List<DisasterAlert> raised) async {
    // Loudest last, so its sound is the one that stays.
    raised.sort((a, b) => a.severityRank.compareTo(b.severityRank));
    for (final alert in raised) {
      if (_shouldNotify(alert)) {
        if (storage.notificationsEnabled) {
          await notifications.showAlert(alert, distance: _distanceText(alert));
        }
      } else if (location.latitude == null) {
        _unplaced.add(alert.id);
      }
      // Mesh alerts are relayed by the mesh itself.
      if (!alert.isFromMesh && _isWorthCarrying(alert)) {
        await mesh.broadcast(alert);
      }
    }
  }

  bool _isDuplicate(DisasterAlert alert) => _alerts.values.any(
    (known) =>
        !known.isFromMesh &&
        isSameEarthquake(known, alert) &&
        alert.severityRank <= known.severityRank,
  );

  bool _shouldNotify(DisasterAlert alert) => shouldNotify(
    alert,
    latitude: location.latitude,
    longitude: location.longitude,
    watchRadiusKm: storage.alertRadiusKm,
  );

  /// Phones around us need what matters here, not every event on earth.
  bool _isWorthCarrying(DisasterAlert alert) {
    if (alert.isTest) return false;
    if (alert.isFromMesh || alert.source == AlertSources.manual) return true;
    final lat = location.latitude, lng = location.longitude;
    if (lat == null || lng == null) return alert.severity == 'critical';
    return alert.isNear(lat, lng, storage.alertRadiusKm);
  }

  String? _distanceText(DisasterAlert alert) {
    final lat = location.latitude, lng = location.longitude;
    if (lat == null || lng == null) return null;
    final km = alert.distanceFrom(lat, lng);
    if (km < 1) return null;
    final point = compassPoint(alert.bearingFrom(lat, lng));
    return ' (${formatKm(km)} $point of you)';
  }

  /// Publishes an alert from a signed-in authority. Throws if the server
  /// refuses it, in which case nothing is shown or passed on.
  Future<void> publish(DisasterAlert alert) async {
    await firebase.publishAlert(alert);
    await ingest([alert]);
  }

  /// Sounds a drill on this phone. It is never uploaded or relayed.
  Future<void> soundTestAlert() {
    // Drop the previous drill so this one counts as new and sounds again.
    _alerts.remove(AlertSources.test);
    final drill = DisasterAlert(
      id: AlertSources.test,
      title: 'Test alert',
      description:
          'This is a drill on your phone only. Nobody else received it. '
          'A real critical alert sounds and looks like this.',
      severity: 'critical',
      alertType: 'other',
      source: AlertSources.test,
      latitude: location.latitude ?? 0,
      longitude: location.longitude ?? 0,
      radiusKm: 1,
      expiresAt: DateTime.now().add(const Duration(minutes: 10)),
    );
    return ingest([drill]);
  }

  /// Sends a harmless message to connected phones, to check the mesh works.
  /// It goes one hop and is not kept. Returns how many phones it reached.
  Future<int> sendMeshTest() => mesh.sendOnce(
    DisasterAlert(
      title: 'Mesh test from a nearby phone',
      description:
          'If you can read this, your phones can pass alerts to each other '
          'without a network. No action needed.',
      severity: 'info',
      alertType: 'other',
      source: AlertSources.meshTest,
      latitude: coarse(location.latitude ?? 0),
      longitude: coarse(location.longitude ?? 0),
      radiusKm: 1,
      expiresAt: DateTime.now().add(const Duration(minutes: 10)),
    ),
  );

  Future<void> markRead(Iterable<String> ids) async {
    final updated = [
      for (final id in ids)
        if (_alerts[id] case final alert? when !alert.isRead)
          alert.copyWith(isRead: true),
    ];
    if (updated.isEmpty) return;
    for (final alert in updated) {
      _alerts[alert.id] = alert;
    }
    _changes.add(null);
    await storage.saveAlerts(updated);
  }

  Future<void> dismiss(Iterable<DisasterAlert> dismissed) async {
    final list = dismissed.toList();
    for (final alert in list) {
      _alerts.remove(alert.id);
    }
    _changes.add(null);
    await storage.markDismissed(list.map(_dismissKey));
    await storage.deleteAlerts(list.map((a) => a.id));
  }

  Future<void> restore(DisasterAlert alert) async {
    _alerts[alert.id] = alert;
    _changes.add(null);
    await storage.undoDismissed(_dismissKey(alert));
    await storage.saveAlerts([alert]);
  }

  Future<void> removeExpired() async {
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final expired = _alerts.values
        .where(
          (a) =>
              a.isExpired ||
              (a.expiresAt == null && a.timestamp.isBefore(cutoff)) ||
              _isLegacyCopy(a),
        )
        .toList();
    if (expired.isEmpty) return;
    for (final alert in expired) {
      _alerts.remove(alert.id);
      mesh.router.forget(alert.contentHash);
    }
    if (!_changes.isClosed) _changes.add(null);
    await storage.deleteAlerts(expired.map((a) => a.id));
  }

  /// Version 1.0 saved a new copy of every feed entry on every poll, under
  /// random ids.
  static bool _isLegacyCopy(DisasterAlert a) =>
      const {
        AlertSources.usgs,
        AlertSources.gdacs,
        AlertSources.openWeather,
      }.contains(a.source) &&
      !a.id.startsWith('${a.source}-');

  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _changes.close();
  }
}
