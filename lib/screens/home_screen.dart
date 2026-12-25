import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import 'alerts_screen.dart';
import 'map_screen.dart';
import 'settings_screen.dart';
import 'sources_screen.dart';

/// The four main sections. Each keeps its state while another is open.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  /// The map is only built once it is first opened, to save data.
  bool _mapOpened = false;

  @override
  Widget build(BuildContext context) {
    final unread = context.select<AppProvider, int>((p) => p.unreadNearbyCount);
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          const AlertsScreen(),
          if (_mapOpened) const MapScreen() else const SizedBox(),
          const SourcesScreen(),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: Divider.createBorderSide(context)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() {
            _index = i;
            _mapOpened |= i == 1;
          }),
          destinations: [
            NavigationDestination(
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text(unread > 99 ? '99+' : '$unread'),
                child: const Icon(Icons.campaign_outlined),
              ),
              label: 'Alerts',
            ),
            const NavigationDestination(
              icon: Icon(Icons.map_outlined),
              label: 'Map',
            ),
            const NavigationDestination(
              icon: Icon(Icons.sensors_outlined),
              label: 'Sources',
            ),
            const NavigationDestination(
              icon: Icon(Icons.tune_outlined),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}
