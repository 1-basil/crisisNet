import 'package:hive_flutter/hive_flutter.dart';
import '../models/alert_model.dart';
import '../models/user_model.dart';
import '../config/env_config.dart';

/// Local storage service using Hive for offline data persistence
class LocalStorageService {
  static final LocalStorageService _instance = LocalStorageService._internal();
  factory LocalStorageService() => _instance;
  LocalStorageService._internal();

  static const String _alertsBoxName = 'alerts';
  static const String _userBoxName = 'user';
  static const String _seenHashesBoxName = 'seen_hashes';
  static const String _settingsBoxName = 'settings';

  late Box<DisasterAlert> _alertsBox;
  late Box<AppUser> _userBox;
  late Box<String> _seenHashesBox;
  late Box<dynamic> _settingsBox;

  bool _isInitialized = false;

  /// Initialize local storage
  Future<void> initialize() async {
    if (_isInitialized) return;

    await Hive.initFlutter();

    // Register adapters
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(DisasterAlertAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(AppUserAdapter());
    }

    // Open boxes
    _alertsBox = await Hive.openBox<DisasterAlert>(_alertsBoxName);
    _userBox = await Hive.openBox<AppUser>(_userBoxName);
    _seenHashesBox = await Hive.openBox<String>(_seenHashesBoxName);
    _settingsBox = await Hive.openBox<dynamic>(_settingsBoxName);

    _isInitialized = true;
  }

  // ============ Alert Operations ============

  /// Save an alert to local storage
  Future<void> saveAlert(DisasterAlert alert) async {
    await _alertsBox.put(alert.id, alert);
  }

  /// Save multiple alerts
  Future<void> saveAlerts(List<DisasterAlert> alerts) async {
    final map = {for (var a in alerts) a.id: a};
    await _alertsBox.putAll(map);
  }

  /// Get an alert by ID
  DisasterAlert? getAlert(String id) {
    return _alertsBox.get(id);
  }

  /// Get all alerts
  List<DisasterAlert> getAllAlerts() {
    return _alertsBox.values.toList();
  }

  /// Get alerts sorted by timestamp (newest first)
  List<DisasterAlert> getRecentAlerts({int limit = 50}) {
    final alerts = _alertsBox.values.toList();
    alerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return alerts.take(limit).toList();
  }

  /// Get unread alerts
  List<DisasterAlert> getUnreadAlerts() {
    return _alertsBox.values.where((a) => !a.isRead).toList();
  }

  /// Get alerts for a location
  List<DisasterAlert> getAlertsForLocation(double lat, double lng) {
    return _alertsBox.values.where((a) => a.isRelevantTo(lat, lng)).toList();
  }

  /// Mark alert as read
  Future<void> markAlertAsRead(String id) async {
    final alert = _alertsBox.get(id);
    if (alert != null) {
      await _alertsBox.put(id, alert.copyWith(isRead: true));
    }
  }

  /// Delete an alert
  Future<void> deleteAlert(String id) async {
    await _alertsBox.delete(id);
  }

  /// Delete expired alerts
  Future<int> deleteExpiredAlerts() async {
    final now = DateTime.now();
    final expiredIds = <String>[];

    for (final alert in _alertsBox.values) {
      if (alert.expiresAt != null && alert.expiresAt!.isBefore(now)) {
        expiredIds.add(alert.id);
      }
    }

    await _alertsBox.deleteAll(expiredIds);
    return expiredIds.length;
  }

  /// Delete old alerts (older than given duration)
  Future<int> deleteOldAlerts({
    Duration maxAge = const Duration(days: 7),
  }) async {
    final cutoff = DateTime.now().subtract(maxAge);
    final oldIds = <String>[];

    for (final alert in _alertsBox.values) {
      if (alert.timestamp.isBefore(cutoff)) {
        oldIds.add(alert.id);
      }
    }

    await _alertsBox.deleteAll(oldIds);
    return oldIds.length;
  }

  // ============ Deduplication Operations ============

  /// Check if alert hash has been seen
  bool hasSeenHash(String hash) {
    return _seenHashesBox.containsKey(hash);
  }

  /// Mark hash as seen
  Future<void> markHashAsSeen(String hash) async {
    await _seenHashesBox.put(hash, DateTime.now().toIso8601String());
  }

  /// Clean old hashes from deduplication cache
  Future<int> cleanOldHashes() async {
    final window = Duration(minutes: EnvConfig.alertDeduplicationWindowMinutes);
    final cutoff = DateTime.now().subtract(window);
    final oldKeys = <String>[];

    for (final key in _seenHashesBox.keys) {
      final timestampStr = _seenHashesBox.get(key);
      if (timestampStr != null) {
        final timestamp = DateTime.tryParse(timestampStr);
        if (timestamp != null && timestamp.isBefore(cutoff)) {
          oldKeys.add(key);
        }
      }
    }

    await _seenHashesBox.deleteAll(oldKeys);
    return oldKeys.length;
  }

  // ============ User Operations ============

  /// Save user profile
  Future<void> saveUser(AppUser user) async {
    await _userBox.put('current_user', user);
  }

  /// Get current user
  AppUser? getCurrentUser() {
    return _userBox.get('current_user');
  }

  /// Delete user profile
  Future<void> deleteUser() async {
    await _userBox.delete('current_user');
  }

  // ============ Settings Operations ============

  /// Save a setting
  Future<void> saveSetting(String key, dynamic value) async {
    await _settingsBox.put(key, value);
  }

  /// Get a setting
  T? getSetting<T>(String key, {T? defaultValue}) {
    return _settingsBox.get(key, defaultValue: defaultValue) as T?;
  }

  /// Delete a setting
  Future<void> deleteSetting(String key) async {
    await _settingsBox.delete(key);
  }

  // Common settings helpers
  bool get notificationsEnabled =>
      getSetting<bool>('notifications_enabled', defaultValue: true) ?? true;

  Future<void> setNotificationsEnabled(bool value) =>
      saveSetting('notifications_enabled', value);

  bool get meshNetworkEnabled =>
      getSetting<bool>('mesh_network_enabled', defaultValue: true) ?? true;

  Future<void> setMeshNetworkEnabled(bool value) =>
      saveSetting('mesh_network_enabled', value);

  bool get smsAlertsEnabled =>
      getSetting<bool>('sms_alerts_enabled', defaultValue: false) ?? false;

  Future<void> setSmsAlertsEnabled(bool value) =>
      saveSetting('sms_alerts_enabled', value);

  double get alertRadius =>
      getSetting<double>('alert_radius', defaultValue: 100.0) ?? 100.0;

  Future<void> setAlertRadius(double value) =>
      saveSetting('alert_radius', value);

  // ============ Maintenance Operations ============

  /// Clear all local data
  Future<void> clearAll() async {
    await _alertsBox.clear();
    await _userBox.clear();
    await _seenHashesBox.clear();
    await _settingsBox.clear();
  }

  /// Get storage stats
  Map<String, dynamic> getStorageStats() {
    return {
      'alertCount': _alertsBox.length,
      'seenHashesCount': _seenHashesBox.length,
      'hasUser': _userBox.isNotEmpty,
      'settingsCount': _settingsBox.length,
    };
  }

  /// Close all boxes
  Future<void> close() async {
    await _alertsBox.close();
    await _userBox.close();
    await _seenHashesBox.close();
    await _settingsBox.close();
  }
}
