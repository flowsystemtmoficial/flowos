import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/flow_theme.dart';
import '../../tracking/domain/tracking_provider.dart';
import '../../tracking/domain/route_player_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// RouteHistoryScreen
//
// Tela dedicada ao histórico de rotas do veículo selecionado.
// Possui seletor de período (Hoje / Ontem / Data Personalizada),
// mapa dark com Polyline Ciano Neon e painel de estatísticas da rota.
// ─────────────────────────────────────────────────────────────────────────────
class RouteHistoryScreen extends ConsumerStatefulWidget {
  final TrackerModel tracker;

  const RouteHistoryScreen({super.key, required this.tracker});

  @override
  ConsumerState<RouteHistoryScreen> createState() => _RouteHistoryScreenState();
}

class _RouteHistoryScreenState extends ConsumerState<RouteHistoryScreen>
    with SingleTickerProviderStateMixin {
  GoogleMapController? _mapController;
  late AnimationController _animController;
  late Animation<double> _fadeIn;
  MapType _mapType = MapType.normal;
  BitmapDescriptor? _stopMarkerIcon;
  StopEvent? _selectedStop;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeIn = CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic);
    _animController.forward();
    _loadMapTypePreference();
    _generateStopMarker();
  }

  Future<void> _generateStopMarker() async {
    const double size = 80;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final center = Offset(size / 2, size / 2);

    // Glow externo
    final glowPaint = Paint()
      ..color = const Color(0xFFFF5722).withValues(alpha: 0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawCircle(center, 28, glowPaint);

    // Borda
    final borderPaint = Paint()
      ..color = const Color(0xFFFF5722)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 22, borderPaint);

    // Núcleo mais escuro
    final corePaint = Paint()
      ..color = const Color(0xFFD32F2F)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 16, corePaint);

    // Ícone de pausa (duas barras verticais)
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

  @override
  void dispose() {
    _mapController?.dispose();
    _mapController = null;
    _animController.dispose();
    super.dispose();
  }

  void _onMapCreated(GoogleMapController controller, WidgetRef ref, List<HistoryPoint> points) {
    _mapController = controller;
    if (_mapType == MapType.normal) {
      _setDarkMapStyle(controller);
    }
    if (points.isNotEmpty) {
      // Add post-frame callback to avoid modifying provider during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(routePlayerProvider.notifier).initialize(points.length - 1);
        }
      });
    }
    if (points.length >= 2) {
      _fitRouteOnMap(points);
    }
  }

  double _calculateBearing(LatLng start, LatLng end) {
    final lat1 = start.latitude * math.pi / 180;
    final lng1 = start.longitude * math.pi / 180;
    final lat2 = end.latitude * math.pi / 180;
    final lng2 = end.longitude * math.pi / 180;

    final dLon = lng2 - lng1;
    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) - math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    final brng = math.atan2(y, x);
    return (brng * 180 / math.pi + 360) % 360;
  }

  void _setDarkMapStyle(GoogleMapController controller) async {
    const darkStyle = '''
    [
      { "elementType": "geometry", "stylers": [{ "color": "#0b0c10" }] },
      { "elementType": "labels.text.fill", "stylers": [{ "color": "#94a3b8" }] },
      { "elementType": "labels.text.stroke", "stylers": [{ "color": "#0b0c10" }] },
      { "featureType": "road", "elementType": "geometry", "stylers": [{ "color": "#1f2833" }] },
      { "featureType": "road", "elementType": "geometry.stroke", "stylers": [{ "color": "#0b0c10" }] },
      { "featureType": "road.highway", "elementType": "geometry", "stylers": [{ "color": "#162234" }] },
      { "featureType": "water", "elementType": "geometry", "stylers": [{ "color": "#06080f" }] },
      { "featureType": "poi", "stylers": [{ "visibility": "off" }] },
      { "featureType": "transit", "stylers": [{ "visibility": "off" }] }
    ]
    ''';
    try {
      await controller.setMapStyle(darkStyle);
    } catch (_) {}
  }

  void _fitRouteOnMap(List<HistoryPoint> points) {
    if (!mounted || points.isEmpty || _mapController == null) return;
    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;
    for (final p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    final bounds = LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
    try {
      _mapController?.animateCamera(
        CameraUpdate.newLatLngBounds(bounds, 60.0),
      );
    } catch (e) {
      // Ignora erro caso o GoogleMap já tenha sido descartado
    }
  }

  double _calcTotalDistanceKm(List<HistoryPoint> points) {
    if (points.length < 2) return 0;
    double total = 0;
    for (int i = 1; i < points.length; i++) {
      final lat1 = points[i - 1].latitude;
      final lon1 = points[i - 1].longitude;
      final lat2 = points[i].latitude;
      final lon2 = points[i].longitude;
      // Haversine simplificado (graus → km ≈ 111.12 km/grau)
      final dlat = (lat2 - lat1) * 111.12;
      final dlon = (lon2 - lon1) * 111.12 * _cosApprox(lat1);
      total += _sqrt(dlat * dlat + dlon * dlon);
    }
    return total;
  }

  double _cosApprox(double deg) {
    final rad = deg * 3.14159265 / 180.0;
    return _cos(rad);
  }

  double _cos(double x) => (x * x * x * x / 24) - (x * x / 2) + 1;
  double _sqrt(double x) => x <= 0 ? 0 : x < 1 ? x : x / 2 + 2 / x;

  String _formatDuration(List<HistoryPoint> points) {
    if (points.length < 2) return '--';
    final ms = points.last.timestamp - points.first.timestamp;
    final mins = (ms / 60000).round();
    if (mins < 60) return '${mins}min';
    return '${(mins / 60).toStringAsFixed(1)}h';
  }

  double _maxSpeed(List<HistoryPoint> points) {
    if (points.isEmpty) return 0;
    return points.map((p) => p.speed).reduce((a, b) => a > b ? a : b);
  }

  @override
  Widget build(BuildContext context) {
    final period = ref.watch(historyPeriodProvider);
    final customDate = ref.watch(customHistoryDateProvider);
    final historyAsync = ref.watch(vehicleHistoryProvider);
    final stopsAsync = ref.watch(vehicleStopsProvider);

    // Anima a câmera quando os dados da rota são atualizados (ex: troca de data)
    ref.listen<AsyncValue<List<HistoryPoint>>>(vehicleHistoryProvider, (prev, next) {
      if (!mounted) return;
      next.whenData((points) {
        if (!mounted) return;
        
        if (points.isNotEmpty) {
          ref.read(routePlayerProvider.notifier).initialize(points.length - 1);
        }

        if (_mapController == null) return;
        if (points.length >= 2) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _fitRouteOnMap(points);
            }
          });
        }
      });
    });

    final Set<Polyline> polylines = historyAsync.maybeWhen(
      data: (points) {
        if (points.length >= 2) {
          return {
            Polyline(
              polylineId: const PolylineId('history_route'),
              points: points.map((p) => LatLng(p.latitude, p.longitude)).toList(),
              color: const Color(0xFF00F0FF),
              width: 5,
              startCap: Cap.roundCap,
              endCap: Cap.roundCap,
              jointType: JointType.round,
            ),
          };
        }
        return {};
      },
      orElse: () => {},
    );

    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      body: FadeTransition(
        opacity: _fadeIn,
        child: Stack(
          children: [
            // ── Glow de fundo ────────────────────────────────────────────────
            Positioned(
              top: -80,
              right: -80,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF00F0FF).withValues(alpha: 0.06),
                ),
              ),
            ),

            // ── Corpo principal ───────────────────────────────────────────────
            Column(
              children: [
                // ── AppBar glassmorphica ──────────────────────────────────────
                _buildAppBar(context, period, customDate),

                // ── Seletor de período ────────────────────────────────────────
                _buildPeriodSelector(context, period, customDate),

                // ── Mapa com Polyline ─────────────────────────────────────────
                Expanded(
                  flex: 5,
                  child: Stack(
                    children: [
                      historyAsync.when(
                        loading: () => _buildMapPlaceholder(isLoading: true),
                        error: (_, _) => _buildMapPlaceholder(isLoading: false, isError: true),
                        data: (points) {
                          final center = points.isNotEmpty
                              ? LatLng(
                                  points[points.length ~/ 2].latitude,
                                  points[points.length ~/ 2].longitude,
                                )
                              : LatLng(widget.tracker.latitude, widget.tracker.longitude);

                          return Consumer(
                            builder: (context, mapRef, _) {
                              final playerState = mapRef.watch(routePlayerProvider);
                              final currentIndex = playerState.currentIndex;

                              double bearing = 0.0;
                              if (points.length > 1 && currentIndex < points.length) {
                                final currentPoint = points[currentIndex];
                                final nextIndex = currentIndex + 1 < points.length ? currentIndex + 1 : currentIndex;
                                if (nextIndex != currentIndex) {
                                  final nextPoint = points[nextIndex];
                                  bearing = _calculateBearing(
                                    LatLng(currentPoint.latitude, currentPoint.longitude),
                                    LatLng(nextPoint.latitude, nextPoint.longitude),
                                  );
                                } else if (currentIndex > 0) {
                                  final prevPoint = points[currentIndex - 1];
                                  bearing = _calculateBearing(
                                    LatLng(prevPoint.latitude, prevPoint.longitude),
                                    LatLng(currentPoint.latitude, currentPoint.longitude),
                                  );
                                }
                              }

                              final currentPos = points.isNotEmpty && currentIndex < points.length
                                  ? LatLng(points[currentIndex].latitude, points[currentIndex].longitude)
                                  : null;

                              // Build stop markers set
                              final stopMarkers = <Marker>{
                                ...?stopsAsync.valueOrNull?.asMap().entries.map((entry) {
                                  final i = entry.key;
                                  final stop = entry.value;
                                  return Marker(
                                    markerId: MarkerId('stop_$i'),
                                    position: LatLng(stop.lat, stop.lng),
                                    icon: _stopMarkerIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
                                    anchor: const Offset(0.5, 0.5),
                                    zIndex: 5,
                                    onTap: () => _showStopDetail(context, stop),
                                  );
                                }),
                              };

                              return GoogleMap(
                                mapType: _mapType,
                                onMapCreated: (controller) => _onMapCreated(controller, ref, points),
                                initialCameraPosition: CameraPosition(
                                  target: center,
                                  zoom: 14,
                                ),
                                polylines: polylines,
                                markers: {
                                  if (points.isNotEmpty) ...[
                                    Marker(
                                      markerId: const MarkerId('start'),
                                      position: LatLng(points.first.latitude, points.first.longitude),
                                      icon: BitmapDescriptor.defaultMarkerWithHue(160),
                                      zIndex: 1,
                                      infoWindow: const InfoWindow(title: 'Início'),
                                    ),
                                    Marker(
                                      markerId: const MarkerId('end'),
                                      position: LatLng(points.last.latitude, points.last.longitude),
                                      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
                                      zIndex: 1,
                                      infoWindow: const InfoWindow(title: 'Fim'),
                                    ),
                                    if (currentPos != null)
                                      Marker(
                                        markerId: const MarkerId('vehicle_pos'),
                                        position: currentPos,
                                        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueYellow),
                                        rotation: bearing,
                                        anchor: const Offset(0.5, 0.5),
                                        zIndex: 10,
                                        flat: true,
                                      ),
                                  ],
                                  ...stopMarkers,
                                },
                                scrollGesturesEnabled: true,
                                zoomGesturesEnabled: true,
                                rotateGesturesEnabled: true,
                                tiltGesturesEnabled: true,
                                zoomControlsEnabled: false,
                                myLocationButtonEnabled: false,
                                trafficEnabled: true,
                                buildingsEnabled: true,
                                compassEnabled: true,
                                indoorViewEnabled: true,
                                mapToolbarEnabled: true,
                              );
                            }
                          );
                        },
                      ),


                      // Player Panel Over Map
                      if (historyAsync.valueOrNull != null && historyAsync.value!.length > 1)
                        _buildPlayerPanel(ref, historyAsync.value!),

                      // Loading overlay sobre o mapa
                      if (historyAsync.isLoading)
                        Container(
                          color: Colors.black54,
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(
                                  color: Color(0xFF00F0FF),
                                  strokeWidth: 2,
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'Carregando rota...',
                                  style: TextStyle(
                                    color: Color(0xFF00F0FF),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Botão flutuante para trocar o tipo de mapa
                      Positioned(
                        right: 16,
                        top: 16,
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
                    ],
                  ),
                ),

                // ── Lista de Viagens ──────────────────────────────────────────
                _buildTripsList(),

                // ── Painel de estatísticas da rota ────────────────────────────
                _buildStatsPanel(historyAsync),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ─── AppBar glassmorphica ──────────────────────────────────────────────────
  Widget _buildAppBar(BuildContext context, HistoryPeriod period, DateTime? customDate) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 8,
            left: 16,
            right: 16,
            bottom: 14,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF0B0C10).withValues(alpha: 0.85),
            border: Border(
              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.07), width: 1),
            ),
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 17,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'HISTÓRICO DE ROTA',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF00F0FF),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${widget.tracker.plate}  ·  ${widget.tracker.brand} ${widget.tracker.vehicleModel}',
                          style: const TextStyle(
                            color: FlowTheme.textSecondary,
                            fontSize: 12,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Badge de placa
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF00F0FF).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF00F0FF).withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Text(
                  widget.tracker.plate,
                  style: const TextStyle(
                    color: Color(0xFF00F0FF),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Seletor de período ────────────────────────────────────────────────────
  Widget _buildPeriodSelector(
      BuildContext context, HistoryPeriod period, DateTime? customDate) {
    return Container(
      color: const Color(0xFF0B0C10),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PERÍODO',
            style: TextStyle(
              color: FlowTheme.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildPeriodChip(
                label: 'Hoje',
                icon: Icons.wb_sunny_rounded,
                isSelected: period == HistoryPeriod.today,
                onTap: () {
                  ref.read(selectedTripIdProvider.notifier).state = null;
                  ref.read(historyPeriodProvider.notifier).state = HistoryPeriod.today;
                  ref.invalidate(vehicleTripsProvider);
                  ref.invalidate(vehicleHistoryProvider);
                },
              ),
              const SizedBox(width: 8),
              _buildPeriodChip(
                label: 'Ontem',
                icon: Icons.history_rounded,
                isSelected: period == HistoryPeriod.yesterday,
                onTap: () {
                  ref.read(selectedTripIdProvider.notifier).state = null;
                  ref.read(historyPeriodProvider.notifier).state = HistoryPeriod.yesterday;
                  ref.invalidate(vehicleTripsProvider);
                  ref.invalidate(vehicleHistoryProvider);
                },
              ),
              const SizedBox(width: 8),
              _buildPeriodChip(
                label: period == HistoryPeriod.custom && customDate != null
                    ? '${customDate.day.toString().padLeft(2, '0')}/${customDate.month.toString().padLeft(2, '0')}/${customDate.year}'
                    : 'Selecionar',
                icon: Icons.calendar_month_rounded,
                isSelected: period == HistoryPeriod.custom,
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: customDate ?? DateTime.now(),
                    firstDate: DateTime.now().subtract(const Duration(days: 365)),
                    lastDate: DateTime.now(),
                    helpText: 'SELECIONAR DATA',
                    builder: (context, child) {
                      return Theme(
                        data: ThemeData.dark().copyWith(
                          colorScheme: const ColorScheme.dark(
                            primary: Color(0xFF00F0FF),
                            onPrimary: Colors.black,
                            surface: Color(0xFF131B2E),
                            onSurface: Colors.white,
                          ), dialogTheme: DialogThemeData(backgroundColor: const Color(0xFF0B0C10)),
                        ),
                        child: child!,
                      );
                    },
                  );
                  if (picked != null) {
                    ref.read(selectedTripIdProvider.notifier).state = null;
                    ref.read(customHistoryDateProvider.notifier).state = picked;
                    ref.read(historyPeriodProvider.notifier).state = HistoryPeriod.custom;
                    ref.invalidate(vehicleTripsProvider);
                    ref.invalidate(vehicleHistoryProvider);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodChip({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF00F0FF).withValues(alpha: 0.15)
              : const Color(0xFF131B2E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF00F0FF).withValues(alpha: 0.6)
                : Colors.white.withValues(alpha: 0.07),
            width: 1.2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                    blurRadius: 12,
                    spreadRadius: 0,
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? const Color(0xFF00F0FF) : FlowTheme.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                color: isSelected ? const Color(0xFF00F0FF) : FlowTheme.textSecondary,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Placeholder (loading / vazio / erro) ─────────────────────────────────
  Widget _buildMapPlaceholder({bool isLoading = false, bool isError = false}) {
    return Container(
      color: const Color(0xFF090D1A),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : Icons.route_rounded,
              size: 48,
              color: isError
                  ? const Color(0xFFFF5D73).withValues(alpha: 0.6)
                  : const Color(0xFF00F0FF).withValues(alpha: 0.3),
            ),
            const SizedBox(height: 14),
            Text(
              isError ? 'Erro ao carregar rota' : 'Nenhuma rota no período',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Painel de estatísticas ───────────────────────────────────────────────
  Widget _buildStatsPanel(AsyncValue<List<HistoryPoint>> historyAsync) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0B0C10).withValues(alpha: 0.92),
            border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.08), width: 1),
            ),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 18,
            bottom: MediaQuery.of(context).padding.bottom + 18,
          ),
          child: historyAsync.when(
            loading: () => _buildStatsLoading(),
            error: (e, _) => _buildStatsError(e.toString()),
            data: (points) => _buildStatsData(points),
          ),
        ),
      ),
    );
  }

  Widget _buildTripsList() {
    final tripsAsync = ref.watch(vehicleTripsProvider);
    final selectedTripId = ref.watch(selectedTripIdProvider);

    return tripsAsync.when(
      loading: () => const SizedBox(height: 80, child: Center(child: CircularProgressIndicator(color: Color(0xFF00F0FF)))),
      error: (_, _) => const SizedBox(),
      data: (trips) {
        if (trips.isEmpty) return const SizedBox();

        return Container(
          height: 90,
          color: const Color(0xFF0B0C10).withValues(alpha: 0.92),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: trips.length,
            itemBuilder: (context, index) {
              final trip = trips[index];
              final isSelected = trip.id == selectedTripId;
              final startStr = DateFormat('HH:mm').format(DateTime.fromMillisecondsSinceEpoch(trip.startTime));
              final endStr = trip.endTime != null 
                  ? DateFormat('HH:mm').format(DateTime.fromMillisecondsSinceEpoch(trip.endTime!)) 
                  : 'Agora';
              final duration = trip.endTime != null 
                  ? ((trip.endTime! - trip.startTime) / 60000).round()
                  : ((DateTime.now().millisecondsSinceEpoch - trip.startTime) / 60000).round();

              return GestureDetector(
                onTap: () {
                  if (isSelected) {
                    ref.read(selectedTripIdProvider.notifier).state = null; // deselect
                  } else {
                    ref.read(selectedTripIdProvider.notifier).state = trip.id;
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 140,
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFF00F0FF).withValues(alpha: 0.15) : const Color(0xFF131B2E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? const Color(0xFF00F0FF) : Colors.white.withValues(alpha: 0.05),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.route_rounded, size: 14, color: isSelected ? const Color(0xFF00F0FF) : Colors.white70),
                          const SizedBox(width: 6),
                          Text(
                            '$startStr - $endStr',
                            style: TextStyle(
                              color: isSelected ? const Color(0xFF00F0FF) : Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${(trip.distance / 1000).toStringAsFixed(1)} km • ${duration}m',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildStatsLoading() {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(
            strokeWidth: 1.5,
            color: Color(0xFF00F0FF),
          ),
        ),
        SizedBox(width: 10),
        Text(
          'Calculando estatísticas...',
          style: TextStyle(color: FlowTheme.textSecondary, fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildStatsError(String error) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.warning_amber_rounded, size: 16, color: Color(0xFFFF5D73)),
        const SizedBox(width: 8),
        Text(
          'Sem dados para exibir',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildStatsData(List<HistoryPoint> points) {
    if (points.isEmpty) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.route_rounded, size: 16, color: Colors.white.withValues(alpha: 0.25)),
          const SizedBox(width: 8),
          Text(
            'Sem registros de rota neste dia',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 13),
          ),
        ],
      );
    }

    final distance = _calcTotalDistanceKm(points);
    final duration = _formatDuration(points);
    final topSpeed = _maxSpeed(points);
    final avgSpeed = points.isNotEmpty
        ? points.map((p) => p.speed).reduce((a, b) => a + b) / points.length
        : 0.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label
        Row(
          children: [
            Container(
              width: 4,
              height: 14,
              decoration: BoxDecoration(
                color: const Color(0xFF00F0FF),
                borderRadius: BorderRadius.circular(2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00F0FF).withValues(alpha: 0.5),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${points.length} pontos registrados',
              style: const TextStyle(
                color: Color(0xFF00F0FF),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Grade de métricas
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                icon: Icons.straighten_rounded,
                label: 'Distância',
                value: '${distance.toStringAsFixed(1)} km',
                color: const Color(0xFF00F0FF),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildStatCard(
                icon: Icons.timer_rounded,
                label: 'Duração',
                value: duration,
                color: const Color(0xFF9D4EDD),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildStatCard(
                icon: Icons.speed_rounded,
                label: 'Vel. Máx.',
                value: '${topSpeed.toStringAsFixed(0)} km/h',
                color: const Color(0xFFFF6B00),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildStatCard(
                icon: Icons.show_chart_rounded,
                label: 'Vel. Média',
                value: '${avgSpeed.toStringAsFixed(0)} km/h',
                color: const Color(0xFF00F5D4),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.18), width: 1),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.4),
              fontSize: 9,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Stop Detail Bottom Sheet ──────────────────────────────────────────────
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
                color: const Color(0xFF0B0C10).withValues(alpha: 0.92),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(
                  top: BorderSide(color: Colors.white.withValues(alpha: 0.10), width: 1),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Drag indicator
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),

                  // Header icon + title
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFD32F2F).withValues(alpha: 0.15),
                          border: Border.all(color: const Color(0xFFFF5722).withValues(alpha: 0.5), width: 1.5),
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
                              color: Colors.white.withValues(alpha: 0.4),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 28),

                  // Duration destaque
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00F0FF).withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.2), width: 1),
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

                  // Período
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'PERÍODO',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.4),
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

  // ─── Player Panel ──────────────────────────────────────────────────────────
  Widget _buildPlayerPanel(WidgetRef ref, List<HistoryPoint> points) {
    return Consumer(
      builder: (context, playerRef, _) {
        final state = playerRef.watch(routePlayerProvider);
        final notifier = playerRef.read(routePlayerProvider.notifier);
        final currentIndex = state.currentIndex;
        
        final currentPoint = currentIndex < points.length ? points[currentIndex] : points.last;
        final timeString = DateFormat('HH:mm').format(
          DateTime.fromMillisecondsSinceEpoch(currentPoint.timestamp)
        );
        
        return Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            margin: const EdgeInsets.only(left: 16, right: 16, bottom: 20),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.05),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Play/Pause Button
                      GestureDetector(
                        onTap: notifier.togglePlay,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                            border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.5), width: 1.5),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00F0FF).withValues(alpha: state.isPlaying ? 0.4 : 0.0),
                                blurRadius: 12,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Icon(
                            state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: const Color(0xFF00F0FF),
                            size: 26,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      
                      // Slider and Time
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Viagem: $timeString',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    final newSpeed = state.playbackSpeed == 1.0 ? 2.0 : (state.playbackSpeed == 2.0 ? 4.0 : 1.0);
                                    notifier.setSpeed(newSpeed);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${state.playbackSpeed.toInt()}x',
                                      style: const TextStyle(
                                        color: Color(0xFF00F0FF),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            SliderTheme(
                              data: SliderThemeData(
                                trackHeight: 4,
                                activeTrackColor: const Color(0xFF00F0FF),
                                inactiveTrackColor: Colors.white.withValues(alpha: 0.15),
                                thumbColor: const Color(0xFFFFC107),
                                overlayColor: const Color(0xFFFFC107).withValues(alpha: 0.2),
                                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                                overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                              ),
                              child: Slider(
                                value: currentIndex.toDouble(),
                                min: 0,
                                max: (points.length - 1).toDouble().clamp(0, double.infinity),
                                onChanged: (val) {
                                  notifier.seek(val.toInt());
                                },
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
        );
      },
    );
  }
}
