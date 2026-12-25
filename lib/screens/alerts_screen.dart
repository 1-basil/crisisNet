import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/alert_model.dart';
import '../providers/app_provider.dart';
import '../services/location_service.dart';
import '../services/mesh_network_service.dart';
import '../services/permission_service.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/geo.dart';
import '../widgets/alert_row.dart';
import '../widgets/common.dart';
import '../widgets/range_chart.dart';
import 'alert_detail_screen.dart';
import 'create_alert_screen.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final alerts = app.visibleAlerts;
    final hasUnread = alerts.any((a) => !a.isRead);

    return Scaffold(
      floatingActionButton: app.isAuthority
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const CreateAlertScreen(),
                ),
              ),
              backgroundColor: context.colors.ink,
              foregroundColor: context.colors.background,
              elevation: 0,
              highlightElevation: 0,
              icon: const Icon(Icons.add),
              label: const Text('New alert'),
            )
          : null,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: app.refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverList.list(
                  children: [
                    _Header(app: app),
                    const SizedBox(height: 16),
                    _Situation(app: app),
                    const SizedBox(height: 24),
                    _Filters(app: app, canMarkRead: hasUnread),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
              if (alerts.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 96),
                  sliver: SliverToBoxAdapter(child: _Empty(app: app)),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.only(bottom: app.isAuthority ? 96 : 24),
                  sliver: SliverList.separated(
                    itemCount: alerts.length,
                    separatorBuilder: (_, _) =>
                        const Divider(indent: 68, endIndent: 16),
                    itemBuilder: (context, i) => AlertRow(
                      alert: alerts[i],
                      latitude: app.latitude,
                      longitude: app.longitude,
                      onTap: () => _open(context, alerts[i]),
                      onDismissed: () => _dismiss(context, app, alerts[i]),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static void _open(BuildContext context, DisasterAlert alert) =>
      Navigator.push(context, AlertDetailScreen.route(alert));

  static void _dismiss(
    BuildContext context,
    AppProvider app,
    DisasterAlert alert,
  ) {
    app.dismiss(alert);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Alert removed'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => app.restore(alert),
          ),
        ),
      );
  }
}

/// Where you are, how fresh the data is, and whether the mesh is up.
class _Header extends StatelessWidget {
  final AppProvider app;
  const _Header({required this.app});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final checked = app.lastChecked;
    final feed = !app.isOnline
        ? 'Offline, showing saved alerts'
        : checked == null
        ? (app.isRefreshing ? 'Checking feeds' : 'Feeds not reached yet')
        : 'Checked ${timeAgo(checked)}';
    final mesh = switch (app.meshStatus) {
      MeshStatus.connected => plural(app.meshPeerCount, 'phone'),
      MeshStatus.searching => 'Searching',
      MeshStatus.blocked => 'Mesh off',
      MeshStatus.off => 'Mesh off',
    };

