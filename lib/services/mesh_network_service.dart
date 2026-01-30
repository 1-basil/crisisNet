import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/env_config.dart';
import '../models/alert_model.dart';

/// Mesh networking service for offline alert propagation
/// Uses Bluetooth LE and WiFi Direct for P2P communication
class MeshNetworkService {
  static final MeshNetworkService _instance = MeshNetworkService._internal();
  factory MeshNetworkService() => _instance;
  MeshNetworkService._internal();

  // Service identifiers
  static const String serviceId = 'com.crisisnet.mesh';
  static const String bleServiceUuid = '6E400001-B5A3-F393-E0A9-E50E24DCCA9E';

  // State
  bool _isInitialized = false;
  bool _isAdvertising = false;
  bool _isDiscovering = false;
  String? _deviceId;

  // Connected peers
  final Map<String, ConnectionInfo> _connectedPeers = {};
  final Map<String, ConnectionInfo> _pendingConnections = {};

  // Message deduplication cache
  final Set<String> _seenMessageHashes = {};
  final Duration _deduplicationWindow = Duration(
    minutes: EnvConfig.alertDeduplicationWindowMinutes,
  );
  final Map<String, DateTime> _messageTimestamps = {};

  // Stream controllers
  final StreamController<DisasterAlert> _receivedAlertController =
      StreamController<DisasterAlert>.broadcast();
  final StreamController<MeshNetworkStatus> _statusController =
      StreamController<MeshNetworkStatus>.broadcast();
  final StreamController<int> _peerCountController =
      StreamController<int>.broadcast();

  Stream<DisasterAlert> get receivedAlerts => _receivedAlertController.stream;
  Stream<MeshNetworkStatus> get statusStream => _statusController.stream;
  Stream<int> get peerCountStream => _peerCountController.stream;

  int get connectedPeerCount => _connectedPeers.length;
  bool get isActive => _isAdvertising || _isDiscovering;

  // Timers for periodic operations
  Timer? _cleanupTimer;
  Timer? _rediscoveryTimer;

  /// Initialize mesh networking
  Future<bool> initialize() async {
    if (_isInitialized) return true;

    try {
      // Request required permissions for Nearby Connections
      final permissionsGranted = await _requestPermissions();
      if (!permissionsGranted) {
        debugPrint('Mesh network: Required permissions not granted');
        _updateStatus(MeshNetworkStatus.error);
        return false;
      }

      // Generate or retrieve device ID
      final prefs = await SharedPreferences.getInstance();
      _deviceId = prefs.getString('mesh_device_id');
      if (_deviceId == null) {
        _deviceId = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
        await prefs.setString('mesh_device_id', _deviceId!);
      }

      // Load seen message hashes from cache
      final seenHashes = prefs.getStringList('seen_message_hashes') ?? [];
      _seenMessageHashes.addAll(seenHashes);

      // Start cleanup timer for deduplication cache
      _cleanupTimer = Timer.periodic(
        const Duration(minutes: 10),
        (_) => _cleanupDeduplicationCache(),
      );

      _isInitialized = true;
      _updateStatus(MeshNetworkStatus.initialized);
      debugPrint('Mesh network initialized successfully');
      return true;
    } catch (e) {
      debugPrint('Mesh network initialization failed: $e');
      _updateStatus(MeshNetworkStatus.error);
      return false;
    }
  }

