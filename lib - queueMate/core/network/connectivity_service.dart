// Wraps connectivity_plus. Works with both the old API (single result)
// and the new API (list of results), so it survives package upgrades.
import 'package:connectivity_plus/connectivity_plus.dart';

class ConnectivityService {
  final Connectivity _connectivity = Connectivity();

  bool _hasNetwork(dynamic result) {
    if (result is List) {
      return result.any((r) => r != ConnectivityResult.none);
    }
    return result != ConnectivityResult.none;
  }

  Future<bool> isOnline() async => _hasNetwork(await _connectivity.checkConnectivity());

  /// Emits true / false every time the network state changes.
  Stream<bool> get onChanged =>
      _connectivity.onConnectivityChanged.map((r) => _hasNetwork(r)).distinct();
}
