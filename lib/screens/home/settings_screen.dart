import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/app_provider.dart';
import '../../services/mesh_network_service.dart';

/// Settings screen
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        return CustomScrollView(
          slivers: [
            const SliverAppBar(
              floating: true,
              backgroundColor: AppTheme.darkBackground,
              title: Text('Settings'),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Profile section
                  _SectionHeader(title: 'Profile'),
                  _SettingsTile(
                    icon: Icons.person,
                    title: provider.currentUser?.displayName ?? 'Guest User',
                    subtitle: provider.currentUser?.email ?? 'Not signed in',
                    trailing: provider.isAuthenticated
                        ? TextButton(
                            onPressed: () => provider.signOut(),
                            child: const Text(
                              'Sign Out',
                              style: TextStyle(color: AppTheme.primaryRed),
                            ),
                          )
                        : TextButton(
                            onPressed: () {},
                            child: const Text(
                              'Sign In',
                              style: TextStyle(color: AppTheme.accentBlue),
                            ),
                          ),
                  ),
                  if (provider.currentUser?.isAuthority ?? false)
                    _SettingsTile(
                      icon: Icons.verified_user,
                      title: 'Authority Account',
                      subtitle: 'You can create and broadcast alerts',
                      iconColor: AppTheme.accentGreen,
                    ),
                  const SizedBox(height: 24),

                  // Notifications section
                  _SectionHeader(title: 'Notifications'),
                  _ToggleTile(
                    icon: Icons.notifications,
                    title: 'Push Notifications',
                    subtitle: 'Receive alerts on your device',
                    value: provider.notificationsEnabled,
                    onChanged: provider.toggleNotifications,
                  ),
                  _ToggleTile(
                    icon: Icons.sms,
                    title: 'SMS Alerts',
                    subtitle: 'Receive critical alerts via SMS',
                    value: provider.smsAlertsEnabled,
                    onChanged: provider.toggleSmsAlerts,
                  ),
                  const SizedBox(height: 24),

                  // Network section
                  _SectionHeader(title: 'Network'),
                  _ToggleTile(
                    icon: Icons.share,
                    title: 'Mesh Network',
                    subtitle: 'Share alerts with nearby devices',
                    value: provider.meshNetworkEnabled,
                    onChanged: provider.toggleMeshNetwork,
                  ),
                  _SettingsTile(
                    icon: Icons.people,
                    title: 'Connected Peers',
                    subtitle: '${provider.meshPeerCount} devices nearby',
                    iconColor: provider.meshPeerCount > 0
                        ? AppTheme.accentGreen
                        : AppTheme.textMuted,
                  ),
                  if (provider.meshNetworkEnabled)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.accentBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.accentBlue.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: AppTheme.accentBlue,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Both devices need the CrisisNet app with Mesh Network enabled. Regular Bluetooth pairing is not used.',
                              style: TextStyle(
                                color: AppTheme.accentBlue,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),

                  // Location section
                  _SectionHeader(title: 'Location'),
                  _SettingsTile(
                    icon: Icons.location_on,
                    title: 'Current Location',
                    subtitle:
                        provider.currentAddress ?? 'Location not available',
                    iconColor: AppTheme.accentGreen,
                  ),
                  _RadiusSlider(
                    value: provider.alertRadius,
                    onChanged: provider.setAlertRadius,
                  ),
                  const SizedBox(height: 24),

                  // Developer section
                  _SectionHeader(title: 'Developer / Testing'),
                  _SettingsTile(
                    icon: Icons.bug_report,
                    title: 'Trigger Test Alert',
                    subtitle: 'Send a test alert to this device',
                    iconColor: AppTheme.accentOrange,
                    onTap: () async {
                      try {
                        await provider.triggerTestAlert();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Test alert created!'),
                              backgroundColor: AppTheme.accentGreen,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed: $e'),
                              backgroundColor: AppTheme.primaryRed,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    },
                    trailing: const Icon(
                      Icons.play_arrow,
                      color: AppTheme.accentOrange,
                    ),
                  ),
                  _SettingsTile(
                    icon: Icons.send,
                    title: 'Broadcast Test via Mesh',
                    subtitle:
                        'Send test alert to connected peers (${provider.meshPeerCount} peers)',
                    iconColor: AppTheme.accentBlue,
                    onTap: provider.meshPeerCount > 0
                        ? () async {
                            try {
                              await provider.broadcastTestAlert();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Broadcast sent to ${provider.meshPeerCount} peers!',
                                    ),
                                    backgroundColor: AppTheme.accentBlue,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Failed: $e'),
                                    backgroundColor: AppTheme.primaryRed,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            }
                          }
                        : null,
                    trailing: Icon(
                      Icons.broadcast_on_personal,
                      color: provider.meshPeerCount > 0
                          ? AppTheme.accentBlue
                          : AppTheme.textMuted,
                    ),
                  ),
                  _SettingsTile(
                    icon: Icons.delete_sweep,
                    title: 'Clear All Alerts',
                    subtitle: 'Remove all cached alerts',
                    iconColor: AppTheme.primaryRed,
                    onTap: () async {
                      await provider.cleanup();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Alerts cleared'),
                            backgroundColor: AppTheme.textMuted,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                  ),

                  // Mesh Debug Info
                  if (provider.meshNetworkEnabled) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.darkCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.darkBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.developer_mode,
                                color: AppTheme.accentGreen,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Mesh Debug Info',
                                style: TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _DebugInfoRow(
                            label: 'Status',
                            value: provider.meshStatus.displayName,
                            valueColor: provider.meshStatus.isActive
                                ? AppTheme.accentGreen
                                : AppTheme.textMuted,
                          ),
                          _DebugInfoRow(
                            label: 'Connected Peers',
                            value: '${provider.meshPeerCount}',
                            valueColor: provider.meshPeerCount > 0
                                ? AppTheme.accentGreen
                                : AppTheme.textMuted,
                          ),
                          _DebugInfoRow(
                            label: 'Is Active',
                            value: provider.meshStatus.isActive ? 'Yes' : 'No',
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Check console for detailed logs',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),

                  // About section
                  _SectionHeader(title: 'About'),
                  _SettingsTile(
                    icon: Icons.info,
                    title: 'CrisisNet',
                    subtitle: 'Version 1.0.0',
                  ),
                  _SettingsTile(
                    icon: Icons.code,
                    title: 'Source Code',
                    subtitle: 'github.com/1-basil/crisisNet',
                    onTap: () {},
                  ),
                  const SizedBox(height: 40),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppTheme.textMuted,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconColor;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppTheme.darkCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.darkBorder),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: (iconColor ?? AppTheme.textMuted).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: iconColor ?? AppTheme.textMuted, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
        ),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }
}

class _ToggleTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return _SettingsTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      iconColor: value ? AppTheme.accentGreen : null,
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppTheme.accentGreen,
        activeTrackColor: AppTheme.accentGreen.withValues(alpha: 0.5),
      ),
    );
  }
}

class _RadiusSlider extends StatelessWidget {
  final double value;
  final ValueChanged<double> onChanged;

  const _RadiusSlider({required this.value, required this.onChanged});

  String _formatValue(double val) {
    if (val < 1) {
      return '${(val * 1000).toInt()} m';
    }
    return '${val.toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.darkCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.darkBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Alert Radius',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                _formatValue(value),
                style: const TextStyle(
                  color: AppTheme.primaryRed,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Slider(
            value: value.clamp(0.1, 5.0),
            min: 0.1,
            max: 5.0,
            divisions: 49,
            activeColor: AppTheme.primaryRed,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _DebugInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _DebugInfoRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? AppTheme.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
