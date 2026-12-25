import 'dart:math';

double _rad(double degrees) => degrees * pi / 180;

/// Great-circle distance in kilometres (haversine).
double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusKm = 6371.0;
  final dLat = _rad(lat2 - lat1);
  final dLng = _rad(lng2 - lng1);
  final a =
      pow(sin(dLat / 2), 2) +
      cos(_rad(lat1)) * cos(_rad(lat2)) * pow(sin(dLng / 2), 2);
  return earthRadiusKm * 2 * atan2(sqrt(a), sqrt(max(0, 1 - a)));
}

/// Initial bearing from the first point to the second, 0 to 360 from north.
double bearingDegrees(double lat1, double lng1, double lat2, double lng2) {
  final dLng = _rad(lng2 - lng1);
  final y = sin(dLng) * cos(_rad(lat2));
  final x =
      cos(_rad(lat1)) * sin(_rad(lat2)) -
      sin(_rad(lat1)) * cos(_rad(lat2)) * cos(dLng);
  return (atan2(y, x) * 180 / pi + 360) % 360;
}

String compassPoint(double bearing) {
  const points = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  return points[((bearing % 360) / 45).round() % 8];
}

/// Rounds a position to about a kilometre before it leaves the phone.
double coarse(double degrees) => (degrees * 100).round() / 100;
