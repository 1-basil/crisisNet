import 'package:flutter/material.dart';

/// Stub implementation for platforms that don't support Mapbox
Widget buildMapWidget({
  required double latitude,
  required double longitude,
  required VoidCallback onMapReady,
}) {
  // Call onMapReady immediately since there's no actual map
  WidgetsBinding.instance.addPostFrameCallback((_) => onMapReady());

  return Container(
    color: const Color(0xFF21262D),
    child: const Center(
      child: Text(
        'Map not available on this platform',
        style: TextStyle(color: Colors.white70),
      ),
    ),
  );
}
