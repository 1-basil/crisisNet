import 'package:crisisnet/models/alert_model.dart';
import 'package:crisisnet/services/alert_rules.dart';
import 'package:crisisnet/services/safety_guidance.dart';
import 'package:crisisnet/utils/format.dart';
import 'package:crisisnet/utils/geo.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('merging', () {
    final low = alert(
      sourceId: 'x',
      source: AlertSources.usgs,
      severity: 'low',
    );
    final high = alert(
      sourceId: 'x',
      source: AlertSources.usgs,
      severity: 'high',
    );
    final relayed = DisasterAlert.fromMeshMessage(high.toMeshMessage());

    test('a new alert is raised', () {
      expect(mergeAlert(null, low), MergeResult.raise);
    });
    test('the same alert again is ignored', () {
      expect(mergeAlert(low, low), MergeResult.ignore);
    });
    test('getting worse raises it again, getting better does not', () {
      expect(mergeAlert(low, high), MergeResult.raise);
      expect(mergeAlert(high, low), MergeResult.update);
    });
    test('a nearby phone cannot change an official alert', () {
      expect(mergeAlert(low, relayed), MergeResult.ignore);
    });
    test('an official copy replaces the unverified one quietly', () {
      expect(mergeAlert(relayed, high), MergeResult.update);
    });
  });

  group('sounding', () {
    bool sounds(DisasterAlert a, {bool located = true, double radius = 100}) =>
        shouldNotify(
          a,
          latitude: located ? homeLat : null,
          longitude: located ? homeLng : null,
          watchRadiusKm: radius,
        );

    test('respects the chosen radius', () {
      final a = alert(lat: 14.5, lng: 75.0, radiusKm: 10); // about 177 km
      expect(sounds(a), isFalse);
      expect(sounds(a, radius: 200), isTrue);
    });
    test('stays quiet for quakes older than a day', () {
      final a = alert(type: 'earthquake', age: const Duration(days: 2));
      expect(sounds(a), isFalse);
    });
    test('without a position only critical alerts sound', () {
      expect(sounds(alert(severity: 'high'), located: false), isFalse);
      expect(sounds(alert(severity: 'critical'), located: false), isTrue);
    });
  });

  test('USGS and GDACS reports of one quake are recognised', () {
    final a = alert(type: 'earthquake', source: AlertSources.usgs);
    final b = alert(type: 'earthquake', source: AlertSources.gdacs, lat: 13.2);
    final far = alert(type: 'earthquake', source: AlertSources.gdacs, lat: 20);
    expect(isSameEarthquake(a, b), isTrue);
    expect(isSameEarthquake(a, far), isFalse);
  });

  test('distance, bearing and compass points', () {
    // Mangaluru to Bengaluru.
    expect(distanceKm(homeLat, homeLng, 12.9716, 77.5946), closeTo(297, 3));
    expect(compassPoint(bearingDegrees(homeLat, homeLng, 12.97, 77.59)), 'E');
    expect(compassPoint(bearingDegrees(0, 0, -10, 0)), 'S');
    expect(compassPoint(359), 'N');
    // Across the date line.
    expect(distanceKm(0, 179.5, 0, -179.5), closeTo(111, 1));
  });

  test('formatting', () {
    expect(formatKm(0.4), '400 m');
    expect(formatKm(2.5), '2.5 km');
    expect(formatKm(184.2), '184 km');
    expect(formatKm(12345), '12 345 km');
    expect(plural(1, 'phone'), '1 phone');
    expect(plural(0, 'phone'), '0 phones');
    final now = DateTime(2026, 12, 25, 12);
    expect(timeAgo(DateTime(2026, 12, 25, 11, 40), now: now), '20 min ago');
    expect(timeAgo(DateTime(2026, 12, 24, 11), now: now), 'yesterday');
  });

  test('typed instructions become clean steps', () {
    expect(parseSteps('1. Leave now\n\n2) Take documents\n- Call 112'), [
      'Leave now',
      'Take documents',
      'Call 112',
    ]);
    for (final type in alertTypes) {
      expect(guidanceFor(type), isNotEmpty, reason: type);
    }
  });
}
