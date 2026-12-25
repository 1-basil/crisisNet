import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../config/env_config.dart';
import '../models/alert_model.dart';
import '../models/user_model.dart';
import '../utils/geo.dart';

/// Accounts and alerts published by authorities. Optional: a build without
/// Firebase keys, or a phone that cannot reach it, runs without.
class FirebaseService {
  bool _available = false;
  bool get isAvailable => _available;

  final _alerts = StreamController<List<DisasterAlert>>.broadcast();
  final _user = StreamController<AppUser?>.broadcast();
  Stream<List<DisasterAlert>> get alertsStream => _alerts.stream;
  Stream<AppUser?> get userStream => _user.stream;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<Object?>? _alertsSub, _profileSub;

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  String? get _uid =>
      _available ? FirebaseAuth.instance.currentUser?.uid : null;

  Future<void> initialize() async {
    if (!EnvConfig.hasFirebase) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: EnvConfig.firebaseApiKey,
            authDomain: EnvConfig.firebaseAuthDomain,
            projectId: EnvConfig.firebaseProjectId,
            storageBucket: EnvConfig.firebaseStorageBucket,
            messagingSenderId: EnvConfig.firebaseMessagingSenderId,
            appId: EnvConfig.firebaseAppId,
          ),
        );
      }
      _available = true;
      _authSub = FirebaseAuth.instance.authStateChanges().listen(_onAuth);
    } catch (e) {
      debugPrint('Running without Firebase: $e');
    }
  }

  void _onAuth(User? user) {
    _profileSub?.cancel();
    if (user == null) {
      _user.add(null);
      return;
    }
    // Show the account at once, then fill in the role from the profile.
    _user.add(AppUser(id: user.uid, email: user.email ?? ''));
    _profileSub = _db.collection('users').doc(user.uid).snapshots().listen((
      doc,
    ) {
      final data = doc.data();
      if (data != null) _user.add(AppUser.fromFirestore(data, doc.id));
    }, onError: (e) => debugPrint('Profile unavailable: $e'));
  }

  Future<void> signIn(String email, String password) async {
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _savePushToken();
  }

  Future<void> register(String email, String password, String name) async {
    final credential = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: password);
    await _db.collection('users').doc(credential.user!.uid).set({
      'email': email,
      'displayName': name,
      'role': 'citizen',
      'createdAt': DateTime.now().millisecondsSinceEpoch,
    });
    await _savePushToken();
  }

  Future<void> signOut() => FirebaseAuth.instance.signOut();

  void startAlertsListener() {
    if (!_available) return;
    _alertsSub?.cancel();
    final since = DateTime.now().subtract(const Duration(days: 3));
    _alertsSub = _db
        .collection('alerts')
        .where('timestamp', isGreaterThan: since.millisecondsSinceEpoch)
        .orderBy('timestamp', descending: true)
        .limit(100)
        .snapshots()
        .listen(
          (snapshot) => _alerts.add([
            for (final doc in snapshot.docs)
              DisasterAlert.fromFirestore(doc.data(), doc.id),
          ]),
          onError: (e) => debugPrint('Authority alerts unavailable: $e'),
        );
  }

  void stopAlertsListener() => _alertsSub?.cancel();

  /// Uses the alert's own id, so the copy that comes back is recognised.
  Future<void> publishAlert(DisasterAlert alert) => _db
      .collection('alerts')
      .doc(alert.id)
      .set({...alert.toFirestore(), 'createdBy': _uid});

  /// Shares the area, to about a kilometre, so push can be targeted.
  Future<void> updateArea(double lat, double lng) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await _db.collection('users').doc(uid).update({
        'latitude': coarse(lat),
        'longitude': coarse(lng),
        'lastLocationUpdate': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e) {
      debugPrint('Area not shared: $e');
    }
  }

  Future<void> _savePushToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && _uid != null) {
        await _db.collection('users').doc(_uid).update({'fcmToken': token});
      }
    } catch (e) {
      debugPrint('Push token not saved: $e');
    }
  }

  void dispose() {
    _authSub?.cancel();
    _alertsSub?.cancel();
    _profileSub?.cancel();
    _alerts.close();
    _user.close();
  }
}

/// Turns a sign-in failure into something a person can act on.
String describeAuthError(Object error) {
  final code = error is FirebaseAuthException ? error.code : '';
  return switch (code) {
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' ||
    'INVALID_LOGIN_CREDENTIALS' => 'That email and password do not match',
    'email-already-in-use' => 'There is already an account with this email',
    'weak-password' => 'Choose a longer password',
    'invalid-email' => 'Check the email address',
    'network-request-failed' => 'No connection. Try again when you are online',
    'too-many-requests' => 'Too many attempts. Wait a few minutes',
    _ => 'Something went wrong. Try again',
  };
}
