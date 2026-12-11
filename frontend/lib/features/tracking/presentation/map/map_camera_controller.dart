import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Controla congelamento de marcadores durante gestos de câmera na Web (AGENTS.md §2).
class MapCameraController {
  bool isCameraMoving = false;
  bool pendingMarkerUpdate = false;
  Set<Marker> frozenMarkers = {};

  Set<Marker> resolveMarkers(Set<Marker> liveMarkers) {
    if (kIsWeb && isCameraMoving) return frozenMarkers;
    return liveMarkers;
  }

  void onCameraMoveStarted(Set<Marker> currentMarkers) {
    if (!kIsWeb) return;
    frozenMarkers = currentMarkers;
    isCameraMoving = true;
  }

  void onCameraIdle(void Function() applyPendingUpdate) {
    isCameraMoving = false;
    frozenMarkers = {};
    if (pendingMarkerUpdate) {
      pendingMarkerUpdate = false;
      applyPendingUpdate();
    }
  }

  void markPendingUpdateWhileMoving() {
    if (isCameraMoving && kIsWeb) {
      pendingMarkerUpdate = true;
    }
  }
}
