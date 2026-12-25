import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../utils/geo.dart';
import 'local_storage_service.dart';

enum LocationAccess { granted, denied, deniedForever, serviceOff }

/// Where the phone is. Starts from the last saved position, so distances are
/// right even before there is a GPS fix.
class LocationService {
  LocationService(this._storage);

  final LocalStorageService _storage;
  final _changes = StreamController<void>.broadcast();
  StreamSubscription<Position>? _updates;

  double? _latitude, _longitude;
  String? _place;
  bool _finding = false, _hasFix = false;

  double? get latitude => _latitude;
  double? get longitude => _longitude;

  /// A short name like `Mangaluru, Karnataka`.
  String? get place => _place;
  Stream<void> get changes => _changes.stream;

  void loadLastPosition() {
    final last = _storage.lastPosition;
    if (last == null) return;
    _latitude = last.lat;
    _longitude = last.lng;
    _place = last.place;
  }

  Future<LocationAccess> checkAccess() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.serviceOff;
      }
      return switch (await Geolocator.checkPermission()) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        _ => LocationAccess.denied,
      };
    } catch (_) {
      return LocationAccess.denied;
    }
  }

  /// Starts following the phone if it is allowed to. Never asks. Calling it
  /// again tries once more if there is still no position.
  Future<void> start() async {
    if (await checkAccess() != LocationAccess.granted) return;
    _follow();
    await _findNow();
  }

  void _follow() {
    if (_updates != null) return;
    _updates =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            distanceFilter: 500,
          ),
        ).listen(
          _onPosition,
          onError: (e) {
            debugPrint('Location updates stopped: $e');
            stop();
          },
        );
  }

  Future<void> _findNow() async {
    if (_finding || _hasFix) return;
    _finding = true;
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) await _onPosition(last, fresh: false);
      // Medium uses Wi-Fi and cell towers, which is quick but gives nothing
      // when the network is down. High uses GPS, which is what is left then.
      for (final (accuracy, seconds) in const [
        (LocationAccuracy.medium, 8),
        (LocationAccuracy.high, 60),
      ]) {
        if (_hasFix) return;
        try {
          await _onPosition(
            await Geolocator.getCurrentPosition(
              desiredAccuracy: accuracy,
              timeLimit: Duration(seconds: seconds),
            ),
          );
        } on TimeoutException {
          debugPrint('No position with ${accuracy.name} accuracy');
        }
      }
    } catch (e) {
      debugPrint('No fresh position: ${e.runtimeType}');
    } finally {
      _finding = false;
    }
  }

  void stop() {
    _updates?.cancel();
    _updates = null;
  }

  Future<void> _onPosition(Position position, {bool fresh = true}) async {
    if (fresh) _hasFix = true;
    _latitude = position.latitude;
    _longitude = position.longitude;
    _notify();
    final name = await _lookUpPlace(position.latitude, position.longitude);
    // Offline, the old name is kept only if nothing better is known.
    if (name != null) _place = name;
    await _storage.setLastPosition(_latitude!, _longitude!, _place);
    _notify();
  }

  Future<String?> _lookUpPlace(double lat, double lng) async {
    try {
      // The lookup is a web service, and a town name does not need more
      // than this.
      final places = await placemarkFromCoordinates(coarse(lat), coarse(lng));
      if (places.isEmpty) return null;
      final p = places.first;
      final parts = <String>{
        for (final part in [p.locality, p.administrativeArea, p.country])
          if (part != null && part.isNotEmpty) part,
      };
      return parts.isEmpty ? null : parts.take(2).join(', ');
    } catch (_) {
      return null;
    }
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  void dispose() {
    stop();
    _changes.close();
  }
}
