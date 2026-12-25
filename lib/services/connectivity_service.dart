import 'package:connectivity_plus/connectivity_plus.dart';

/// Whether the phone has any network interface up.
class ConnectivityService {
  final Connectivity _connectivity = Connectivity();

  Future<bool> isOnline() async {
    try {
      return _up(await _connectivity.checkConnectivity());
    } catch (_) {
      return true;
    }
  }

  Stream<bool> get changes =>
      _connectivity.onConnectivityChanged.map(_up).distinct();

  static bool _up(ConnectivityResult result) =>
      result != ConnectivityResult.none &&
      result != ConnectivityResult.bluetooth;
}
