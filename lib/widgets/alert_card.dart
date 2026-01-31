import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../config/app_theme.dart';
import '../../models/alert_model.dart';

/// Animated alert card widget with severity-based styling
class AlertCard extends StatelessWidget {
  final DisasterAlert alert;
  final VoidCallback? onTap;
  final VoidCallback? onDismiss;
  final bool showActions;

  const AlertCard({
    super.key,
    required this.alert,
    this.onTap,
    this.onDismiss,
    this.showActions = true,
  });

  @override
  Widget build(BuildContext context) {
    final severityColor = AppTheme.getSeverityColor(alert.severity);

    return Dismissible(
      key: Key(alert.id),
      direction: showActions
          ? DismissDirection.endToStart
          : DismissDirection.none,
      background: _buildDismissBackground(),
      onDismissed: (_) => onDismiss?.call(),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: AppTheme.darkCard.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: alert.isRead
                  ? AppTheme.darkBorder
                  : severityColor.withValues(alpha: 0.3),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header row
                      Row(
                        children: [
                          // Severity badge
                          _SeverityBadge(
                            severity: alert.severity,
                            color: severityColor,
                          ),
                          const SizedBox(width: 8),

                          // Alert type chip
                          _TypeChip(type: alert.alertType),

                          const Spacer(),

                          // Unread indicator
                          if (!alert.isRead)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: severityColor,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: severityColor.withValues(alpha: 0.4),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // Title
                      Text(
                        alert.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                          letterSpacing: -0.2,
                          height: 1.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 8),

                      // Description
                      Text(
                        alert.description,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                          height: 1.5,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 16),

                      // Footer metadata chips
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Source chip with lower opacity box
                          _MetadataChip(
                            icon: _getSourceIcon(alert.source),
                            label: _formatSource(alert.source),
                          ),

                          // Time chip
                          _MetadataChip(
                            icon: Icons.access_time_rounded,
                            label: _formatTime(alert.timestamp),
                          ),

                          // Distance indicator (if applicable)
                          if (alert.radiusKm > 0)
                            _MetadataChip(
                              icon: Icons.location_on_outlined,
                              label: _formatDistance(alert.radiusKm),
                            ),
                        ],
                      ),

                      // Mesh relay indicator
                      if (alert.hopCount > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Row(
                            children: [
                              Icon(
                                Icons.hub_outlined,
                                size: 12,
                                color: AppTheme.accentBlue.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Relayed via mesh device',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.accentBlue.withValues(
                                    alpha: 0.6,
                                  ),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).animate().fadeIn(duration: 300.ms).slideX(begin: -0.1, end: 0);
  }

  Widget _buildDismissBackground() {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 24),
      decoration: BoxDecoration(
        color: AppTheme.severityCritical.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Icon(
        Icons.delete_outline,
        color: AppTheme.severityCritical,
        size: 28,
      ),
    );
  }

  IconData _getSourceIcon(String source) {
    switch (source.toLowerCase()) {
      case 'usgs':
        return Icons.public;
      case 'gdacs':
        return Icons.language;
      case 'openweather':
        return Icons.cloud;
      case 'manual':
        return Icons.person;
      case 'meshrelay':
        return Icons.share;
      default:
        return Icons.notifications;
    }
  }

  String _formatSource(String source) {
    switch (source.toLowerCase()) {
      case 'usgs':
        return 'USGS';
      case 'gdacs':
        return 'GDACS';
      case 'openweather':
        return 'Weather';
      case 'manual':
        return 'Authority';
      case 'meshrelay':
        return 'Mesh Network';
      default:
        return source;
    }
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inMinutes < 1) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    } else {
      return '${diff.inDays}d ago';
    }
  }

  String _formatDistance(double km) {
    if (km < 1) {
      return '${(km * 1000).toInt()}m';
    }
    return '${km.toStringAsFixed(1)}km';
  }
}

/// Minimalist metadata chip
class _MetadataChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetadataChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppTheme.textMuted),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Severity badge widget
class _SeverityBadge extends StatelessWidget {
  final String severity;
  final Color color;

  const _SeverityBadge({required this.severity, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_getSeverityIcon(), size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            severity.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getSeverityIcon() {
    switch (severity.toLowerCase()) {
      case 'critical':
        return Icons.warning_amber_rounded;
      case 'high':
        return Icons.priority_high;
      case 'medium':
        return Icons.info_outline;
      case 'low':
        return Icons.check_circle_outline;
      default:
        return Icons.notifications_none;
    }
  }
}

/// Alert type chip widget
class _TypeChip extends StatelessWidget {
  final String type;

  const _TypeChip({required this.type});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_getTypeIcon(), size: 10, color: AppTheme.textSecondary),
          const SizedBox(width: 4),
          Text(
            _formatType(),
            style: const TextStyle(
              fontSize: 10,
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getTypeIcon() {
    switch (type.toLowerCase()) {
      case 'earthquake':
        return Icons.vibration;
      case 'flood':
        return Icons.water;
      case 'cyclone':
        return Icons.cyclone;
      case 'tsunami':
        return Icons.waves;
      case 'fire':
        return Icons.local_fire_department;
      case 'volcano':
        return Icons.volcano;
      case 'storm':
        return Icons.thunderstorm;
      case 'landslide':
        return Icons.landscape;
      case 'heatwave':
        return Icons.thermostat;
      case 'coldwave':
        return Icons.ac_unit;
      default:
        return Icons.warning;
    }
  }

  String _formatType() {
    if (type.isEmpty) return 'Alert';
    return type[0].toUpperCase() + type.substring(1);
  }
}
