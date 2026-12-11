import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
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
      _setOnline(_hasConnection(results));
    });
  }

  bool get _isDesktop {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  void _setOnline(bool next) {
    if (next == _isOnline) return;
    _isOnline = next;
    _controller.add(_isOnline);
  }

  bool _hasConnection(List<ConnectivityResult> results) {
    // Linux/Windows: NetworkManager often reports `other` or `none` even online.
    // Fail-open on desktop so caixa/sync reaches the server (garçom no celular depende disso).
    if (_isDesktop) {
      if (results.isEmpty) return true;
      if (results.every((r) => r == ConnectivityResult.none)) return true;
    }
    return results.any((r) =>
        r == ConnectivityResult.mobile ||
        r == ConnectivityResult.wifi ||
        r == ConnectivityResult.ethernet ||
        r == ConnectivityResult.vpn ||
        r == ConnectivityResult.other);
  }

  Future<bool> checkNow() async {
    final results = await _connectivity.checkConnectivity();
    _setOnline(_hasConnection(results));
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
  return service.onlineStream.distinct();
});