  /// Request all required permissions for mesh networking
  Future<bool> _requestPermissions() async {
    try {
      debugPrint('Mesh network: Requesting permissions...');

      // Request location permissions (both required for Nearby Connections)
      final locationCoarse = await Permission.locationAlways.request();
      debugPrint('Coarse location: $locationCoarse');

      final locationStatus = await Permission.locationWhenInUse.request();
      if (!locationStatus.isGranted) {
        debugPrint('Location permission denied: $locationStatus');
        return false;
      }
      debugPrint('Fine location permission granted');

      // Request Bluetooth permissions (Android 12+)
      final bluetoothScan = await Permission.bluetoothScan.request();
      if (!bluetoothScan.isGranted) {
        debugPrint('Bluetooth scan permission denied: $bluetoothScan');
        // Continue anyway, might work on older Android versions
      } else {
        debugPrint('Bluetooth scan permission granted');
      }

      final bluetoothAdvertise = await Permission.bluetoothAdvertise.request();
      if (!bluetoothAdvertise.isGranted) {
        debugPrint(
          'Bluetooth advertise permission denied: $bluetoothAdvertise',
        );
        // Continue anyway
      } else {
        debugPrint('Bluetooth advertise permission granted');
      }

      final bluetoothConnect = await Permission.bluetoothConnect.request();
      if (!bluetoothConnect.isGranted) {
        debugPrint('Bluetooth connect permission denied: $bluetoothConnect');
        // Continue anyway
      } else {
        debugPrint('Bluetooth connect permission granted');
      }

      // Request nearby WiFi devices permission (Android 13+)
      final nearbyWifi = await Permission.nearbyWifiDevices.request();
      if (!nearbyWifi.isGranted) {
        debugPrint('Nearby WiFi devices permission denied: $nearbyWifi');
        // Continue anyway
      } else {
        debugPrint('Nearby WiFi devices permission granted');
      }

      debugPrint('Mesh network: All permissions requested');
      return true;
    } catch (e) {
      debugPrint('Permission request failed: $e');
      return false;
    }
  }

  /// Start mesh networking (both advertising and discovery)
  Future<void> start() async {
    if (!_isInitialized) {
      await initialize();
    }

    await startAdvertising();
    await startDiscovery();

    // Periodic rediscovery
    _rediscoveryTimer = Timer.periodic(
      Duration(seconds: EnvConfig.bluetoothScanIntervalSeconds),
      (_) => _rediscover(),
    );
  }

  /// Stop mesh networking
  Future<void> stop() async {
    await stopAdvertising();
    await stopDiscovery();
    _rediscoveryTimer?.cancel();
    _updateStatus(MeshNetworkStatus.stopped);
  }

  /// Start advertising this device
  Future<bool> startAdvertising() async {
    if (_isAdvertising) return true;

    try {
      final result = await Nearby().startAdvertising(
        _deviceId ?? 'CrisisNet',
        Strategy.P2P_CLUSTER,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult: _onConnectionResult,
        onDisconnected: _onDisconnected,
        serviceId: serviceId,
      );

      _isAdvertising = result;
      if (result) {
        _updateStatus(MeshNetworkStatus.advertising);
      }
      return result;
    } catch (e) {
      debugPrint('Failed to start advertising: $e');
      return false;
    }
  }

  /// Stop advertising
  Future<void> stopAdvertising() async {
    try {
      await Nearby().stopAdvertising();
      _isAdvertising = false;
    } catch (e) {
      debugPrint('Failed to stop advertising: $e');
    }
  }

  /// Start discovering other devices
  Future<bool> startDiscovery() async {
    if (_isDiscovering) return true;

    try {
      final result = await Nearby().startDiscovery(
        _deviceId ?? 'CrisisNet',
        Strategy.P2P_CLUSTER,
        onEndpointFound: _onEndpointFound,
        onEndpointLost: _onEndpointLost,
        serviceId: serviceId,
      );

      _isDiscovering = result;
      if (result) {
        _updateStatus(MeshNetworkStatus.discovering);
      }
      return result;
    } catch (e) {
      debugPrint('Failed to start discovery: $e');
      return false;
    }
  }

  /// Stop discovery
  Future<void> stopDiscovery() async {
    try {
      await Nearby().stopDiscovery();
      _isDiscovering = false;
    } catch (e) {
      debugPrint('Failed to stop discovery: $e');
    }
  }

