import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

/// Mobile implementation using Mapbox Maps Flutter SDK
Widget buildMapWidget({
  required double latitude,
  required double longitude,
  required VoidCallback onMapReady,
}) {
  return MapWidget(
    key: const ValueKey('mapWidget'),
    cameraOptions: CameraOptions(
      center: Point(coordinates: Position(longitude, latitude)),
      zoom: 5.0,
    ),
    styleUri: MapboxStyles.DARK,
    onMapCreated: (MapboxMap map) {
      onMapReady();
    },
  );
}
