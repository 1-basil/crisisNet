import 'dart:convert';
import 'dart:typed_data';

import '../models/alert_model.dart';

/// The mesh logic that does not touch a radio: what to pass on, to whom, and
/// what to hand a phone that has just connected.
class MeshRouter {
  MeshRouter({required this.maxHops});

  final int maxHops;

  /// Nearby Connections rejects byte payloads above 32 KiB.
  static const maxPayloadBytes = 32 * 1024;
  static const _carryLimit = 50;

  /// Alerts this phone carries, newest last, keyed by content hash.
  final Map<String, DisasterAlert> _carried = {};

  bool knows(String contentHash) => _carried.containsKey(contentHash);

  /// Starts carrying an alert. Returns false if it was carried already.
  bool carry(DisasterAlert alert) {
    if (knows(alert.contentHash)) return false;
    _carried[alert.contentHash] = alert;
    while (_carried.length > _carryLimit) {
      // Drop the least severe, and the oldest among those.
      final weakest = _carried.values.reduce(
        (a, b) => b.severityRank < a.severityRank ? b : a,
      );
      _carried.remove(weakest.contentHash);
    }
    return true;
  }

  void forget(String contentHash) => _carried.remove(contentHash);

  bool canForward(DisasterAlert alert) =>
      !alert.isTest && !alert.isExpired && alert.hopCount < maxHops;

  /// Everything worth handing to a phone that has just connected.
  List<DisasterAlert> backlog() =>
      _carried.values.where(canForward).toList()
        ..sort((a, b) => b.severityRank.compareTo(a.severityRank));

  Uint8List encode(DisasterAlert alert) =>
      utf8.encode(json.encode(alert.toMeshMessage()));

  /// Throws a [FormatException] on anything that is not a valid alert.
  DisasterAlert decode(Uint8List bytes) {
    if (bytes.length > maxPayloadBytes) {
      throw const FormatException('payload too large');
    }
    final data = json.decode(utf8.decode(bytes));
    if (data is! Map<String, dynamic>) {
      throw const FormatException('not an object');
    }
    return DisasterAlert.fromMeshMessage(data);
  }
}
