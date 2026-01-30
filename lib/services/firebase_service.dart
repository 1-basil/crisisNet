import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart' hide Query;
import 'package:firebase_messaging/firebase_messaging.dart';
import '../models/alert_model.dart';
import '../models/user_model.dart';

/// Firebase service for real-time data synchronization
class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseDatabase _database = FirebaseDatabase.instance;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  // Stream controllers
  final StreamController<List<DisasterAlert>> _alertsController =
      StreamController<List<DisasterAlert>>.broadcast();
  final StreamController<AppUser?> _userController =
      StreamController<AppUser?>.broadcast();

  Stream<List<DisasterAlert>> get alertsStream => _alertsController.stream;
  Stream<AppUser?> get userStream => _userController.stream;

  StreamSubscription<QuerySnapshot>? _alertsSubscription;
  StreamSubscription<DocumentSnapshot>? _userSubscription;

  User? get currentUser => _auth.currentUser;
  bool get isAuthenticated => currentUser != null;

  /// Initialize Firebase services
  Future<void> initialize() async {
    // Request notification permissions
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      criticalAlert: true,
    );

    // Listen to auth state changes
    _auth.authStateChanges().listen((user) {
      if (user != null) {
        _startUserListener(user.uid);
      } else {
        _userController.add(null);
      }
    });
  }

  /// Sign in with email and password
  Future<UserCredential> signInWithEmail(String email, String password) async {
    return await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  /// Register with email and password
  Future<UserCredential> registerWithEmail(
    String email,
    String password,
    String displayName,
  ) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    // Create user profile in Firestore
    if (credential.user != null) {
      final user = AppUser(
        id: credential.user!.uid,
        email: email,
        displayName: displayName,
      );
      await _firestore
          .collection('users')
          .doc(credential.user!.uid)
          .set(user.toFirestore());
    }

    return credential;
  }

  /// Sign out
  Future<void> signOut() async {
    await _auth.signOut();
    _alertsSubscription?.cancel();
    _userSubscription?.cancel();
  }

  /// Start listening to user document
  void _startUserListener(String userId) {
    _userSubscription?.cancel();
    _userSubscription = _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final user = AppUser.fromFirestore(
          snapshot.data() as Map<String, dynamic>,
          snapshot.id,
        );
        _userController.add(user);
      }
    });
  }

  /// Start listening to alerts
  void startAlertsListener({
    double? userLat,
    double? userLng,
    double radiusKm = 100,
  }) {
    _alertsSubscription?.cancel();
    
    Query query = _firestore
        .collection('alerts')
        .where('timestamp', isGreaterThan: DateTime.now()
            .subtract(const Duration(hours: 24))
            .millisecondsSinceEpoch)
        .orderBy('timestamp', descending: true)
        .limit(50);

    _alertsSubscription = query.snapshots().listen((snapshot) {
      final alerts = snapshot.docs
          .map((doc) => DisasterAlert.fromFirestore(
                doc.data() as Map<String, dynamic>,
                doc.id,
              ))
          .where((alert) {
            // Filter by location if provided
            if (userLat != null && userLng != null) {
              return alert.isRelevantTo(userLat, userLng);
            }
            return true;
          })
          .toList();
      
      _alertsController.add(alerts);
    });
  }

  /// Create a new alert
  Future<String> createAlert(DisasterAlert alert) async {
    final docRef = await _firestore.collection('alerts').add(alert.toFirestore());
    
    // Also push to realtime database for faster sync
    await _database.ref('alerts/${docRef.id}').set(alert.toFirestore());
    
    return docRef.id;
  }

  /// Update an alert
  Future<void> updateAlert(String alertId, Map<String, dynamic> updates) async {
    await _firestore.collection('alerts').doc(alertId).update(updates);
    await _database.ref('alerts/$alertId').update(updates);
  }

  /// Mark alert as read
  Future<void> markAlertAsRead(String alertId) async {
    await updateAlert(alertId, {'isRead': true});
  }

  /// Update user profile
  Future<void> updateUserProfile(String userId, Map<String, dynamic> updates) async {
    await _firestore.collection('users').doc(userId).update(updates);
  }

  /// Update user location
  Future<void> updateUserLocation(String userId, double lat, double lng) async {
    await updateUserProfile(userId, {
      'latitude': lat,
      'longitude': lng,
      'lastLocationUpdate': DateTime.now().millisecondsSinceEpoch,
      'lastActiveAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Get FCM token and update user
  Future<String?> getFcmToken() async {
    final token = await _messaging.getToken();
    if (token != null && currentUser != null) {
      await updateUserProfile(currentUser!.uid, {'fcmToken': token});
    }
    return token;
  }

  /// Get users in a specific location for targeted alerts
  Future<List<AppUser>> getUsersInLocation(
    double lat,
    double lng,
    double radiusKm,
  ) async {
    // Note: Firestore doesn't support geo queries natively
    // In production, use GeoFirestore or Cloud Functions
    final snapshot = await _firestore
        .collection('users')
        .where('notificationsEnabled', isEqualTo: true)
        .get();

    return snapshot.docs
        .map((doc) => AppUser.fromFirestore(doc.data(), doc.id))
        .where((user) {
          if (user.latitude == null || user.longitude == null) return false;
          return _isWithinRadius(
            lat, lng,
            user.latitude!, user.longitude!,
            radiusKm,
          );
        })
        .toList();
  }

  /// Check if a point is within radius
  bool _isWithinRadius(
    double lat1, double lng1,
    double lat2, double lng2,
    double radiusKm,
  ) {
    const earthRadius = 6371.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);
    final a = (sin(dLat / 2) * sin(dLat / 2)) +
        cos(_toRadians(lat1)) * cos(_toRadians(lat2)) *
        (sin(dLng / 2) * sin(dLng / 2));
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    final distance = earthRadius * c;
    return distance <= radiusKm;
  }

  double _toRadians(double degrees) => degrees * (pi / 180);

  /// Dispose resources
  void dispose() {
    _alertsSubscription?.cancel();
    _userSubscription?.cancel();
    _alertsController.close();
    _userController.close();
  }
}

