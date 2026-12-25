import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'providers/app_provider.dart';
import 'screens/alert_detail_screen.dart';
import 'screens/home_screen.dart';
import 'screens/setup_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Barlow',
    ], await rootBundle.loadString('assets/fonts/Barlow-OFL.txt'));
  });
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  final provider = AppProvider();
  unawaited(provider.initialize());
  runApp(CrisisNetApp(provider: provider));
}

class CrisisNetApp extends StatefulWidget {
  final AppProvider provider;
  const CrisisNetApp({super.key, required this.provider});

  @override
  State<CrisisNetApp> createState() => _CrisisNetAppState();
}

class _CrisisNetAppState extends State<CrisisNetApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late final StreamSubscription<Object?> _openRequests;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _openRequests = widget.provider.openRequests.listen((alert) {
      _navigator.currentState?.push(AlertDetailScreen.route(alert));
    });
    _lifecycle = AppLifecycleListener(onResume: widget.provider.onResume);
  }

  @override
  void dispose() {
    _openRequests.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: widget.provider,
    child: MaterialApp(
      title: 'CrisisNet',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigator,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: context.colors.surface,
            systemNavigationBarIconBrightness: dark
                ? Brightness.light
                : Brightness.dark,
          ),
          child: child!,
        );
      },
      home: const _Start(),
    ),
  );
}

class _Start extends StatelessWidget {
  const _Start();

  @override
  Widget build(BuildContext context) {
    final ready = context.select<AppProvider, bool>((p) => p.isReady);
    // Reading saved alerts takes a few frames. The launch screen has the
    // same background, so an empty page here is not noticeable.
    if (!ready) return const Scaffold();
    final setupDone = context.select<AppProvider, bool>((p) => p.setupDone);
    return setupDone ? const HomeScreen() : const SetupScreen();
  }
}
