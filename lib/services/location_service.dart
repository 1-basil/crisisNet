import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Location service for tracking user position
class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  Position? _currentPosition;
  String? _currentAddress;
  StreamSubscription<Position>? _positionSubscription;

  final StreamController<Position> _positionController =
      StreamController<Position>.broadcast();
  final StreamController<String> _addressController =
      StreamController<String>.broadcast();

  Stream<Position> get positionStream => _positionController.stream;
  Stream<String> get addressStream => _addressController.stream;

  Position? get currentPosition => _currentPosition;
  String? get currentAddress => _currentAddress;

  double? get latitude => _currentPosition?.latitude;
  double? get longitude => _currentPosition?.longitude;

  /// Check if location services are available
  Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  /// Check location permission status
  Future<LocationPermission> checkPermission() async {
    return await Geolocator.checkPermission();
  }

  /// Request location permission
  Future<LocationPermission> requestPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return permission;
  }

  /// Initialize location service
  Future<bool> initialize() async {
    // Check if location service is enabled
    final serviceEnabled = await isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    // Check/request permission
    final permission = await requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return false;
    }

    // Get initial position
    await getCurrentPosition();

    return true;
  }

  /// Get current position
  Future<Position?> getCurrentPosition() async {
    try {
      _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      _positionController.add(_currentPosition!);

      // Get address
      await _updateAddress();

      // Cache position
      await _cachePosition();

      return _currentPosition;
    } catch (e) {
      // Try to get last known position
      return await getLastKnownPosition();
    }
  }

  /// Get last known position
  Future<Position?> getLastKnownPosition() async {
    try {
      _currentPosition = await Geolocator.getLastKnownPosition();
      if (_currentPosition != null) {
        _positionController.add(_currentPosition!);
      }
      return _currentPosition;
    } catch (e) {
      // Try to get cached position
      return await _getCachedPosition();
    }
  }

  /// Start listening to position updates
  void startPositionUpdates({
    int distanceFilterMeters = 100,
    Duration? updateInterval,
  }) {
    _positionSubscription?.cancel();

    final locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: distanceFilterMeters,
    );

    _positionSubscription =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          (position) {
            _currentPosition = position;
            _positionController.add(position);
            _updateAddress();
            _cachePosition();
          },
        );
  }

  /// Stop listening to position updates
  void stopPositionUpdates() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  /// Update address from coordinates
  Future<void> _updateAddress() async {
    if (_currentPosition == null) return;

    try {
      final placemarks = await placemarkFromCoordinates(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
      );

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        _currentAddress = _formatAddress(place);
        _addressController.add(_currentAddress!);
      }
    } catch (e) {
      _currentAddress = 'Unable to determine address';
    }
  }

  /// Format placemark to readable address
  String _formatAddress(Placemark place) {
    final parts = <String>[];

    if (place.subLocality?.isNotEmpty ?? false) {
      parts.add(place.subLocality!);
    }
    if (place.locality?.isNotEmpty ?? false) {
      parts.add(place.locality!);
    }
    if (place.administrativeArea?.isNotEmpty ?? false) {
      parts.add(place.administrativeArea!);
    }
    if (place.country?.isNotEmpty ?? false) {
      parts.add(place.country!);
    }

    return parts.join(', ');
  }

  /// Cache current position
  Future<void> _cachePosition() async {
    if (_currentPosition == null) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('cached_lat', _currentPosition!.latitude);
    await prefs.setDouble('cached_lng', _currentPosition!.longitude);
    await prefs.setInt('cached_time', DateTime.now().millisecondsSinceEpoch);
  }

  /// Get cached position
  Future<Position?> _getCachedPosition() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('cached_lat');
    final lng = prefs.getDouble('cached_lng');
    final time = prefs.getInt('cached_time');

    if (lat == null || lng == null) return null;

    return Position(
      latitude: lat,
      longitude: lng,
      timestamp: time != null
          ? DateTime.fromMillisecondsSinceEpoch(time)
          : DateTime.now(),
      accuracy: 0,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }

  /// Calculate distance between two points
  double calculateDistance(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) {
    return Geolocator.distanceBetween(startLat, startLng, endLat, endLng) /
        1000;
  }

  /// Check if user is within radius of a point
  bool isWithinRadius(double lat, double lng, double radiusKm) {
    if (_currentPosition == null) return false;

    final distance = calculateDistance(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      lat,
      lng,
    );

    return distance <= radiusKm;
  }

  /// Get coordinates from address
  Future<Location?> getCoordinatesFromAddress(String address) async {
    try {
      final locations = await locationFromAddress(address);
      if (locations.isNotEmpty) {
        return locations.first;
      }
    } catch (e) {
      return null;
    }
    return null;
  }

  /// Dispose resources
  void dispose() {
    _positionSubscription?.cancel();
    _positionController.close();
    _addressController.close();
  }
}
