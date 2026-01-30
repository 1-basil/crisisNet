import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:xml2json/xml2json.dart';
import '../config/env_config.dart';
import '../models/alert_model.dart';
import 'threat_validator.dart';

/// Service for ingesting disaster data from verified sources
class DisasterSourceService {
  static final DisasterSourceService _instance =
      DisasterSourceService._internal();
  factory DisasterSourceService() => _instance;
  DisasterSourceService._internal();

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );

  final Xml2Json _xml2json = Xml2Json();

  // Cache to prevent duplicate fetching
  final Map<String, DateTime> _lastFetch = {};
  final Duration _fetchCooldown = const Duration(minutes: 5);

  // Stream controller for new alerts
  final StreamController<DisasterAlert> _alertController =
      StreamController<DisasterAlert>.broadcast();

  Stream<DisasterAlert> get alertStream => _alertController.stream;

  Timer? _pollingTimer;

  // Threat validator instance
  final ThreatValidator _validator = ThreatValidator();

  /// Start polling all sources
  void startPolling({Duration interval = const Duration(minutes: 5)}) {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(interval, (_) => fetchAllSources());
    // Initial fetch
    fetchAllSources();
  }

  /// Stop polling
  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  /// Fetch alerts from all sources
  Future<List<DisasterAlert>> fetchAllSources() async {
    final List<DisasterAlert> allAlerts = [];

    try {
      final earthquakes = await fetchUSGSEarthquakes();
      allAlerts.addAll(earthquakes);
    } catch (e) {
      print('Error fetching USGS data: $e');
    }

    try {
      final gdacs = await fetchGDACSAlerts();
      allAlerts.addAll(gdacs);
    } catch (e) {
      print('Error fetching GDACS data: $e');
    }

    try {
      final weather = await fetchWeatherAlerts();
      allAlerts.addAll(weather);
    } catch (e) {
      print('Error fetching weather data: $e');
    }

    return allAlerts;
  }

  /// Fetch earthquake data from USGS
  Future<List<DisasterAlert>> fetchUSGSEarthquakes({
    String feedType = 'significant_week',
  }) async {
    if (!_shouldFetch('usgs_$feedType')) return [];

    try {
      final url = '${EnvConfig.usgsApiEndpoint}/$feedType.geojson';
      final response = await _dio.get(url);

      if (response.statusCode == 200) {
        final data = response.data;
        final features = data['features'] as List? ?? [];

        final alerts = features.map<DisasterAlert>((feature) {
          final props = feature['properties'];
          final coords = feature['geometry']['coordinates'];
          final magnitude = (props['mag'] ?? 0).toDouble();

          // Determine severity based on magnitude
          String severity;
          if (magnitude >= 7.0) {
            severity = 'critical';
          } else if (magnitude >= 5.0) {
            severity = 'high';
          } else if (magnitude >= 4.0) {
            severity = 'medium';
          } else {
            severity = 'low';
          }

          return DisasterAlert(
            title:
                'Earthquake: M${magnitude.toStringAsFixed(1)} - ${props['place'] ?? 'Unknown'}',
            description:
                'A magnitude ${magnitude.toStringAsFixed(1)} earthquake has been detected. '
                '${props['tsunami'] == 1 ? 'TSUNAMI WARNING ISSUED!' : ''}',
            severity: severity,
            alertType: 'earthquake',
            source: 'usgs',
            latitude: coords[1].toDouble(),
            longitude: coords[0].toDouble(),
            radiusKm: _estimateEarthquakeRadius(magnitude),
            timestamp: DateTime.fromMillisecondsSinceEpoch(props['time']),
            sourceId: feature['id'],
            instructions: _getEarthquakeInstructions(magnitude),
            metadata: {
              'magnitude': magnitude,
              'depth': coords[2],
              'tsunami': props['tsunami'],
              'felt': props['felt'],
              'cdi': props['cdi'],
              'url': props['url'],
            },
          );
        }).toList();

        _lastFetch['usgs_$feedType'] = DateTime.now();
        
        // Validate and filter alerts
        final validatedAlerts = await _validateAlerts(alerts);
        
        for (final alert in validatedAlerts) {
          _alertController.add(alert);
        }
        return validatedAlerts;
      }
    } catch (e) {
      print('USGS fetch error: $e');
    }

    return [];
  }

  /// Fetch alerts from GDACS (Global Disaster Alert and Coordination System)
  Future<List<DisasterAlert>> fetchGDACSAlerts() async {
    if (!_shouldFetch('gdacs')) return [];

    try {
      final response = await _dio.get(
        EnvConfig.gdacsApiEndpoint,
        options: Options(responseType: ResponseType.plain),
      );

      if (response.statusCode == 200) {
        _xml2json.parse(response.data);
        final jsonData = json.decode(_xml2json.toGData());

        final items = jsonData['rss']?['channel']?['item'] as List? ?? [];

        final alerts = items.map<DisasterAlert>((item) {
          final title = item['title']?['\$t'] ?? 'Unknown Event';
          final description = item['description']?['\$t'] ?? '';

          // Extract coordinates from geo tags
          final lat = double.tryParse(item['geo\$lat']?['\$t'] ?? '0') ?? 0.0;
          final lng = double.tryParse(item['geo\$long']?['\$t'] ?? '0') ?? 0.0;

          // Determine alert type and severity from title
          final alertType = _determineGDACSAlertType(title);
          final severity = _determineGDACSseverity(item);

          return DisasterAlert(
            title: title,
            description: _cleanDescription(description),
            severity: severity,
            alertType: alertType,
            source: 'gdacs',
            latitude: lat,
            longitude: lng,
            radiusKm: 100,
            sourceId: item['guid']?['\$t'],
            instructions: _getDisasterInstructions(alertType),
            metadata: {
              'link': item['link']?['\$t'],
              'pubDate': item['pubDate']?['\$t'],
            },
          );
        }).toList();

        _lastFetch['gdacs'] = DateTime.now();
        
        // Validate and filter alerts
        final validatedAlerts = await _validateAlerts(alerts);
        
        for (final alert in validatedAlerts) {
          _alertController.add(alert);
        }
        return validatedAlerts;
      }
    } catch (e) {
      print('GDACS fetch error: $e');
    }

    return [];
  }

  /// Fetch weather alerts from OpenWeatherMap
  Future<List<DisasterAlert>> fetchWeatherAlerts({
    double? lat,
    double? lng,
  }) async {
    if (EnvConfig.openWeatherApiKey.isEmpty) return [];
    if (lat == null || lng == null) return [];
    if (!_shouldFetch('weather_${lat}_$lng')) return [];

    try {
      final url =
          'https://api.openweathermap.org/data/2.5/onecall'
          '?lat=$lat&lon=$lng&appid=${EnvConfig.openWeatherApiKey}&exclude=minutely,hourly,daily';

      final response = await _dio.get(url);

      if (response.statusCode == 200) {
        final data = response.data;
        final weatherAlerts = data['alerts'] as List? ?? [];

        final alerts = weatherAlerts.map<DisasterAlert>((alert) {
          return DisasterAlert(
            title: alert['event'] ?? 'Weather Alert',
            description: alert['description'] ?? '',
            severity: _determineWeatherSeverity(alert['event']),
            alertType: _determineWeatherAlertType(alert['event']),
            source: 'openWeather',
            latitude: lat,
            longitude: lng,
            radiusKm: 50,
            timestamp: DateTime.fromMillisecondsSinceEpoch(
              (alert['start'] ?? 0) * 1000,
            ),
            expiresAt: DateTime.fromMillisecondsSinceEpoch(
              (alert['end'] ?? 0) * 1000,
            ),
            instructions: _getWeatherInstructions(alert['event']),
            metadata: {'sender': alert['sender_name'], 'tags': alert['tags']},
          );
        }).toList();

        _lastFetch['weather_${lat}_$lng'] = DateTime.now();
        
        // Validate and filter alerts
        final validatedAlerts = await _validateAlerts(alerts);
        
        for (final a in validatedAlerts) {
          _alertController.add(a);
        }
        return validatedAlerts;
      }
    } catch (e) {
      print('Weather fetch error: $e');
    }

    return [];
  }

  /// Create a manual alert (for authorities)
  Future<DisasterAlert?> createManualAlert({
    required String title,
    required String description,
    required String severity,
    required String alertType,
    required double latitude,
    required double longitude,
    double radiusKm = 50,
    String? instructions,
    DateTime? expiresAt,
    String? authorityId,
  }) async {
    final alert = DisasterAlert(
      title: title,
      description: description,
      severity: severity,
      alertType: alertType,
      source: authorityId != null ? 'authority' : 'manual',
      latitude: latitude,
      longitude: longitude,
      radiusKm: radiusKm,
      instructions: instructions,
      expiresAt: expiresAt,
      verifiedBy: authorityId,
    );

    // Validate manual alert
    final validation = await _validator.validate(alert, authorityId: authorityId);
    
    if (!validation.isValid) {
      print('Manual alert rejected: ${validation.rejectionReason}');
      return null;
    }

    // Update alert with validation results
    final validatedAlert = alert.copyWith(
      verificationLevel: validation.verificationLevel,
      credibilityScore: validation.credibilityScore,
      validationMetadata: validation.metadata,
      verificationTimestamp: DateTime.now(),
    );

    _alertController.add(validatedAlert);
    return validatedAlert;
  }

  // Helper methods

  bool _shouldFetch(String key) {
    final lastTime = _lastFetch[key];
    if (lastTime == null) return true;
    return DateTime.now().difference(lastTime) > _fetchCooldown;
  }

  double _estimateEarthquakeRadius(double magnitude) {
    // Rough estimate of affected radius based on magnitude
    if (magnitude >= 8.0) return 500;
    if (magnitude >= 7.0) return 200;
    if (magnitude >= 6.0) return 100;
    if (magnitude >= 5.0) return 50;
    return 20;
  }

  String _determineGDACSAlertType(String title) {
    final lower = title.toLowerCase();
    if (lower.contains('earthquake')) return 'earthquake';
    if (lower.contains('flood')) return 'flood';
    if (lower.contains('cyclone') ||
        lower.contains('hurricane') ||
        lower.contains('typhoon')) {
      return 'cyclone';
    }
    if (lower.contains('tsunami')) return 'tsunami';
    if (lower.contains('volcano')) return 'volcano';
    if (lower.contains('drought')) return 'other';
    return 'other';
  }

  String _determineGDACSseverity(Map<String, dynamic> item) {
    // GDACS uses alert levels: Green, Orange, Red
    final alertLevel = item['gdacs\$alertlevel']?['\$t']
        ?.toString()
        .toLowerCase();
    if (alertLevel == 'red') return 'critical';
    if (alertLevel == 'orange') return 'high';
    if (alertLevel == 'green') return 'medium';
    return 'info';
  }

  String _determineWeatherSeverity(String? event) {
    if (event == null) return 'info';
    final lower = event.toLowerCase();
    if (lower.contains('extreme') || lower.contains('severe'))
      return 'critical';
    if (lower.contains('warning')) return 'high';
    if (lower.contains('watch') || lower.contains('advisory')) return 'medium';
    return 'low';
  }

  String _determineWeatherAlertType(String? event) {
    if (event == null) return 'storm';
    final lower = event.toLowerCase();
    if (lower.contains('flood')) return 'flood';
    if (lower.contains('heat')) return 'heatwave';
    if (lower.contains('cold') || lower.contains('freeze')) return 'coldwave';
    if (lower.contains('fire')) return 'fire';
    if (lower.contains('tornado') || lower.contains('storm')) return 'storm';
    if (lower.contains('hurricane') || lower.contains('cyclone'))
      return 'cyclone';
    return 'storm';
  }

  String _cleanDescription(String html) {
    // Remove HTML tags
    return html
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .trim();
  }

  String _getEarthquakeInstructions(double magnitude) {
    if (magnitude >= 7.0) {
      return '''
CRITICAL EARTHQUAKE ALERT
1. DROP to the ground immediately
2. Take COVER under sturdy furniture
3. HOLD ON until shaking stops
4. Move away from buildings after shaking
5. Expect aftershocks
6. Check for injuries and damage
7. Listen to emergency broadcasts
8. Do NOT use elevators''';
    } else if (magnitude >= 5.0) {
      return '''
EARTHQUAKE SAFETY
1. Drop, Cover, and Hold On
2. Stay away from windows and heavy furniture
3. If outdoors, move to open area
4. Check for gas leaks after shaking stops
5. Be prepared for aftershocks''';
    }
    return 'Minor earthquake detected. Stay alert for updates.';
  }

  String _getDisasterInstructions(String alertType) {
    switch (alertType) {
      case 'flood':
        return '''
FLOOD SAFETY
1. Move to higher ground immediately
2. Do NOT walk or drive through flood water
3. Stay away from streams and drainage channels
4. Disconnect electrical appliances
5. Monitor emergency broadcasts''';
      case 'cyclone':
        return '''
CYCLONE PREPAREDNESS
1. Secure loose objects outdoors
2. Stay indoors away from windows
3. Stock emergency supplies
4. Follow evacuation orders if issued
5. Keep emergency contacts ready''';
      case 'tsunami':
        return '''
TSUNAMI WARNING
1. Move to high ground IMMEDIATELY
2. Go inland as far as possible
3. Do NOT return until authorities say safe
4. Stay away from beaches and harbors
5. If caught in water, grab floating debris''';
      default:
        return 'Follow official emergency instructions. Stay tuned for updates.';
    }
  }

  String _getWeatherInstructions(String? event) {
    return 'Weather alert in effect. Take precautions and follow local emergency guidance.';
  }

  /// Validate alerts and attach validation metadata
  Future<List<DisasterAlert>> _validateAlerts(List<DisasterAlert> alerts) async {
    final List<DisasterAlert> validatedAlerts = [];

    for (final alert in alerts) {
      try {
        final validation = await _validator.validate(alert);

        if (validation.isValid) {
          // Update alert with validation results
          final validatedAlert = alert.copyWith(
            verificationLevel: validation.verificationLevel,
            credibilityScore: validation.credibilityScore,
            validationMetadata: validation.metadata,
            verificationTimestamp: DateTime.now(),
          );
          validatedAlerts.add(validatedAlert);
        } else {
          print(
              'Alert rejected: ${alert.title} - ${validation.rejectionReason}');
        }
      } catch (e) {
        print('Validation error for alert ${alert.id}: $e');
        // On validation error, add with low credibility
        validatedAlerts.add(alert.copyWith(
          verificationLevel: 'unverified',
          credibilityScore: 0.3,
          validationMetadata: {'error': e.toString()},
        ));
      }
    }

    return validatedAlerts;
  }

  void dispose() {
    _pollingTimer?.cancel();
    _alertController.close();
  }
}