  /// Broadcast alert to all connected peers
  Future<int> broadcastAlert(DisasterAlert alert) async {
    if (_connectedPeers.isEmpty) return 0;

    // Check hop limit
    if (alert.hopCount >= EnvConfig.maxMeshHops) {
      debugPrint('Alert exceeded max hops, not broadcasting');
      return 0;
    }

    // Check for duplicate
    if (_isDuplicate(alert.contentHash)) {
      debugPrint('Alert is duplicate, not broadcasting');
      return 0;
    }

    // Mark as seen
    _markAsSeen(alert.contentHash);

    // Prepare message
    final message = json.encode(alert.toMeshMessage());
    final bytes = Uint8List.fromList(utf8.encode(message));

    int successCount = 0;
    for (final endpointId in _connectedPeers.keys) {
      try {
        await Nearby().sendBytesPayload(endpointId, bytes);
        successCount++;
      } catch (e) {
        debugPrint('Failed to send to $endpointId: $e');
      }
    }

    return successCount;
  }

  /// Relay alert received from mesh (forward to other peers)
  Future<void> relayAlert(DisasterAlert alert) async {
    // Only relay if under hop limit
    if (alert.hopCount < EnvConfig.maxMeshHops) {
      await broadcastAlert(alert);
    }
  }

  // Connection callbacks

  void _onConnectionInitiated(String endpointId, ConnectionInfo info) {
    debugPrint('Connection initiated: $endpointId');

    // Store the connection info for later use
    _pendingConnections[endpointId] = info;

    // Auto-accept connections from CrisisNet users
    Nearby().acceptConnection(
      endpointId,
      onPayLoadRecieved: (endpointId, payload) {
        debugPrint('📥 onPayLoadRecieved callback triggered from $endpointId');
        _onPayloadReceived(endpointId, payload);
      },
      onPayloadTransferUpdate: (endpointId, update) {
        debugPrint(
          '📤 Transfer update from $endpointId: ${update.status} (${update.bytesTransferred}/${update.totalBytes} bytes)',
        );
        if (update.status == PayloadStatus.SUCCESS) {
          debugPrint(
            '✅ Payload transfer completed successfully from $endpointId',
          );
        } else if (update.status == PayloadStatus.FAILURE) {
          debugPrint('❌ Payload transfer FAILED from $endpointId');
        }
      },
    );
  }

  void _onConnectionResult(String endpointId, Status status) {
    debugPrint('Connection result: $endpointId - ${status.name}');

    if (status == Status.CONNECTED) {
      // Move from pending to connected peers
      final info = _pendingConnections.remove(endpointId);
      if (info != null) {
        _connectedPeers[endpointId] = info;
      }
      _peerCountController.add(_connectedPeers.length);
      _updateStatus(MeshNetworkStatus.connected);
    } else {
      // Connection failed, remove from pending
      _pendingConnections.remove(endpointId);
    }
  }

  void _onDisconnected(String endpointId) {
    debugPrint('Disconnected: $endpointId');
    _connectedPeers.remove(endpointId);
    _pendingConnections.remove(endpointId);
    _peerCountController.add(_connectedPeers.length);

    if (_connectedPeers.isEmpty) {
      _updateStatus(MeshNetworkStatus.discovering);
    }
  }

  void _onEndpointFound(
    String endpointId,
    String endpointName,
    String serviceId,
  ) {
    debugPrint('Endpoint found: $endpointId ($endpointName)');

    // Skip if already connected or pending connection
    if (_connectedPeers.containsKey(endpointId)) {
      debugPrint('Already connected to $endpointId, skipping');
      return;
    }
    if (_pendingConnections.containsKey(endpointId)) {
      debugPrint('Already connecting to $endpointId, skipping');
      return;
    }

    // Request connection
    try {
      Nearby().requestConnection(
        _deviceId ?? 'CrisisNet',
        endpointId,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult: _onConnectionResult,
        onDisconnected: _onDisconnected,
      );
    } catch (e) {
      // Handle already connected error gracefully
      debugPrint('Connection request failed (may already be connected): $e');
    }
  }

  void _onEndpointLost(String? endpointId) {
    debugPrint('Endpoint lost: $endpointId');
    if (endpointId != null) {
      _connectedPeers.remove(endpointId);
      _pendingConnections.remove(endpointId);
      _peerCountController.add(_connectedPeers.length);
    }
  }

