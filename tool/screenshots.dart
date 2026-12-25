// Renders the screenshots in docs/. Run from the repository root:
//   flutter test tool/screenshots.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crisisnet/main.dart';
import 'package:crisisnet/providers/app_provider.dart';
import 'package:crisisnet/screens/alert_detail_screen.dart';
import 'package:crisisnet/screens/create_alert_screen.dart';
import 'package:crisisnet/theme/app_theme.dart';
import 'package:crisisnet/widgets/base_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../test/fake_app.dart';

void main() {
  setUpAll(() async {
    await loadFonts();
    await BaseMapData.load();
  });

  final app = FakeApp(alerts: sampleAlerts());
  Widget page(Widget child) => ChangeNotifierProvider<AppProvider>.value(
    value: app,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: child,
    ),
  );
  Widget home() => CrisisNetApp(provider: app);
  Widget quiet() =>
      CrisisNetApp(provider: FakeApp(alerts: sampleAlerts().sublist(3)));
  Widget noLocation() => CrisisNetApp(
    provider: FakeApp(alerts: sampleAlerts(), located: false, online: false),
  );

  final shots = <(String, Widget Function(), String?, Brightness)>[
    ('alerts', home, null, Brightness.light),
    ('alerts-dark', home, null, Brightness.dark),
    ('quiet', quiet, null, Brightness.light),
    ('offline', noLocation, null, Brightness.light),
    (
      'detail',
      () => page(AlertDetailScreen(alert: app.alerts.first)),
      null,
      Brightness.light,
    ),
    (
      'detail-mesh-dark',
      () => page(AlertDetailScreen(alert: app.alerts[1])),
      null,
      Brightness.dark,
    ),
    ('sources', home, 'Sources', Brightness.light),
    ('settings', home, 'Settings', Brightness.light),
    (
      'setup',
      () => CrisisNetApp(provider: FakeApp(setup: false)),
      null,
      Brightness.light,
    ),
    ('create', () => page(const CreateAlertScreen()), null, Brightness.light),
    ('map', home, 'Map', Brightness.light),
    ('map-dark', home, 'Map', Brightness.dark),
    ('map-world', noLocation, 'Map', Brightness.light),
  ];

  for (final (name, build, tab, brightness) in shots) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = const Size(780, 1688)
        ..devicePixelRatio = 2
        ..padding = const FakeViewPadding(top: 64, bottom: 32);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: build()));
      await tester.pumpAndSettle();
      if (tab != null) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
      }
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('docs/screenshots/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
    });
  }
}
