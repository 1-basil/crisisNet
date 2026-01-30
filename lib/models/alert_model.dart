import 'dart:convert';
import 'dart:math';
import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';
import 'package:crypto/crypto.dart';

part 'alert_model.g.dart';

/// Alert severity levels
enum AlertSeverity { critical, high, medium, low, info }

/// Alert source types
enum AlertSource {
  usgs, // US Geological Survey (Earthquakes)
  gdacs, // Global Disaster Alert Coordination System
  openWeather, // Weather-based alerts
  manual, // Manually triggered alerts
  authority, // Government/Authority alerts
  meshRelay, // Received via mesh network
}

/// Alert types
enum AlertType {
  earthquake,
  flood,
  cyclone,
  tsunami,
  fire,
  industrial,
  landslide,
  volcano,
  storm,
  heatwave,
  coldwave,
  airQuality,
  other,
}

/// Delivery status for alerts
enum DeliveryStatus { pending, sent, delivered, failed, relayed }

@HiveType(typeId: 0)
class DisasterAlert {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String title;

  @HiveField(2)
  final String description;

  @HiveField(3)
  final String severity;

  @HiveField(4)
  final String alertType;

  @HiveField(5)
  final String source;

  @HiveField(6)
  final double latitude;

  @HiveField(7)
  final double longitude;

  @HiveField(8)
  final double radiusKm;

  @HiveField(9)
  final DateTime timestamp;

  @HiveField(10)
  final DateTime? expiresAt;

  @HiveField(11)
  final String? instructions;

  @HiveField(12)
  final String? sourceId;

  @HiveField(13)
  final String contentHash;

  @HiveField(14)
  final int hopCount;

  @HiveField(15)
  final String deliveryStatus;

  @HiveField(16)
  final bool isRead;

  @HiveField(17)
  final Map<String, dynamic>? metadata;

  // Threat Validation Fields
  @HiveField(18)
  final String verificationLevel; // unverified, partial, verified, trusted

  @HiveField(19)
  final double credibilityScore; // 0.0 to 1.0

  @HiveField(20)
  final Map<String, dynamic>? validationMetadata;

  @HiveField(21)
  final String? verifiedBy; // Authority ID for manual alerts

  @HiveField(22)
  final DateTime? verificationTimestamp;

  DisasterAlert({
    String? id,
    required this.title,
    required this.description,
    required this.severity,
    required this.alertType,
    required this.source,
    required this.latitude,
    required this.longitude,
    this.radiusKm = 50.0,
    DateTime? timestamp,
    this.expiresAt,
    this.instructions,
    this.sourceId,
    String? contentHash,
    this.hopCount = 0,
    this.deliveryStatus = 'pending',
    this.isRead = false,
    this.metadata,
    this.verificationLevel = 'unverified',
    this.credibilityScore = 0.0,
    this.validationMetadata,
    this.verifiedBy,
    this.verificationTimestamp,
  }) : id = id ?? const Uuid().v4(),
       timestamp = timestamp ?? DateTime.now(),
       contentHash =
           contentHash ??
           _generateContentHash(title, description, latitude, longitude);

  /// Generate a unique content hash for deduplication
  static String _generateContentHash(
    String title,
    String description,
    double lat,
    double lng,
  ) {
    final content =
        '$title|$description|${lat.toStringAsFixed(2)}|${lng.toStringAsFixed(2)}';
    return md5.convert(utf8.encode(content)).toString();
  }

