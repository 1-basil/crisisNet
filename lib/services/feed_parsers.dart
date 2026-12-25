import 'package:flutter/foundation.dart';
import 'package:xml/xml.dart';

import '../models/alert_model.dart';

/// Turns a list of raw feed entries into alerts. One malformed entry is
/// skipped rather than losing the whole feed.
List<DisasterAlert> _parseEach<T>(
  Iterable<T> entries,
  DisasterAlert? Function(T) parse,
) {
  final alerts = <DisasterAlert>[];
  for (final entry in entries) {
    try {
      final alert = parse(entry);
      if (alert != null) alerts.add(alert);
    } catch (e) {
      debugPrint('Skipped a malformed feed entry: $e');
    }
  }
  return alerts;
}

// ---------------------------------------------------------------- USGS

List<DisasterAlert> parseUsgs(Map<String, dynamic> geojson) {
  return _parseEach(geojson['features'] as List? ?? const [], (feature) {
    final props = feature['properties'] as Map;
    if (props['type'] != 'earthquake') return null;
    final coords = feature['geometry']['coordinates'] as List;
    final magnitude = (props['mag'] as num).toDouble();
    final depth = (coords[2] as num?)?.toDouble();
    final place = props['place'] as String? ?? 'unknown location';
    final time = DateTime.fromMillisecondsSinceEpoch(props['time'] as int);

    // USGS sets `tsunami` for any large quake in an ocean region. It says
    // nothing about whether a tsunami exists, so it must not read as one.
    final oceanic = props['tsunami'] == 1;

    return DisasterAlert(
      title: 'M${magnitude.toStringAsFixed(1)} earthquake, $place',
      description: [
        'A magnitude ${magnitude.toStringAsFixed(1)} earthquake struck '
            '${depth == null ? '' : '${depth.round()} km deep, '}$place.',
        if (oceanic)
          'It was large and in an ocean region. If you are near the coast, '
              'check your national tsunami service for warnings.',
      ].join(' '),
      severity: earthquakeSeverity(magnitude),
      alertType: 'earthquake',
      source: AlertSources.usgs,
      latitude: (coords[1] as num).toDouble(),
      longitude: (coords[0] as num).toDouble(),
      radiusKm: earthquakeRadiusKm(magnitude),
      timestamp: time,
      expiresAt: time.add(const Duration(days: 7)),
      sourceId: feature['id'] as String,
      metadata: {
        'magnitude': magnitude,
        'depthKm': ?depth,
        'url': ?props['url'],
      },
    );
  });
}

String earthquakeSeverity(double magnitude) {
  if (magnitude >= 7) return 'critical';
  if (magnitude >= 5.5) return 'high';
  if (magnitude >= 4.5) return 'medium';
  return 'low';
}

/// Rough distance at which shaking is still widely felt.
double earthquakeRadiusKm(double magnitude) {
  if (magnitude >= 8) return 500;
  if (magnitude >= 7) return 250;
  if (magnitude >= 6) return 120;
  if (magnitude >= 5) return 60;
  return 30;
}

// --------------------------------------------------------------- GDACS

const _gdacsTypes = <String, (String, String, double)>{
  'EQ': ('earthquake', 'Earthquake', 100),
  'TC': ('cyclone', 'Tropical cyclone', 300),
  'FL': ('flood', 'Flood', 100),
  'VO': ('volcano', 'Volcanic activity', 60),
  'DR': ('drought', 'Drought', 200),
  'WF': ('fire', 'Forest fire', 30),
  'TS': ('tsunami', 'Tsunami', 300),
};

/// GDACS colours rate the expected humanitarian impact.
const _gdacsSeverity = {'red': 'critical', 'orange': 'high', 'green': 'low'};

