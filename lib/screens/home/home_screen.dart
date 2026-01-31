import 'package:crisisnet/services/mesh_network_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/app_provider.dart';
import '../../widgets/alert_card.dart';
import '../../widgets/network_status_widget.dart';
import 'alert_detail_screen.dart';
import 'create_alert_screen.dart';
import 'settings_screen.dart';
import 'map_screen.dart';

/// Main home screen with alert feed
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      setState(() => _currentIndex = _tabController.index);
    });

    // Start monitoring
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppProvider>().startMonitoring();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          physics: const NeverScrollableScrollPhysics(),
          children: const [
            _AlertsFeed(),
            MapScreen(),
            _SourcesScreen(),
            SettingsScreen(),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
      floatingActionButton: _currentIndex == 0 ? _buildFab() : null,
    );
  }

  Widget _buildBottomNav() {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.darkSurface,
            border: Border(
              top: BorderSide(
                color: AppTheme.darkBorder.withValues(alpha: 0.5),
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _NavItem(
                    icon: Icons.notifications_active,
                    label: 'Alerts',
                    isSelected: _currentIndex == 0,
                    badge: provider.unreadCount > 0
                        ? provider.unreadCount
                        : null,
                    onTap: () => _tabController.animateTo(0),
                  ),
                  _NavItem(
                    icon: Icons.map,
                    label: 'Map',
                    isSelected: _currentIndex == 1,
                    onTap: () => _tabController.animateTo(1),
                  ),
                  _NavItem(
                    icon: Icons.rss_feed,
                    label: 'Sources',
                    isSelected: _currentIndex == 2,
                    onTap: () => _tabController.animateTo(2),
                  ),
                  _NavItem(
                    icon: Icons.settings,
                    label: 'Settings',
                    isSelected: _currentIndex == 3,
                    onTap: () => _tabController.animateTo(3),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget? _buildFab() {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        if (!provider.isAuthority) return const SizedBox.shrink();

        return FloatingActionButton.extended(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CreateAlertScreen()),
          ),
          backgroundColor: AppTheme.primaryRed,
          icon: const Icon(Icons.add_alert),
          label: const Text('New Alert'),
        ).animate().scale(delay: 300.ms);
      },
    );
  }
}

/// Alerts feed tab
class _AlertsFeed extends StatelessWidget {
  const _AlertsFeed();

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        return CustomScrollView(
          slivers: [
            // App bar
            SliverAppBar(
              floating: true,
              backgroundColor: AppTheme.darkBackground,
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: AppTheme.emergencyGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.warning_amber_rounded, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CrisisNet',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Real-Time Disaster Alerts',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                // Network status indicator
                CompactNetworkStatus(
                  isOnline: provider.isOnline,
                  meshStatus: provider.meshStatus,
                  peerCount: provider.meshPeerCount,
                ),
                const SizedBox(width: 8),
                // Mark all read
                if (provider.unreadCount > 0)
                  IconButton(
                    icon: const Icon(Icons.done_all),
                    tooltip: 'Mark all as read',
                    onPressed: () => provider.markAllAsRead(),
                  ),
                const SizedBox(width: 8),
              ],
            ),

            // Network status card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 16),
                child: NetworkStatusWidget(
                  isOnline: provider.isOnline,
                  meshStatus: provider.meshStatus,
                  peerCount: provider.meshPeerCount,
                  onTap: () {
                    // Show network details bottom sheet
                    _showNetworkDetails(context, provider);
                  },
                ),
              ),
            ),

            // Filter chips
            SliverToBoxAdapter(child: _FilterChips()),

            // Stats cards
            if (provider.alerts.isNotEmpty)
              SliverToBoxAdapter(child: _StatsRow(alerts: provider.alerts)),

            // Alerts list
            if (provider.alerts.isEmpty)
              SliverFillRemaining(child: _EmptyState())
            else
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 100),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final alert = provider.alerts[index];
                    return AlertCard(
                      alert: alert,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AlertDetailScreen(alert: alert),
                        ),
                      ),
                      onDismiss: () => provider.deleteAlert(alert.id),
                    );
                  }, childCount: provider.alerts.length),
                ),
              ),
          ],
        );
      },
    );
  }

  void _showNetworkDetails(BuildContext context, AppProvider provider) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.darkCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Network Status',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 24),
            _NetworkDetailRow(
              icon: Icons.wifi,
              title: 'Internet Connection',
              value: provider.isOnline ? 'Connected' : 'Offline',
              color: provider.isOnline
                  ? AppTheme.accentGreen
                  : AppTheme.severityCritical,
            ),
            const SizedBox(height: 16),
            _NetworkDetailRow(
              icon: Icons.share,
              title: 'Mesh Network',
              value: provider.meshStatus.displayName,
              color: provider.meshStatus.isActive
                  ? AppTheme.accentBlue
                  : AppTheme.textMuted,
            ),
            const SizedBox(height: 16),
            _NetworkDetailRow(
              icon: Icons.people,
              title: 'Connected Peers',
              value: '${provider.meshPeerCount} devices',
              color: AppTheme.accentBlue,
            ),
            const SizedBox(height: 24),
            const Text(
              'Mesh networking enables alert sharing with nearby devices even without internet.',
              style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _NetworkDetailRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;

  const _NetworkDetailRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Filter chips widget
class _FilterChips extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChip(
                  label: 'All',
                  isSelected: provider.alerts == provider.allAlerts,
                  onTap: () => provider.clearFilters(),
                ),
                _FilterChip(
                  label: 'Critical',
                  isSelected: false,
                  color: AppTheme.severityCritical,
                  onTap: () => provider.setSeverityFilter('critical'),
                ),
                _FilterChip(
                  label: 'High',
                  isSelected: false,
                  color: AppTheme.severityHigh,
                  onTap: () => provider.setSeverityFilter('high'),
                ),
                _FilterChip(
                  label: 'Unread',
                  isSelected: false,
                  onTap: () => provider.toggleUnreadOnly(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color? color;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? (color ?? AppTheme.primaryRed).withValues(alpha: 0.2)
                : AppTheme.glassWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? (color ?? AppTheme.primaryRed)
                  : AppTheme.darkBorder,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isSelected
                  ? (color ?? AppTheme.primaryRed)
                  : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Stats row widget
class _StatsRow extends StatelessWidget {
  final List alerts;

  const _StatsRow({required this.alerts});

  @override
  Widget build(BuildContext context) {
    final critical = alerts.where((a) => a.severity == 'critical').length;
    final high = alerts.where((a) => a.severity == 'high').length;
    final unread = alerts.where((a) => !a.isRead).length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: _StatCard(
              icon: Icons.warning_amber,
              value: '$critical',
              label: 'Critical',
              color: AppTheme.severityCritical,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              icon: Icons.priority_high,
              value: '$high',
              label: 'High',
              color: AppTheme.severityHigh,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              icon: Icons.mark_email_unread,
              value: '$unread',
              label: 'Unread',
              color: AppTheme.accentBlue,
            ),
          ),
        ],
      ),
    ).animate().fadeIn().slideY(begin: 0.2, end: 0);
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Empty state widget
class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: AppTheme.accentGreen.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_circle_outline,
              size: 64,
              color: AppTheme.accentGreen.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'All Clear',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'No active alerts in your area',
            style: TextStyle(fontSize: 16, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 24),
          TextButton.icon(
            onPressed: () {
              // Trigger test alert
              context.read<AppProvider>().triggerTestAlert();
            },
            icon: const Icon(Icons.science),
            label: const Text('Send Test Alert'),
            style: TextButton.styleFrom(foregroundColor: AppTheme.accentBlue),
          ),
        ],
      ),
    ).animate().fadeIn().scale(begin: const Offset(0.9, 0.9));
  }
}

