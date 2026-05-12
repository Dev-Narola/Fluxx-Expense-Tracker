import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:get/get.dart';

class ConnectivityService extends GetxService {
  final _connectivity = Connectivity();
  final isConnected = true.obs;
  late StreamSubscription<List<ConnectivityResult>> _subscription;

  Future<ConnectivityService> init() async {
    final results = await _connectivity.checkConnectivity();
    _updateState(results);
    
    _subscription = _connectivity.onConnectivityChanged.listen(_updateState);
    return this;
  }

  void _updateState(List<ConnectivityResult> results) {
    // If list contains anything other than 'none', we consider it connected
    // results is a list because modern devices can have multiple connections (WiFi + Cellular)
    isConnected.value = results.any((result) => result != ConnectivityResult.none);
  }

  @override
  void onClose() {
    _subscription.cancel();
    super.onClose();
  }
}
