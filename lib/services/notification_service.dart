import 'dart:async';
import 'dart:ui';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:vibration/vibration.dart';

import '../models/alert_model.dart';

/// Sounds the alarm on this phone.
class NotificationService {
  static const _icon = 'ic_stat_alert';
  static const _siren = RawResourceAndroidNotificationSound('emergency_alert');

  static const _critical = AndroidNotificationChannel(
    'critical_alerts',
    'Critical alerts',
    description: 'Immediate danger near you. Plays a siren.',
    importance: Importance.max,
    sound: _siren,
    enableLights: true,
    ledColor: Color(0xFFB3261E),
    audioAttributesUsage: AudioAttributesUsage.alarm,
  );
  static const _high = AndroidNotificationChannel(
    'high_alerts',
    'Serious alerts',
    description: 'Serious hazards near you. Plays a siren.',
    importance: Importance.high,
    sound: _siren,
  );
  static const _other = AndroidNotificationChannel(
    'other_alerts',
    'Other alerts',
    description: 'Lesser hazards near you.',
  );

  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  final List<StreamSubscription<RemoteMessage>> _push = [];

  /// The alert that launched the app, if a notification did.
  String? launchAlertId;

  /// Ids of alerts whose notification was tapped.
  Stream<String> get taps => _taps.stream;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  Future<void> initialize({required bool withPush}) async {
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        linux: LinuxInitializationSettings(defaultActionName: 'Open'),
      ),
      onDidReceiveNotificationResponse: (r) => _tapped(r.payload),
    );
    for (final channel in const [_critical, _high, _other]) {
      await _android?.createNotificationChannel(channel);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        launchAlertId = launch!.notificationResponse?.payload;
      }
    }
    if (withPush) await _listenForPush();
  }

  Future<void> _listenForPush() async {
    _push.addAll([
      FirebaseMessaging.onMessage.listen(_showPush),
      FirebaseMessaging.onMessageOpenedApp.listen(
        (m) => _tapped(m.data['alertId'] as String?),
      ),
    ]);
    final first = await FirebaseMessaging.instance.getInitialMessage();
    launchAlertId ??= first?.data['alertId'] as String?;
  }

  void _tapped(String? id) {
    if (id != null && id.isNotEmpty) _taps.add(id);
  }

  void _showPush(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;
    final id = message.data['alertId'] as String?;
    _show(
      id: (id ?? message.messageId).hashCode,
      title: notification.title ?? 'Alert',
      body: notification.body ?? '',
      severity: message.data['severity'] as String? ?? 'info',
      payload: id,
    );
  }

  Future<void> showAlert(DisasterAlert alert, {String? distance}) async {
    await _show(
      id: alert.id.hashCode,
      title: alert.isTest ? alert.title : '${alert.title}${distance ?? ''}',
      body: alert.isFromMesh
          ? 'Passed on by a nearby phone, not verified. ${alert.description}'
          : alert.description,
      severity: alert.severity,
      payload: alert.id,
    );
    if (alert.severity == 'critical') await _vibrate();
  }

  Future<void> _show({
    required int id,
    required String title,
    required String body,
    required String severity,
    String? payload,
  }) async {
    final (channel, priority) = switch (severity) {
      'critical' => (_critical, Priority.max),
      'high' => (_high, Priority.high),
      _ => (_other, Priority.defaultPriority),
    };
    try {
      await _plugin.show(
        id,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            channel.id,
            channel.name,
            channelDescription: channel.description,
            importance: channel.importance,
            priority: priority,
            icon: _icon,
            sound: channel.sound,
            audioAttributesUsage: channel.audioAttributesUsage,
            category: AndroidNotificationCategory.alarm,
            visibility: NotificationVisibility.public,
            fullScreenIntent: severity == 'critical',
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: DarwinNotificationDetails(
            interruptionLevel: severity == 'critical'
                ? InterruptionLevel.timeSensitive
                : InterruptionLevel.active,
          ),
        ),
        payload: payload,
      );
    } catch (e) {
      debugPrint('Notification not shown: $e');
    }
  }

  /// SOS three times over, about ten seconds.
  Future<void> _vibrate() async {
    const s = [300, 150, 300, 150, 300, 300];
    const o = [600, 200, 600, 200, 600, 300];
    try {
      if (await Vibration.hasVibrator()) {
        await Vibration.vibrate(
          pattern: [
            0,
            for (var i = 0; i < 3; i++) ...[...s, ...o, ...s],
          ],
        );
      }
    } catch (e) {
      debugPrint('No vibration: $e');
    }
  }

  void dispose() {
    for (final sub in _push) {
      sub.cancel();
    }
    _taps.close();
  }
}
