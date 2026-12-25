import 'dart:io';

import 'package:crisisnet/config/env_config.dart';
import 'package:crisisnet/main.dart';
import 'package:crisisnet/models/user_model.dart';
import 'package:crisisnet/providers/app_provider.dart';
import 'package:crisisnet/screens/alert_detail_screen.dart';
import 'package:crisisnet/screens/auth_screen.dart';
import 'package:crisisnet/screens/create_alert_screen.dart';
import 'package:crisisnet/screens/map_screen.dart';
import 'package:crisisnet/services/mesh_network_service.dart';
import 'package:crisisnet/theme/app_theme.dart';
import 'package:crisisnet/widgets/alert_row.dart';
import 'package:crisisnet/widgets/base_map.dart';
import 'package:crisisnet/widgets/range_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'fake_app.dart';

const official = AppUser(
  id: 'u',
  email: 'control@dk.gov.in',
  displayName: 'District control room',
  role: 'authority',
);

void main() {
  setUpAll(() async {
    await loadFonts();
    await BaseMapData.load();
  });

  void phone(WidgetTester tester, {Size size = const Size(360, 720)}) {
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  Future<void> openApp(WidgetTester tester, FakeApp app) async {
    await tester.pumpWidget(CrisisNetApp(provider: app));
    await tester.pumpAndSettle();
  }

  Future<void> openScreen(
    WidgetTester tester,
    FakeApp app,
    Widget screen,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Material(child: screen),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Overflow errors fail these on their own, so each screen is simply laid
  // out where it is most likely to break: small phone, large text.
  group('fits', () {
    for (final (name, size, scale) in const [
      ('a normal phone', Size(390, 844), 1.0),
      ('a small phone with large text', Size(320, 568), 1.6),
    ]) {
      for (final (screen, app) in [
        ('main tabs', FakeApp(alerts: sampleAlerts())),
        (
          'main tabs with nothing working',
          FakeApp(
            located: false,
            online: false,
            checked: false,
            mesh: MeshStatus.blocked,
          ),
        ),
        ('setup', FakeApp(setup: false)),
      ]) {
        testWidgets('$screen on $name', (tester) async {
          phone(tester, size: size);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await openApp(tester, app);
          for (final tab in ['Sources', 'Settings']) {
            if (find.text(tab).evaluate().isEmpty) continue;
            await tester.tap(find.text(tab).last);
            await tester.pumpAndSettle();
            await tester.drag(
              find.byType(Scrollable).hitTestable().last,
              const Offset(0, -2000),
            );
            await tester.pumpAndSettle();
          }
        });
      }
      testWidgets('detail, map and forms on $name', (tester) async {
        phone(tester, size: size);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final app = FakeApp(alerts: sampleAlerts(), account: official);
        for (final screen in [
          for (final a in app.alerts.take(3)) AlertDetailScreen(alert: a),
          const Scaffold(body: MapScreen()),
          const CreateAlertScreen(),
          const AuthScreen(),
        ]) {
          await openScreen(
            tester,
            app,
            KeyedSubtree(key: UniqueKey(), child: screen),
          );
        }
      });
    }
  });

  testWidgets('lists nearby alerts worst first, and the world on request', (
    tester,
  ) async {
    phone(tester, size: const Size(390, 2400));
    await openApp(tester, FakeApp(alerts: sampleAlerts()));
    Iterable<String> titles() => tester
        .widgetList<AlertRow>(find.byType(AlertRow))
        .map((r) => r.alert.id);
    expect(titles(), ['a1', 'a2', 'a3']);

    await tester.tap(find.text('Worldwide'));
    await tester.pumpAndSettle();
    expect(titles(), hasLength(13));

    await tester.tap(find.text('Critical').first);
    await tester.pumpAndSettle();
    expect(titles(), ['a1', 'w0']);
  });

  testWidgets('opening an alert shows what to do and marks it read', (
    tester,
  ) async {
    phone(tester);
    final app = FakeApp(alerts: sampleAlerts());
    await openApp(tester, app);
    final row = find.byType(AlertRow).first;
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('What to do'), findsOneWidget);
    expect(find.text('Move to higher ground'), findsOneWidget);
    expect(app.alerts.first.isRead, isTrue);
  });

  testWidgets('alert text never scrolls under the status bar', (tester) async {
    phone(tester);
    tester.view.padding = const FakeViewPadding(top: 64);
    final app = FakeApp(alerts: sampleAlerts());
    await openScreen(tester, app, AlertDetailScreen(alert: app.alerts.first));
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(ListView)).dy, 32);
  });

  testWidgets('a relayed alert says it is not verified', (tester) async {
    phone(tester);
    final app = FakeApp(alerts: sampleAlerts());
    await openScreen(tester, app, AlertDetailScreen(alert: app.alerts[1]));
    expect(find.text('Not verified'), findsOneWidget);
  });

  testWidgets('swiping removes an alert and undo brings it back', (
    tester,
  ) async {
    phone(tester, size: const Size(390, 1200));
    final app = FakeApp(alerts: sampleAlerts().take(1).toList());
    await openApp(tester, app);
    await tester.drag(find.byType(AlertRow), const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(app.alerts, isEmpty);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertRow), findsOneWidget);
  });

  testWidgets('never claims it is safe before any feed was read', (
    tester,
  ) async {
    phone(tester, size: const Size(390, 1200));
    await openApp(tester, FakeApp(checked: false, online: false));
    expect(find.text('No data yet'), findsOneWidget);
    expect(find.textContaining('Nothing reported'), findsNothing);
  });

  testWidgets('tapping a dot on the range chart picks that alert', (
    tester,
  ) async {
    phone(tester);
    final app = FakeApp(alerts: sampleAlerts());
    String? tapped;
    await openScreen(
      tester,
      app,
      Center(
        child: SizedBox.square(
          dimension: 300,
          child: RangeChart(
            latitude: app.latitude!,
            longitude: app.longitude!,
            watchRadiusKm: 100,
            alerts: app.alerts,
            onTap: (a) => tapped = a.id,
          ),
        ),
      ),
    );
    // Hokkaido, to the north-east.
    final target = app.alerts.firstWhere((a) => a.id == 'w0');
    final r =
        RangeChart.scale(target.distanceFrom(app.latitude!, app.longitude!)) *
        138;
    final bearing = target.bearingFrom(app.latitude!, app.longitude!);
    final centre = tester.getCenter(find.byType(RangeChart));
    await tester.tapAt(
      centre + Offset.fromDirection((bearing - 90) / 57.29578, r),
    );
    expect(tapped, 'w0');
  });

  testWidgets('publishing asks first, then sends what was typed', (
    tester,
  ) async {
    phone(tester, size: const Size(390, 1800));
    final app = FakeApp(account: official);
    await openScreen(tester, app, const CreateAlertScreen());

    await tester.tap(find.text('Review and publish'));
    await tester.pumpAndSettle();
    expect(find.text('This cannot be empty'), findsNWidgets(2));

    await tester.enterText(find.byType(TextFormField).at(0), 'Dam release');
    await tester.enterText(find.byType(TextFormField).at(1), 'Gates open');
    await tester.tap(find.text('Review and publish'));
    await tester.pumpAndSettle();
    expect(app.published, isEmpty);

    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();
    expect(app.published.single.title, 'Dam release');
    expect(app.published.single.expiresAt, isNotNull);
  });

  testWidgets('only authorities can start a new alert', (tester) async {
    phone(tester);
    await openApp(tester, FakeApp());
    expect(find.text('New alert'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await openApp(tester, FakeApp(account: official));
    expect(find.text('New alert'), findsOneWidget);
  });

  test('the version shown in the app matches pubspec.yaml', () {
    final version = RegExp(
      r'^version: ([\d.]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())![1];
    expect(EnvConfig.appVersion, version);
  });
}