    return InkWell(
      onTap: () => _showConnections(context),
      borderRadius: BorderRadius.circular(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            app.placeName ??
                (app.hasLocation
                    ? formatCoordinates(app.latitude!, app.longitude!)
                    : 'CrisisNet'),
            style: context.text.headlineLarge,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  feed,
                  style: context.text.bodyMedium!.copyWith(
                    color: app.isOnline ? null : c.high,
                  ),
                ),
              ),
              Icon(
                Icons.hub_outlined,
                size: 16,
                color: app.meshPeerCount > 0 ? c.accent : c.muted,
              ),
              const SizedBox(width: 8),
              Text(
                mesh,
                style: context.text.bodyMedium!.copyWith(
                  color: app.meshPeerCount > 0 ? c.accent : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showConnections(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    builder: (_) => const _ConnectionsSheet(),
  );
}

class _ConnectionsSheet extends StatelessWidget {
  const _ConnectionsSheet();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'How alerts reach this phone',
              style: context.text.headlineSmall,
            ),
            const SizedBox(height: 16),
            RowGroup(
              children: [
                InfoRow(
                  title: 'Internet',
                  detail: app.isOnline
                      ? 'Connected. Feeds are read every 5 minutes while the '
                            'app is open'
                      : 'No connection. Saved alerts stay available',
                ),
                InfoRow(
                  title: 'Mesh',
                  detail: switch (app.meshStatus) {
                    MeshStatus.connected =>
                      'Exchanging alerts with '
                          '${plural(app.meshPeerCount, 'nearby phone')}',
                    MeshStatus.searching =>
                      'Looking for other phones with CrisisNet open',
                    MeshStatus.blocked => app.meshProblem,
                    MeshStatus.off => 'Switched off in Settings',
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
            const SizedBox(height: 16),
            Text(
              'Alerts from nearby phones are marked as unverified until an '
              'official source confirms them.',
              style: context.text.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// The range chart next to the two figures that matter most.
class _Situation extends StatelessWidget {
  final AppProvider app;
  const _Situation({required this.app});

  @override
  Widget build(BuildContext context) {
    if (!app.hasLocation) return _LocationPrompt(app: app);

    final text = context.text;
    final lat = app.latitude!, lng = app.longitude!;
    final plotted = app.allAlerts.where((a) => !a.isTest).toList();
    final near = plotted.where(app.isNearby).length;
    final nearest = plotted.isEmpty
        ? null
        : plotted.reduce(
            (a, b) =>
                b.distanceFrom(lat, lng) < a.distanceFrom(lat, lng) ? b : a,
          );
    final bearing = nearest?.bearingFrom(lat, lng);

    return Panel(
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$near', style: text.displayLarge),
                Text(
                  '${near == 1 ? 'alert reaches' : 'alerts reach'} within\n'
                  '${formatKm(app.alertRadiusKm)} of you',
                  style: text.bodyMedium,
                ),
                if (nearest != null) ...[
                  const SizedBox(height: 20),
                  Text('Nearest', style: text.bodySmall),
                  const SizedBox(height: 2),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      Text(
                        formatKm(nearest.distanceFrom(lat, lng)),
                        style: text.headlineSmall,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          BearingArrow(bearing!, size: 16),
                          const SizedBox(width: 4),
                          Text(compassPoint(bearing), style: text.titleMedium),
                        ],
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 8,
            child: RangeChart(
              latitude: lat,
              longitude: lng,
              watchRadiusKm: app.alertRadiusKm,
              alerts: plotted,
              onTap: (alert) => AlertsScreen._open(context, alert),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationPrompt extends StatelessWidget {
  final AppProvider app;
  const _LocationPrompt({required this.app});

  @override
  Widget build(BuildContext context) {
    final off = app.locationAccess == LocationAccess.serviceOff;
    final waiting = app.locationAccess == LocationAccess.granted;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            waiting ? 'Finding your position' : 'Location is off',
            style: context.text.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Until your position is known, only critical alerts make a sound, '
            'and the list below covers the whole world.',
            style: context.text.bodyMedium,
          ),
          if (off) ...[
            const SizedBox(height: 12),
            Text(
              'Turn on location in your phone’s quick settings.',
              style: context.text.titleSmall,
            ),
          ] else if (!waiting) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () async {
                final access = await app.allowLocation();
                if (access == Access.blocked) await app.openSystemSettings();
              },
              child: const Text('Use my location'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  final AppProvider app;
  final bool canMarkRead;
  const _Filters({required this.app, required this.canMarkRead});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (app.hasLocation) ...[
        SegmentedButton<AlertScope>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: AlertScope.nearby, label: Text('Near you')),
            ButtonSegment(
              value: AlertScope.worldwide,
              label: Text('Worldwide'),
            ),
          ],
          selected: {app.scope},
          onSelectionChanged: (s) => app.setScope(s.first),
        ),
        const SizedBox(height: 12),
      ],
      Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (filter, label) in const [
                    (AlertFilter.all, 'All'),
                    (AlertFilter.critical, 'Critical'),
                    (AlertFilter.high, 'High'),
                    (AlertFilter.unread, 'Unread'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: app.filter == filter,
                        onSelected: (_) => app.setFilter(filter),
                      ),
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Mark all as read',
            onPressed: canMarkRead ? app.markVisibleRead : null,
            icon: const Icon(Icons.done_all_outlined),
          ),
        ],
      ),
    ],
  );
}

class _Empty extends StatelessWidget {
  final AppProvider app;
  const _Empty({required this.app});

  @override
  Widget build(BuildContext context) {
    final checked = app.lastChecked;
    final filtered = app.filter != AlertFilter.all;
    final (title, detail) = filtered
        ? ('Nothing matches this filter', 'Choose All to see every alert.')
        : checked == null
        // Silence is not the same as safety, so do not claim it is.
        ? (
            app.isRefreshing ? 'Checking the feeds' : 'No data yet',
            'Connect to the internet once to load current alerts, or keep '
                'the app open near another phone that has them.',
          )
        : app.scope == AlertScope.nearby
        ? (
            'Nothing reported within ${formatKm(app.alertRadiusKm)}',
            'The feeds were read ${timeAgo(checked)}. Small or very recent '
                'events may not be listed yet, so follow local advice too.',
          )
        : ('No current alerts', 'The feeds were read ${timeAgo(checked)}.');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.headlineSmall),
        const SizedBox(height: 4),
        Text(detail, style: context.text.bodyMedium),
        const SizedBox(height: 16),
        if (filtered)
          OutlinedButton(
            onPressed: () => app.setFilter(AlertFilter.all),
            child: const Text('Show all'),
          )
        else
          OutlinedButton(
            onPressed: app.isRefreshing ? null : app.refresh,
            child: const Text('Check again'),
          ),
      ],
    );
  }
}
