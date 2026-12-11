import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Anima suavemente o marcador entre a posição antiga e a nova (estilo Uber).
class MapMarkerAnimator {
  final String trackerId;
  final TickerProvider vsync;
  final void Function(String id, LatLng pos) onUpdate;

  AnimationController? _controller;
  LatLng _currentPos;
  LatLng _targetPos;

  MapMarkerAnimator({
    required this.trackerId,
    required this.vsync,
    required LatLng initialPos,
    required this.onUpdate,
  })  : _currentPos = initialPos,
        _targetPos = initialPos;

  void animateTo(LatLng newPos) {
    if ((newPos.latitude - _targetPos.latitude).abs() < 1e-9 &&
        (newPos.longitude - _targetPos.longitude).abs() < 1e-9) {
      return;
    }

    final LatLng from = _currentPos;
    _targetPos = newPos;

    _controller?.stop();
    _controller?.dispose();

    _controller = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 800),
    );

    final Animation<double> anim = CurvedAnimation(
      parent: _controller!,
      curve: Curves.easeInOut,
    );

    _controller!.addListener(() {
      final t = anim.value;
      _currentPos = LatLng(
        from.latitude + (newPos.latitude - from.latitude) * t,
        from.longitude + (newPos.longitude - from.longitude) * t,
      );
      onUpdate(trackerId, _currentPos);
    });

    _controller!.forward();
  }

  LatLng get position => _currentPos;

  void jumpTo(LatLng newPos) {
    _controller?.stop();
    _targetPos = newPos;
    _currentPos = newPos;
    onUpdate(trackerId, _currentPos);
  }

  void dispose() {
    _controller?.stop();
    _controller?.dispose();
  }
}
