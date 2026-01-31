import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/alert_model.dart';
import 'firebase_service.dart';
import 'disaster_source_service.dart';
import 'mesh_network_service.dart';
import 'sms_service.dart';
import 'notification_service.dart';
import 'location_service.dart';
import 'local_storage_service.dart';
import '../config/env_config.dart';

/// Central alert management service
/// Coordinates all alert sources, delivery channels, and deduplication
class AlertManager {
  static final AlertManager _instance = AlertManager._internal();
  factory AlertManager() => _instance;
  AlertManager._internal();

  // Services
  final FirebaseService _firebaseService = FirebaseService();
  final DisasterSourceService _disasterSource = DisasterSourceService();
  final MeshNetworkService _meshNetwork = MeshNetworkService();
  final SmsService _smsService = SmsService();
  final NotificationService _notificationService = NotificationService();
  final LocationService _locationService = LocationService();
  final LocalStorageService _localStorage = LocalStorageService();

  // State
  bool _isInitialized = false;
  final List<DisasterAlert> _activeAlerts = [];
  final Set<String> _processedHashes = {};

  // Stream controllers
  final StreamController<List<DisasterAlert>> _alertsController =
      StreamController<List<DisasterAlert>>.broadcast();
  final StreamController<DisasterAlert> _newAlertController =
      StreamController<DisasterAlert>.broadcast();
  final StreamController<AlertManagerStatus> _statusController =
      StreamController<AlertManagerStatus>.broadcast();

  // Subscriptions
  final List<StreamSubscription> _subscriptions = [];

  // Public streams
  Stream<List<DisasterAlert>> get alertsStream => _alertsController.stream;
  Stream<DisasterAlert> get newAlertStream => _newAlertController.stream;
  Stream<AlertManagerStatus> get statusStream => _statusController.stream;

  // Public getters
  List<DisasterAlert> get activeAlerts => List.unmodifiable(_activeAlerts);
  int get unreadCount => _activeAlerts.where((a) => !a.isRead).length;
  bool get isInitialized => _isInitialized;

  /// Initialize all services
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      _updateStatus(AlertManagerStatus.initializing);

      // Initialize environment config
      await EnvConfig.init();

      // Initialize local storage first
      await _localStorage.initialize();

      // Load cached alerts
      _loadCachedAlerts();

      // Initialize Firebase
      await _firebaseService.initialize();

      // Initialize notifications
      await _notificationService.initialize();

      // Initialize location
      await _locationService.initialize();

      // Initialize mesh network if enabled
      if (_localStorage.meshNetworkEnabled) {
        await _meshNetwork.initialize();
      }

      // Setup listeners
      _setupListeners();

