import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/alert_model.dart';
import '../models/user_model.dart';
import '../services/alert_manager.dart';
import '../services/connectivity_service.dart';
import '../services/disaster_source_service.dart';
import '../services/firebase_service.dart';
import '../services/local_storage_service.dart';
import '../services/location_service.dart';
import '../services/mesh_network_service.dart';
import '../services/notification_service.dart';
import '../services/permission_service.dart';

enum AlertScope { nearby, worldwide }

enum AlertFilter { all, critical, high, unread }

/// Everything the screens show and every action they offer.
class AppProvider extends ChangeNotifier {
  AppProvider() {
    _location = LocationService(_storage);
    _manager = AlertManager(
      storage: _storage,
      sources: _sources,
      mesh: _mesh,
      firebase: _firebase,
      notifications: _notifications,
      location: _location,
    );
  }

  final _storage = LocalStorageService();
  final _sources = DisasterSourceService();
  final _mesh = MeshNetworkService();
  final _firebase = FirebaseService();
  final _notifications = NotificationService();
  final _connectivity = ConnectivityService();
  final _permissions = PermissionService();
  late final LocationService _location;
  late final AlertManager _manager;

  final List<StreamSubscription<Object?>> _subs = [];
  final _openRequests = StreamController<DisasterAlert>.broadcast();
  Timer? _clock;

  bool _isReady = false;
  bool _isOnline = true;
  bool _isRefreshing = false;
  bool _disposed = false;
  AppUser? _user;
  AlertScope? _scope;
  AlertFilter _filter = AlertFilter.all;
  LocationAccess _locationAccess = LocationAccess.denied;
  DateTime? _lastAreaShare;

  // ------------------------------------------------------------- Start-up

  /// Gets saved alerts on screen, then connects everything else.
  Future<void> initialize() async {
    if (_isReady) return;
    await _storage.initialize();
    _location.loadLastPosition();
    _sources.enabled = _sources.enabled.difference(_storage.disabledSources);
    _listen();
    await _manager.initialize();
    _isReady = true;
    notifyListeners();
    if (setupDone) await startMonitoring();
  }

  void _listen() {
    _subs.addAll([
      _manager.changes.listen((_) => notifyListeners()),
      _mesh.changes.listen((_) => notifyListeners()),
      _location.changes.listen((_) => _onLocation()),
      _firebase.userStream.listen((user) {
        _user = user;
        notifyListeners();
      }),
      _notifications.taps.listen(_open),
      _connectivity.changes.listen((online) {
        final cameBack = online && !_isOnline;
        _isOnline = online;
        notifyListeners();
        if (cameBack) refresh();
      }),
    ]);
  }

  bool _monitoring = false;

