import 'dart:async';
import 'dart:io';

import 'package:crisisnet/models/alert_model.dart';
import 'package:crisisnet/services/alert_manager.dart';
import 'package:crisisnet/services/disaster_source_service.dart';
import 'package:crisisnet/services/firebase_service.dart';
import 'package:crisisnet/services/local_storage_service.dart';
import 'package:crisisnet/services/location_service.dart';
import 'package:crisisnet/services/mesh_network_service.dart';
import 'package:crisisnet/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'helpers.dart';

class FakeNotifications extends NotificationService {
  final shown = <DisasterAlert>[];
  @override
  Future<void> showAlert(DisasterAlert alert, {String? distance}) async =>
      shown.add(alert);
}

class FakeMesh extends MeshNetworkService {
  final sent = <DisasterAlert>[];
  @override
  Future<int> broadcast(DisasterAlert alert) async {
    sent.add(alert);
    return 1;
  }
}

class StubLocation extends LocationService {
  StubLocation(super.storage);
  final _moved = StreamController<void>.broadcast();
  bool _known = false;
  @override
  double? get latitude => _known ? homeLat : null;
  @override
  double? get longitude => _known ? homeLng : null;
  @override
  Stream<void> get changes => _moved.stream;
  void arrive() {
    _known = true;
    _moved.add(null);
  }
}

class FakeFirebase extends FirebaseService {
  bool refuse = false;
  @override
  Future<void> publishAlert(DisasterAlert alert) async {
    if (refuse) throw Exception('permission-denied');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late LocalStorageService storage;
  late FakeNotifications notifications;
  late FakeMesh mesh;
  late FakeFirebase firebase;
  late AlertManager manager;

  Future<void> open() async {
    storage = LocalStorageService();
    await storage.initialize(path: dir.path);
    notifications = FakeNotifications();
    mesh = FakeMesh();
    firebase = FakeFirebase();
    manager = AlertManager(
      storage: storage,
      sources: DisasterSourceService(),
      mesh: mesh,
      firebase: firebase,
      notifications: notifications,
      location: LocationService(storage)..loadLastPosition(),
    );
    await manager.initialize();
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('crisisnet_test');
    storage = LocalStorageService();
    await storage.initialize(path: dir.path);
    await storage.setLastPosition(homeLat, homeLng, 'Mangaluru, Karnataka');
    await open();
  });

  tearDown(() async {
    manager.dispose();
    await Hive.close();
    await dir.delete(recursive: true);
  });

  DisasterAlert quake({String severity = 'medium', double lat = 13.0}) => alert(
    title: 'M5.0 earthquake',
    type: 'earthquake',
    source: AlertSources.usgs,
    sourceId: 'us1',
    severity: severity,
    lat: lat,
  );

  test('polling the same feed twice alerts once', () async {
    await manager.ingest([quake()]);
    await manager.ingest([quake()]);
    expect(manager.alerts, hasLength(1));
    expect(notifications.shown, hasLength(1));
    expect(mesh.sent, hasLength(1));
  });

  test('an upgrade in severity sounds again and is unread', () async {
    await manager.ingest([quake()]);
    await manager.markRead(['usgs-us1']);
    await manager.ingest([quake(severity: 'critical')]);
    expect(notifications.shown, hasLength(2));
    expect(manager.alerts.single.isRead, isFalse);
  });

  test('distant alerts are listed but silent and not relayed', () async {
    await manager.ingest([quake(lat: 40)]);
    expect(manager.alerts, hasLength(1));
    expect(notifications.shown, isEmpty);
    expect(mesh.sent, isEmpty);
  });

  test('dismissed alerts stay away, and can be restored', () async {
    await manager.ingest([quake()]);
    final removed = manager.alerts.single;
    await manager.dismiss([removed]);
    await manager.ingest([quake()]);
    expect(manager.alerts, isEmpty);
    await manager.restore(removed);
    expect(manager.alerts, hasLength(1));
  });

  test('dismissing a relayed copy does not hide the official one', () async {
    await manager.ingest([
      DisasterAlert.fromMeshMessage(quake().toMeshMessage()),
    ]);
    await manager.dismiss([manager.alerts.single]);
    await manager.ingest([quake()]);
    expect(manager.alerts.single.isFromMesh, isFalse);
  });

  test('two services reporting one quake show it once', () async {
    await manager.ingest([quake(severity: 'high')]);
    await manager.ingest([
      alert(
        type: 'earthquake',
        source: AlertSources.gdacs,
        sourceId: 'EQ9',
        severity: 'low',
        lat: 13.1,
      ),
    ]);
    expect(manager.alerts, hasLength(1));
  });

  test('a drill sounds every time and never leaves the phone', () async {
    await manager.soundTestAlert();
    await manager.soundTestAlert();
    expect(notifications.shown, hasLength(2));
    expect(manager.alerts, hasLength(1));
    expect(mesh.sent, isEmpty);
  });

  test('an alert the server refuses is not shown or relayed', () async {
    firebase.refuse = true;
    await expectLater(manager.publish(alert()), throwsException);
    expect(manager.alerts, isEmpty);
    expect(mesh.sent, isEmpty);
  });

  test(
    'an alert that beat the first position sounds once it is known',
    () async {
      final located = StubLocation(storage);
      final manager = AlertManager(
        storage: storage,
        sources: DisasterSourceService(),
        mesh: mesh,
        firebase: firebase,
        notifications: notifications,
        location: located,
      );
      addTearDown(manager.dispose);
      await manager.initialize();
      await manager.ingest([
        quake(),
        alert(id: 'far', severity: 'high', lat: 40),
      ]);
      expect(notifications.shown, isEmpty);

      located.arrive();
      await pumpEventQueue();
      expect(notifications.shown.map((a) => a.id), ['usgs-us1']);

      located.arrive();
      await pumpEventQueue();
      expect(notifications.shown, hasLength(1));
    },
  );

  test('the alarm switch silences notifications', () async {
    await storage.setNotificationsEnabled(false);
    await manager.ingest([quake(severity: 'critical')]);
    expect(notifications.shown, isEmpty);
    expect(manager.alerts, hasLength(1));
  });

  test('alerts survive a restart, expired and 1.0 copies do not', () async {
    await manager.ingest([quake()]);
    await storage.saveAlerts([
      alert(id: 'old', endsIn: const Duration(seconds: -5)),
      // As saved by 1.0: a random id for a feed entry.
      alert(id: 'b7c9', source: AlertSources.gdacs, endsIn: null),
    ]);
    manager.dispose();
    await Hive.close();
    await open();
    final kept = manager.alerts.single;
    expect(kept.id, 'usgs-us1');
    expect(kept.title, 'M5.0 earthquake');
    expect(mesh.router.backlog(), hasLength(1));
  });
}
