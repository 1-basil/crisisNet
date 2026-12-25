import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/permission_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Shown once. Explains each permission before the system asks for it.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  Access? _location, _notifications, _nearby;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final app = context.read<AppProvider>();
    final results = await Future.wait([
      app.locationPermission(),
      app.notificationPermission(),
      app.nearbyPermission(),
    ]);
    if (!mounted) return;
    setState(() {
      _location = results[0];
      _notifications = results[1];
      _nearby = results[2];
    });
  }

  Future<void> _ask(
    Future<Access> Function() request,
    Access? current,
    ValueSetter<Access> store,
  ) async {
    if (current == Access.blocked) {
      await context.read<AppProvider>().openSystemSettings();
      return;
    }
    final result = await request();
    if (mounted) setState(() => store(result));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppProvider>();
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 48, 20, 24),
                children: [
                  Text(
                    'Know what is happening around you, even when the '
                    'network is down',
                    style: context.text.displaySmall,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'CrisisNet reads public hazard feeds and passes alerts '
                    'from phone to phone. It needs three things to do that. '
                    'You can change them later.',
                    style: context.text.bodyLarge!.copyWith(
                      color: context.colors.secondary,
                    ),
                  ),
                  const SizedBox(height: 32),
                  RowGroup(
                    children: [
                      _PermissionRow(
                        title: 'Location',
                        why:
                            'To tell a flood next door from one across the '
                            'world. Your exact position stays on this phone.',
                        access: _location,
                        onAllow: () => _ask(
                          app.allowLocation,
                          _location,
                          (a) => _location = a,
                        ),
                      ),
                      _PermissionRow(
                        title: 'Notifications',
                        why: 'To sound an alarm when something is close.',
                        access: _notifications,
                        onAllow: () => _ask(
                          app.allowNotifications,
                          _notifications,
                          (a) => _notifications = a,
                        ),
                      ),
                      _PermissionRow(
                        title: 'Nearby devices',
                        why:
                            'To exchange alerts with other CrisisNet phones '
                            'over Bluetooth and Wi-Fi, without internet.',
                        access: _nearby,
                        onAllow: () =>
                            _ask(app.allowNearby, _nearby, (a) => _nearby = a),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: app.finishSetup,
                  child: const Text('Show alerts'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final String title, why;
  final Access? access;
  final VoidCallback onAllow;

  const _PermissionRow({
    required this.title,
    required this.why,
    required this.access,
    required this.onAllow,
  });

  @override
  Widget build(BuildContext context) => InfoRow(
    title: title,
    detail: why,
    trailing: SizedBox(
      width: 88,
      child: Align(
        alignment: Alignment.centerRight,
        child: access == Access.granted
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Allowed',
                  style: context.text.titleSmall!.copyWith(
                    color: context.colors.positive,
                  ),
                ),
              )
            : TextButton(
                onPressed: access == null ? null : onAllow,
                child: Text(access == Access.blocked ? 'Settings' : 'Allow'),
              ),
      ),
    ),
  );
}
