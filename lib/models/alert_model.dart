import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

import '../utils/geo.dart';

/// Severities from least to most urgent. Index is used as the rank.
const alertSeverities = ['info', 'low', 'medium', 'high', 'critical'];

const alertTypes = [
  'earthquake',
  'flood',
  'cyclone',
  'tsunami',
  'fire',
  'industrial',
  'landslide',
  'volcano',
  'storm',
  'heatwave',
  'coldwave',
  'drought',
  'airQuality',
  'other',
];

class AlertSources {
  static const usgs = 'usgs';
  static const gdacs = 'gdacs';
  static const openWeather = 'openWeather';

  /// Issued by a signed-in authority account.
  static const manual = 'manual';

  /// Received from a nearby phone, so not verified by us.
  static const mesh = 'meshRelay';

  /// A drill on this phone only.
  static const test = 'test';

  /// A check that two phones can reach each other.
  static const meshTest = 'meshTest';
}

class DisasterAlert {
  final String id;
  final String title;
  final String description;
  final String severity;
  final String alertType;
  final String source;
  final double latitude;
  final double longitude;

  /// How far from the centre the hazard itself reaches.
  final double radiusKm;
  final DateTime timestamp;
  final DateTime? expiresAt;
  final String? instructions;
  final String? sourceId;

  /// Identifies this version of the alert. Two copies that arrive by
  /// different routes share a hash.
  final String contentHash;
  final int hopCount;
  final bool isRead;
  final Map<String, dynamic>? metadata;

  DisasterAlert._({
    required this.id,
    required this.title,
    required this.description,
    required this.severity,
    required this.alertType,
    required this.source,
    required this.latitude,
    required this.longitude,
    required this.radiusKm,
    required this.timestamp,
    required this.expiresAt,
    required this.instructions,
    required this.sourceId,
    required this.contentHash,
    required this.hopCount,
    required this.isRead,
    required this.metadata,
  });

  factory DisasterAlert({
    String? id,
    required String title,
    required String description,
    required String severity,
    required String alertType,
    required String source,
    required double latitude,
    required double longitude,
    double radiusKm = 50,
    DateTime? timestamp,
    DateTime? expiresAt,
    String? instructions,
    String? sourceId,
    String? contentHash,
    int hopCount = 0,
    bool isRead = false,
    Map<String, dynamic>? metadata,
  }) {
    final time = timestamp ?? DateTime.now();
    final level = alertSeverities.contains(severity) ? severity : 'info';
    return DisasterAlert._(
      // Feed events keep one id for life, so a refreshed feed updates the
      // alert instead of adding a second copy.
      id: id ?? (sourceId != null ? '$source-$sourceId' : const Uuid().v4()),
      title: title,
      description: description,
      severity: level,
      alertType: alertTypes.contains(alertType) ? alertType : 'other',
      source: source,
      latitude: latitude,
      longitude: longitude,
      radiusKm: radiusKm,
      timestamp: time,
      expiresAt: expiresAt,
      instructions: instructions,
      sourceId: sourceId,
      contentHash:
          contentHash ??
          _hash(
            sourceId != null
                ? '$source|$sourceId|$level'
                : '$title|$description|${latitude.toStringAsFixed(4)}|'
                      '${longitude.toStringAsFixed(4)}|'
                      '${time.millisecondsSinceEpoch}',
          ),
      hopCount: hopCount,
      isRead: isRead,
      metadata: metadata,
    );
  }

  static String _hash(String content) =>
      md5.convert(utf8.encode(content)).toString();

  int get severityRank => alertSeverities.indexOf(severity);
  bool get isFromMesh => source == AlertSources.mesh;
  bool get isTest =>
      source == AlertSources.test || claimedSource == AlertSources.meshTest;
  bool get isExpired => expiresAt != null && DateTime.now().isAfter(expiresAt!);

  /// For mesh alerts, the source the original sender claimed.
  String? get claimedSource => metadata?['origin'] as String?;

  double distanceFrom(double lat, double lng) =>
      distanceKm(lat, lng, latitude, longitude);

  double bearingFrom(double lat, double lng) =>
      bearingDegrees(lat, lng, latitude, longitude);

  /// Whether the hazard reaches into [watchRadiusKm] around a person.
  bool isNear(double lat, double lng, double watchRadiusKm) =>
      distanceFrom(lat, lng) <= radiusKm + watchRadiusKm;