/// Bottom nav item
class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final int? badge;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primaryRed.withValues(alpha: 0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                Icon(
                  icon,
                  color: isSelected ? AppTheme.primaryRed : AppTheme.textMuted,
                  size: 24,
                ),
                if (badge != null && badge! > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: AppTheme.severityCritical,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        badge! > 9 ? '9+' : '$badge',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                color: isSelected ? AppTheme.primaryRed : AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sources screen placeholder
class _SourcesScreen extends StatelessWidget {
  const _SourcesScreen();

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        final settings = provider.sourceSettings;

        return CustomScrollView(
          slivers: [
            const SliverAppBar(
              floating: true,
              backgroundColor: AppTheme.darkBackground,
              title: Text('Alert Sources'),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _SourceCard(
                    icon: Icons.public,
                    title: 'USGS Earthquake Data',
                    description:
                        'Real-time earthquake monitoring from US Geological Survey',
                    isEnabled: settings['usgs'] ?? true,
                    color: AppTheme.accentBlue,
                    onChanged: (val) => provider.toggleSource('usgs', val),
                  ),
                  _SourceCard(
                    icon: Icons.language,
                    title: 'GDACS',
                    description:
                        'Global Disaster Alert and Coordination System',
                    isEnabled: settings['gdacs'] ?? true,
                    color: AppTheme.accentOrange,
                    onChanged: (val) => provider.toggleSource('gdacs', val),
                  ),
                  _SourceCard(
                    icon: Icons.cloud,
                    title: 'OpenWeatherMap',
                    description: 'Weather-based alerts and warnings',
                    isEnabled: settings['openweather'] ?? true,
                    color: AppTheme.accentGreen,
                    onChanged: (val) =>
                        provider.toggleSource('openweather', val),
                  ),
                  _SourceCard(
                    icon: Icons.person,
                    title: 'Manual Triggers',
                    description: 'Authority-issued alerts and notifications',
                    isEnabled: settings['manual'] ?? true,
                    color: AppTheme.primaryRed,
                    onChanged: (val) => provider.toggleSource('manual', val),
                  ),
                  _SourceCard(
                    icon: Icons.share,
                    title: 'Mesh Network',
                    description: 'Peer-to-peer alerts from nearby devices',
                    isEnabled: settings['mesh'] ?? true,
                    color: AppTheme.severityInfo,
                    onChanged: (val) => provider.toggleSource('mesh', val),
                  ),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SourceCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final bool isEnabled;
  final Color color;
  final ValueChanged<bool> onChanged;

  const _SourceCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.isEnabled,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.darkCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.darkBorder),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: isEnabled,
            onChanged: onChanged,
            activeThumbColor: color,
            activeTrackColor: color.withValues(alpha: 0.5),
          ),
        ],
      ),
    ).animate().fadeIn().slideX(begin: 0.1);
  }
}
