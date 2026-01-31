import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../config/app_theme.dart';
import '../../services/mesh_network_service.dart';

/// Network status indicator widget
class NetworkStatusWidget extends StatelessWidget {
  final bool isOnline;
  final MeshNetworkStatus meshStatus;
  final int peerCount;
  final VoidCallback? onTap;

  const NetworkStatusWidget({
    super.key,
    required this.isOnline,
    required this.meshStatus,
    required this.peerCount,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: AppTheme.darkCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.darkBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Internet status
            Flexible(
              child: _StatusIndicator(
                icon: isOnline ? Icons.wifi : Icons.wifi_off,
                label: isOnline ? 'Online' : 'Offline',
                isActive: isOnline,
                activeColor: AppTheme.accentGreen,
                inactiveColor: AppTheme.severityCritical,
              ),
            ),

            const SizedBox(width: 12),

            // Mesh status
            Flexible(
              child: _StatusIndicator(
                icon: Icons.share,
                label: _getMeshLabel(meshStatus),
                isActive: meshStatus.isActive,
                activeColor: AppTheme.accentBlue,
                inactiveColor: AppTheme.textMuted,
              ),
            ),

            // Peer count
            if (meshStatus.isActive) ...[
              const SizedBox(width: 8),
              _PeerCountBadge(count: peerCount),
            ],

            const Spacer(),

            // Arrow for expandable details
            Icon(Icons.chevron_right, color: AppTheme.textMuted, size: 20),
          ],
        ),
      ),
    ).animate().fadeIn().slideY(begin: -0.2, end: 0);
  }

  String _getMeshLabel(MeshNetworkStatus status) {
    switch (status) {
      case MeshNetworkStatus.advertising:
        return 'Mesh';
      case MeshNetworkStatus.connected:
        return 'Connected';
      case MeshNetworkStatus.discovering:
        return 'Scanning';
      default:
        return 'Off';
    }
  }
}

/// Status indicator with animated dot
class _StatusIndicator extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final Color activeColor;
  final Color inactiveColor;

  const _StatusIndicator({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.activeColor,
    required this.inactiveColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = isActive ? activeColor : inactiveColor;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Animated status dot
        Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.5),
                          blurRadius: 4,
                        ),
                      ]
                    : null,
              ),
            )
            .animate(
              onPlay: (controller) => isActive ? controller.repeat() : null,
            )
            .fadeIn()
            .then()
            .fadeOut(duration: 1000.ms)
            .then()
            .fadeIn(duration: 1000.ms),

        const SizedBox(width: 4),

        Icon(icon, size: 14, color: color),

        const SizedBox(width: 2),

        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Peer count badge with animation
class _PeerCountBadge extends StatelessWidget {
  final int count;

  const _PeerCountBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppTheme.accentBlue.withValues(alpha: 0.2),
                AppTheme.accentBlue.withValues(alpha: 0.1),
              ],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: AppTheme.accentBlue.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.people, size: 12, color: AppTheme.accentBlue),
              const SizedBox(width: 3),
              Text(
                '$count',
                style: const TextStyle(
                  fontSize: 10,
                  color: AppTheme.accentBlue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        )
        .animate(onPlay: (controller) => controller.repeat())
        .shimmer(
          duration: 2000.ms,
          color: AppTheme.accentBlue.withValues(alpha: 0.3),
        );
  }
}

/// Compact network status for app bar
class CompactNetworkStatus extends StatelessWidget {
  final bool isOnline;
  final MeshNetworkStatus meshStatus;
  final int peerCount;

  const CompactNetworkStatus({
    super.key,
    required this.isOnline,
    required this.meshStatus,
    required this.peerCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.glassWhite,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Internet indicator
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: isOnline
                  ? AppTheme.accentGreen
                  : AppTheme.severityCritical,
              shape: BoxShape.circle,
            ),
          ),

          if (meshStatus.isActive) ...[
            const SizedBox(width: 6),
            Icon(Icons.share, size: 12, color: AppTheme.accentBlue),
            if (peerCount > 0) ...[
              const SizedBox(width: 2),
              Text(
                '$peerCount',
                style: const TextStyle(
                  fontSize: 10,
                  color: AppTheme.accentBlue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
