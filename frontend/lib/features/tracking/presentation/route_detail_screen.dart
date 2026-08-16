import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/network/convex_client.dart';
import '../domain/tracking_provider.dart';
import '../domain/route_player_provider.dart';

class RouteDetailScreen extends ConsumerStatefulWidget {
  final TripModel trip;
  final TrackerModel tracker;

  const RouteDetailScreen({super.key, required this.trip, required this.tracker});

  @override
  ConsumerState<RouteDetailScreen> createState() => _RouteDetailScreenState();
}

class _RouteDetailScreenState extends ConsumerState<RouteDetailScreen> {
  GoogleMapController? _mapController;
  List<HistoryPoint> _points = [];
  bool _isLoading = true;
  MapType _mapType = MapType.satellite;

  @override
  void initState() {
    super.initState();
    _loadRouteData();
    _loadMapTypePreference();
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

  Future<void> _loadRouteData() async {
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_trips:getTripRoute', {'tripId': widget.trip.id});
      
      if (result != null && result['route'] is List) {
        final points = (result['route'] as List).map((e) => HistoryPoint.fromMap(e as Map)).toList();
        if (mounted) {
          setState(() {
            _points = points;
            _isLoading = false;
          });
          ref.read(routePlayerProvider.notifier).initialize(points.length - 1);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    if (_mapType == MapType.normal) {
      _setDarkMapStyle(controller);
    }
    if (_points.length >= 2) {
      _fitRouteOnMap();
    }
  }

  void _setDarkMapStyle(GoogleMapController controller) async {
    const darkStyle = '[{"elementType":"geometry","stylers":[{"color":"#0b0c10"}]},{"elementType":"labels.text.fill","stylers":[{"color":"#94a3b8"}]},{"featureType":"road","elementType":"geometry","stylers":[{"color":"#1f2833"}]},{"featureType":"water","elementType":"geometry","stylers":[{"color":"#06080f"}]}]';
    try { await controller.setMapStyle(darkStyle); } catch (_) {}
  }

  void _fitRouteOnMap() {
    if (_points.isEmpty || _mapController == null) return;
    double minLat = _points.first.latitude, maxLat = _points.first.latitude, minLng = _points.first.longitude, maxLng = _points.first.longitude;
    for (final p in _points) {
      if (p.latitude < minLat) minLat = p.latitude; if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude; if (p.longitude > maxLng) maxLng = p.longitude;
    }
    _mapController?.animateCamera(CameraUpdate.newLatLngBounds(LatLngBounds(southwest: LatLng(minLat, minLng), northeast: LatLng(maxLat, maxLng)), 80.0));
  }

  @override
  Widget build(BuildContext context) {
    final playerState = ref.watch(routePlayerProvider);
    final currentPoint = _points.isNotEmpty && playerState.currentIndex < _points.length 
        ? _points[playerState.currentIndex] 
        : null;

    return Scaffold(
      backgroundColor: FlowTheme.background,
      body: Stack(
        children: [
          // Mapa
          _isLoading 
              ? const Center(child: CircularProgressIndicator(color: Color(0xFF00F0FF)))
              : GoogleMap(
                  onMapCreated: _onMapCreated,
                  mapType: _mapType,
                  initialCameraPosition: CameraPosition(
                    target: _points.isNotEmpty ? LatLng(_points.first.latitude, _points.first.longitude) : const LatLng(0,0),
                    zoom: 15,
                  ),
                  scrollGesturesEnabled: true,
                  zoomGesturesEnabled: true,
                  rotateGesturesEnabled: true,
                  tiltGesturesEnabled: true,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  trafficEnabled: true,
                  buildingsEnabled: true,
                  compassEnabled: true,
                  indoorViewEnabled: true,
                  mapToolbarEnabled: true,
                  polylines: {
                    Polyline(
                      polylineId: const PolylineId('route'),
                      points: _points.map((p) => LatLng(p.latitude, p.longitude)).toList(),
                      color: const Color(0xFF00F0FF),
                      width: 5,
                      startCap: Cap.roundCap,
                      endCap: Cap.roundCap,
                    ),
                  },
                  markers: {
                    if (currentPoint != null)
                      Marker(
                        markerId: const MarkerId('car'),
                        position: LatLng(currentPoint.latitude, currentPoint.longitude),
                        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueYellow),
                        anchor: const Offset(0.5, 0.5),
                        flat: true,
                      ),
                  },
                ),

          // Header Overlay
          Positioned(
            top: 0, left: 0, right: 0,
            child: _buildHeader(),
          ),

          // Botão de Camadas de Mapa
          if (!_isLoading)
            Positioned(
              right: 16,
              top: MediaQuery.of(context).padding.top + 70,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0C10).withValues(alpha: 0.6),
                      border: Border.all(color: Colors.white10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: IconButton(
                      icon: Icon(
                        Icons.layers_rounded,
                        color: _mapType == MapType.satellite
                            ? const Color(0xFF00F0FF)
                            : Colors.white70,
                      ),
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
                    ),
                  ),
                ),
              ),
            ),

          // Player e Stats Overlay
          if (!_isLoading)
            Positioned(
              bottom: 0, left: 0, right: 0,
              child: _buildBottomPanel(playerState),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 10, left: 16, right: 16, bottom: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Colors.black.withValues(alpha: 0.8), Colors.transparent],
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('DETALHES DA ROTA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
              Text(widget.tracker.plate, style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomPanel(RoutePlayerState playerState) {
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF0B0C10).withValues(alpha: 0.8),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Player
              Row(
                children: [
                  IconButton(
                    icon: Icon(playerState.isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled, color: const Color(0xFF00F0FF), size: 48),
                    onPressed: () => ref.read(routePlayerProvider.notifier).togglePlay(),
                  ),
                  Expanded(
                    child: Slider(
                      value: playerState.currentIndex.toDouble(),
                      min: 0, max: (_points.length - 1).toDouble().clamp(0, double.infinity),
                      activeColor: const Color(0xFF00F0FF),
                      onChanged: (v) => ref.read(routePlayerProvider.notifier).seek(v.toInt()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // Stats
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStat('DISTÂNCIA', '${(widget.trip.distance / 1000).toStringAsFixed(1)}km'),
                  _buildStat('VEL. MÁX', '${widget.trip.maxSpeed.toStringAsFixed(0)}km/h'),
                  _buildStat('DURAÇÃO', '${((widget.trip.endTime ?? DateTime.now().millisecondsSinceEpoch) - widget.trip.startTime) ~/ 60000}min'),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStat(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
