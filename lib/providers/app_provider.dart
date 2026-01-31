import 'package:flutter/foundation.dart';
import '../models/alert_model.dart';
import '../models/user_model.dart';
import '../services/alert_manager.dart';
import '../services/firebase_service.dart';
import '../services/mesh_network_service.dart';
import '../services/location_service.dart';
import '../services/local_storage_service.dart';
import '../services/connectivity_service.dart';

/// Main application state provider
class AppProvider extends ChangeNotifier {
  final AlertManager _alertManager = AlertManager();
  final FirebaseService _firebaseService = FirebaseService();
  final MeshNetworkService _meshNetwork = MeshNetworkService();
  final LocationService _locationService = LocationService();
  final LocalStorageService _localStorage = LocalStorageService();
  final ConnectivityService _connectivityService = ConnectivityService();

  // State
  bool _isInitialized = false;
  bool _isLoading = true;
  String? _error;
  List<DisasterAlert> _alerts = [];
  AppUser? _currentUser;
  AlertManagerStatus _status = AlertManagerStatus.uninitialized;
  MeshNetworkStatus _meshStatus = MeshNetworkStatus.uninitialized;
  int _meshPeerCount = 0;
  String? _currentAddress;
  bool _isOnline = true;

  // Filter & sort state
  String? _severityFilter;
  String? _typeFilter;
  bool _showUnreadOnly = false;
  final Map<String, bool> _sourceSettings = {
    'usgs': true,
    'gdacs': true,
    'openweather': true,
    'manual': true,
    'mesh': true,
  };

  // Getters
  bool get isInitialized => _isInitialized;
  bool get isLoading => _isLoading;
  String? get error => _error;
  List<DisasterAlert> get alerts => _filteredAlerts;
  List<DisasterAlert> get allAlerts => _alerts;
  AppUser? get currentUser => _currentUser;
  AlertManagerStatus get status => _status;
  MeshNetworkStatus get meshStatus => _meshStatus;
  int get meshPeerCount => _meshPeerCount;
  String? get currentAddress => _currentAddress;
  bool get isAuthenticated => _firebaseService.isAuthenticated;
  bool get isAuthority => _currentUser?.isAuthority ?? false;
  double? get userLatitude => _locationService.latitude;
  double? get userLongitude => _locationService.longitude;
  bool get isOnline => _isOnline;

  int get unreadCount => _alerts.where((a) => !a.isRead).length;
  int get criticalCount =>
      _alerts.where((a) => a.severity == 'critical').length;

  // Filtered alerts based on current filters
  List<DisasterAlert> get _filteredAlerts {
    var filtered = _alerts;

    if (_showUnreadOnly) {
      filtered = filtered.where((a) => !a.isRead).toList();
    }
    if (_severityFilter != null) {
      filtered = filtered.where((a) => a.severity == _severityFilter).toList();
    }
    if (_typeFilter != null) {
      filtered = filtered.where((a) => a.alertType == _typeFilter).toList();
    }

    return filtered;
  }

