import 'dart:async';
import 'dart:ui';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:vibration/vibration.dart';
import '../models/alert_model.dart';

/// Notification service for local and push notifications
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;

  // Stream for notification taps
  final StreamController<String?> _notificationTapController =
      StreamController<String?>.broadcast();

  Stream<String?> get onNotificationTap => _notificationTapController.stream;

  // Notification channels
  static const String _criticalChannelId = 'critical_alerts';
  static const String _highChannelId = 'high_alerts';
  static const String _normalChannelId = 'other_alerts';

  /// Initialize notification service
  Future<void> initialize() async {
    // Android initialization
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    // iOS initialization
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      requestCriticalPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    // Create notification channels
    await _createNotificationChannels();

    // Setup FCM handlers
    _setupFcmHandlers();
  }

  // Custom sound for emergency alerts (from res/raw folder)
  static const _emergencyAlertSound = RawResourceAndroidNotificationSound(
    'emergency_alert',
  );

  /// Create Android notification channels
  Future<void> _createNotificationChannels() async {
    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidPlugin != null) {
      // Critical alerts channel (high importance, bypass DND, custom alarm sound)
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _criticalChannelId,
          'Critical Alerts',
          description: 'Critical disaster alerts requiring immediate attention',
          importance: Importance.max,
          playSound: true,
          sound: _emergencyAlertSound,
          enableVibration: true,
          enableLights: true,
          ledColor: Color.fromARGB(255, 255, 0, 0),
        ),
      );

      // High alerts channel (custom alarm sound)
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _highChannelId,
          'High Priority Alerts',
          description: 'High priority disaster alerts',
          importance: Importance.high,
          playSound: true,
          sound: _emergencyAlertSound,
          enableVibration: true,
        ),
      );

      // Other alerts channel (default sound)
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _normalChannelId,
          'Other Alerts',
          description: 'General disaster alerts and updates',
          importance: Importance.defaultImportance,
        ),
      );
    }
  }

  /// Setup Firebase Cloud Messaging handlers
  void _setupFcmHandlers() {
    // Foreground messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _handleFcmMessage(message);
    });

    // Background message tap
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _notificationTapController.add(message.data['alertId']);
    });

    // Check if app was opened from terminated state
    _firebaseMessaging.getInitialMessage().then((message) {
      if (message != null) {
        _notificationTapController.add(message.data['alertId']);
      }
    });
  }

  /// Handle FCM message in foreground
  void _handleFcmMessage(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;

    final severity = message.data['severity'] ?? 'info';
    final alertId = message.data['alertId'];

    showNotification(
      id: alertId.hashCode,
      title: notification.title ?? 'Alert',
      body: notification.body ?? '',
      severity: severity,
      payload: alertId,
    );
  }

  /// Show alert notification
  Future<void> showAlertNotification(DisasterAlert alert) async {
    await showNotification(
      id: alert.id.hashCode,
      title: _formatAlertTitle(alert),
      body: alert.description,
      severity: alert.severity,
      payload: alert.id,
    );

    // Play alarm sound AND vibrate for critical alerts
    if (alert.severity == 'critical') {
      await _vibrateForCritical();
    }
  }

  /// Show a notification
  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String severity = 'info',
    String? payload,
  }) async {
    final channelId = _getChannelForSeverity(severity);

    // Use custom sound for critical/high severity alerts
    final useCustomSound = severity == 'critical' || severity == 'high';

    final androidDetails = AndroidNotificationDetails(
      channelId,
      _getChannelName(channelId),
      importance: _getImportance(severity),
      priority: _getPriority(severity),
      ticker: title,
      icon: '@mipmap/ic_launcher',
      color: _getNotificationColor(severity),
      styleInformation: BigTextStyleInformation(body),
      fullScreenIntent: severity == 'critical',
      playSound: true,
      sound: useCustomSound ? _emergencyAlertSound : null,
      audioAttributesUsage: severity == 'critical'
          ? AudioAttributesUsage.alarm
          : AudioAttributesUsage.notification,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.critical,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(id, title, body, details, payload: payload);
  }

  /// Handle notification tap
  void _onNotificationTap(NotificationResponse response) {
    _notificationTapController.add(response.payload);
  }

  /// Vibrate pattern for critical alerts
  Future<void> _vibrateForCritical() async {
    final hasVibrator = await Vibration.hasVibrator();
    if (hasVibrator) {
      // Extended intense SOS pattern (6-7 seconds total)
      // Pattern repeats multiple times for maximum attention
      await Vibration.vibrate(
        pattern: [
          0, // Start immediately
          // First SOS cycle
          300, // Short burst (S)
          150, // Pause
          300, // Short burst (S)
          150, // Pause
          300, // Short burst (S)
          300, // Longer pause
          600, // Long burst (O)
          200, // Pause
          600, // Long burst (O)
          200, // Pause
          600, // Long burst (O)
          300, // Longer pause
          300, // Short burst (S)
          150, // Pause
          300, // Short burst (S)
          150, // Pause
          300, // Short burst (S)
          400, // Pause before repeat
          // Second SOS cycle
          300, // Short burst (S)
          150,
          300,
          150,
          300,
          300,
          600, // Long burst (O)
          200,
          600,
          200,
          600,
          300,
          300, // Short burst (S)
          150,
          300,
          150,
          300,
          400, // Pause before repeat
          // Third SOS cycle
          300, // Short burst (S)
          150,
          300,
          150,
          300,
          300,
          600, // Long burst (O)
          200,
          600,
          200,
          600,
          300,
          300, // Short burst (S)
          150,
          300,
          150,
          300,
          400, // Pause before final burst
          // Final attention-grabbing burst
          800, // Very long final burst
          200,
          800,
          200,
          800,
        ],
      );
    }
  }

  String _formatAlertTitle(DisasterAlert alert) {
    final emoji = _getSeverityEmoji(alert.severity);
    return '$emoji ${alert.title}';
  }

  String _getSeverityEmoji(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return '🚨';
      case 'high':
        return '⚠️';
      case 'medium':
        return '🔶';
      case 'low':
        return '✅';
      default:
        return 'ℹ️';
    }
  }

  String _getChannelForSeverity(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return _criticalChannelId;
      case 'high':
        return _highChannelId;
      default:
        return _normalChannelId;
    }
  }

  String _getChannelName(String channelId) {
    switch (channelId) {
      case _criticalChannelId:
        return 'Critical Alerts';
      case _highChannelId:
        return 'High Priority Alerts';
      default:
        return 'Other Alerts';
    }
  }

  Importance _getImportance(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return Importance.max;
      case 'high':
        return Importance.high;
      default:
        return Importance.defaultImportance;
    }
  }

  Priority _getPriority(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return Priority.max;
      case 'high':
        return Priority.high;
      default:
        return Priority.defaultPriority;
    }
  }

  Color _getNotificationColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return const Color(0xFFD32F2F);
      case 'high':
        return const Color(0xFFF57C00);
      case 'medium':
        return const Color(0xFFFBC02D);
      default:
        return const Color(0xFF1976D2);
    }
  }

  /// Cancel a notification
  Future<void> cancelNotification(int id) async {
    await _localNotifications.cancel(id);
  }

  /// Cancel all notifications
  Future<void> cancelAllNotifications() async {
    await _localNotifications.cancelAll();
  }

  void dispose() {
    _notificationTapController.close();
  }
}
