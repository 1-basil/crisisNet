import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/app_provider.dart';
import '../../widgets/common_widgets.dart';
import '../../services/location_service.dart';

/// Create alert screen for authorities
class CreateAlertScreen extends StatefulWidget {
  const CreateAlertScreen({super.key});

  @override
  State<CreateAlertScreen> createState() => _CreateAlertScreenState();
}

class _CreateAlertScreenState extends State<CreateAlertScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();

  String _severity = 'high';
  String _alertType = 'other';
  double _radius = 1.0;
  bool _isLoading = false;
  DateTime? _expiresAt;

  @override
  void initState() {
    super.initState();
    _loadCurrentLocation();
  }

  void _loadCurrentLocation() {
    final location = LocationService();
    if (location.latitude != null && location.longitude != null) {
      _latController.text = location.latitude!.toStringAsFixed(6);
      _lngController.text = location.longitude!.toStringAsFixed(6);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _instructionsController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Alert'),
        backgroundColor: AppTheme.darkSurface,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Title
            GlassTextField(
              controller: _titleController,
              labelText: 'Alert Title',
              hintText: 'Enter a clear, concise title',
              prefixIcon: Icons.title,
              validator: (v) => v?.isEmpty ?? true ? 'Title is required' : null,
            ),
            const SizedBox(height: 20),

            // Severity
            const Text(
              'Severity Level',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            SeverityButtonGroup(
              selectedSeverity: _severity,
              onChanged: (s) => setState(() => _severity = s),
            ),
            const SizedBox(height: 20),

            // Alert Type
            const Text(
              'Alert Type',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            AlertTypeDropdown(
              selectedType: _alertType,
              onChanged: (t) => setState(() => _alertType = t ?? 'other'),
            ),
            const SizedBox(height: 20),

            // Description
            GlassTextField(
              controller: _descriptionController,
              labelText: 'Description',
              hintText: 'Describe the situation in detail',
              maxLines: 4,
              validator: (v) =>
                  v?.isEmpty ?? true ? 'Description is required' : null,
            ),
            const SizedBox(height: 20),

            // Safety Instructions
            GlassTextField(
              controller: _instructionsController,
              labelText: 'Safety Instructions (Optional)',
              hintText: 'Provide actionable safety guidance',
              maxLines: 4,
            ),
            const SizedBox(height: 20),

            // Location
            const Text(
              'Location',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: GlassTextField(
                    controller: _latController,
                    hintText: 'Latitude',
                    keyboardType: TextInputType.number,
                    validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GlassTextField(
                    controller: _lngController,
                    hintText: 'Longitude',
                    keyboardType: TextInputType.number,
                    validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                  ),
                ),
                IconButton(
                  onPressed: _loadCurrentLocation,
                  icon: const Icon(
                    Icons.my_location,
                    color: AppTheme.accentBlue,
                  ),
                  tooltip: 'Use current location',
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Radius slider
            const Text(
              'Affected Radius',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.darkCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.darkBorder),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Radius',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                      Text(
                        _radius < 1
                            ? '${(_radius * 1000).toInt()} m'
                            : '${_radius.toStringAsFixed(1)} km',
                        style: const TextStyle(
                          color: AppTheme.primaryRed,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _radius.clamp(0.1, 5.0),
                    min: 0.1,
                    max: 5.0,
                    divisions: 49,
                    activeColor: AppTheme.primaryRed,
                    onChanged: (v) => setState(() => _radius = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Expiry
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Alert Expiry',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              subtitle: Text(
                _expiresAt != null
                    ? '${_expiresAt!.day}/${_expiresAt!.month}/${_expiresAt!.year}'
                    : 'No expiry set',
                style: const TextStyle(color: AppTheme.textPrimary),
              ),
              trailing: IconButton(
                icon: const Icon(
                  Icons.calendar_today,
                  color: AppTheme.accentBlue,
                ),
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now().add(const Duration(days: 1)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 30)),
                  );
                  if (date != null) setState(() => _expiresAt = date);
                },
              ),
            ),
            const SizedBox(height: 32),

            // Submit button
            GlassButton(
              text: 'Create Alert',
              icon: Icons.send,
              isLoading: _isLoading,
              width: double.infinity,
              onPressed: _submitAlert,
            ),
            const SizedBox(height: 16),

            // Test alert button
            GlassButton(
              text: 'Send Test Alert',
              icon: Icons.science,
              isOutlined: true,
              width: double.infinity,
              onPressed: () async {
                final navigator = Navigator.of(context);
                final messenger = ScaffoldMessenger.of(context);
                await context.read<AppProvider>().triggerTestAlert();
                if (mounted) {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Test alert sent')),
                  );
                  navigator.pop();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitAlert() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      await context.read<AppProvider>().createAlert(
        title: _titleController.text,
        description: _descriptionController.text,
        severity: _severity,
        alertType: _alertType,
        latitude: double.parse(_latController.text),
        longitude: double.parse(_lngController.text),
        radiusKm: _radius,
        instructions: _instructionsController.text.isNotEmpty
            ? _instructionsController.text
            : null,
        expiresAt: _expiresAt,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Alert created successfully')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}