List<DisasterAlert> parseGdacs(String rss) {
  // The feed starts with a byte order mark, which the parser rejects.
  final start = rss.indexOf('<');
  final document = XmlDocument.parse(start > 0 ? rss.substring(start) : rss);

  return _parseEach(document.findAllElements('item'), (item) {
    String? text(String name) {
      final value = item.findAllElements(name).firstOrNull?.innerText.trim();
      return value == null || value.isEmpty ? null : value;
    }

    if (text('gdacs:iscurrent') == 'false') return null;

    final code = text('gdacs:eventtype') ?? '';
    final (type, label, radius) =
        _gdacsTypes[code] ?? ('other', text('title') ?? 'Hazard', 100.0);
    final from = parseRfc822(text('gdacs:fromdate') ?? text('pubDate')!)!;
    final until = parseRfc822(text('gdacs:todate') ?? '') ?? from;
    final measure = text('gdacs:severity');
    final magnitude = code == 'EQ'
        ? double.tryParse(
            RegExp(r'Magnitude ([\d.]+)').firstMatch(measure ?? '')?[1] ?? '',
          )
        : null;
    // Names look like "ZITA-26" or "Algeria-2026"; the second kind only
    // repeats the country.
    final country = text('gdacs:country');
    final name = code == 'TC' || code == 'VO' ? text('gdacs:eventname') : null;
    final place = _shortCountries(country);

    return DisasterAlert(
      title: [
        if (magnitude != null)
          'M${magnitude.toStringAsFixed(1)} earthquake'
        else if (name != null)
          '$label $name'
        else
          label,
        ?place,
      ].join(', '),
      description: _plainText(text('description') ?? measure ?? label),
      severity:
          _gdacsSeverity[text('gdacs:alertlevel')?.toLowerCase()] ?? 'info',
      alertType: type,
      source: AlertSources.gdacs,
      latitude: double.parse(text('geo:lat')!),
      longitude: double.parse(text('geo:long')!),
      radiusKm: magnitude != null ? earthquakeRadiusKm(magnitude) : radius,
      timestamp: from,
      expiresAt: until.add(const Duration(days: 7)),
      sourceId: text('guid') ?? '$code${text('gdacs:eventid')}',
      metadata: {'magnitude': ?magnitude, 'url': ?text('link')},
    );
  });
}

String? _shortCountries(String? value) {
  if (value == null) return null;
  final names = value.split(',').map((s) => s.trim()).toList();
  if (names.length <= 2) return names.join(' and ');
  return '${names.take(2).join(', ')} and ${names.length - 2} more';
}

/// Parses `Tue, 22 Dec 2026 08:20:34 GMT`.
DateTime? parseRfc822(String value) {
  final m = RegExp(
    r'(\d{1,2}) (\w{3}) (\d{4}) (\d{2}):(\d{2}):(\d{2})',
  ).firstMatch(value);
  if (m == null) return null;
  const months = 'JanFebMarAprMayJunJulAugSepOctNovDec';
  final month = months.indexOf(m[2]!) ~/ 3 + 1;
  if (!months.contains(m[2]!)) return null;
  return DateTime.utc(
    int.parse(m[3]!),
    month,
    int.parse(m[1]!),
    int.parse(m[4]!),
    int.parse(m[5]!),
    int.parse(m[6]!),
  ).toLocal();
}

String _plainText(String html) => html
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(' ,', ',')
    .trim();

// --------------------------------------------------------- OpenWeather

List<DisasterAlert> parseOpenWeather(
  Map<String, dynamic> json,
  double lat,
  double lng,
) {
  return _parseEach(json['alerts'] as List? ?? const [], (entry) {
    final event = entry['event'] as String? ?? 'Weather warning';
    DateTime at(String key) =>
        DateTime.fromMillisecondsSinceEpoch((entry[key] as num).toInt() * 1000);
    return DisasterAlert(
      title: event,
      description: _plainText(entry['description'] as String? ?? event),
      severity: _weatherSeverity(event),
      alertType: _weatherType(event),
      source: AlertSources.openWeather,
      latitude: lat,
      longitude: lng,
      radiusKm: 50,
      timestamp: at('start'),
      expiresAt: at('end'),
      sourceId: '$event-${entry['start']}',
      metadata: {'sender': ?entry['sender_name']},
    );
  });
}

String _weatherSeverity(String event) {
  final e = event.toLowerCase();
  if (e.contains('extreme') || e.contains('red')) return 'critical';
  if (e.contains('severe') || e.contains('warning') || e.contains('orange')) {
    return 'high';
  }
  if (e.contains('watch') || e.contains('advisory') || e.contains('yellow')) {
    return 'medium';
  }
  return 'low';
}

String _weatherType(String event) {
  final e = event.toLowerCase();
  if (e.contains('flood')) return 'flood';
  if (e.contains('heat') || e.contains('high temp')) return 'heatwave';
  if (RegExp('cold|freez|frost|snow|ice|low temp').hasMatch(e)) {
    return 'coldwave';
  }
  if (e.contains('fire')) return 'fire';
  if (RegExp('hurricane|cyclone|typhoon|tropical').hasMatch(e)) {
    return 'cyclone';
  }
  if (RegExp('air quality|smoke|dust').hasMatch(e)) return 'airQuality';
  return 'storm';
}
