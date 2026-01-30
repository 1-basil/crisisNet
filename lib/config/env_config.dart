import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Environment configuration class for managing all API keys and settings
class EnvConfig {
  // Firebase Configuration
  static String get firebaseApiKey => dotenv.env['FIREBASE_API_KEY'] ?? '';
  static String get firebaseAuthDomain =>
      dotenv.env['FIREBASE_AUTH_DOMAIN'] ?? '';
  static String get firebaseProjectId =>
      dotenv.env['FIREBASE_PROJECT_ID'] ?? '';
  static String get firebaseStorageBucket =>
      dotenv.env['FIREBASE_STORAGE_BUCKET'] ?? '';
  static String get firebaseMessagingSenderId =>
      dotenv.env['FIREBASE_MESSAGING_SENDER_ID'] ?? '';
  static String get firebaseAppId => dotenv.env['FIREBASE_APP_ID'] ?? '';
  static String get firebaseDatabaseUrl =>
      dotenv.env['FIREBASE_DATABASE_URL'] ?? '';

  // Twilio SMS Gateway
  static String get twilioAccountSid => dotenv.env['TWILIO_ACCOUNT_SID'] ?? '';
  static String get twilioAuthToken => dotenv.env['TWILIO_AUTH_TOKEN'] ?? '';
  static String get twilioPhoneNumber =>
      dotenv.env['TWILIO_PHONE_NUMBER'] ?? '';

  // Africa's Talking SMS Gateway
  static String get atUsername => dotenv.env['AT_USERNAME'] ?? '';
  static String get atApiKey => dotenv.env['AT_API_KEY'] ?? '';

  // Weather & Disaster APIs
  static String get openWeatherApiKey =>
      dotenv.env['OPENWEATHER_API_KEY'] ?? '';
  static String get usgsApiEndpoint =>
      dotenv.env['USGS_API_ENDPOINT'] ??
      'https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary';
  static String get gdacsApiEndpoint =>
      dotenv.env['GDACS_API_ENDPOINT'] ?? 'https://www.gdacs.org/xml/rss.xml';

  // Mapbox
  static String get mapboxAccessToken =>
      dotenv.env['MAPBOX_ACCESS_TOKEN'] ?? '';

  // FCM
  static String get fcmServerKey => dotenv.env['FCM_SERVER_KEY'] ?? '';

  // App Configuration
  static bool get isDebugMode =>
      dotenv.env['APP_DEBUG_MODE']?.toLowerCase() == 'true';
  static int get alertDeduplicationWindowMinutes =>
      int.tryParse(dotenv.env['ALERT_DEDUPLICATION_WINDOW_MINUTES'] ?? '30') ??
      30;
  static int get maxMeshHops =>
      int.tryParse(dotenv.env['MAX_MESH_HOPS'] ?? '5') ?? 5;
  static int get bluetoothScanIntervalSeconds =>
      int.tryParse(dotenv.env['BLUETOOTH_SCAN_INTERVAL_SECONDS'] ?? '30') ?? 30;
  static int get wifiDirectDiscoveryTimeoutSeconds =>
      int.tryParse(
        dotenv.env['WIFI_DIRECT_DISCOVERY_TIMEOUT_SECONDS'] ?? '60',
      ) ??
      60;

  /// Initialize environment configuration
  static Future<void> init() async {
    await dotenv.load(fileName: ".env");
  }

  /// Validate that required configuration is present
  static bool validateConfig() {
    final requiredFields = [firebaseApiKey, firebaseProjectId, firebaseAppId];
    return requiredFields.every((field) => field.isNotEmpty);
  }
}
