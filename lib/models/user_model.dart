import 'package:hive/hive.dart';

part 'user_model.g.dart';

/// User roles in the system
enum UserRole { citizen, responder, authority, admin }

@HiveType(typeId: 1)
class AppUser {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String email;

  @HiveField(2)
  final String? displayName;

  @HiveField(3)
  final String? phoneNumber;

  @HiveField(4)
  final String role;

  @HiveField(5)
  final double? latitude;

  @HiveField(6)
  final double? longitude;

  @HiveField(7)
  final DateTime? lastLocationUpdate;

  @HiveField(8)
  final bool notificationsEnabled;

  @HiveField(9)
  final bool smsAlertsEnabled;

  @HiveField(10)
  final bool meshNetworkEnabled;

  @HiveField(11)
  final List<String> subscribedAlertTypes;

  @HiveField(12)
  final double alertRadiusKm;

  @HiveField(13)
  final String? fcmToken;

  @HiveField(14)
  final DateTime createdAt;

  @HiveField(15)
  final DateTime? lastActiveAt;

  AppUser({
    required this.id,
    required this.email,
    this.displayName,
    this.phoneNumber,
    this.role = 'citizen',
    this.latitude,
    this.longitude,
    this.lastLocationUpdate,
    this.notificationsEnabled = true,
    this.smsAlertsEnabled = false,
    this.meshNetworkEnabled = true,
    List<String>? subscribedAlertTypes,
    this.alertRadiusKm = 100.0,
    this.fcmToken,
    DateTime? createdAt,
    this.lastActiveAt,
  }) : subscribedAlertTypes = subscribedAlertTypes ?? _defaultAlertTypes,
       createdAt = createdAt ?? DateTime.now();

  static const List<String> _defaultAlertTypes = [
    'earthquake',
    'flood',
    'cyclone',
    'tsunami',
    'fire',
    'industrial',
    'landslide',
    'volcano',
    'storm',
  ];

  /// Create from Firebase document
  factory AppUser.fromFirestore(Map<String, dynamic> data, String docId) {
    return AppUser(
      id: docId,
      email: data['email'] ?? '',
      displayName: data['displayName'],
      phoneNumber: data['phoneNumber'],
      role: data['role'] ?? 'citizen',
      latitude: data['latitude']?.toDouble(),
      longitude: data['longitude']?.toDouble(),
      lastLocationUpdate: data['lastLocationUpdate'] != null
          ? DateTime.fromMillisecondsSinceEpoch(data['lastLocationUpdate'])
          : null,
      notificationsEnabled: data['notificationsEnabled'] ?? true,
      smsAlertsEnabled: data['smsAlertsEnabled'] ?? false,
      meshNetworkEnabled: data['meshNetworkEnabled'] ?? true,
      subscribedAlertTypes: List<String>.from(
        data['subscribedAlertTypes'] ?? [],
      ),
      alertRadiusKm: data['alertRadiusKm']?.toDouble() ?? 100.0,
      fcmToken: data['fcmToken'],
      createdAt: data['createdAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(data['createdAt'])
          : DateTime.now(),
      lastActiveAt: data['lastActiveAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(data['lastActiveAt'])
          : null,
    );
  }

  /// Convert to Firebase document
  Map<String, dynamic> toFirestore() {
    return {
      'email': email,
      'displayName': displayName,
      'phoneNumber': phoneNumber,
      'role': role,
      'latitude': latitude,
      'longitude': longitude,
      'lastLocationUpdate': lastLocationUpdate?.millisecondsSinceEpoch,
      'notificationsEnabled': notificationsEnabled,
      'smsAlertsEnabled': smsAlertsEnabled,
      'meshNetworkEnabled': meshNetworkEnabled,
      'subscribedAlertTypes': subscribedAlertTypes,
      'alertRadiusKm': alertRadiusKm,
      'fcmToken': fcmToken,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'lastActiveAt': lastActiveAt?.millisecondsSinceEpoch,
    };
  }

  /// Check if user has authority privileges
  bool get isAuthority => role == 'authority' || role == 'admin';

  /// Check if user is admin
  bool get isAdmin => role == 'admin';

  /// Check if user is emergency responder
  bool get isResponder => role == 'responder' || isAuthority;

  /// Create a copy with updated fields
  AppUser copyWith({
    String? id,
    String? email,
    String? displayName,
    String? phoneNumber,
    String? role,
    double? latitude,
    double? longitude,
    DateTime? lastLocationUpdate,
    bool? notificationsEnabled,
    bool? smsAlertsEnabled,
    bool? meshNetworkEnabled,
    List<String>? subscribedAlertTypes,
    double? alertRadiusKm,
    String? fcmToken,
    DateTime? createdAt,
    DateTime? lastActiveAt,
  }) {
    return AppUser(
      id: id ?? this.id,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      role: role ?? this.role,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      lastLocationUpdate: lastLocationUpdate ?? this.lastLocationUpdate,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      smsAlertsEnabled: smsAlertsEnabled ?? this.smsAlertsEnabled,
      meshNetworkEnabled: meshNetworkEnabled ?? this.meshNetworkEnabled,
      subscribedAlertTypes: subscribedAlertTypes ?? this.subscribedAlertTypes,
      alertRadiusKm: alertRadiusKm ?? this.alertRadiusKm,
      fcmToken: fcmToken ?? this.fcmToken,
      createdAt: createdAt ?? this.createdAt,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
    );
  }

  @override
  String toString() => 'AppUser(id: $id, email: $email, role: $role)';
}
