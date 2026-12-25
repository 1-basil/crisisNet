import 'dart:convert';
import 'dart:typed_data';

import 'package:crisisnet/models/alert_model.dart';
import 'package:crisisnet/services/mesh_router.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Uint8List bytes(Object? data) => utf8.encode(jsonEncode(data));

/// Phones in a line, each only in reach of its neighbours. Mirrors what
/// MeshNetworkService does with a payload.
List<DisasterAlert?> passAlong(DisasterAlert alert, int phones, int maxHops) {
  final received = List<DisasterAlert?>.filled(phones, null);
  final routers = List.generate(phones, (_) => MeshRouter(maxHops: maxHops));
  void deliver(int to, DisasterAlert from) {
    if (to < 0 || to >= phones) return;
    final copy = routers[to].decode(routers[to].encode(from));
    if (!routers[to].carry(copy)) return;
    received[to] = copy;
    if (!routers[to].canForward(copy)) return;
    deliver(to - 1, copy);
    deliver(to + 1, copy);
  }

  routers.first.carry(alert);
  deliver(1, alert);
  return received;
}

void main() {
  test('an alert hops beyond the first phone, up to the limit', () {
    final received = passAlong(alert(), 8, 5);
    expect(
      [for (final a in received) a?.hopCount],
      [
        null, // the sender, which must not get its own alert back
        1,
        2,
        3,
        4,
        5,
        null,
        null,
      ],
    );
    expect(received[5]!.title, alert().title);
  });

  test('a phone that connects later gets the backlog, worst first', () {
    final router = MeshRouter(maxHops: 5)
      ..carry(alert(id: 'a', title: 'a', severity: 'low'))
      ..carry(alert(id: 'b', title: 'b', severity: 'critical'))
      ..carry(alert(id: 'c', endsIn: const Duration(seconds: -1)));
    expect(router.backlog().map((a) => a.id), ['b', 'a']);
  });

  test('carries a limited number and lets the least severe go', () {
    final router = MeshRouter(maxHops: 5);
    final worst = alert(title: 'worst', severity: 'critical');
    router.carry(worst);
    for (var i = 0; i < 80; i++) {
      router.carry(alert(title: 'minor $i', severity: 'low'));
    }
    expect(router.backlog(), hasLength(50));
    expect(router.knows(worst.contentHash), isTrue);
  });

  test('drills are never passed on', () {
    final router = MeshRouter(maxHops: 5);
    expect(router.canForward(alert(source: AlertSources.test)), isFalse);
    final meshTest = alert(source: AlertSources.meshTest);
    final received = router.decode(router.encode(meshTest));
    expect(received.isTest, isTrue);
    expect(router.canForward(received), isFalse);
  });

  test('relayed alerts are marked and remember the claimed source', () {
    final router = MeshRouter(maxHops: 5);
    final original = alert(source: AlertSources.usgs, sourceId: 'us1');
    final first = router.decode(router.encode(original));
    final second = router.decode(router.encode(first));
    expect(second.isFromMesh, isTrue);
    expect(second.claimedSource, AlertSources.usgs);
    expect(second.id, original.id);
    expect(second.contentHash, original.contentHash);
    expect(second.hopCount, 2);
  });

  group('refuses', () {
    final router = MeshRouter(maxHops: 5);
    final valid = alert().toMeshMessage();
    final cases = <String, Object?>{
      'a list': [1, 2],
      'no title': {...valid, 'title': ''},
      'no id': {...valid, 'id': null},
      'no hash': {...valid, 'hash': 5},
      'a latitude off the earth': {...valid, 'lat': 123},
      'a time in the future': {
        ...valid,
        'ts': DateTime.now()
            .add(const Duration(days: 2))
            .millisecondsSinceEpoch,
      },
    };
    cases.forEach((name, data) {
      test(name, () {
        expect(() => router.decode(bytes(data)), throwsFormatException);
      });
    });
    test('text that is not JSON', () {
      expect(() => router.decode(utf8.encode('hi')), throwsFormatException);
    });
    test('oversized payloads', () {
      expect(() => router.decode(Uint8List(40000)), throwsFormatException);
    });
  });

  test('odd values are tamed instead of trusted', () {
    final a = MeshRouter(maxHops: 5).decode(
      bytes({
        ...alert().toMeshMessage(),
        'severity': 'apocalyptic',
        'alertType': 'zombies',
        'radius': 999999,
        'hops': -4,
      }),
    );
    expect(a.severity, 'info');
    expect(a.alertType, 'other');
    expect(a.radiusKm, 2000);
    expect(a.hopCount, 1);
  });
}