      _isInitialized = true;
      _updateStatus(AlertManagerStatus.ready);
    } catch (e) {
      debugPrint('AlertManager initialization failed: $e');
      _updateStatus(AlertManagerStatus.error);
      rethrow;
    }
  }

  /// Start all alert sources
  Future<void> startMonitoring() async {
    if (!_isInitialized) {
      await initialize();
    }

    // Start Firebase listener
    _firebaseService.startAlertsListener(
      userLat: _locationService.latitude,
      userLng: _locationService.longitude,
      radiusKm: _localStorage.alertRadius,
    );

    // Start disaster source polling
    _disasterSource.startPolling();

    // Start mesh network
    if (_localStorage.meshNetworkEnabled) {
      await _meshNetwork.start();
    }

    // Start location updates
    _locationService.startPositionUpdates();

    _updateStatus(AlertManagerStatus.monitoring);
  }

  /// Stop monitoring
  Future<void> stopMonitoring() async {
    _disasterSource.stopPolling();
    await _meshNetwork.stop();
    _locationService.stopPositionUpdates();
    _updateStatus(AlertManagerStatus.ready);
  }

  /// Setup stream listeners
  void _setupListeners() {
    // Firebase alerts
    _subscriptions.add(
      _firebaseService.alertsStream.listen((alerts) {
        for (final alert in alerts) {
          _processAlert(alert, source: 'firebase');
        }
      }),
    );

    // Disaster source alerts
    _subscriptions.add(
      _disasterSource.alertStream.listen((alert) {
        _processAlert(alert, source: 'disaster_source');
      }),
    );

    // Mesh network alerts
    _subscriptions.add(
      _meshNetwork.receivedAlerts.listen((alert) {
        _processAlert(alert, source: 'mesh');
      }),
    );

    // Notification taps
    _subscriptions.add(
      _notificationService.onNotificationTap.listen((alertId) {
        if (alertId != null) {
          markAsRead(alertId);
        }
      }),
    );

    // Location updates
    _subscriptions.add(
      _locationService.positionStream.listen((position) {
        // Update Firebase with new location
        if (_firebaseService.isAuthenticated) {
          _firebaseService.updateUserLocation(
            _firebaseService.currentUser!.uid,
            position.latitude,
            position.longitude,
          );
        }
      }),
    );
  }

  /// Load cached alerts from local storage
  void _loadCachedAlerts() {
    final cached = _localStorage.getRecentAlerts(limit: 100);
    for (final alert in cached) {
      if (!_processedHashes.contains(alert.contentHash)) {
        _activeAlerts.add(alert);
        _processedHashes.add(alert.contentHash);
      }
    }
    _sortAndEmitAlerts();
  }

  /// Process an incoming alert
  Future<void> _processAlert(
    DisasterAlert alert, {
    required String source,
  }) async {
    // Check for duplicates
    if (_isDuplicate(alert)) {
      debugPrint('Duplicate alert ignored: ${alert.contentHash}');
      return;
    }

    // Check if alert is expired
    if (alert.isExpired) {
      debugPrint('Expired alert ignored: ${alert.id}');
      return;
    }

    // Check location relevance (skip for mesh alerts - they come from nearby devices)
    if (source != 'mesh' && _locationService.currentPosition != null) {
      if (!alert.isRelevantTo(
        _locationService.latitude!,
        _locationService.longitude!,
      )) {
        debugPrint('Alert not relevant to user location: ${alert.id}');
        return;
      }
    }

    // Log mesh alert reception
    if (source == 'mesh') {
      debugPrint('📥 MESH ALERT RECEIVED: ${alert.title}');
    }

    // Mark as processed
    _processedHashes.add(alert.contentHash);
    await _localStorage.markHashAsSeen(alert.contentHash);

    // Add to active alerts
    _activeAlerts.add(alert);
    _sortAndEmitAlerts();

    // Save to local storage
    await _localStorage.saveAlert(alert);

    // Emit new alert event
    _newAlertController.add(alert);

    // Show notification
    if (_localStorage.notificationsEnabled) {
      await _notificationService.showAlertNotification(alert);
    }

    // Forward via mesh network (relay to other peers)
    if (_localStorage.meshNetworkEnabled && source != 'mesh') {
      await _meshNetwork.broadcastAlert(alert);
    }

    // Upload to Firebase if from external source
    if (_firebaseService.isAuthenticated && source == 'disaster_source') {
      await _firebaseService.createAlert(alert);
    }

    debugPrint('Alert processed: ${alert.title} from $source');
  }

  /// Check if alert is a duplicate
  bool _isDuplicate(DisasterAlert alert) {
    if (_processedHashes.contains(alert.contentHash)) {
      return true;
    }
    if (_localStorage.hasSeenHash(alert.contentHash)) {
      return true;
    }
    return false;
  }

  /// Sort alerts by timestamp and emit
  void _sortAndEmitAlerts() {
    _activeAlerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    _alertsController.add(List.from(_activeAlerts));
  }

  /// Create manual alert (authorities only)
  Future<DisasterAlert> createManualAlert({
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
    final alert = DisasterAlert(
      title: title,
      description: description,
      severity: severity,
      alertType: alertType,
      source: 'manual',
      latitude: latitude,
      longitude: longitude,
      radiusKm: radiusKm,
      instructions: instructions,
      expiresAt: expiresAt,
    );

    // Save to Firebase
    if (_firebaseService.isAuthenticated) {
      await _firebaseService.createAlert(alert);
    }

    // Process locally
    await _processAlert(alert, source: 'manual');

    return alert;
  }

  /// Trigger test alert
  Future<DisasterAlert> triggerTestAlert() async {
    return await createManualAlert(
      title: 'Test Alert - Please Ignore',
      description:
          'This is a test of the emergency alert system. '
          'No action is required. This is only a test.',
      severity: 'critical', // Use critical to play emergency alert sound
      alertType: 'other',
      latitude: _locationService.latitude ?? 0,
      longitude: _locationService.longitude ?? 0,
      radiusKm: 10,
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );
  }

  /// Send SMS alert to specific users
  Future<List<SmsResult>> sendSmsAlert(
    DisasterAlert alert,
    List<String> phoneNumbers,
  ) async {
    return await _smsService.sendBulkAlertSms(
      alert: alert,
      phoneNumbers: phoneNumbers,
    );
  }

  /// Mark alert as read
  Future<void> markAsRead(String alertId) async {
    final index = _activeAlerts.indexWhere((a) => a.id == alertId);
    if (index != -1) {
      _activeAlerts[index] = _activeAlerts[index].copyWith(isRead: true);
      await _localStorage.markAlertAsRead(alertId);

      if (_firebaseService.isAuthenticated) {
        await _firebaseService.markAlertAsRead(alertId);
      }

      _sortAndEmitAlerts();
    }
  }

  /// Mark all alerts as read
  Future<void> markAllAsRead() async {
    for (int i = 0; i < _activeAlerts.length; i++) {
      if (!_activeAlerts[i].isRead) {
        _activeAlerts[i] = _activeAlerts[i].copyWith(isRead: true);
        await _localStorage.markAlertAsRead(_activeAlerts[i].id);
      }
    }
    _sortAndEmitAlerts();
  }

  /// Delete alert
  Future<void> deleteAlert(String alertId) async {
    _activeAlerts.removeWhere((a) => a.id == alertId);
    await _localStorage.deleteAlert(alertId);
    _sortAndEmitAlerts();
  }

  /// Clean up old data
  Future<void> cleanup() async {
    await _localStorage.deleteExpiredAlerts();
    await _localStorage.deleteOldAlerts();
    await _localStorage.cleanOldHashes();

    // Remove expired from active list
    _activeAlerts.removeWhere((a) => a.isExpired);
    _sortAndEmitAlerts();
  }

  /// Update enabled sources
  void updateSourceSettings(Map<String, bool> settings) {
    _disasterSource.updateEnabledSources(settings);
  }

  /// Update status
  void _updateStatus(AlertManagerStatus status) {
    _statusController.add(status);
  }

  /// Get alert by ID
  DisasterAlert? getAlert(String id) {
    try {
      return _activeAlerts.firstWhere((a) => a.id == id);
    } catch (e) {
      return _localStorage.getAlert(id);
    }
  }

  /// Get alerts by severity
  List<DisasterAlert> getAlertsBySeverity(String severity) {
    return _activeAlerts.where((a) => a.severity == severity).toList();
  }

  /// Get alerts by type
  List<DisasterAlert> getAlertsByType(String type) {
    return _activeAlerts.where((a) => a.alertType == type).toList();
  }

  /// Dispose resources
  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    _alertsController.close();
    _newAlertController.close();
    _statusController.close();
    _disasterSource.dispose();
    _meshNetwork.dispose();
    _notificationService.dispose();
    _locationService.dispose();
  }
}

/// Alert manager status
enum AlertManagerStatus {
  uninitialized,
  initializing,
  ready,
  monitoring,
  error,
}
