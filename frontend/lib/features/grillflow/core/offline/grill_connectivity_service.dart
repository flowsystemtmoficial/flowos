import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class GrillConnectivityService {
  GrillConnectivityService() {
    _init();
  }

  final Connectivity _connectivity = Connectivity();
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool _isOnline = true;

  bool get isOnline => _isOnline;
  Stream<bool> get onlineStream => _controller.stream;

  Future<void> _init() async {
    final results = await _connectivity.checkConnectivity();
    _isOnline = _hasConnection(results);
    _controller.add(_isOnline);
    _connectivity.onConnectivityChanged.listen((results) {
      _isOnline = _hasConnection(results);
      _controller.add(_isOnline);
    });
  }

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((r) =>
        r == ConnectivityResult.mobile ||
        r == ConnectivityResult.wifi ||
        r == ConnectivityResult.ethernet ||
        r == ConnectivityResult.vpn);
  }

  Future<bool> checkNow() async {
    final results = await _connectivity.checkConnectivity();
    _isOnline = _hasConnection(results);
    _controller.add(_isOnline);
    return _isOnline;
  }

  void dispose() {
    _controller.close();
  }
}

final grillConnectivityServiceProvider = Provider<GrillConnectivityService>((ref) {
  final service = GrillConnectivityService();
  ref.onDispose(service.dispose);
  return service;
});

final grillIsOnlineProvider = StreamProvider<bool>((ref) {
  final service = ref.watch(grillConnectivityServiceProvider);
  return service.onlineStream;
});
