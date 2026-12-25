import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/env_config.dart';
import '../models/alert_model.dart';
import '../utils/geo.dart';
import 'feed_parsers.dart';

/// How a public feed is doing, shown on the Sources screen.
class FeedStatus {
  final DateTime? lastSuccess;
  final bool failed;
  final int count;

  const FeedStatus({this.lastSuccess, this.failed = false, this.count = 0});
}

/// Polls the public hazard feeds while the app is open.
class DisasterSourceService {
  DisasterSourceService({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

  static const pollInterval = Duration(minutes: 5);

  final Dio _dio;
  final _alerts = StreamController<List<DisasterAlert>>.broadcast();
  final Map<String, FeedStatus> _status = {};
  Set<String> enabled = {
    AlertSources.usgs,
    AlertSources.gdacs,
    AlertSources.openWeather,
  };

  /// Used for weather warnings, which are issued per location.
  double? latitude, longitude;

  Timer? _timer;
  Future<void>? _inFlight;

  /// Each event is everything one feed currently lists.
  Stream<List<DisasterAlert>> get alertStream => _alerts.stream;
  FeedStatus statusOf(String source) => _status[source] ?? const FeedStatus();
  bool get hasWeatherKey => EnvConfig.openWeatherApiKey.isNotEmpty;

  void startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(pollInterval, (_) => refresh());
    refresh();
  }

  void stopPolling() => _timer?.cancel();

  /// Fetches every enabled feed. Calls made while one is running share it.
  Future<void> refresh() =>
      _inFlight ??= _refresh().whenComplete(() => _inFlight = null);

  Future<void> _refresh() async {
    await Future.wait([
      if (enabled.contains(AlertSources.usgs))
        _run(AlertSources.usgs, _fetchUsgs),
      if (enabled.contains(AlertSources.gdacs))
        _run(AlertSources.gdacs, _fetchGdacs),
      if (enabled.contains(AlertSources.openWeather) &&
          hasWeatherKey &&
          latitude != null &&
          longitude != null)
        _run(AlertSources.openWeather, _fetchWeather),
    ]);
  }

  Future<void> _run(
    String source,
    Future<List<DisasterAlert>> Function() fetch,
  ) async {
    try {
      final alerts = await fetch();
      _status[source] = FeedStatus(
        lastSuccess: DateTime.now(),
        count: alerts.length,
      );
      if (!_alerts.isClosed) _alerts.add(alerts);
    } catch (e) {
      debugPrint('Could not read $source: ${e.runtimeType}');
      final previous = statusOf(source);
      _status[source] = FeedStatus(
        lastSuccess: previous.lastSuccess,
        count: previous.count,
        failed: true,
      );
    }
  }

  Future<List<DisasterAlert>> _fetchUsgs() async {
    // The daily feed catches moderate quakes nearby, the weekly one keeps
    // the large ones visible for longer.
    final feeds = await Future.wait([
      for (final name in ['4.5_day', 'significant_week'])
        _dio.get<Map<String, dynamic>>(
          '${EnvConfig.usgsFeedBase}/$name.geojson',
        ),
    ]);
    final byId = <String, DisasterAlert>{
      for (final feed in feeds)
        for (final alert in parseUsgs(feed.data!)) alert.id: alert,
    };
    return byId.values.toList();
  }

  Future<List<DisasterAlert>> _fetchGdacs() async {
    final response = await _dio.get<String>(
      EnvConfig.gdacsFeedUrl,
      options: Options(responseType: ResponseType.plain),
    );
    return compute(parseGdacs, response.data!);
  }

  Future<List<DisasterAlert>> _fetchWeather() async {
    final lat = coarse(latitude!), lng = coarse(longitude!);
    final response = await _dio.get<Map<String, dynamic>>(
      'https://api.openweathermap.org/data/3.0/onecall',
      queryParameters: {
        'lat': lat,
        'lon': lng,
        'exclude': 'current,minutely,hourly,daily',
        'appid': EnvConfig.openWeatherApiKey,
      },
    );
    return parseOpenWeather(response.data!, lat, lng);
  }

  void dispose() {
    _timer?.cancel();
    _alerts.close();
    _dio.close();
  }
}
