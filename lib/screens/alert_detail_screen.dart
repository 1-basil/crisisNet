import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/alert_model.dart';
import '../providers/app_provider.dart';
import '../services/safety_guidance.dart';
import '../theme/alert_labels.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/geo.dart';
import '../widgets/common.dart';

class AlertDetailScreen extends StatefulWidget {
  final DisasterAlert alert;
  const AlertDetailScreen({super.key, required this.alert});

  static Route<void> route(DisasterAlert alert) =>
      MaterialPageRoute(builder: (_) => AlertDetailScreen(alert: alert));

  @override
  State<AlertDetailScreen> createState() => _AlertDetailScreenState();
}

class _AlertDetailScreenState extends State<AlertDetailScreen> {
  DisasterAlert get alert => widget.alert;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppProvider>().markRead(alert);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final text = context.text;
    final steps = alert.instructions == null
        ? guidanceFor(alert.alertType)
        : parseSteps(alert.instructions!);

    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Column(
        children: [
          // Stays put, so that nothing scrolls under the clock.
          AnnotatedRegion<SystemUiOverlayStyle>(
            value: dark
                ? SystemUiOverlayStyle.dark
                : SystemUiOverlayStyle.light,
            child: Container(
              height: MediaQuery.paddingOf(context).top,
              color: context.colors.severity(alert.severity),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _Banner(alert: alert, app: app),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (alert.isFromMesh) ...[
                        const SizedBox(height: 16),
                        _Unverified(alert: alert),
                      ],
                      if (!alert.isTest) ...[
                        const SectionTitle('What to do'),
                        for (final (i, step) in steps.indexed)
                          _Step(number: i + 1, text: step),
                      ],
                      const SectionTitle('What happened'),
                      Text(alert.description, style: text.bodyLarge),
                      if (!alert.isTest) ...[
                        const SizedBox(height: 24),
                        _Facts(alert: alert),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!alert.isTest) _Actions(alert: alert),
        ],
      ),
    );
  }
}

/// Severity, title and range on one flat block of the severity colour, so
/// the level reads before any word does.
class _Banner extends StatelessWidget {
  final DisasterAlert alert;
  final AppProvider app;
  const _Banner({required this.alert, required this.app});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = c.onSeverity;
    final located = app.hasLocation && !alert.isTest;
    final km = located
        ? alert.distanceFrom(app.latitude!, app.longitude!)
        : null;
    final bearing = located
        ? alert.bearingFrom(app.latitude!, app.longitude!)
        : null;

    return ColoredBox(
      color: c.severity(alert.severity),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: BackButton(color: on),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(alertIcon(alert.alertType), color: on, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          alert.isTest
                              ? 'Drill'
                              : '${severityLabel(alert.severity)}, '
                                    '${timeAgo(alert.timestamp)}',
                          style: context.text.titleMedium!.copyWith(color: on),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    alert.title,
                    style: context.text.displaySmall!.copyWith(color: on),
                  ),
                  if (km != null) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        BearingArrow(bearing!, size: 20, color: on),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            km <= alert.radiusKm
                                ? 'You are inside the affected area'
                                : '${formatKm(km)} ${compassPoint(bearing)} '
                                      'of you',
                            style: context.text.titleLarge!.copyWith(color: on),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Unverified extends StatelessWidget {
  final DisasterAlert alert;
  const _Unverified({required this.alert});

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Not verified', style: context.text.titleMedium),
        const SizedBox(height: 4),
        Text(
          'This came from a nearby phone, through '
          '${plural(alert.hopCount, 'hop')}. It says the source is '
          '${sourceName(alert.claimedSource)}, which this phone could not '
          'check. Look for other signs before you act on it.',
          style: context.text.bodyMedium,
        ),
      ],
    ),
  );
}

class _Step extends StatelessWidget {
  final int number;
  final String text;
  const _Step({required this.number, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 28,
          child: Text(
            '$number',
            style: context.text.bodyLarge!.copyWith(
              color: context.colors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(child: Text(text, style: context.text.bodyLarge)),
      ],
    ),
  );
}

class _Facts extends StatelessWidget {
  final DisasterAlert alert;
  const _Facts({required this.alert});

  @override
  Widget build(BuildContext context) {
    final magnitude = alert.metadata?['magnitude'];
    final depth = alert.metadata?['depthKm'];
    final facts = <(String, String)>[
      ('Type', typeLabel(alert.alertType)),
      if (magnitude is num) ('Magnitude', magnitude.toStringAsFixed(1)),
      if (depth is num) ('Depth', formatKm(depth.roundToDouble())),
      ('Started', formatDateTime(alert.timestamp)),
      ('Affected radius', 'about ${formatKm(alert.radiusKm)}'),
      ('Source', sourceName(alert.source)),
    ];
    return RowGroup(
      children: [
        for (final (label, value) in facts)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Text(label, style: context.text.bodyMedium),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: context.text.titleSmall!.copyWith(
                      fontSize: 15,
                      height: 22 / 15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        InfoRow(
          title: 'Open in maps',
          detail: formatCoordinates(alert.latitude, alert.longitude),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            final at = '${alert.latitude},${alert.longitude}';
            _launch(
              context,
              Uri.parse('geo:$at?q=$at(${Uri.encodeComponent(alert.title)})'),
              'No maps app found',
            );
          },
        ),
      ],
    );
  }
}

Future<void> _launch(BuildContext context, Uri uri, String failure) async {
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) showMessage(context, failure);
}

class _Actions extends StatelessWidget {
  final DisasterAlert alert;
  const _Actions({required this.alert});

  String get _message {
    final link = _reportUrl;
    return [
      '${severityLabel(alert.severity)} alert: ${alert.title}',
      '${formatDateTime(alert.timestamp)}, '
          '${sourceName(alert.source)}'
          '${alert.isFromMesh ? ' (not verified)' : ''}',
      if (link != null && !alert.isFromMesh) link.toString(),
    ].join('\n');
  }

  /// Only web links, since the value comes from outside the app.
  Uri? get _reportUrl {
    final uri = Uri.tryParse(alert.metadata?['url'] as String? ?? '');
    return uri != null && (uri.isScheme('https') || uri.isScheme('http'))
        ? uri
        : null;
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: Border(top: Divider.createBorderSide(context)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => _launch(
                  context,
                  Uri.parse('sms:?body=${Uri.encodeComponent(_message)}'),
                  'No messaging app found',
                ),
                child: const Text('Send as SMS'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Copy alert',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _message));
                showMessage(context, 'Alert copied');
              },
              icon: const Icon(Icons.copy_outlined),
            ),
            if (_reportUrl case final url?)
              IconButton(
                tooltip: 'Open the full report',
                onPressed: () =>
                    _launch(context, url, 'Could not open the report'),
                icon: const Icon(Icons.open_in_new_outlined),
              ),
          ],
        ),
      ),
    ),
  );
}
