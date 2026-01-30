import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../config/env_config.dart';
import '../../providers/app_provider.dart';
import '../../models/alert_model.dart';

/// Interactive map screen - Shows Mapbox on mobile, placeholder on desktop
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  bool get _isMapSupported {
    if (kIsWeb) return false;
    try {
      return Platform.isAndroid || Platform.isIOS;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final token = EnvConfig.mapboxAccessToken;
    final hasToken = token.isNotEmpty && !token.contains('your_mapbox');

    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        return CustomScrollView(
          slivers: [
            const SliverAppBar(
              floating: true,
              backgroundColor: AppTheme.darkBackground,
              title: Text('Alert Map'),
            ),
            SliverFillRemaining(
              child: Stack(
                children: [
                  // Map placeholder (always show on desktop, show on mobile if no token)
                  _buildPlaceholder(hasToken),

                  // Alert count overlay
                  Positioned(
                    top: 16,
                    left: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.darkSurface.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.darkBorder),
                      ),
                      child: Row(
                        children: [
                          _MapStatItem(
                            icon: Icons.warning_amber,
                            label: 'Active Alerts',
                            value: '${provider.alerts.length}',
                            color: AppTheme.primaryRed,
                          ),
                          const SizedBox(width: 16),
                          _MapStatItem(
                            icon: Icons.location_on,
                            label: 'Your Location',
                            value:
                                provider.currentAddress?.split(',').first ??
                                'Unknown',
                            color: AppTheme.accentBlue,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Alert list overlay
                  if (provider.alerts.isNotEmpty)
                    Positioned(
                      bottom: 16,
                      left: 16,
                      right: 16,
                      child: SizedBox(
                        height: 120,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: provider.alerts.length,
                          itemBuilder: (context, index) {
                            final alert = provider.alerts[index];
                            return _MapAlertCard(alert: alert);
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPlaceholder(bool hasToken) {
    String message;
    IconData icon;

    if (!_isMapSupported) {
      message =
          'Map view is only available on Android and iOS.\n\nRun this app on a mobile device to see the interactive Mapbox map.';
      icon = Icons.desktop_windows;
    } else if (!hasToken) {
      message =
          'Configure MAPBOX_ACCESS_TOKEN in .env to enable the interactive map view.\n\nGet your free token at mapbox.com';
      icon = Icons.vpn_key_off;
    } else {
      message = 'Map is available! Run on a mobile device.';
      icon = Icons.map;
    }

    return Container(
      color: AppTheme.darkCard,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.accentBlue.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 64, color: AppTheme.accentBlue),
            ),
            const SizedBox(height: 24),
            const Text(
              'Map View',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textMuted, fontSize: 14),
              ),
            ),
            const SizedBox(height: 24),
            // Show alert locations as a list instead
            if (!_isMapSupported) _buildAlertLocationList(),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertLocationList() {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        if (provider.alerts.isEmpty) {
          return const Text(
            'No active alerts',
            style: TextStyle(color: AppTheme.textMuted),
          );
        }
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.darkSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.darkBorder),
          ),
          child: Column(
            children: [
              const Text(
                'Alert Locations',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ...provider.alerts
                  .take(3)
                  .map(
                    (alert) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.location_on,
                            size: 16,
                            color: AppTheme.getSeverityColor(alert.severity),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${alert.title} (${alert.latitude.toStringAsFixed(2)}, ${alert.longitude.toStringAsFixed(2)})',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _MapStatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _MapStatItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapAlertCard extends StatelessWidget {
  final DisasterAlert alert;

  const _MapAlertCard({required this.alert});

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.getSeverityColor(alert.severity);
    return Container(
      width: 200,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.darkCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  alert.severity.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.location_on,
                size: 14,
                color: AppTheme.textMuted,
              ),
              Text(
                '${alert.radiusKm.toInt()}km',
                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            alert.title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const Spacer(),
          Text(
            '${alert.latitude.toStringAsFixed(2)}, ${alert.longitude.toStringAsFixed(2)}',
            style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }
}