  factory DisasterAlert.fromFirestore(Map<String, dynamic> data, String docId) {
    return DisasterAlert(
      id: docId,
      title: _text(data['title'], 200),
      description: _text(data['description'], 4000),
      severity: _text(data['severity'], 20),
      alertType: _text(data['alertType'], 20),
      source: _text(data['source'], 20, fallback: AlertSources.manual),
      latitude: _number(data['latitude']),
      longitude: _number(data['longitude']),
      radiusKm: _number(data['radiusKm'], fallback: 50),
      timestamp: _time(data['timestamp']),
      expiresAt: _time(data['expiresAt']),
      instructions: data['instructions'] as String?,
      sourceId: data['sourceId'] as String?,
      contentHash: data['contentHash'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() => {
    'title': title,
    'description': description,
    'severity': severity,
    'alertType': alertType,
    'source': source,
    'latitude': latitude,
    'longitude': longitude,
    'radiusKm': radiusKm,
    'timestamp': timestamp.millisecondsSinceEpoch,
    'expiresAt': expiresAt?.millisecondsSinceEpoch,
    'instructions': instructions,
    'sourceId': sourceId,
    'contentHash': contentHash,
  };

  Map<String, dynamic> toMeshMessage() => {
    'id': id,
    'title': title,
    'description': description,
    'severity': severity,
    'alertType': alertType,
    'source': isFromMesh ? claimedSource : source,
    'lat': latitude,
    'lng': longitude,
    'radius': radiusKm,
    'ts': timestamp.millisecondsSinceEpoch,
    'exp': expiresAt?.millisecondsSinceEpoch,
    'inst': instructions,
    'hash': contentHash,
    'hops': hopCount + 1,
  };

  /// Parses a message from another phone. The sender is not trusted, so
  /// anything malformed or out of range throws a [FormatException].
  factory DisasterAlert.fromMeshMessage(Map<String, dynamic> data) {
    final id = data['id'];
    final hash = data['hash'];
    final title = _text(data['title'], 200);
    final lat = data['lat'], lng = data['lng'];
    final timestamp = _time(data['ts']);
    if (id is! String || id.isEmpty || id.length > 100) {
      throw const FormatException('bad id');
    }
    if (hash is! String || hash.isEmpty || hash.length > 64) {
      throw const FormatException('bad hash');
    }
    if (title.isEmpty) throw const FormatException('missing title');
    if (lat is! num || lng is! num || lat.abs() > 90 || lng.abs() > 180) {
      throw const FormatException('bad position');
    }
    if (timestamp == null ||
        timestamp.isAfter(DateTime.now().add(const Duration(hours: 1)))) {
      throw const FormatException('bad timestamp');
    }
    final hops = data['hops'];
    return DisasterAlert(
      id: id,
      title: title,
      description: _text(data['description'], 4000),
      severity: _text(data['severity'], 20),
      alertType: _text(data['alertType'], 20),
      source: AlertSources.mesh,
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      radiusKm: _number(data['radius'], fallback: 50).clamp(0, 2000).toDouble(),
      timestamp: timestamp,
      expiresAt: _time(data['exp']),
      instructions: data['inst'] is String ? _text(data['inst'], 4000) : null,
      contentHash: hash,
      hopCount: hops is int && hops > 0 ? hops : 1,
      metadata: {'origin': _text(data['source'], 20, fallback: 'unknown')},
    );
  }

  DisasterAlert copyWith({bool? isRead}) => DisasterAlert._(
    id: id,
    title: title,
    description: description,
    severity: severity,
    alertType: alertType,
    source: source,
    latitude: latitude,
    longitude: longitude,
    radiusKm: radiusKm,
    timestamp: timestamp,
    expiresAt: expiresAt,
    instructions: instructions,
    sourceId: sourceId,
    contentHash: contentHash,
    hopCount: hopCount,
    isRead: isRead ?? this.isRead,
    metadata: metadata,
  );

  static String _text(Object? value, int max, {String fallback = ''}) {
    if (value is! String || value.isEmpty) return fallback;
    return value.length > max ? value.substring(0, max) : value;
  }

  static double _number(Object? value, {double fallback = 0}) =>
      value is num && value.isFinite ? value.toDouble() : fallback;

  static DateTime? _time(Object? value) => value is int && value.abs() < 8e15
      ? DateTime.fromMillisecondsSinceEpoch(value)
      : null;

  @override
  String toString() => 'DisasterAlert($id, $severity, $title)';
}

/// Written by hand so a fresh clone builds without a code generation step.
/// Field numbers match the generated adapter used in 1.0, so alerts saved by
/// that version still load. Field 15 (delivery status) is retired.
class DisasterAlertAdapter extends TypeAdapter<DisasterAlert> {
  @override
  final int typeId = 0;

  @override
  DisasterAlert read(BinaryReader reader) {
    final count = reader.readByte();
    final f = <int, dynamic>{
      for (var i = 0; i < count; i++) reader.readByte(): reader.read(),
    };
    return DisasterAlert(
      id: f[0] as String,
      title: f[1] as String,
      description: f[2] as String,
      severity: f[3] as String,
      alertType: f[4] as String,
      source: f[5] as String,
      latitude: f[6] as double,
      longitude: f[7] as double,
      radiusKm: f[8] as double,
      timestamp: f[9] as DateTime,
      expiresAt: f[10] as DateTime?,
      instructions: f[11] as String?,
      sourceId: f[12] as String?,
      contentHash: f[13] as String,
      hopCount: f[14] as int,
      isRead: f[16] as bool,
      metadata: (f[17] as Map?)?.cast<String, dynamic>(),
    );
  }

  @override
  void write(BinaryWriter writer, DisasterAlert a) {
    final fields = <int, dynamic>{
      0: a.id,
      1: a.title,
      2: a.description,
      3: a.severity,
      4: a.alertType,
      5: a.source,
      6: a.latitude,
      7: a.longitude,
      8: a.radiusKm,
      9: a.timestamp,
      10: a.expiresAt,
      11: a.instructions,
      12: a.sourceId,
      13: a.contentHash,
      14: a.hopCount,
      16: a.isRead,
      17: a.metadata,
    };
    writer.writeByte(fields.length);
    fields.forEach((key, value) {
      writer.writeByte(key);
      writer.write(value);
    });
  }
}
