import 'dart:async';
import 'dart:ui';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../../../core/auth/clerk_service.dart';
import '../domain/tracking_provider.dart';
import '../../../core/theme/flow_theme.dart';

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

// ─────────────────────────────────────────────────────────────────────────────
// _MarkerAnimator — anima suavemente o marcador entre a posição antiga e a nova
// Inspirado na abordagem do Uber: interpola lat/lng frame a frame via Ticker.
// ─────────────────────────────────────────────────────────────────────────────
class _MarkerAnimator {
  final String trackerId;
  final TickerProvider vsync;
  final void Function(String id, LatLng pos) onUpdate;

  AnimationController? _controller;
  LatLng _currentPos;
  LatLng _targetPos;

  _MarkerAnimator({
    required this.trackerId,
    required this.vsync,
    required LatLng initialPos,
    required this.onUpdate,
  })  : _currentPos = initialPos,
        _targetPos = initialPos;

  /// Inicia animação da posição atual para [newPos].
  /// Se uma animação estiver em curso, parte da posição interpolada atual.
  void animateTo(LatLng newPos) {
    if ((newPos.latitude - _targetPos.latitude).abs() < 1e-9 &&
        (newPos.longitude - _targetPos.longitude).abs() < 1e-9) {
      return; // sem mudança real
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

class _LoginScreenEntrance extends StatelessWidget {
  final Widget child;
  const _LoginScreenEntrance({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, anim, child) {
        return Transform.translate(
          offset: Offset(0, 30 * (1 - anim)),
          child: Opacity(opacity: anim, child: child),
        );
      },
      child: child,
    );
  }
}

class _MapScreenState extends ConsumerState<MapScreen>
    with TickerProviderStateMixin {
  GoogleMapController? _mapController;
  final Map<String, Marker> _markers = {};
  String? _lastCenteredId;
  bool _isFollowing = true;
  bool _isProgrammaticScroll = false;
  Timer? _programmaticScrollTimer;

  // ── Throttle de câmera ─────────────────────────────────────────────────────
  // Só recentra o mapa se o rastreador se moveu mais de 15 metros desde o
  // último recentramento, evitando que o animateCamera() fique em loop
  // e bloqueie os gestos do usuário.
  double? _lastCenteredLat;
  double? _lastCenteredLng;
  static const double _cameraFollowMinDistanceMeters = 15.0;

  // ── Animadores de marcador ────────────────────────────────────────────────
  // Um _MarkerAnimator por rastreador: anima suavemente lat/lng entre updates.
  final Map<String, _MarkerAnimator> _animators = {};

  // ── Debounce de câmera ────────────────────────────────────────────────────
  // Garante que animateCamera seja disparado uma única vez por burst de updates.
  Timer? _cameraMoveTimer;

  BitmapDescriptor? _neonCyanMarker;
  BitmapDescriptor? _neonOrangeMarker;
  BitmapDescriptor? _stopMarkerIcon;
  MapType _mapType = MapType.normal;
  bool _isMinimized = false;
  final Map<String, BitmapDescriptor> _customImageMarkers = {};
  final Set<String> _loadingImages = {};

  @override
  void initState() {
    super.initState();
    _loadCustomMarkers();
    _loadMapTypePreference();
    _generateStopMarker();
  }

  Future<void> _loadMapTypePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final mapTypeIndex = prefs.getInt('preferred_map_type_index');
      if (mapTypeIndex != null && mounted) {
        setState(() {
          _mapType = MapType.values[mapTypeIndex];
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar preferência de mapa: $e');
    }
  }

  Future<void> _saveMapTypePreference(MapType type) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('preferred_map_type_index', type.index);
    } catch (e) {
      debugPrint('Erro ao salvar preferência de mapa: $e');
    }
  }

  Future<void> _loadCustomMarkers() async {
    final cyan = await _generateNeonMarker(const Color(0xFF00F0FF));
    final orange = await _generateNeonMarker(const Color(0xFFFF6B00));
    if (mounted) {
      setState(() {
        _neonCyanMarker = cyan;
        _neonOrangeMarker = orange;
      });
    }
  }

  Future<BitmapDescriptor> _generateNeonMarker(Color color) async {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    const size = Size(80, 80);
    final center = Offset(size.width / 2, size.height / 2);

    // Glow externo
    final glowPaint = Paint()
      ..color = color.withOpacity(0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(center, 28, glowPaint);
    canvas.drawCircle(center, 18, glowPaint);

    // Borda brilhante
    final ringPaint = Paint()
      ..color = color.withOpacity(0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(center, 12, ringPaint);

    // Núcleo sólido
    final corePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 6, corePaint);

    // Centro brilhante branco (hotspot)
    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 2, whitePaint);

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.width.toInt(), size.height.toInt());
    final byteData = await image.toByteData(format: ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();
    return BitmapDescriptor.fromBytes(bytes);
  }

  Future<ui.Image> _loadNetworkImage(String url) async {
    final client = HttpClient();
    client.badCertificateCallback = (cert, host, port) => true;
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close();
    if (response.statusCode != 200) {
      throw Exception('Erro HTTP ${response.statusCode}: ${response.reasonPhrase}');
    }
    final builder = BytesBuilder();
    await for (final chunk in response) {
      builder.add(chunk);
    }
    final bytes = builder.takeBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frameInfo = await codec.getNextFrame();
    return frameInfo.image;
  }

  Future<BitmapDescriptor> _generateVehicleMarker(ui.Image img, Color color) async {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    
    final double srcWidth = img.width.toDouble();
    final double srcHeight = img.height.toDouble();
    
    // Aumenta o tamanho da imagem no mapa (largura de 180px) mantendo o aspect ratio original
    const double dstWidth = 300.0;
    final double dstHeight = dstWidth * (srcHeight / srcWidth);
    final size = Size(dstWidth, dstHeight);

    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, srcWidth, srcHeight),
      Rect.fromLTWH(0, 0, dstWidth, dstHeight),
      Paint()..isAntiAlias = true,
    );