  /// Initialize the application
  Future<void> initialize() async {
    if (_isInitialized) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Initialize connectivity service
      await _connectivityService.initialize();

      // Initialize alert manager (handles all services)
      await _alertManager.initialize();

      // Setup listeners
      _setupListeners();

      _isInitialized = true;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Setup stream listeners
  void _setupListeners() {
    // Alerts stream
    _alertManager.alertsStream.listen((alerts) {
      _alerts = alerts;
      notifyListeners();
    });

    // Status stream
    _alertManager.statusStream.listen((status) {
      _status = status;
      notifyListeners();
    });

    // User stream
    _firebaseService.userStream.listen((user) {
      _currentUser = user;
      notifyListeners();
    });

    // Mesh status stream
    _meshNetwork.statusStream.listen((status) {
      _meshStatus = status;
      notifyListeners();
    });

    // Mesh peer count stream
    _meshNetwork.peerCountStream.listen((count) {
      _meshPeerCount = count;
      notifyListeners();
    });

    // Address stream
    _locationService.addressStream.listen((address) {
      _currentAddress = address;
      notifyListeners();
    });

    // Connectivity stream
    _connectivityService.connectivityStream.listen((isOnline) {
      _isOnline = isOnline;
      notifyListeners();
    });
  }

  /// Start monitoring for alerts
  Future<void> startMonitoring() async {
    await _alertManager.startMonitoring();
  }

  /// Stop monitoring
  Future<void> stopMonitoring() async {
    await _alertManager.stopMonitoring();
  }

  // ============ Authentication ============

  /// Sign in
  Future<void> signIn(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _firebaseService.signInWithEmail(email, password);
      await _firebaseService.getFcmToken();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = _parseAuthError(e.toString());
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  /// Register
  Future<void> register(
    String email,
    String password,
    String displayName,
  ) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _firebaseService.registerWithEmail(email, password, displayName);
      await _firebaseService.getFcmToken();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = _parseAuthError(e.toString());
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  /// Sign out
  Future<void> signOut() async {
    await _firebaseService.signOut();
    _currentUser = null;
    notifyListeners();
  }

  String _parseAuthError(String error) {
    if (error.contains('user-not-found')) {
      return 'No user found with this email';
    }
    if (error.contains('wrong-password')) {
      return 'Incorrect password';
    }
    if (error.contains('email-already-in-use')) {
      return 'Email is already registered';
    }
    if (error.contains('weak-password')) {
      return 'Password is too weak';
    }
    if (error.contains('invalid-email')) {
      return 'Invalid email address';
    }
    return 'Authentication failed';
  }

  // ============ Alert Management ============

  /// Create manual alert
  Future<DisasterAlert> createAlert({
    required String title,
    required String description,
    required String severity,
    required String alertType,
    required double latitude,
    required double longitude,
    double radiusKm = 50,
    String? instructions,
    DateTime? expiresAt,
  }) async {
    return await _alertManager.createManualAlert(
      title: title,
      description: description,
      severity: severity,
      alertType: alertType,
      latitude: latitude,
      longitude: longitude,
      radiusKm: radiusKm,
      instructions: instructions,
      expiresAt: expiresAt,
    );
  }

  /// Trigger test alert
  Future<void> triggerTestAlert() async {
    await _alertManager.triggerTestAlert();
  }

  /// Broadcast test alert via mesh network
  Future<int> broadcastTestAlert() async {
    final testAlert = DisasterAlert(
      id: 'mesh-test-${DateTime.now().millisecondsSinceEpoch}',
      title: 'Mesh Broadcast Test',
      description:
          'This is a test alert sent via mesh network from another device!',
      severity: 'warning',
      alertType: 'test',
      source: 'mesh_network',
      latitude: _locationService.latitude ?? 0,
      longitude: _locationService.longitude ?? 0,
      timestamp: DateTime.now(),
    );

    final count = await _meshNetwork.broadcastAlert(testAlert);
    debugPrint('Broadcast test alert to $count peers');
    return count;
  }

  /// Mark alert as read
  Future<void> markAsRead(String alertId) async {
    await _alertManager.markAsRead(alertId);
  }

  /// Mark all as read
  Future<void> markAllAsRead() async {
    await _alertManager.markAllAsRead();
  }

  /// Delete alert
  Future<void> deleteAlert(String alertId) async {
    await _alertManager.deleteAlert(alertId);
  }

  /// Get alert by ID
  DisasterAlert? getAlert(String id) {
    return _alertManager.getAlert(id);
  }

  // ============ Filters ============

  /// Set severity filter
  void setSeverityFilter(String? severity) {
    _severityFilter = severity;
    notifyListeners();
  }

  /// Set type filter
  void setTypeFilter(String? type) {
    _typeFilter = type;
    notifyListeners();
  }

  /// Toggle unread only filter
  void toggleUnreadOnly() {
    _showUnreadOnly = !_showUnreadOnly;
    notifyListeners();
  }

  /// Clear all filters
  void clearFilters() {
    _severityFilter = null;
    _typeFilter = null;
    _showUnreadOnly = false;
    notifyListeners();
  }

  // ============ Settings ============

  /// Toggle mesh network
  Future<void> toggleMeshNetwork(bool enabled) async {
    await _localStorage.setMeshNetworkEnabled(enabled);
    if (enabled) {
      // Initialize first, then start
      final initialized = await _meshNetwork.initialize();
      if (initialized) {
        await _meshNetwork.start();
      } else {
        _error = 'Failed to initialize mesh network. Check permissions.';
      }
    } else {
      await _meshNetwork.stop();
    }
    notifyListeners();
  }

  /// Toggle notifications
  Future<void> toggleNotifications(bool enabled) async {
    await _localStorage.setNotificationsEnabled(enabled);
    notifyListeners();
  }

  /// Toggle SMS alerts
  Future<void> toggleSmsAlerts(bool enabled) async {
    await _localStorage.setSmsAlertsEnabled(enabled);
    notifyListeners();
  }

  /// Set alert radius
  Future<void> setAlertRadius(double radiusKm) async {
    await _localStorage.setAlertRadius(radiusKm);
    notifyListeners();
  }

  // Settings getters
  bool get notificationsEnabled => _localStorage.notificationsEnabled;
  bool get meshNetworkEnabled => _localStorage.meshNetworkEnabled;
  bool get smsAlertsEnabled => _localStorage.smsAlertsEnabled;
  double get alertRadius => _localStorage.alertRadius;
  Map<String, bool> get sourceSettings => _sourceSettings;

  /// Toggle a specific alert source
  Future<void> toggleSource(String source, bool enabled) async {
    _sourceSettings[source] = enabled;
    // We could persist this to local storage here if needed
    // For now we'll just update the disaster service
    _alertManager.updateSourceSettings(_sourceSettings);
    notifyListeners();
  }

  // ============ Cleanup ============

  /// Cleanup old data
  Future<void> cleanup() async {
    await _alertManager.cleanup();
  }

  @override
  void dispose() {
    _alertManager.dispose();
    _connectivityService.dispose();
    super.dispose();
  }
}
