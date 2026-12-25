import 'dart:convert';
import 'dart:io';

import 'package:crisisnet/services/feed_parsers.dart';
import 'package:flutter_test/flutter_test.dart';

/// The fixtures are real feed output from 25 December 2026, each with one
/// broken entry added.
void main() {
  group('USGS', () {
    final json =
        jsonDecode(File('test/fixtures/usgs.geojson').readAsStringSync())
            as Map<String, dynamic>;
    final alerts = parseUsgs(json);

    test('reads every valid quake and skips the broken one', () {
      expect(alerts, hasLength((json['features'] as List).length - 1));
      expect(alerts.first.title, startsWith('M'));
      expect(alerts.first.sourceId, isNotEmpty);
    });

    test('never claims a tsunami warning from the oceanic flag', () {
      final oceanic = [
        for (final (i, f) in (json['features'] as List).indexed)
          if (i < alerts.length && f['properties']['tsunami'] == 1) alerts[i],
      ];
      expect(oceanic, isNotEmpty, reason: 'fixture should cover this case');
      for (final alert in oceanic) {
        expect(alert.description.toLowerCase(), isNot(contains('issued')));
        expect(alert.description, contains('check your national tsunami'));
        expect(alert.alertType, 'earthquake');
      }
    });

    test('gives the same id and hash on every poll', () {
      final again = parseUsgs(json);
      expect(again.map((a) => a.id), alerts.map((a) => a.id));
      expect(again.map((a) => a.contentHash), alerts.map((a) => a.contentHash));
    });
  });

  group('GDACS', () {
    final rss = File('test/fixtures/gdacs.xml').readAsStringSync();
    final alerts = parseGdacs(rss);

    test('reads current events only and skips the broken one', () {
      expect(alerts.map((a) => a.alertType), [
        'cyclone',
        'fire',
        'earthquake',
        'flood',
        'drought',
      ]);
    });

    test('writes short titles from the event fields', () {
      expect(alerts[0].title, 'Tropical cyclone ZITA-26, French Polynesia');
      expect(alerts[1].title, 'Forest fire, South Sudan');
      expect(alerts[2].title, 'M5.5 earthquake, United States');
    });

    test('takes the position and time from the feed', () {
      expect(alerts[0].latitude, -14.9);
      expect(alerts[0].longitude, -148.9);
      expect(alerts[0].timestamp.toUtc(), DateTime.utc(2026, 12, 22, 6));
    });

    test('gives the same id and hash on every poll', () async {
      // Version 1.0 stamped entries with the current time, so each poll
      // raised every alert again.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(
        parseGdacs(rss).map((a) => (a.id, a.contentHash)),
        alerts.map((a) => (a.id, a.contentHash)),
      );
    });
  });

  test('OpenWeather warnings carry their own start and end', () {
    final alerts = parseOpenWeather(
      {
        'alerts': [
          {
            'sender_name': 'IMD',
            'event': 'Orange heavy rain warning',
            'start': 1798156800,
            'end': 1798243200,
            'description': 'Heavy rain likely',
          },
          {'event': 'No times'},
        ],
      },
      12.91,
      74.86,
    );
    expect(alerts, hasLength(1));
    expect(alerts.single.severity, 'high');
    expect(
      alerts.single.expiresAt!.difference(alerts.single.timestamp),
      const Duration(days: 1),
    );
  });

  test('RFC 822 dates', () {
    expect(
      parseRfc822('Fri, 25 Dec 2026 00:00:49 GMT')!.toUtc(),
      DateTime.utc(2026, 12, 25, 0, 0, 49),
    );
    expect(parseRfc822('nonsense'), isNull);
  });
}