  Future<void> startMonitoring() async {
    if (_monitoring) return;
    _monitoring = true;

    _isOnline = await _connectivity.isOnline();
    await _firebase.initialize();
    try {
      await _notifications.initialize(withPush: _firebase.isAvailable);
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }
    final launchId = _notifications.launchAlertId;
    if (launchId != null) _open(launchId);

    _firebase.startAlertsListener();
    _syncSourcePosition();
    _sources.startPolling();
    if (meshEnabled) unawaited(_mesh.start());
    unawaited(_startLocation());

    // Keeps "5 min ago" honest and clears alerts as they end.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      _manager.removeExpired();
      notifyListeners();
    });
    notifyListeners();
  }

  void _open(String id) {
    final alert = _manager.byId(id);
    if (alert != null) _openRequests.add(alert);
  }

  Future<void> _startLocation() async {
    _locationAccess = await _location.checkAccess();
    if (!_disposed) notifyListeners();
    await _location.start();
  }

  void _syncSourcePosition() {
    _sources
      ..latitude = latitude
      ..longitude = longitude;
  }

  void _onLocation() {
    _syncSourcePosition();
    notifyListeners();
    final last = _lastAreaShare;
    if (last == null ||
        DateTime.now().difference(last) > const Duration(minutes: 15)) {
      _lastAreaShare = DateTime.now();
      _firebase.updateArea(latitude!, longitude!);
    }
  }

  // ---------------------------------------------------------------- State

  bool get isReady => _isReady;
  bool get setupDone => _storage.setupDone;
  bool get isOnline => _isOnline;
  bool get isRefreshing => _isRefreshing;

  /// Alerts the app should open because a notification was tapped.
  Stream<DisasterAlert> get openRequests => _openRequests.stream;

  double? get latitude => _location.latitude;
  double? get longitude => _location.longitude;
  bool get hasLocation => latitude != null && longitude != null;
  String? get placeName => _location.place;
  LocationAccess get locationAccess => _locationAccess;

  MeshStatus get meshStatus => _mesh.status;
  int get meshPeerCount => _mesh.peerCount;
  String? get meshProblem => _mesh.problem;

  AppUser? get user => _user;
  bool get isAuthority => _user?.isAuthority ?? false;
  bool get accountsAvailable => _firebase.isAvailable;

  bool get notificationsEnabled => _storage.notificationsEnabled;
  bool get meshEnabled => _storage.meshEnabled;
  double get alertRadiusKm => _storage.alertRadiusKm;

  bool get hasWeatherKey => _sources.hasWeatherKey;
  bool isSourceEnabled(String source) => _sources.enabled.contains(source);
  FeedStatus feedStatus(String source) => _sources.statusOf(source);

  /// When any public feed was last read.
  DateTime? get lastChecked {
    final times = [
      for (final s in _sources.enabled) ?feedStatus(s).lastSuccess,
    ];
    return times.isEmpty ? null : times.reduce((a, b) => a.isAfter(b) ? a : b);
  }

  // --------------------------------------------------------------- Alerts

  /// Every current alert from the sources that are switched on, newest first.
  List<DisasterAlert> get allAlerts => [
    for (final alert in _manager.alerts)
      if (!_storage.disabledSources.contains(alert.source)) alert,
  ];

  bool isNearby(DisasterAlert alert) =>
      alert.isTest ||
      (hasLocation && alert.isNear(latitude!, longitude!, alertRadiusKm));

  /// The most serious first, then the closest.
  List<DisasterAlert> get nearbyAlerts {
    final list = allAlerts.where(isNearby).toList();
    if (!hasLocation) return list;
    double distance(DisasterAlert a) => a.distanceFrom(latitude!, longitude!);
    return list..sort((a, b) {
      final bySeverity = b.severityRank.compareTo(a.severityRank);
      return bySeverity != 0 ? bySeverity : distance(a).compareTo(distance(b));
    });
  }

  AlertScope get scope =>
      _scope ?? (hasLocation ? AlertScope.nearby : AlertScope.worldwide);
  AlertFilter get filter => _filter;

  /// What the feed lists right now.
  List<DisasterAlert> get visibleAlerts {
    final base = scope == AlertScope.nearby ? nearbyAlerts : allAlerts;
    return switch (_filter) {
      AlertFilter.all => base,
      AlertFilter.critical =>
        base.where((a) => a.severity == 'critical').toList(),
      AlertFilter.high => base.where((a) => a.severity == 'high').toList(),
      AlertFilter.unread => base.where((a) => !a.isRead).toList(),
    };
  }

  int get unreadNearbyCount => nearbyAlerts.where((a) => !a.isRead).length;

  void setScope(AlertScope scope) {
    _scope = scope;
    notifyListeners();
  }

  void setFilter(AlertFilter filter) {
    _filter = filter;
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    notifyListeners();
    if (!hasLocation) unawaited(_startLocation());
    await _sources.refresh();
    _isRefreshing = false;
    if (!_disposed) notifyListeners();
  }

  Future<void> markRead(DisasterAlert alert) => _manager.markRead([alert.id]);
  Future<void> markVisibleRead() =>
      _manager.markRead(visibleAlerts.map((a) => a.id).toList());
  Future<void> dismiss(DisasterAlert alert) => _manager.dismiss([alert]);
  Future<void> restore(DisasterAlert alert) => _manager.restore(alert);
  Future<void> dismissAll() => _manager.dismiss(_manager.alerts);
  Future<void> publish(DisasterAlert alert) => _manager.publish(alert);
  Future<void> soundTestAlert() => _manager.soundTestAlert();
  Future<int> sendMeshTest() => _manager.sendMeshTest();

  // ------------------------------------------------------------- Settings

  Future<void> setNotificationsEnabled(bool enabled) async {
    await _storage.setNotificationsEnabled(enabled);
    notifyListeners();
    if (enabled) await allowNotifications();
  }

  Future<void> setMeshEnabled(bool enabled) async {
    await _storage.setMeshEnabled(enabled);
    notifyListeners();
    if (!enabled) return _mesh.stop();
    await _permissions.nearbyDevices(ask: true);
    await _mesh.start();
  }

  Future<void> retryMesh() => setMeshEnabled(true);

  Future<void> setAlertRadiusKm(double km) async {
    await _storage.setAlertRadiusKm(km);
    notifyListeners();
  }

  Future<void> setSourceEnabled(String source, bool enabled) async {
    final disabled = _storage.disabledSources;
    enabled ? disabled.remove(source) : disabled.add(source);
    await _storage.setDisabledSources(disabled);
    enabled ? _sources.enabled.add(source) : _sources.enabled.remove(source);
    notifyListeners();
    if (enabled) await refresh();
  }

  // ---------------------------------------------------------- Permissions

  Future<Access> locationPermission() => _permissions.location();
  Future<Access> notificationPermission() => _permissions.notifications();
  Future<Access> nearbyPermission() => _permissions.nearbyDevices();

  Future<Access> allowLocation() async {
    final access = await _permissions.location(ask: true);
    if (access == Access.granted) unawaited(_startLocation());
    return access;
  }

  Future<Access> allowNotifications() => _permissions.notifications(ask: true);
  Future<Access> allowNearby() => _permissions.nearbyDevices(ask: true);
  Future<void> openSystemSettings() => _permissions.openSettings();

  Future<void> finishSetup() async {
    await _storage.setSetupDone();
    notifyListeners();
    await startMonitoring();
  }

  /// Picks up permissions changed while the app was in the background.
  Future<void> onResume() async {
    if (!_monitoring) return;
    unawaited(_startLocation());
    if (meshEnabled && meshStatus == MeshStatus.blocked) {
      unawaited(_mesh.start());
    }
    await refresh();
  }

  // -------------------------------------------------------------- Account

  Future<void> signIn(String email, String password) =>
      _firebase.signIn(email, password);
  Future<void> register(String email, String password, String name) =>
      _firebase.register(email, password, name);
  Future<void> signOut() => _firebase.signOut();

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _clock?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    _openRequests.close();
    _manager.dispose();
    _sources.dispose();
    _mesh.dispose();
    _firebase.dispose();
    _notifications.dispose();
    _location.dispose();
    super.dispose();
  }
}