  void _onPayloadReceived(String endpointId, Payload payload) {
    debugPrint('📨 Payload received from $endpointId, type: ${payload.type}');

    if (payload.type != PayloadType.BYTES) {
      debugPrint('Ignoring non-bytes payload');
      return;
    }

    try {
      final bytes = payload.bytes;
      if (bytes == null) {
        debugPrint('Payload bytes are null');
        return;
      }

      debugPrint('📨 Received ${bytes.length} bytes from $endpointId');

      final message = utf8.decode(bytes);
      debugPrint(
        '📨 Decoded message: ${message.substring(0, message.length > 100 ? 100 : message.length)}...',
      );

      final data = json.decode(message) as Map<String, dynamic>;

      // Check for duplicate
      final hash = data['hash'] as String?;
      if (hash != null && _isDuplicate(hash)) {
        debugPrint('Received duplicate message, ignoring');
        return;
      }

      // Mark as seen
      if (hash != null) {
        _markAsSeen(hash);
      }

      // Parse alert
      final alert = DisasterAlert.fromMeshMessage(data);
      debugPrint('📨 Parsed alert: ${alert.title}');

      // Emit to listeners
      _receivedAlertController.add(alert);
      debugPrint('📨 Alert emitted to listeners');

      // Relay to other peers (mesh propagation)
      relayAlert(alert);
    } catch (e) {
      debugPrint('❌ Failed to parse mesh message: $e');
    }
  }

  // Deduplication methods

  bool _isDuplicate(String hash) {
    return _seenMessageHashes.contains(hash);
  }

  void _markAsSeen(String hash) {
    _seenMessageHashes.add(hash);
    _messageTimestamps[hash] = DateTime.now();
    _persistSeenHashes();
  }

  Future<void> _persistSeenHashes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'seen_message_hashes',
        _seenMessageHashes.toList(),
      );
    } catch (e) {
      debugPrint('Failed to persist seen hashes: $e');
    }
  }

  void _cleanupDeduplicationCache() {
    final now = DateTime.now();
    final expiredHashes = <String>[];

    _messageTimestamps.forEach((hash, timestamp) {
      if (now.difference(timestamp) > _deduplicationWindow) {
        expiredHashes.add(hash);
      }
    });

    for (final hash in expiredHashes) {
      _seenMessageHashes.remove(hash);
      _messageTimestamps.remove(hash);
    }

    _persistSeenHashes();
  }

  // Utility methods

  void _updateStatus(MeshNetworkStatus status) {
    _statusController.add(status);
  }

  Future<void> _rediscover() async {
    // Periodically refresh discovery
    if (_isDiscovering && _connectedPeers.length < 5) {
      await stopDiscovery();
      await Future.delayed(const Duration(seconds: 2));
      await startDiscovery();
    }
  }

  /// Dispose resources
  void dispose() {
    stop();
    _cleanupTimer?.cancel();
    _rediscoveryTimer?.cancel();
    _receivedAlertController.close();
    _statusController.close();
    _peerCountController.close();
  }
}

/// Mesh network status
enum MeshNetworkStatus {
  uninitialized,
  initialized,
  advertising,
  discovering,
  connected,
  stopped,
  error,
}

/// Extension to get readable status names
extension MeshNetworkStatusX on MeshNetworkStatus {
  String get displayName {
    switch (this) {
      case MeshNetworkStatus.uninitialized:
        return 'Not Initialized';
      case MeshNetworkStatus.initialized:
        return 'Ready';
      case MeshNetworkStatus.advertising:
        return 'Broadcasting';
      case MeshNetworkStatus.discovering:
        return 'Searching';
      case MeshNetworkStatus.connected:
        return 'Connected';
      case MeshNetworkStatus.stopped:
        return 'Stopped';
      case MeshNetworkStatus.error:
        return 'Error';
    }
  }

  bool get isActive {
    return this == MeshNetworkStatus.advertising ||
        this == MeshNetworkStatus.discovering ||
        this == MeshNetworkStatus.connected;
  }
}
