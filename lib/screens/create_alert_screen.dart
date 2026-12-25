import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/alert_model.dart';
import '../providers/app_provider.dart';
import '../theme/alert_labels.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// For authorities. What is entered here goes to every phone in range.
class CreateAlertScreen extends StatefulWidget {
  const CreateAlertScreen({super.key});

  @override
  State<CreateAlertScreen> createState() => _CreateAlertScreenState();
}

class _CreateAlertScreenState extends State<CreateAlertScreen> {
  static const _durations = [
    (Duration(hours: 6), '6 hours'),
    (Duration(days: 1), '1 day'),
    (Duration(days: 3), '3 days'),
    (Duration(days: 7), '7 days'),
    (Duration(days: 30), '30 days'),
  ];

  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _instructions = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  String _severity = 'high';
  String _type = 'flood';
  double _radiusKm = 10;
  Duration _duration = const Duration(days: 1);
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _useMyPosition();
  }

  @override
  void dispose() {
    for (final c in [_title, _description, _instructions, _lat, _lng]) {
      c.dispose();
    }
    super.dispose();
  }

  void _useMyPosition() {
    final app = context.read<AppProvider>();
    if (!app.hasLocation) return;
    _lat.text = app.latitude!.toStringAsFixed(5);
    _lng.text = app.longitude!.toStringAsFixed(5);
  }

  String? Function(String?) _coordinate(double limit) => (value) {
    final number = double.tryParse(value!.trim());
    return number == null || number.abs() > limit
        ? 'Between -${limit.round()} and ${limit.round()}'
        : null;
  };

  static String? _required(String? value) =>
      value!.trim().isEmpty ? 'This cannot be empty' : null;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final app = context.read<AppProvider>();
    final instructions = _instructions.text.trim();
    final now = DateTime.now();
    final alert = DisasterAlert(
      title: _title.text.trim(),
      description: _description.text.trim(),
      severity: _severity,
      alertType: _type,
      source: AlertSources.manual,
      latitude: double.parse(_lat.text.trim()),
      longitude: double.parse(_lng.text.trim()),
      radiusKm: _radiusKm,
      timestamp: now,
      expiresAt: now.add(_duration),
      instructions: instructions.isEmpty ? null : instructions,
    );

    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Publish this alert?'),
        content: Text(
          '${severityLabel(_severity)}: ${alert.title}\n\n'
          'It goes to people within ${formatKm(_radiusKm)} of the position '
          'you entered, and to phones around them. It cannot be recalled '
          'from phones that are offline.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Publish'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await app.publish(alert);
      if (!mounted) return;
      showMessage(context, 'Alert published');
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      showMessage(
        context,
        'Not published. Check your connection and that your account is an '
        'approved authority',
      );
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    const gap = SizedBox(height: 16);
    return Scaffold(
      appBar: AppBar(title: const Text('New alert')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text('How serious is it?', style: text.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final level in alertSeverities.reversed)
                  ChoiceChip(
                    avatar: Icon(
                      Icons.circle,
                      size: 12,
                      color: context.colors.severity(level),
                    ),
                    label: Text(severityLabel(level)),
                    selected: _severity == level,
                    onSelected: (_) => setState(() => _severity = level),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Hazard'),
              style: text.bodyLarge,
              items: [
                for (final type in alertTypes)
                  DropdownMenuItem(value: type, child: Text(typeLabel(type))),
              ],
              onChanged: (v) => setState(() => _type = v!),
            ),
            gap,
            TextFormField(
              controller: _title,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Title',
                helperText:
                    'What and where, like Netravati river over its '
                    'banks at Bantwal',
                helperMaxLines: 2,
              ),
              textCapitalization: TextCapitalization.sentences,
              validator: _required,
            ),
            gap,
            TextFormField(
              controller: _description,
              decoration: const InputDecoration(
                labelText: 'What happened',
                alignLabelWithHint: true,
              ),
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              validator: _required,
            ),
            gap,
            TextFormField(
              controller: _instructions,
              decoration: const InputDecoration(
                labelText: 'What people should do',
                helperText:
                    'One step per line. Leave empty for the standard '
                    'advice for this hazard',
                helperMaxLines: 2,
                alignLabelWithHint: true,
              ),
              minLines: 3,
              maxLines: 8,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SectionTitle('Area'),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (controller, label, limit) in [
                  (_lat, 'Latitude', 90.0),
                  (_lng, 'Longitude', 180.0),
                ]) ...[
                  Expanded(
                    child: TextFormField(
                      controller: controller,
                      decoration: InputDecoration(
                        labelText: label,
                        errorMaxLines: 2,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      validator: _coordinate(limit),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                IconButton(
                  tooltip: 'Use my position',
                  onPressed: () => setState(_useMyPosition),
                  icon: const Icon(Icons.my_location_outlined),
                ),
              ],
            ),
            gap,
            Row(
              children: [
                Expanded(child: Text('Reaches', style: text.titleMedium)),
                Text(formatKm(_radiusKm), style: text.titleMedium),
              ],
            ),
            Slider(
              value: _radiusKm,
              min: 1,
              max: 200,
              divisions: 199,
              semanticFormatterCallback: formatKm,
              onChanged: (v) => setState(() => _radiusKm = v.roundToDouble()),
            ),
            gap,
            DropdownButtonFormField<Duration>(
              initialValue: _duration,
              decoration: const InputDecoration(labelText: 'Stays active for'),
              style: text.bodyLarge,
              items: [
                for (final (duration, label) in _durations)
                  DropdownMenuItem(value: duration, child: Text(label)),
              ],
              onChanged: (v) => setState(() => _duration = v!),
            ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Publishing' : 'Review and publish'),
            ),
          ],
        ),
      ),
    );
  }
}
