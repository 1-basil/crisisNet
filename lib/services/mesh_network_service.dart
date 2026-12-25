import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nearby_connections/nearby_connections.dart';

import '../config/env_config.dart';
import '../models/alert_model.dart';
import 'mesh_router.dart';

enum MeshStatus { off, searching, connected, blocked }

/// Passes alerts between phones over Bluetooth and Wi-Fi with Google's Nearby
/// Connections. Every phone advertises and searches at the same time.
class MeshNetworkService {
  static const _serviceId = 'com.crisisnet.mesh';
  static const _strategy = Strategy.P2P_CLUSTER;
  static const _maxPeers = 5;

  final MeshRouter router = MeshRouter(maxHops: EnvConfig.maxMeshHops);

  /// New for every session, so the name cannot be used to follow a phone.
  final String _name = List.generate(
    10,
    (_) => Random.secure().nextInt(36).toRadixString(36),
  ).join();

  final Set<String> _peers = {};
  final Set<String> _connecting = {};
  final Map<String, String> _visible = {};
  bool _running = false;
  Timer? _refreshTimer;

  MeshStatus _status = MeshStatus.off;
  String? _problem;

  final _received = StreamController<DisasterAlert>.broadcast();
  final _changes = StreamController<void>.broadcast();

  Stream<DisasterAlert> get receivedAlerts => _received.stream;

  /// Fires when [status] or [peerCount] changes.
  Stream<void> get changes => _changes.stream;
  MeshStatus get status => _status;
  int get peerCount => _peers.length;

