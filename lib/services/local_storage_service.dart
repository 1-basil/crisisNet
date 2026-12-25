import 'package:hive_flutter/hive_flutter.dart';

import '../models/alert_model.dart';

/// Alerts, dismissals and settings kept on the phone, so the app is useful
/// the moment it opens with no signal.
class LocalStorageService {
  late Box<DisasterAlert> _alerts;
  late Box<String> _seen;
  late Box<dynamic> _settings;

  /// [path] is only given in tests.
  Future<void> initialize({String? path}) async {
    path == null ? await Hive.initFlutter() : Hive.init(path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(DisasterAlertAdapter());
    }
    _alerts = await _openOrReset<DisasterAlert>('alerts');
    _seen = await _openOrReset<String>('seen_hashes');
    _settings = await _openOrReset<dynamic>('settings');
  }

  /// A damaged cache must not stop the app from opening. The feeds refill it.
  Future<Box<T>> _openOrReset<T>(String name) async {
    try {
      return await Hive.openBox<T>(name);
    } catch (_) {
      await Hive.deleteBoxFromDisk(name);
      return Hive.openBox<T>(name);
    }
  }

  // Alerts

  List<DisasterAlert> get alerts => _alerts.values.toList();

  Future<void> saveAlerts(Iterable<DisasterAlert> alerts) =>
      _alerts.putAll({for (final a in alerts) a.id: a});

  Future<void> deleteAlerts(Iterable<String> ids) => _alerts.deleteAll(ids);

  // Alerts the person has removed, so feeds do not bring them back

  bool wasDismissed(String key) => _seen.containsKey(key);

  Future<void> markDismissed(Iterable<String> keys) {
    final now = DateTime.now().toIso8601String();
    return _seen.putAll({for (final k in keys) k: now});
  }

  Future<void> undoDismissed(String key) => _seen.delete(key);

  Future<void> pruneDismissed({
    Duration maxAge = const Duration(days: 30),
  }) async {
    final cutoff = DateTime.now().subtract(maxAge);
    final old = _seen.keys.where((key) {
      final at = DateTime.tryParse(_seen.get(key) ?? '');
      return at == null || at.isBefore(cutoff);
    }).toList();
    await _seen.deleteAll(old);
  }

  // Settings

  T _get<T>(String key, T fallback) {
    final value = _settings.get(key);
    return value is T ? value : fallback;
  }

  bool get setupDone => _get('setup_done', false);
  Future<void> setSetupDone() => _settings.put('setup_done', true);

  bool get notificationsEnabled => _get('notifications_enabled', true);
  Future<void> setNotificationsEnabled(bool v) =>
      _settings.put('notifications_enabled', v);

  bool get meshEnabled => _get('mesh_network_enabled', true);
  Future<void> setMeshEnabled(bool v) =>
      _settings.put('mesh_network_enabled', v);

  /// Version 1.0 only offered up to 5 km, which is less than the reach of any
  /// real hazard, so small saved values are lifted to the new minimum.
  double get alertRadiusKm =>
      _get<double>('alert_radius', 100).clamp(25, 1000).toDouble();
  Future<void> setAlertRadiusKm(double v) => _settings.put('alert_radius', v);

  Set<String> get disabledSources =>
      _get<List<dynamic>>('disabled_sources', const []).cast<String>().toSet();
  Future<void> setDisabledSources(Set<String> v) =>
      _settings.put('disabled_sources', v.toList());

  ({double lat, double lng, String? place})? get lastPosition {
    final lat = _settings.get('last_lat'), lng = _settings.get('last_lng');
    if (lat is! double || lng is! double) return null;
    return (lat: lat, lng: lng, place: _settings.get('last_place') as String?);
  }

  Future<void> setLastPosition(double lat, double lng, String? place) =>
      _settings.putAll({'last_lat': lat, 'last_lng': lng, 'last_place': place});
}
