import 'dart:convert';

import 'package:crisisnet/models/alert_model.dart';
import 'package:crisisnet/models/user_model.dart';
import 'package:crisisnet/providers/app_provider.dart';
import 'package:crisisnet/services/disaster_source_service.dart';
import 'package:crisisnet/services/location_service.dart';
import 'package:crisisnet/services/mesh_network_service.dart';
import 'package:crisisnet/services/permission_service.dart';
import 'package:flutter/services.dart';

import 'helpers.dart';

/// The provider with fixed state and no plugins behind it.
class FakeApp extends AppProvider {
  FakeApp({
    this.alerts = const [],
    this.located = true,
    this.online = true,
    this.checked = true,
    this.peers = 2,
    this.mesh = MeshStatus.connected,
    this.ready = true,
    this.setup = true,
    this.account,
    this.server = false,
  });

  List<DisasterAlert> alerts;
  final bool located, online, checked, ready, setup, server;
  final int peers;
  final MeshStatus mesh;
  final AppUser? account;
  final published = <DisasterAlert>[];
  double radius = 100;

  @override
  bool get isReady => ready;
  @override
  bool get setupDone => setup;
  @override
  bool get isOnline => online;
  @override
  double? get latitude => located ? homeLat : null;
  @override
  double? get longitude => located ? homeLng : null;
  @override
  String? get placeName => located ? 'Mangaluru, Karnataka' : null;
  @override
  LocationAccess get locationAccess =>
      located ? LocationAccess.granted : LocationAccess.denied;
  @override
  MeshStatus get meshStatus => mesh;
  @override
  int get meshPeerCount => mesh == MeshStatus.connected ? peers : 0;
  @override
  String? get meshProblem =>
      mesh == MeshStatus.blocked ? 'Turn on Bluetooth and try again' : null;
  @override
  bool get meshEnabled => mesh != MeshStatus.off;
  @override
  bool get notificationsEnabled => true;
  @override
  double get alertRadiusKm => radius;
  @override
  AppUser? get user => account;
  @override
  bool get isAuthority => account?.isAuthority ?? false;
  @override
  bool get accountsAvailable => server;
  @override
  DateTime? get lastChecked =>
      checked ? DateTime.now().subtract(const Duration(minutes: 2)) : null;
  @override
  FeedStatus feedStatus(String source) => !checked
      ? const FeedStatus(failed: true)
      : FeedStatus(
          lastSuccess: lastChecked,
          count: alerts.where((a) => a.source == source).length,
        );
  @override
  List<DisasterAlert> get allAlerts => alerts;

  @override
  Future<void> initialize() async {}
  @override
  Future<void> onResume() async {}
  @override
  Future<void> refresh() async {}
  @override
  Future<void> markRead(DisasterAlert alert) async {
    alerts = [
      for (final a in alerts) a.id == alert.id ? a.copyWith(isRead: true) : a,
    ];
    notifyListeners();
  }

  @override
  Future<void> markVisibleRead() async {
    alerts = [for (final a in alerts) a.copyWith(isRead: true)];
    notifyListeners();
  }

  @override
  Future<void> dismiss(DisasterAlert alert) async {
    alerts = alerts.where((a) => a.id != alert.id).toList();
    notifyListeners();
  }

  @override
  Future<void> restore(DisasterAlert alert) async {
    alerts = [...alerts, alert];
    notifyListeners();
  }

  @override
  Future<void> dismissAll() async {
    alerts = [];
    notifyListeners();
  }

  @override
  Future<void> publish(DisasterAlert alert) async => published.add(alert);
  @override
  Future<void> setAlertRadiusKm(double km) async {
    radius = km;
    notifyListeners();
  }

  @override
  Future<Access> locationPermission() async => Access.granted;
  @override
  Future<Access> notificationPermission() async => Access.denied;
  @override
  Future<Access> nearbyPermission() async => Access.blocked;
}

/// Tests draw text as boxes unless the bundled fonts are loaded first.
Future<void> loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest) {
    final loader = FontLoader(family['family'] as String);
    for (final font in family['fonts'] as List) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// A plausible monsoon day near the coast, plus the rest of the world.
List<DisasterAlert> sampleAlerts() => [
  alert(
    id: 'a1',
    title: 'Netravati river over its banks at Bantwal',
    description:
        'The river passed the danger mark at 05:40 and is still rising. '
        'Water is entering low streets near the old bridge.',
    severity: 'critical',
    lat: 12.89,
    lng: 75.03,
  ),
  alert(
    id: 'a2',
    title: 'Landslide blocks NH 75 at Shiradi Ghat',
    description: 'Both lanes are closed. Smaller slides are still falling.',
    severity: 'high',
    type: 'landslide',
    source: AlertSources.mesh,
    metadata: {'origin': 'manual'},
    hops: 2,
    lat: 12.83,
    lng: 75.73,
    radiusKm: 5,
    age: const Duration(minutes: 48),
  ),
  alert(
    id: 'a3',
    title: 'M4.6 earthquake, 60 km W of Bhatkal, India',
    severity: 'medium',
    type: 'earthquake',
    source: AlertSources.usgs,
    lat: 13.75,
    lng: 74.2,
    radiusKm: 30,
    age: const Duration(hours: 3),
    read: true,
    metadata: {
      'magnitude': 4.6,
      'depthKm': 10.0,
      'url': 'https://earthquake.usgs.gov/',
    },
  ),
  for (final (i, (title, type, severity, lat, lng, hours)) in const [
    (
      'M7.1 earthquake, East of Hokkaido, Japan',
      'earthquake',
      'critical',
      43.0,
      149.0,
      20,
    ),
    (
      'Tropical cyclone ZITA-26, French Polynesia',
      'cyclone',
      'low',
      -14.9,
      -148.9,
      30,
    ),
    (
      'M5.8 earthquake, 34 km ESE of Erciş, Turkey',
      'earthquake',
      'high',
      38.9,
      43.7,
      40,
    ),
    ('Flood, Democratic Republic of Congo', 'flood', 'low', -4.3, 15.3, 50),
    ('Forest fire, South Sudan', 'fire', 'low', 7.4, 26.1, 52),
    ('Forest fire, Australia', 'fire', 'low', -25.0, 133.0, 54),
    ('Forest fire, Argentina', 'fire', 'low', -34.0, -64.0, 55),
    ('Drought, Algeria', 'drought', 'low', 28.0, 2.0, 60),
    (
      'M5.2 earthquake, Kokopo, Papua New Guinea',
      'earthquake',
      'medium',
      -5.5,
      152.2,
      9,
    ),
    ('Volcanic activity Dukono, Indonesia', 'volcano', 'high', 1.7, 127.9, 14),
  ].indexed)
    alert(
      id: 'w$i',
      title: title,
      type: type,
      severity: severity,
      source: type == 'earthquake' ? AlertSources.usgs : AlertSources.gdacs,
      lat: lat,
      lng: lng,
      radiusKm: 60,
      age: Duration(hours: hours),
    ),
];