  /// Why the mesh could not start, in words for the user.
  String? get problem => _problem;

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _problem = null;
    try {
      await _advertise();
      await _discover();
      _refreshTimer = Timer.periodic(
        const Duration(seconds: 45),
        (_) => _refresh(),
      );
      _updateStatus();
    } catch (e) {
      debugPrint('Mesh failed to start: $e');
      await stop();
      _problem = _explain(e);
      _setStatus(MeshStatus.blocked);
    }
  }

  Future<void> stop() async {
    _running = false;
    _refreshTimer?.cancel();
    for (final step in [
      Nearby().stopAdvertising,
      Nearby().stopDiscovery,
      Nearby().stopAllEndpoints,
    ]) {
      try {
        await step();
      } catch (e) {
        debugPrint('Mesh stop: $e');
      }
    }
    _peers.clear();
    _connecting.clear();
    _visible.clear();
    _setStatus(MeshStatus.off);
  }

  /// Carries [alert] and sends it to every connected phone. Phones that
  /// connect later get it then. Returns how many phones it reached now.
  Future<int> broadcast(DisasterAlert alert) async {
    if (!router.canForward(alert)) return 0;
    router.carry(alert);
    return _sendToPeers(alert);
  }

  /// Sends to the phones connected right now, without carrying it further.
  Future<int> sendOnce(DisasterAlert alert) => _sendToPeers(alert);

  Future<int> _sendToPeers(DisasterAlert alert, {String? except}) async {
    final targets = _peers.where((id) => id != except).toList();
    final sent = await Future.wait(targets.map((id) => _send(id, alert)));
    return sent.where((ok) => ok).length;
  }

  Future<bool> _send(String endpointId, DisasterAlert alert) async {
    final bytes = router.encode(alert);
    if (bytes.length > MeshRouter.maxPayloadBytes) return false;
    try {
      await Nearby().sendBytesPayload(endpointId, bytes);
      return true;
    } catch (e) {
      debugPrint('Mesh send to $endpointId failed: $e');
      return false;
    }
  }

  Future<void> _advertise() => Nearby().startAdvertising(
    _name,
    _strategy,
    serviceId: _serviceId,
    onConnectionInitiated: _onConnectionInitiated,
    onConnectionResult: _onConnectionResult,
    onDisconnected: _onDisconnected,
  );

  Future<void> _discover() => Nearby().startDiscovery(
    _name,
    _strategy,
    serviceId: _serviceId,
    onEndpointFound: _onEndpointFound,
    // Out of sight for discovery does not mean disconnected.
    onEndpointLost: (id) => _visible.remove(id),
  );

  void _onEndpointFound(String endpointId, String name, String serviceId) {
    _visible[endpointId] = name;
    // Both phones see each other at once, and two simultaneous requests
    // cancel out. The lower name asks first, the other only steps in if
    // nothing has happened after a while.
    if (_name.compareTo(name) < 0) {
      _connect(endpointId);
    } else {
      Timer(const Duration(seconds: 12), () => _connect(endpointId));
    }
  }

  Future<void> _connect(String endpointId) async {
    if (!_running ||
        !_visible.containsKey(endpointId) ||
        _peers.contains(endpointId) ||
        _connecting.contains(endpointId) ||
        _peers.length >= _maxPeers) {
      return;
    }
    _connecting.add(endpointId);
    try {
      await Nearby().requestConnection(
        _name,
        endpointId,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult: _onConnectionResult,
        onDisconnected: _onDisconnected,
      );
    } catch (e) {
      debugPrint('Mesh connection request failed: $e');
      _connecting.remove(endpointId);
    }
  }

  Future<void> _onConnectionInitiated(
    String endpointId,
    ConnectionInfo info,
  ) async {
    _connecting.add(endpointId);
    try {
      await Nearby().acceptConnection(
        endpointId,
        onPayLoadRecieved: _onPayload,
      );
    } catch (e) {
      debugPrint('Mesh accept failed: $e');
      _connecting.remove(endpointId);
    }
  }

  Future<void> _onConnectionResult(String endpointId, Status status) async {
    _connecting.remove(endpointId);
    if (status != Status.CONNECTED) return;
    _peers.add(endpointId);
    _updateStatus();
    for (final alert in router.backlog()) {
      if (!_peers.contains(endpointId)) return;
      await _send(endpointId, alert);
    }
  }

  void _onDisconnected(String endpointId) {
    _peers.remove(endpointId);
    _connecting.remove(endpointId);
    _updateStatus();
  }

  void _onPayload(String endpointId, Payload payload) {
    final bytes = payload.bytes;
    if (payload.type != PayloadType.BYTES || bytes == null) return;
    final DisasterAlert alert;
    try {
      alert = router.decode(bytes);
    } catch (e) {
      debugPrint('Mesh ignored a bad message from $endpointId: $e');
      return;
    }
    if (alert.isExpired || !router.carry(alert)) return;
    _received.add(alert);
    if (router.canForward(alert)) _sendToPeers(alert, except: endpointId);
  }

  /// Discovery goes quiet after a while on some phones, so nudge it, but
  /// only when idle since it disturbs open connections.
  Future<void> _refresh() async {
    if (!_running || _peers.isNotEmpty || _connecting.isNotEmpty) return;
    try {
      await Nearby().stopDiscovery();
      _visible.clear();
      if (_running) await _discover();
    } catch (e) {
      debugPrint('Mesh refresh failed: $e');
    }
  }

  void _updateStatus() {
    if (!_running) return;
    _setStatus(_peers.isEmpty ? MeshStatus.searching : MeshStatus.connected);
  }

  void _setStatus(MeshStatus status) {
    _status = status;
    if (!_changes.isClosed) _changes.add(null);
  }

  static String _explain(Object error) {
    final text = error.toString();
    if (error is MissingPluginException) return 'Not available on this device';
    if (text.contains('PERMISSION')) {
      return 'Needs the nearby devices and location permissions';
    }
    if (text.contains('BLUETOOTH') || text.contains('RADIO')) {
      return 'Turn on Bluetooth and try again';
    }
    return 'Turn on Bluetooth, Wi-Fi and location, then try again';
  }

  Future<void> dispose() async {
    if (_running) await stop();
    await _received.close();
    await _changes.close();
  }
}
