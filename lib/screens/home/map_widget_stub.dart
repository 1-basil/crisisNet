import 'package:flutter/material.dart';
import '../../models/alert_model.dart';

/// Stub implementation for platforms that don't support flutter_map (web)
Widget buildMapWidget({
  required double latitude,
  required double longitude,
  required VoidCallback onMapReady,
  List<DisasterAlert> alerts = const [],
}) {
  // Call onMapReady immediately since there's no actual map
  WidgetsBinding.instance.addPostFrameCallback((_) => onMapReady());

  return Container(
    color: const Color(0xFF21262D),
    child: const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.map_outlined, size: 64, color: Colors.white38),
          SizedBox(height: 16),
          Text(
            'Map not available on this platform',
            style: TextStyle(color: Colors.white70),
          ),
        ],
      ),
    ),
  );
}
