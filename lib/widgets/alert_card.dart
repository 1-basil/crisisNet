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
    final gradient = AppTheme.getSeverityGradient(alert.severity);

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
            gradient: LinearGradient(
              colors: [AppTheme.darkCard, AppTheme.darkCard.withOpacity(0.95)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: alert.isRead
                  ? AppTheme.darkBorder
                  : severityColor.withOpacity(0.5),
              width: alert.isRead ? 1 : 2,
            ),
            boxShadow: [
              BoxShadow(
                color: severityColor.withOpacity(alert.isRead ? 0.05 : 0.2),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Severity indicator bar
                Container(
                  height: 4,
                  decoration: BoxDecoration(gradient: gradient),
                ),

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
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: severityColor,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: severityColor.withOpacity(0.5),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Title
                      Text(
                        alert.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 8),

                      // Description
                      Text(
                        alert.description,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.textSecondary,
                          height: 1.4,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 12),

                      // Footer
                      Row(
                        children: [
                          // Source icon
                          Icon(
                            _getSourceIcon(alert.source),
                            size: 14,
                            color: AppTheme.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatSource(alert.source),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),

                          const SizedBox(width: 16),

                          // Time
                          Icon(
                            Icons.access_time,
                            size: 14,
                            color: AppTheme.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatTime(alert.timestamp),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),

                          const Spacer(),

                          // Distance indicator (if applicable)
                          if (alert.radiusKm > 0)
                            Row(
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: AppTheme.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${alert.radiusKm.toInt()} km',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),

                      // Mesh relay indicator
                      if (alert.hopCount > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              Icon(
                                Icons.share,
                                size: 12,
                                color: AppTheme.accentBlue.withOpacity(0.7),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Relayed via mesh (${alert.hopCount} hops)',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.accentBlue.withOpacity(0.7),
                                  fontStyle: FontStyle.italic,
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
        color: AppTheme.severityCritical.withOpacity(0.2),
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
}

/// Severity badge widget
class _SeverityBadge extends StatelessWidget {
  final String severity;
  final Color color;

  const _SeverityBadge({required this.severity, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_getSeverityIcon(), size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            severity.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.glassWhite,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_getTypeIcon(), size: 12, color: AppTheme.textSecondary),
          const SizedBox(width: 4),
          Text(
            _formatType(),
            style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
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
    return type[0].toUpperCase() + type.substring(1);
  }
}
