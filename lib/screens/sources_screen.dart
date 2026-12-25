import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/alert_model.dart';
import '../providers/app_provider.dart';
import '../services/mesh_network_service.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// Where alerts come from and whether each source is working right now.
class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Text('Sources', style: context.text.headlineLarge),
            const SizedBox(height: 4),
            Text(
              'Switching a source off also hides its alerts',
              style: context.text.bodyMedium,
            ),
            const SectionTitle('Public feeds'),
            RowGroup(
              children: [
                _feed(
                  context,
                  app,
                  AlertSources.usgs,
                  'USGS',
                  'Earthquakes of magnitude 4.5 and up, worldwide',
                ),
                _feed(
                  context,
                  app,
                  AlertSources.gdacs,
                  'GDACS',
                  'Cyclones, floods, fires, volcanoes and droughts, rated by '
                      'the UN and European Commission',
                ),
                if (app.hasWeatherKey)
                  _feed(
                    context,
                    app,
                    AlertSources.openWeather,
                    'OpenWeather',
                    'National weather warnings for your area',
                  )
                else
                  const SwitchRow(
                    title: 'OpenWeather',
                    detail:
                        'National weather warnings. This build has no '
                        'OpenWeather key',
                    value: false,
                  ),
              ],
            ),
            const SectionTitle('People'),
            RowGroup(
              children: [
                InfoRow(
                  title: 'Authorities',
                  detail: app.accountsAvailable
                      ? 'Alerts published by verified accounts. Always on'
                      : 'Needs a CrisisNet server, which this build does not '
                            'have',
                ),
                SwitchRow(
                  title: 'Nearby phones',
                  detail: switch (app.meshStatus) {
                    MeshStatus.connected =>
                      'Connected to ${plural(app.meshPeerCount, 'phone')}',
                    MeshStatus.searching =>
                      'Looking for phones with CrisisNet open',
                    MeshStatus.blocked => app.meshProblem,
                    MeshStatus.off => 'Off',
                  },
                  detailColor: app.meshStatus == MeshStatus.blocked
                      ? context.colors.high
                      : null,
                  value: app.meshEnabled,
                  onChanged: app.setMeshEnabled,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _feed(
    BuildContext context,
    AppProvider app,
    String source,
    String title,
    String what,
  ) {
    final enabled = app.isSourceEnabled(source);
    final status = app.feedStatus(source);
    final last = status.lastSuccess;
    final state = !enabled
        ? null
        : status.failed
        ? last == null
              ? 'Could not be reached'
              : 'Could not be reached, last read ${timeAgo(last)}'
        : last == null
        ? null
        : '${plural(status.count, 'event')}, read ${timeAgo(last)}';
    return SwitchRow(
      title: title,
      detail: [what, ?state].join('\n'),
      detailColor: enabled && status.failed ? context.colors.high : null,
      value: enabled,
      onChanged: (on) => app.setSourceEnabled(source, on),
    );
  }
}
