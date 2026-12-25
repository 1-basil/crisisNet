import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

enum Access { granted, denied, blocked }

/// The three things the app asks for, one at a time and only when the person
/// taps for it.
class PermissionService {
  static const _nearby = [
    Permission.bluetoothScan,
    Permission.bluetoothAdvertise,
    Permission.bluetoothConnect,
  ];

  Future<Access> location({bool ask = false}) =>
      _resolve([Permission.locationWhenInUse], ask);

  Future<Access> notifications({bool ask = false}) =>
      _resolve([Permission.notification], ask);

  Future<Access> nearbyDevices({bool ask = false}) async {
    final access = await _resolve(_nearby, ask);
    if (ask && access == Access.granted) {
      // Android 13 and later. Speeds up transfers, but Bluetooth is enough.
      await _resolve([Permission.nearbyWifiDevices], true);
    }
    return access;
  }

  Future<void> openSettings() => openAppSettings();

  Future<Access> _resolve(List<Permission> permissions, bool ask) async {
    try {
      final results = ask
          ? (await permissions.request()).values.toList()
          : [for (final p in permissions) await p.status];
      if (results.every((s) => s.isGranted || s.isLimited)) {
        return Access.granted;
      }
      return results.any((s) => s.isPermanentlyDenied)
          ? Access.blocked
          : Access.denied;
    } catch (e) {
      debugPrint('Permission check failed: $e');
      return Access.denied;
    }
  }
}