    final picture = recorder.endRecording();
    final imgMarker = await picture.toImage(size.width.toInt(), size.height.toInt());
    final byteData = await imgMarker.toByteData(format: ImageByteFormat.png);
    return BitmapDescriptor.fromBytes(byteData!.buffer.asUint8List());
  }

  Future<void> _fetchAndGenerateCustomMarker(String url, Color color, String cacheKey) async {
    if (_customImageMarkers.containsKey(cacheKey) || _loadingImages.contains(cacheKey)) {
      return;
    }
    _loadingImages.add(cacheKey);
    debugPrint('[CustomMarker] Iniciando carregamento para $cacheKey a partir do URL: $url');
    try {
      final ui.Image image = await _loadNetworkImage(url);
      debugPrint('[CustomMarker] Imagem baixada e decodificada com sucesso: ${image.width}x${image.height}');
      final markerIcon = await _generateVehicleMarker(image, color);
      debugPrint('[CustomMarker] Marcador tático gerado com sucesso.');
      if (mounted) {
        setState(() {
          _customImageMarkers[cacheKey] = markerIcon;
        });
      }
    } catch (e, stack) {
      debugPrint('[CustomMarker] Erro ao carregar/gerar marcador: $e\n$stack');
    } finally {
      _loadingImages.remove(cacheKey);
    }
  }

  Future<void> _generateStopMarker() async {
    const double size = 80;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final center = Offset(size / 2, size / 2);

    final glowPaint = Paint()
      ..color = const Color(0xFFFF5722).withOpacity(0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawCircle(center, 28, glowPaint);

    final borderPaint = Paint()
      ..color = const Color(0xFFFF5722)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 22, borderPaint);

    final corePaint = Paint()
      ..color = const Color(0xFFD32F2F)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 16, corePaint);

    final iconPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(center.dx - 7, center.dy - 8, 5, 16),
        const Radius.circular(2),
      ),
      iconPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(center.dx + 2, center.dy - 8, 5, 16),
        const Radius.circular(2),
      ),
      iconPaint,
    );

    final picture = recorder.endRecording();
    final img = await picture.toImage(size.toInt(), size.toInt());
    final data = await img.toByteData(format: ImageByteFormat.png);
    if (mounted && data != null) {
      setState(() {
        _stopMarkerIcon = BitmapDescriptor.fromBytes(data.buffer.asUint8List());
      });
    }
  }

  void _showStopDetail(BuildContext context, StopEvent stop) {
    final startStr = DateFormat('HH:mm').format(DateTime.fromMillisecondsSinceEpoch(stop.startTime));
    final endStr = DateFormat('HH:mm').format(DateTime.fromMillisecondsSinceEpoch(stop.endTime));

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (ctx) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 8,
                bottom: MediaQuery.of(ctx).padding.bottom + 28,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF0B0C10).withOpacity(0.92),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(
                  top: BorderSide(color: Colors.white.withOpacity(0.10), width: 1),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFD32F2F).withOpacity(0.15),
                          border: Border.all(color: const Color(0xFFFF5722).withOpacity(0.5), width: 1.5),
                        ),
                        child: const Icon(Icons.pause_circle_filled_rounded, color: Color(0xFFFF5722), size: 26),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'VEÍCULO PARADO',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.4,
                            ),
                          ),
                          Text(
                            'Parada detectada automaticamente',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.4),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00F0FF).withOpacity(0.06),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF00F0FF).withOpacity(0.2), width: 1),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'DURAÇÃO',
                          style: TextStyle(
                            color: FlowTheme.textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          stop.durationString,
                          style: const TextStyle(
                            color: Color(0xFF00F0FF),
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.08), width: 1),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'PERÍODO',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.4),
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Das $startStr às $endStr',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _programmaticScrollTimer?.cancel();
    _cameraMoveTimer?.cancel();
    for (final anim in _animators.values) {
      anim.dispose();
    }
    _animators.clear();
    _mapController?.dispose();
    super.dispose();
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    if (_mapType == MapType.normal) {
      _setDarkMapStyle(controller);
    }
  }

  void _setDarkMapStyle(GoogleMapController controller) async {
    const darkStyle = '''
    [
      {
        "elementType": "geometry",
        "stylers": [
          { "color": "#0b0c10" }
        ]
      },
      {
        "elementType": "labels.icon",
        "stylers": [
          { "visibility": "off" }
        ]
      },
      {
        "elementType": "labels.text.fill",
        "stylers": [
          { "color": "#454a52" }
        ]
      },
      {
        "elementType": "labels.text.stroke",
        "stylers": [
          { "color": "#0b0c10" }
        ]
      },
      {
        "featureType": "administrative",
        "elementType": "geometry",
        "stylers": [
          { "color": "#1f2833" },
          { "visibility": "on" }
        ]
      },
      {
        "featureType": "poi",
        "stylers": [
          { "visibility": "simplified" }
        ]
      },
      {
        "featureType": "poi",
        "elementType": "geometry",
        "stylers": [
          { "color": "#0b0c10" }
        ]
      },
      {
        "featureType": "poi",
        "elementType": "labels.text",
        "stylers": [
          { "visibility": "off" }
        ]
      },
      {
        "featureType": "road",
        "elementType": "geometry.fill",
        "stylers": [
          { "color": "#1f2833" }
        ]
      },
      {
        "featureType": "road",
        "elementType": "labels.text.fill",
        "stylers": [
          { "color": "#454a52" }
        ]
      },
      {
        "featureType": "road.arterial",
        "elementType": "geometry",
        "stylers": [
          { "color": "#232e3a" }
        ]
      },
      {
        "featureType": "road.highway",
        "elementType": "geometry",
        "stylers": [
          { "color": "#2c3945" }
        ]
      },
      {
        "featureType": "road.highway",
        "elementType": "geometry.stroke",
        "stylers": [
          { "color": "#1f2833" }
        ]
      },
      {
        "featureType": "road.highway.controlled_access",
        "elementType": "geometry",
        "stylers": [
          { "color": "#31404d" }
        ]
      },
      {
        "featureType": "transit",
        "elementType": "geometry",
        "stylers": [
          { "color": "#1f2833" }
        ]
      },
      {
        "featureType": "water",
        "elementType": "geometry",
        "stylers": [
          { "color": "#0b0c10" }
        ]
      }
    ]
    ''';
    try {
      await controller.setMapStyle(darkStyle);
    } catch (_) {}
  }

  // Calcula distância em metros entre dois pontos (fórmula simplificada suficiente para distâncias < 1km)
  double _distanceMeters(double lat1, double lng1, double lat2, double lng2) {
    const double degToRad = 3.14159265358979 / 180.0;
    final dLat = (lat2 - lat1) * degToRad;
    final dLng = (lng2 - lng1) * degToRad;
    final a = dLat * dLat + dLng * dLng * 0.6; // aproximação rápida
    return 6371000 * math.sqrt(a); // metros
  }

  void _updateMarkers(List<TrackerModel> trackers, String? selectedId) {
    bool hasChanges = false;

    for (var tracker in trackers) {
      final trackerId = tracker.id;
      final newPos = LatLng(tracker.latitude, tracker.longitude);
      final color = tracker.ignition ? const Color(0xFF00F0FF) : const Color(0xFFFF6B00);
      BitmapDescriptor expectedIcon;

      if (tracker.imageUrl != null) {
        final cacheKey = '${tracker.id}_${tracker.ignition}';
        if (_customImageMarkers.containsKey(cacheKey)) {
          expectedIcon = _customImageMarkers[cacheKey]!;
        } else {
          expectedIcon = tracker.ignition
              ? (_neonCyanMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueCyan))
              : (_neonOrangeMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange));
          _fetchAndGenerateCustomMarker(tracker.imageUrl!, color, cacheKey);
        }
      } else {
        expectedIcon = tracker.ignition
            ? (_neonCyanMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueCyan))
            : (_neonOrangeMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange));
      }

      // ── Criação ou atualização do marcador ─────────────────────────────────
      if (!_markers.containsKey(trackerId)) {
        // Primeira vez: cria marcador na posição atual e inicia animator
        _markers[trackerId] = Marker(
          markerId: MarkerId(trackerId),
          position: newPos,
          icon: expectedIcon,
          onTap: () {
            ref.read(selectedTrackerIdProvider.notifier).state = trackerId;
          },
        );
        // Cria o animator para este rastreador
        _animators[trackerId] = _MarkerAnimator(
          trackerId: trackerId,
          vsync: this,
          initialPos: newPos,
          onUpdate: (id, pos) {
            // Chamado a cada frame da animação: atualiza posição do marcador
            if (!mounted) return;
            final existing = _markers[id];
            if (existing == null) return;
            setState(() {
              _markers[id] = existing.copyWith(positionParam: pos);
            });
          },
        );
        hasChanges = true;
      } else {
        final oldMarker = _markers[trackerId]!;
        final posChanged = (oldMarker.position.latitude - newPos.latitude).abs() > 1e-7 ||
            (oldMarker.position.longitude - newPos.longitude).abs() > 1e-7;
        final iconChanged = oldMarker.icon != expectedIcon;

        if (iconChanged) {
          _markers[trackerId] = oldMarker.copyWith(iconParam: expectedIcon);
          hasChanges = true;
        }

        if (posChanged) {
          if (_isFollowing) {
            // Delega o movimento ao animator (animação suave)
            _animators[trackerId]?.animateTo(newPos);
          } else {
            // Pula direto para a posição (evita setState contínuo que cancela o pinch-zoom)
            _animators[trackerId]?.jumpTo(newPos);
          }
          hasChanges = true;
        }
      }
    }

    // ── Auto-center ───────────────────────────────────────────────────────────
    if (trackers.isNotEmpty) {
      final activeId = selectedId ?? trackers.first.id;
      if (selectedId == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ref.read(selectedTrackerIdProvider.notifier).state = trackers.first.id;
        });
      }

      final targetTracker = trackers.firstWhere(
        (t) => t.id == activeId,
        orElse: () => trackers.first,
      );

      if (_lastCenteredId != activeId) {
        // Trocou de rastreador: força recentramento com zoom
        _lastCenteredId = activeId;
        _lastCenteredLat = null;
        _lastCenteredLng = null;
        _isFollowing = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _centerOnTracker(targetTracker, forceZoom: true);
        });
      } else {
        // Regra de negócio: se a ignição estiver ligada, o app obrigatoriamente segue o veículo
        if (targetTracker.ignition && !_isFollowing) {
          _isFollowing = true;
          // Chama o recentramento imediatamente se o usuário tinha tirado o foco
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _centerOnTracker(targetTracker, forceZoom: false);
          });
        }

        if (_isFollowing && hasChanges) {
          final movedEnough = _lastCenteredLat == null ||
            _distanceMeters(
              _lastCenteredLat!,
              _lastCenteredLng!,
              targetTracker.latitude,
              targetTracker.longitude,
            ) >= _cameraFollowMinDistanceMeters;

        if (movedEnough) {
          // ── Debounce: agenda câmera 250ms após o último update ────────────
          // Evita chamar animateCamera a cada frame da animação do marcador.
          _cameraMoveTimer?.cancel();
          _cameraMoveTimer = Timer(const Duration(milliseconds: 250), () {
            if (mounted) _centerOnTracker(targetTracker, forceZoom: false);
          });
        }
      }
    }
    } // Fechamento do else que adicionei
  }

  Future<void> _centerOnTracker(TrackerModel tracker, {bool forceZoom = false}) async {
    if (_mapController == null) return;

    _programmaticScrollTimer?.cancel();
    _isProgrammaticScroll = true;

    // Atualiza posição do último recentramento para o throttle
    _lastCenteredLat = tracker.latitude;
    _lastCenteredLng = tracker.longitude;

    // Lê o zoom atual de forma assíncrona (necessária), mas não bloqueia a UI
    double currentZoom = 19.0;
    if (!forceZoom) {
      try {
        currentZoom = await _mapController!.getZoomLevel();
      } catch (_) {}
    }

    // ── Fire-and-forget: não await animateCamera ──────────────────────────
    // Awaitar animateCamera bloqueava os gestos do GoogleMap enquanto a
    // animação estava em curso. Disparamos sem esperar para manter a UI
    // responsiva e o usuário poder pinçar/arrastar o mapa a qualquer momento.
    _mapController!.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: LatLng(tracker.latitude, tracker.longitude),
          zoom: currentZoom,
        ),
      ),
    ).catchError((_) {});

    // Libera o flag de scroll programático após a animação terminar (~600ms)
    _programmaticScrollTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) _isProgrammaticScroll = false;
    });
  }



  @override
  Widget build(BuildContext context) {
    final trackingStream = ref.watch(trackingStreamProvider);
    final selectedTrackerId = ref.watch(selectedTrackerIdProvider);
    final String? profilePhotoPath = null;
    final stopsAsync = ref.watch(vehicleStopsProvider);

    // ── Reage ao stream FORA da fase de layout (via ref.listen) ──────────────
    // Chamar _updateMarkers() diretamente no build() é um anti-pattern no
    // Flutter: pode causar rebuilds aninhados e jank. ref.listen() garante
    // que a lógica de side-effect rode pós-frame, de forma segura.
    ref.listen<AsyncValue<List<TrackerModel>>>(trackingStreamProvider,
        (_, next) {
      next.whenData((trackers) {
        final currentSelectedId = ref.read(selectedTrackerIdProvider);
        _updateMarkers(trackers, currentSelectedId);
      });
    });

    return Scaffold(
      body: trackingStream.when(
        skipError: true,
        data: (trackers) {

          if (trackers.isEmpty) {
            return Container(
              color: FlowTheme.background,
              child: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: FlowTheme.surface,
                            border: Border.all(color: Colors.white10),
                          ),
                          child: const Icon(Icons.directions_car_outlined, size: 64, color: FlowTheme.textSecondary),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Nenhum veículo vinculado',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Não encontramos nenhum veículo ativo na sua conta.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: FlowTheme.textSecondary),
                        ),
                        const SizedBox(height: 32),
                        ElevatedButton.icon(
                          onPressed: () {
                            ref.read(authStateProvider.notifier).logout();
                          },
                          icon: const Icon(Icons.logout_rounded),
                          label: const Text('Sair da Conta'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: FlowTheme.errorRed,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          final selectedTracker = trackers.firstWhere(
            (t) => t.id == selectedTrackerId,
            orElse: () => trackers.first,
          );

          final stopsList = stopsAsync.valueOrNull ?? [];
          final lastStop = stopsList.isNotEmpty ? stopsList.last : null;

          final stopMarkers = <Marker>{
            if (lastStop != null)
              Marker(
                markerId: const MarkerId('stop_last'),
                position: LatLng(lastStop.lat, lastStop.lng),
                icon: _stopMarkerIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
                anchor: const Offset(0.5, 0.5),
                zIndex: 5,
                onTap: () => _showStopDetail(context, lastStop),
              ),
          };

          return Stack(
            children: [
              // Map View
              Listener(
                onPointerDown: (event) {
                  // Cancela o acompanhamento automático assim que o usuário tocar no mapa,
                  // EXCETO se a regra de negócio for obrigatoriamente seguir a moto (ignição ligada).
                  if (!selectedTracker.ignition && _isFollowing) {
                    _isFollowing = false;
                  }
                },
                child: GoogleMap(
                  mapType: _mapType,
                onMapCreated: _onMapCreated,
                initialCameraPosition: CameraPosition(
                  target: LatLng(selectedTracker.latitude, selectedTracker.longitude),
                  zoom: 19,
                ),
                scrollGesturesEnabled: !selectedTracker.ignition,
                zoomGesturesEnabled: !selectedTracker.ignition,
                rotateGesturesEnabled: !selectedTracker.ignition,
                tiltGesturesEnabled: !selectedTracker.ignition,
                markers: {
                  ..._markers.values,
                  ...stopMarkers,
                },
                zoomControlsEnabled: false,
                myLocationButtonEnabled: false,
                onCameraMoveStarted: () {
                  if (!_isProgrammaticScroll && _isFollowing && !selectedTracker.ignition) {
                    _isFollowing = false;
                  }
                },
              ),
              ),

              // Glassmorphic Gradient Top Overlay
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 300,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        FlowTheme.background.withOpacity(0.9),
                        FlowTheme.background.withOpacity(0.5),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),

              // Title and Logout Action
              Positioned(
                top: 48,
                left: 20,
                right: 20,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'GUARDIAN',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            shadows: [
                              Shadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 2)),
                            ],
                          ),
                        ),
                        Text(
                          'MONITORAMENTO ATIVO',
                          style: TextStyle(
                            color: FlowTheme.textPrimary,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const Placeholder(),
                          ),
                        );
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: FlowTheme.surface.withOpacity(0.4),
                              border: Border.all(
                                color: const Color(0xFF00F0FF).withOpacity(0.3),
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: profilePhotoPath != null
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.file(
                                      File(profilePhotoPath),
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                : const Center(
                                    child: Icon(
                                      Icons.person_rounded,
                                      color: Color(0xFF00F0FF),
                                      size: 22,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Floating map layer toggle quick action
              AnimatedPositioned(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOutCubic,
                right: 20,
                bottom: _isMinimized ? 200 : 335,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: FlowTheme.surface.withOpacity(0.6),
                        border: Border.all(color: Colors.white10),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: FloatingActionButton(
                        heroTag: 'map_layer_button',
                        backgroundColor: Colors.transparent,
                        foregroundColor: _mapType == MapType.satellite ? FlowTheme.accentOrange : FlowTheme.textPrimary,
                        elevation: 0,
                        mini: true,
                        hoverColor: FlowTheme.textPrimary.withOpacity(0.1),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        onPressed: () {
                          setState(() {
                            if (_mapType == MapType.normal) {
                              _mapType = MapType.satellite;
                            } else {
                              _mapType = MapType.normal;
                              if (_mapController != null) {
                                _setDarkMapStyle(_mapController!);
                              }
                            }
                            _saveMapTypePreference(_mapType);
                          });
                        },
                        child: const Icon(Icons.layers_rounded),
                      ),
                    ),
                  ),
                ),
              ),

              // Floating camera re-center quick action
              AnimatedPositioned(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOutCubic,
                right: 20,
                bottom: _isMinimized ? 140 : 275,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: FlowTheme.surface.withOpacity(0.6),
                        border: Border.all(color: Colors.white10),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: FloatingActionButton(
                        heroTag: 'map_recenter_button',
                        backgroundColor: Colors.transparent,
                        foregroundColor: _isFollowing ? FlowTheme.accentOrange : FlowTheme.textPrimary,
                        elevation: 0,
                        mini: true,
                        hoverColor: FlowTheme.textPrimary.withOpacity(0.1),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        onPressed: () {
                          setState(() {
                            _isFollowing = true;
                          });
                          _centerOnTracker(selectedTracker);
                        },
                        child: const Icon(Icons.my_location),
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom Details Panel (Smart Bottom Sheet - Glassmorphism)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _LoginScreenEntrance(
                  key: ValueKey(selectedTracker.id),
                  child: GestureDetector(
                    onVerticalDragUpdate: (details) {
                      if (details.delta.dy > 5) {
                        setState(() {
                          _isMinimized = true;
                        });
                      } else if (details.delta.dy < -5) {
                        setState(() {
                          _isMinimized = false;
                        });
                      }
                    },
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOutCubic,
                          padding: EdgeInsets.only(
                            left: 24,
                            right: 24,
                            top: 20,
                            bottom: _isMinimized ? 24 : 36,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B0C10).withOpacity(0.8),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                            border: Border(
                              top: BorderSide(
                                color: Colors.white.withOpacity(0.1),
                                width: 1,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Pill / Drag Indicator
                              Center(
                                child: Container(
                                  width: 40,
                                  height: 4,
                                  margin: const EdgeInsets.only(bottom: 20),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                              
                              // Header: Placa e Status
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        if (selectedTracker.imageUrl != null) ...[
                                          Container(
                                            width: 48,
                                            height: 48,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: (selectedTracker.ignition 
                                                    ? const Color(0xFF00F0FF) 
                                                    : const Color(0xFFFF6B00)).withOpacity(0.5),
                                                width: 1.5,
                                              ),
                                            ),
                                            child: ClipOval(
                                              child: Image.network(
                                                selectedTracker.imageUrl!,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) => const SizedBox(),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                        ],
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                selectedTracker.plate,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 24,
                                                  fontWeight: FontWeight.w900,
                                                  letterSpacing: 2.0,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${selectedTracker.brand} ${selectedTracker.vehicleModel}'.toUpperCase(),
                                                style: TextStyle(
                                                  color: Colors.white.withOpacity(0.6),
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  letterSpacing: 1.0,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: selectedTracker.ignition 
                                          ? const Color(0xFF00F0FF).withOpacity(0.15) 
                                          : const Color(0xFFFF7A00).withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: selectedTracker.ignition 
                                            ? const Color(0xFF00F0FF).withOpacity(0.5) 
                                            : const Color(0xFFFF7A00).withOpacity(0.5),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.power_settings_new_rounded,
                                          color: selectedTracker.ignition ? const Color(0xFF00F0FF) : const Color(0xFFFF7A00),
                                          size: 16,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          selectedTracker.ignition ? 'LIGADO' : 'DESLIGADO',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w900,
                                            color: selectedTracker.ignition ? const Color(0xFF00F0FF) : const Color(0xFFFF7A00),
                                            letterSpacing: 1,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              
                              // Collapsible Content
                              AnimatedSize(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeInOutCubic,
                                child: _isMinimized
                                    ? const SizedBox.shrink()
                                    : Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Divider(height: 32, color: Colors.white10),
                                          Row(
                                            children: [
                                              // Speed Telemetry
                                              Expanded(
                                                child: _buildTelemetrySection(
                                                  context,
                                                  Icons.speed_rounded,
                                                  'VELOCIDADE',
                                                  '${selectedTracker.speed.toInt()} km/h',
                                                  accentColor: const Color(0xFF00F0FF),
                                                  subtext: selectedTracker.speed > 5 ? 'Em movimento' : 'Parado',
                                                ),
                                              ),
                                              const SizedBox(width: 8),

                                              // Battery Telemetry
                                              Expanded(
                                                child: _buildBatteryWidget(selectedTracker.batteryLevel),
                                              ),
                                              const SizedBox(width: 8),

                                              // GSM Signal Telemetry
                                              Expanded(
                                                child: _buildSignalWidget(selectedTracker.signalStrength),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 16),

                                          // Address Section
                                          Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withOpacity(0.03),
                                              borderRadius: BorderRadius.circular(16),
                                              border: Border.all(color: Colors.white.withOpacity(0.06)),
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.location_on_rounded,
                                                  color: Color(0xFF00F0FF),
                                                  size: 20,
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        'ÚLTIMA ATUALIZAÇÃO',
                                                        style: TextStyle(
                                                          fontSize: 9,
                                                          fontWeight: FontWeight.bold,
                                                          color: Colors.white.withOpacity(0.4),
                                                          letterSpacing: 0.5,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        mockLocations[selectedTracker.plate]?['address'] ?? 'Av. Paulista, 1578 - SP',
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 13,
                                                          fontWeight: FontWeight.w500,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => Container(
          color: FlowTheme.background,
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(FlowTheme.textPrimary),
                  strokeWidth: 3,
                ),
                SizedBox(height: 16),
                Text('Carregando mapa e conexões...', style: TextStyle(color: FlowTheme.textSecondary)),
              ],
            ),
          ),
        ),
        error: (err, stack) => Container(
          color: FlowTheme.background,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wifi_off_rounded, size: 64, color: FlowTheme.errorRed),
                  const SizedBox(height: 20),
                  const Text(
                    'Erro na conexão com o servidor',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    err.toString().replaceAll('Exception: ', ''),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: FlowTheme.textSecondary),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ElevatedButton(
                        onPressed: () => ref.invalidate(trackingStreamProvider),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: FlowTheme.surface,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Tentar Novamente'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: () => ref.read(authStateProvider.notifier).logout(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: FlowTheme.errorRed,
                          side: const BorderSide(color: FlowTheme.errorRed),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Sair'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTelemetrySection(
    BuildContext context,
    IconData icon,
    String label,
    String value, {
    required Color accentColor,
    required String subtext,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: accentColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: FlowTheme.textSecondary, letterSpacing: 0.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtext,
            style: TextStyle(
              fontSize: 9,
              color: FlowTheme.textSecondary.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBatteryWidget(int? batteryLevel) {
    final int value = batteryLevel ?? 0;
    final bool hasData = batteryLevel != null;
    
    Color color = FlowTheme.textSecondary;
    IconData icon = Icons.battery_unknown_rounded;
    String status = 'Desconectada';
    
    if (hasData) {
      if (value > 60) {
        color = const Color(0xFF00F0FF);
        icon = Icons.battery_full_rounded;
        status = 'Normal';
      } else if (value > 20) {
        color = Colors.amber;
        icon = Icons.battery_3_bar_rounded;
        status = 'Alerta';
      } else {
        color = FlowTheme.errorRed;
        icon = Icons.battery_alert_rounded;
        status = 'Crítica';
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              const Expanded(
                child: Text(
                  'BATERIA',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: FlowTheme.textSecondary, letterSpacing: 0.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            hasData ? '$value%' : 'N/A',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            status,
            style: TextStyle(
              fontSize: 9,
              color: color.withOpacity(0.8),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignalWidget(int? signalStrength) {
    final int value = signalStrength ?? 0;
    final bool hasData = signalStrength != null;
    
    Color color = FlowTheme.textSecondary;
    IconData icon = Icons.signal_cellular_nodata_rounded;
    String status = 'Sem Sinal';
    
    if (hasData) {
      if (value >= 4) {
        color = const Color(0xFF00F0FF);
        icon = Icons.signal_cellular_4_bar_rounded;
        status = 'Excelente';
      } else if (value >= 2) {
        color = Colors.amber;
        icon = Icons.signal_cellular_connected_no_internet_4_bar_rounded;
        status = 'Regular';
      } else {
        color = FlowTheme.errorRed;
        icon = Icons.signal_cellular_connected_no_internet_0_bar_rounded;
        status = 'Fraco';
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              const Expanded(
                child: Text(
                  'SINAL GSM',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: FlowTheme.textSecondary, letterSpacing: 0.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            hasData ? '$value/5' : 'N/A',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            status,
            style: TextStyle(
              fontSize: 9,
              color: color.withOpacity(0.8),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}



