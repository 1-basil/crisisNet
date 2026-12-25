import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/env_config.dart';
import '../providers/app_provider.dart';
import '../services/location_service.dart';
import '../services/mesh_network_service.dart';
import '../services/permission_service.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'auth_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    const chevron = Icon(Icons.chevron_right);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Text('Settings', style: context.text.headlineLarge),

            const SectionTitle('Alerts'),
            RowGroup(
              children: [
                SwitchRow(
                  title: 'Sound an alarm',
                  detail: 'A notification when something is close to you',
                  value: app.notificationsEnabled,
                  onChanged: app.setNotificationsEnabled,
                ),
                _RadiusRow(
                  value: app.alertRadiusKm,
                  onChanged: app.setAlertRadiusKm,
                ),
                InfoRow(
                  title: 'Your location',
                  detail: _locationText(app),
                  trailing: app.locationAccess == LocationAccess.granted
                      ? null
                      : TextButton(
                          onPressed: () async {
                            final access = await app.allowLocation();
                            if (access == Access.blocked) {
                              await app.openSystemSettings();
                            }
                          },
                          child: const Text('Allow'),
                        ),
                ),
              ],
            ),

            const SectionTitle('Mesh'),
            RowGroup(
              children: [
                SwitchRow(
                  title: 'Share with nearby phones',
                  detail: 'Both phones need CrisisNet open. No pairing needed',
                  value: app.meshEnabled,
                  onChanged: app.setMeshEnabled,
                ),
                if (app.meshEnabled)
                  InfoRow(
                    title: 'Status',
                    detail: switch (app.meshStatus) {
                      MeshStatus.connected =>
                        'Connected to ${plural(app.meshPeerCount, 'phone')}',
                      MeshStatus.searching => 'Searching',
                      MeshStatus.blocked => app.meshProblem,
                      MeshStatus.off => 'Off',
                    },
                    trailing: app.meshStatus == MeshStatus.blocked
                        ? TextButton(
                            onPressed: app.retryMesh,
                            child: const Text('Try again'),
                          )
                        : null,
                  ),
              ],
            ),

            const SectionTitle('Account'),
            RowGroup(children: [_account(context, app)]),

            const SectionTitle('Try it out'),
            RowGroup(
              children: [
                InfoRow(
                  title: 'Sound a test alert',
                  detail: 'Plays the siren on this phone only',
                  trailing: chevron,
                  onTap: () async {
                    await app.soundTestAlert();
                    if (!context.mounted) return;
                    showMessage(
                      context,
                      app.notificationsEnabled
                          ? 'Test alert sent to this phone'
                          : 'Added to Alerts. Turn on the alarm to hear it',
                    );
                  },
                ),
                InfoRow(
                  title: 'Send a mesh test',
                  detail: app.meshPeerCount == 0
                      ? 'Connect to another phone first'
                      : 'A harmless message to '
                            '${plural(app.meshPeerCount, 'phone')}',
                  trailing: app.meshPeerCount == 0 ? null : chevron,
                  onTap: app.meshPeerCount == 0
                      ? null
                      : () async {
                          final reached = await app.sendMeshTest();
                          if (!context.mounted) return;
                          showMessage(
                            context,
                            reached == 0
                                ? 'No phone could be reached'
                                : 'Sent to ${plural(reached, 'phone')}',
                          );
                        },
                ),
                InfoRow(
                  title: 'Remove all alerts',
                  detail: 'They come back only if they get worse',
                  trailing: chevron,
                  onTap: () => _confirmRemoveAll(context, app),
                ),
              ],
            ),

            const SectionTitle('About'),
            RowGroup(
              children: [
                const InfoRow(
                  title: 'CrisisNet',
                  detail: 'Version ${EnvConfig.appVersion}',
                ),
                InfoRow(
                  title: 'Source code',
                  detail: 'github.com/1-basil/crisisNet',
                  trailing: chevron,
                  onTap: () => launchUrl(
                    Uri.parse(EnvConfig.repositoryUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                InfoRow(
                  title: 'Licences',
                  trailing: chevron,
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'CrisisNet',
                    applicationVersion: EnvConfig.appVersion,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _locationText(AppProvider app) {
    final known = app.hasLocation
        ? app.placeName ?? formatCoordinates(app.latitude!, app.longitude!)
        : null;
    return switch (app.locationAccess) {
      LocationAccess.granted => known ?? 'Finding your position',
      LocationAccess.serviceOff => 'Location is switched off on this phone',
      _ =>
        known == null
            ? 'Not allowed, so nearby alerts cannot be picked out'
            : '$known, not updating',
    };
  }

  Widget _account(BuildContext context, AppProvider app) {
    final user = app.user;
    if (user != null) {
      return InfoRow(
        title: user.displayName ?? user.email,
        detail: user.isAuthority
            ? 'Authority account. You can publish alerts'
            : user.email,
        trailing: TextButton(
          onPressed: app.signOut,
          child: const Text('Sign out'),
        ),
      );
    }
    if (!app.accountsAvailable) {
      return const InfoRow(
        title: 'No account needed',
        detail:
            'Accounts are for authorities who publish alerts. This build has '
            'no server to sign in to',
      );
    }
    return InfoRow(
      title: 'Not signed in',
      detail: 'Only authorities who publish alerts need an account',
      trailing: TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
        ),
        child: const Text('Sign in'),
      ),
    );
  }

  Future<void> _confirmRemoveAll(BuildContext context, AppProvider app) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove all alerts?'),
        content: const Text(
          'This clears the list on this phone, including alerts that are '
          'still active near you.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep them'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await app.dismissAll();
    if (context.mounted) showMessage(context, 'All alerts removed');
  }
}

/// Slides through sensible steps instead of single kilometres.
class _RadiusRow extends StatefulWidget {
  final double value;
  final ValueChanged<double> onChanged;
  const _RadiusRow({required this.value, required this.onChanged});

  @override
  State<_RadiusRow> createState() => _RadiusRowState();
}

class _RadiusRowState extends State<_RadiusRow> {
  static const _steps = [25.0, 50.0, 100.0, 150.0, 200.0, 300.0, 500.0, 1000.0];

  /// Only while dragging, so the list is not rebuilt for every pixel.
  int? _dragging;

  int get _saved {
    var best = 0;
    for (var i = 1; i < _steps.length; i++) {
      final closer =
          (_steps[i] - widget.value).abs() <
          (_steps[best] - widget.value).abs();
      if (closer) best = i;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final index = _dragging ?? _saved;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Alert me within', style: context.text.titleMedium),
              ),
              Text(formatKm(_steps[index]), style: context.text.titleMedium),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            ),
            child: Slider(
              padding: const EdgeInsets.symmetric(vertical: 16),
              value: index.toDouble(),
              max: _steps.length - 1,
              divisions: _steps.length - 1,
              semanticFormatterCallback: (v) => formatKm(_steps[v.round()]),
              onChanged: (v) =>
                  setState(() => _dragging = min(v.round(), _steps.length - 1)),
              onChangeEnd: (v) {
                widget.onChanged(_steps[v.round()]);
                setState(() => _dragging = null);
              },
            ),
          ),
        ],
      ),
    );
  }
}
