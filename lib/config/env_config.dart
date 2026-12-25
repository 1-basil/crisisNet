/// Build-time configuration, supplied with
/// `--dart-define-from-file=.env`. Every value is optional.
class EnvConfig {
  const EnvConfig._();

  static const appVersion = '1.1.0';
  static const repositoryUrl = 'https://github.com/1-basil/crisisNet';

  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAuthDomain = String.fromEnvironment(
    'FIREBASE_AUTH_DOMAIN',
  );
  static const firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const firebaseStorageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );
  static const firebaseMessagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');

  static const _openWeatherApiKey = String.fromEnvironment(
    'OPENWEATHER_API_KEY',
  );
  static String get openWeatherApiKey =>
      _isSet(_openWeatherApiKey) ? _openWeatherApiKey : '';

  static const usgsFeedBase =
      'https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary';
  static const gdacsFeedUrl = 'https://www.gdacs.org/xml/rss.xml';

  static const maxMeshHops = int.fromEnvironment(
    'MAX_MESH_HOPS',
    defaultValue: 5,
  );

  static bool get hasFirebase =>
      _isSet(firebaseApiKey) &&
      _isSet(firebaseProjectId) &&
      _isSet(firebaseAppId) &&
      _isSet(firebaseMessagingSenderId);

  /// Treats untouched `.env.example` placeholders as missing.
  static bool _isSet(String value) =>
      value.isNotEmpty && !value.startsWith('your_');
}