  /// Create from Firebase document
  factory DisasterAlert.fromFirestore(Map<String, dynamic> data, String docId) {
    return DisasterAlert(
      id: docId,
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      severity: data['severity'] ?? 'info',
      alertType: data['alertType'] ?? 'other',
      source: data['source'] ?? 'manual',
      latitude: (data['latitude'] ?? 0.0).toDouble(),
      longitude: (data['longitude'] ?? 0.0).toDouble(),
      radiusKm: (data['radiusKm'] ?? 50.0).toDouble(),
      timestamp: data['timestamp'] != null
          ? DateTime.fromMillisecondsSinceEpoch(data['timestamp'])
          : DateTime.now(),
      expiresAt: data['expiresAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(data['expiresAt'])
          : null,
      instructions: data['instructions'],
      sourceId: data['sourceId'],
      contentHash: data['contentHash'],
      hopCount: data['hopCount'] ?? 0,
      deliveryStatus: data['deliveryStatus'] ?? 'pending',
      isRead: data['isRead'] ?? false,
      metadata: data['metadata'],
    );
  }

  /// Convert to Firebase document
  Map<String, dynamic> toFirestore() {
    return {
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
      'hopCount': hopCount,
      'deliveryStatus': deliveryStatus,
      'isRead': isRead,
      'metadata': metadata,
    };
  }

  /// Convert to mesh network message
  Map<String, dynamic> toMeshMessage() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'severity': severity,
      'alertType': alertType,
      'source': source,
      'lat': latitude,
      'lng': longitude,
      'radius': radiusKm,
      'ts': timestamp.millisecondsSinceEpoch,
      'exp': expiresAt?.millisecondsSinceEpoch,
      'inst': instructions,
      'hash': contentHash,
      'hops': hopCount + 1,
    };
  }

  /// Create from mesh network message
  factory DisasterAlert.fromMeshMessage(Map<String, dynamic> data) {
    return DisasterAlert(
      id: data['id'],
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      severity: data['severity'] ?? 'info',
      alertType: data['alertType'] ?? 'other',
      source: 'meshRelay',
      latitude: (data['lat'] ?? 0.0).toDouble(),
      longitude: (data['lng'] ?? 0.0).toDouble(),
      radiusKm: (data['radius'] ?? 50.0).toDouble(),
      timestamp: data['ts'] != null
          ? DateTime.fromMillisecondsSinceEpoch(data['ts'])
          : DateTime.now(),
      expiresAt: data['exp'] != null
          ? DateTime.fromMillisecondsSinceEpoch(data['exp'])
          : null,
      instructions: data['inst'],
      contentHash: data['hash'],
      hopCount: data['hops'] ?? 1,
      deliveryStatus: 'relayed',
    );
  }

  /// Create a copy with updated fields
  DisasterAlert copyWith({
    String? id,
    String? title,
    String? description,
    String? severity,
    String? alertType,
    String? source,
    double? latitude,
    double? longitude,
    double? radiusKm,
    DateTime? timestamp,
    DateTime? expiresAt,
    String? instructions,
    String? sourceId,
    String? contentHash,
    int? hopCount,
    String? deliveryStatus,
    bool? isRead,
    Map<String, dynamic>? metadata,
    String? verificationLevel,
    double? credibilityScore,
    Map<String, dynamic>? validationMetadata,
    String? verifiedBy,
    DateTime? verificationTimestamp,
  }) {
    return DisasterAlert(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      severity: severity ?? this.severity,
      alertType: alertType ?? this.alertType,
      source: source ?? this.source,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      radiusKm: radiusKm ?? this.radiusKm,
      timestamp: timestamp ?? this.timestamp,
      expiresAt: expiresAt ?? this.expiresAt,
      instructions: instructions ?? this.instructions,
      sourceId: sourceId ?? this.sourceId,
      contentHash: contentHash ?? this.contentHash,
      hopCount: hopCount ?? this.hopCount,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      isRead: isRead ?? this.isRead,
      metadata: metadata ?? this.metadata,
      verificationLevel: verificationLevel ?? this.verificationLevel,
      credibilityScore: credibilityScore ?? this.credibilityScore,
      validationMetadata: validationMetadata ?? this.validationMetadata,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      verificationTimestamp: verificationTimestamp ?? this.verificationTimestamp,
    );
  }

  /// Check if alert is expired
  bool get isExpired {
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  /// Check if alert is relevant to a location
  bool isRelevantTo(double userLat, double userLng) {
    final distance = calculateDistance(latitude, longitude, userLat, userLng);
    return distance <= radiusKm;
  }

  /// Calculate distance between two coordinates (Haversine formula)
  static double calculateDistance(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthRadius = 6371.0; // km
    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);
    final a =
        (sin(dLat / 2) * sin(dLat / 2)) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            (sin(dLng / 2) * sin(dLng / 2));
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  static double _toRadians(double degrees) => degrees * (pi / 180);

  @override
  String toString() =>
      'DisasterAlert(id: $id, title: $title, severity: $severity)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DisasterAlert &&
          runtimeType == other.runtimeType &&
          contentHash == other.contentHash;

  @override
  int get hashCode => contentHash.hashCode;
}
