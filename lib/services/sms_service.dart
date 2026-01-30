import 'dart:convert';
import 'package:dio/dio.dart';
import '../config/env_config.dart';
import '../models/alert_model.dart';

/// SMS service for sending alerts via Twilio or Africa's Talking
class SmsService {
  static final SmsService _instance = SmsService._internal();
  factory SmsService() => _instance;
  SmsService._internal();

  final Dio _dio = Dio();

  /// SMS Gateway types
  SmsGateway _activeGateway = SmsGateway.twilio;

  /// Set active SMS gateway
  void setGateway(SmsGateway gateway) {
    _activeGateway = gateway;
  }

  /// Send alert via SMS to a single recipient
  Future<SmsResult> sendAlertSms({
    required DisasterAlert alert,
    required String phoneNumber,
  }) async {
    final message = _formatAlertMessage(alert);
    return await sendSms(phoneNumber: phoneNumber, message: message);
  }

  /// Send SMS to a single recipient
  Future<SmsResult> sendSms({
    required String phoneNumber,
    required String message,
  }) async {
    switch (_activeGateway) {
      case SmsGateway.twilio:
        return await _sendViaTwilio(phoneNumber, message);
      case SmsGateway.africasTalking:
        return await _sendViaAfricasTalking(phoneNumber, message);
    }
  }

  /// Send alert to multiple recipients
  Future<List<SmsResult>> sendBulkAlertSms({
    required DisasterAlert alert,
    required List<String> phoneNumbers,
  }) async {
    final message = _formatAlertMessage(alert);
    final results = <SmsResult>[];

    for (final number in phoneNumbers) {
      final result = await sendSms(phoneNumber: number, message: message);
      results.add(result);

      // Rate limiting - wait between sends
      await Future.delayed(const Duration(milliseconds: 100));
    }

    return results;
  }

  /// Send via Twilio
  Future<SmsResult> _sendViaTwilio(String phoneNumber, String message) async {
    if (EnvConfig.twilioAccountSid.isEmpty ||
        EnvConfig.twilioAuthToken.isEmpty) {
      return SmsResult(
        success: false,
        phoneNumber: phoneNumber,
        error: 'Twilio credentials not configured',
      );
    }

    try {
      final url =
          'https://api.twilio.com/2010-04-01/Accounts/'
          '${EnvConfig.twilioAccountSid}/Messages.json';

      final response = await _dio.post(
        url,
        data: {
          'To': phoneNumber,
          'From': EnvConfig.twilioPhoneNumber,
          'Body': message,
        },
        options: Options(
          headers: {
            'Authorization': 'Basic ${_getTwilioAuth()}',
            'Content-Type': 'application/x-www-form-urlencoded',
          },
        ),
      );

      if (response.statusCode == 201) {
        return SmsResult(
          success: true,
          phoneNumber: phoneNumber,
          messageId: response.data['sid'],
        );
      } else {
        return SmsResult(
          success: false,
          phoneNumber: phoneNumber,
          error: 'Failed with status ${response.statusCode}',
        );
      }
    } catch (e) {
      return SmsResult(
        success: false,
        phoneNumber: phoneNumber,
        error: e.toString(),
      );
    }
  }

  /// Send via Africa's Talking
  Future<SmsResult> _sendViaAfricasTalking(
    String phoneNumber,
    String message,
  ) async {
    if (EnvConfig.atUsername.isEmpty || EnvConfig.atApiKey.isEmpty) {
      return SmsResult(
        success: false,
        phoneNumber: phoneNumber,
        error: 'Africa\'s Talking credentials not configured',
      );
    }

    try {
      final url = 'https://api.africastalking.com/version1/messaging';

      final response = await _dio.post(
        url,
        data: {
          'username': EnvConfig.atUsername,
          'to': phoneNumber,
          'message': message,
        },
        options: Options(
          headers: {
            'apiKey': EnvConfig.atApiKey,
            'Content-Type': 'application/x-www-form-urlencoded',
            'Accept': 'application/json',
          },
        ),
      );

      if (response.statusCode == 201) {
        final data = response.data;
        final recipients = data['SMSMessageData']?['Recipients'] as List?;
        if (recipients != null && recipients.isNotEmpty) {
          final status = recipients[0]['status'];
          return SmsResult(
            success: status == 'Success',
            phoneNumber: phoneNumber,
            messageId: recipients[0]['messageId'],
            error: status != 'Success' ? status : null,
          );
        }
      }

      return SmsResult(
        success: false,
        phoneNumber: phoneNumber,
        error: 'Unexpected response',
      );
    } catch (e) {
      return SmsResult(
        success: false,
        phoneNumber: phoneNumber,
        error: e.toString(),
      );
    }
  }

  /// Get Twilio Basic Auth header
  String _getTwilioAuth() {
    final credentials =
        '${EnvConfig.twilioAccountSid}:${EnvConfig.twilioAuthToken}';
    return base64Encode(utf8.encode(credentials));
  }

  /// Format alert message for SMS (160 char limit consideration)
  String _formatAlertMessage(DisasterAlert alert) {
    final severityEmoji = _getSeverityEmoji(alert.severity);
    final type = alert.alertType.toUpperCase();

    // Create concise message
    String message =
        '$severityEmoji $type ALERT\n'
        '${alert.title}\n';

    // Add truncated description if space allows
    final remainingChars = 160 - message.length - 30; // Reserve for link
    if (alert.description.length > remainingChars) {
      message += '${alert.description.substring(0, remainingChars - 3)}...\n';
    } else {
      message += '${alert.description}\n';
    }

    message += 'Stay safe. Follow official guidance.';

    return message;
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
        return 'ℹ️';
      default:
        return '📢';
    }
  }
}

/// SMS gateway options
enum SmsGateway { twilio, africasTalking }

/// Result of SMS sending operation
class SmsResult {
  final bool success;
  final String phoneNumber;
  final String? messageId;
  final String? error;

  SmsResult({
    required this.success,
    required this.phoneNumber,
    this.messageId,
    this.error,
  });

  @override
  String toString() =>
      'SmsResult(success: $success, phone: $phoneNumber, error: $error)';
}
