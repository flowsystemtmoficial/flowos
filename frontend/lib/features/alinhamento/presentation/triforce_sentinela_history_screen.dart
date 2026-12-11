import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/utils/url_helper.dart';
import 'aln_page_widgets.dart';

const Color _bgCard = Color(0xFF101218);
const Color _bgSurface = Color(0xFF161922);
const Color _cyanAccent = Color(0xFF00E5FF);
const Color _emeraldAccent = Color(0xFF10B981);
const Color _purpleAccent = Color(0xFFA855F7);
const Color _amberAccent = Color(0xFFF59E0B);

class TriforceSentinelaHistoryScreen extends ConsumerStatefulWidget {
  const TriforceSentinelaHistoryScreen({super.key});

  @override
  ConsumerState<TriforceSentinelaHistoryScreen> createState() =>
      _TriforceSentinelaHistoryScreenState();
}

class _TriforceSentinelaHistoryScreenState
    extends ConsumerState<TriforceSentinelaHistoryScreen> {
  final _searchCtrl = TextEditingController();
  GoogleMapController? _mapController;

  List<Map<String, dynamic>> _vehicles = [];
  Map<String, dynamic>? _selectedVehicle;

  List<Map<String, dynamic>> _trips = [];
  List<Map<String, dynamic>> _stops = [];
  List<Map<String, dynamic>> _routePoints = [];

  String? _selectedTripId;
  String _period = '24h'; // today | 24h | 7d | 30d
  int _timelineTab = 0; // 0 = Viagens | 1 = Paradas
  bool _satelliteMode = true;

  bool _isLoadingVehicles = true;
  bool _isLoadingHistory = false;
  String? _error;

  // Replay
  Timer? _replayTimer;
  bool _isPlaying = false;
  int _replayIndex = 0;
  int _replaySpeed = 2; // 1x, 2x, 5x

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() => setState(() {}));
    _loadVehicles();
  }

  @override
  void dispose() {
    _replayTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadVehicles() async {
    setState(() {
      _isLoadingVehicles = true;
      _error = null;
    });
    try {
      final res = await ref.read(convexClientProvider).query('gt_vehicles:list', {});
      if (!mounted) return;
      final list = (res as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      setState(() {
        _vehicles = list;
        _isLoadingVehicles = false;
        if (_vehicles.isNotEmpty && _selectedVehicle == null) {
          _selectVehicle(_vehicles.first);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoadingVehicles = false;
      });
    }
  }

  (int startMs, int endMs) _periodRange() {
    final now = DateTime.now();
    final end = now.millisecondsSinceEpoch;
    final DateTime startDt = switch (_period) {
      'today' => DateTime(now.year, now.month, now.day),
      '7d' => now.subtract(const Duration(days: 7)),
      '30d' => now.subtract(const Duration(days: 30)),
      _ => now.subtract(const Duration(hours: 24)),
    };
    return (startDt.millisecondsSinceEpoch, end);
  }

  Future<void> _selectVehicle(Map<String, dynamic> vehicle) async {
    _stopReplay();
    setState(() {
      _selectedVehicle = vehicle;
      _selectedTripId = null;
      _isLoadingHistory = true;
    });

    final vehicleId = (vehicle['_id'] ?? vehicle['id'])?.toString() ?? '';
    if (vehicleId.isEmpty) {
      setState(() => _isLoadingHistory = false);
      return;
    }

    final (startMs, endMs) = _periodRange();
    try {
      final convex = ref.read(convexClientProvider);
      final results = await Future.wait([
        convex.query('gt_trips:listByVehicle', {'vehicleId': vehicleId}),
        convex.query('gt_history:getVehicleHistory', {
          'vehicleId': vehicleId,
          'timestampRange': {'start': startMs, 'end': endMs},
        }),
        convex.query('gt_history:getVehicleStops', {
          'vehicleId': vehicleId,
          'timestampRange': {'start': startMs, 'end': endMs},
        }),
      ]);
      if (!mounted) return;

      final trips = (results[0] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((t) {
        final st = _parseTs(t['startTime'] ?? t['start_time']);
        return st != null && st.millisecondsSinceEpoch >= startMs;
      }).toList();

      final points = (results[1] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      final stops = (results[2] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      setState(() {
        _trips = trips;
        _routePoints = points;
        _stops = stops;
        _replayIndex = 0;
        _isLoadingHistory = false;
      });
      _fitMapToPoints(points, fallbackVehicle: vehicle);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingHistory = false);
    }
  }

  Future<void> _selectTrip(Map<String, dynamic> trip) async {
    _stopReplay();
    final tripId = (trip['_id'] ?? trip['id'])?.toString() ?? '';
    if (tripId.isEmpty) return;

    setState(() {
      _selectedTripId = tripId;
      _isLoadingHistory = true;
    });

    try {
      final res = await ref.read(convexClientProvider).query(
        'gt_trips:getTripRoute',
        {'tripId': tripId},
      );
      if (!mounted) return;
      final route = (res is Map ? res['route'] as List? : null) ?? [];
      final points = route
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      setState(() {
        _routePoints = points;
        _replayIndex = 0;
        _isLoadingHistory = false;
      });
      _fitMapToPoints(points, fallbackVehicle: _selectedVehicle);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingHistory = false);
    }
  }

  void _fitMapToPoints(
    List<Map<String, dynamic>> pts, {
    Map<String, dynamic>? fallbackVehicle,
  }) {
    final controller = _mapController;
    if (controller == null) return;

    final latLngs = pts
        .map((p) => _toLatLng(p))
        .whereType<LatLng>()
        .toList();

    if (latLngs.isEmpty) {
      final vLat = (fallbackVehicle?['latitude'] as num?)?.toDouble();
      final vLng = (fallbackVehicle?['longitude'] as num?)?.toDouble();
      if (vLat != null && vLng != null && (vLat != 0 || vLng != 0)) {
        controller.animateCamera(
          CameraUpdate.newLatLngZoom(LatLng(vLat, vLng), 15),
        );
      }
      return;
    }

    if (latLngs.length == 1) {
      controller.animateCamera(CameraUpdate.newLatLngZoom(latLngs.first, 16));
      return;
    }

    double minLat = latLngs.first.latitude;
    double maxLat = latLngs.first.latitude;
    double minLng = latLngs.first.longitude;
    double maxLng = latLngs.first.longitude;
    for (final ll in latLngs) {
      if (ll.latitude < minLat) minLat = ll.latitude;
      if (ll.latitude > maxLat) maxLat = ll.latitude;
      if (ll.longitude < minLng) minLng = ll.longitude;
      if (ll.longitude > maxLng) maxLng = ll.longitude;
    }

    controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat, minLng),
          northeast: LatLng(maxLat, maxLng),
        ),
        56,
      ),
    );
  }

  void _toggleReplay() {
    if (_routePoints.length < 2) return;
    if (_isPlaying) {
      _stopReplay();
      return;
    }
    setState(() {
      _isPlaying = true;
      if (_replayIndex >= _routePoints.length - 1) {
        _replayIndex = 0;
      }
    });
    _replayTimer?.cancel();
    final intervalMs = (600 / _replaySpeed).round().clamp(80, 600);
    _replayTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      if (!mounted) return;
      if (_replayIndex >= _routePoints.length - 1) {
        _stopReplay();
        return;
      }
      setState(() => _replayIndex++);
      final ll = _toLatLng(_routePoints[_replayIndex]);
      if (ll != null) {
        _mapController?.animateCamera(CameraUpdate.newLatLng(ll));
      }
    });
  }

  void _stopReplay() {
    _replayTimer?.cancel();
    _replayTimer = null;
    if (mounted && _isPlaying) {
      setState(() => _isPlaying = false);
    }
  }

  LatLng? _toLatLng(Map<String, dynamic> p) {
    final lat = (p['latitude'] as num?)?.toDouble() ??
        double.tryParse('${p['latitude'] ?? ''}');
    final lng = (p['longitude'] as num?)?.toDouble() ??
        double.tryParse('${p['longitude'] ?? ''}');
    if (lat == null || lng == null || (lat == 0 && lng == 0)) return null;
    return LatLng(lat, lng);
  }

  double _totalDistanceKm() {
    if (_trips.isNotEmpty && _selectedTripId == null) {
      final sum = _trips.fold<double>(
        0.0,
        (s, t) => s + ((t['distanceKm'] ?? t['distance_km'] ?? 0) as num).toDouble(),
      );
      if (sum > 0) return sum;
    }
    if (_routePoints.length < 2) return 0;
    double meters = 0;
    for (var i = 1; i < _routePoints.length; i++) {
      final a = _toLatLng(_routePoints[i - 1]);
      final b = _toLatLng(_routePoints[i]);
      if (a != null && b != null) {
        meters += _haversineMeters(a, b);
      }
    }
    return meters / 1000.0;
  }

  double _maxSpeedKmh() {
    double maxSpd = 0;
    for (final p in _routePoints) {
      final s = (p['speed'] as num?)?.toDouble() ?? 0.0;
      if (s > maxSpd) maxSpd = s;
    }
    if (maxSpd == 0) {
      for (final t in _trips) {
        final s = (t['maxSpeed'] ?? t['max_speed'] as num?)?.toDouble() ?? 0.0;
        if (s > maxSpd) maxSpd = s;
      }
    }
    return maxSpd;
  }

  double _haversineMeters(LatLng a, LatLng b) {
    const r = 6371000.0;
    final dLat = (b.latitude - a.latitude) * math.pi / 180.0;
    final dLon = (b.longitude - a.longitude) * math.pi / 180.0;
    final lat1 = a.latitude * math.pi / 180.0;
    final lat2 = b.latitude * math.pi / 180.0;
    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) * math.cos(lat2) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * r * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  }

  List<Map<String, dynamic>> get _filteredVehicles {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _vehicles;
    return _vehicles.where((v) {
      final plate = (v['plate'] ?? '').toString().toLowerCase();
      final model = '${v['brand'] ?? ''} ${v['model'] ?? ''}'.toLowerCase();
      final client = (v['client'] is Map ? v['client']['name'] : '').toString().toLowerCase();
      return plate.contains(q) || model.contains(q) || client.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 1020;

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: FlowBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isWide ? 20 : 12,
                isWide ? 16 : 10,
                isWide ? 20 : 12,
                isWide ? 16 : 10,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(isWide),
                  const SizedBox(height: 12),
                  _buildKpiStrip(isWide),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _isLoadingVehicles
                        ? const Center(child: CircularProgressIndicator(color: _cyanAccent))
                        : _error != null
                            ? Center(
                                child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                              )
                            : _buildWorkspace(isWide),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isWide) {
    final periods = [
      ('today', 'Hoje'),
      ('24h', '24 horas'),
      ('7d', '7 dias'),
      ('30d', '30 dias'),
    ];

    return Wrap(
      spacing: 12,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: const LinearGradient(
                  colors: [_cyanAccent, _purpleAccent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Icon(Icons.route_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Histórico & Rotas da Frota',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: isWide ? 20 : 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Telemetria de trajetos, paradas e replay de velocidade por veículo',
                  style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ...periods.map((p) {
              final sel = _period == p.$1;
              return InkWell(
                onTap: () {
                  setState(() => _period = p.$1);
                  if (_selectedVehicle != null) {
                    _selectVehicle(_selectedVehicle!);
                  }
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: sel
                        ? _cyanAccent.withValues(alpha: 0.18)
                        : Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: sel
                          ? _cyanAccent.withValues(alpha: 0.7)
                          : Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Text(
                    p.$2,
                    style: GoogleFonts.inter(
                      color: sel ? _cyanAccent : Colors.white70,
                      fontSize: 11.5,
                      fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              );
            }),
            IconButton(
              onPressed: () {
                if (_selectedVehicle != null) _selectVehicle(_selectedVehicle!);
              },
              tooltip: 'Atualizar',
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.06),
              ),
              icon: const Icon(Icons.refresh_rounded, color: _cyanAccent, size: 19),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiStrip(bool isWide) {
    final dist = _totalDistanceKm();
    final maxSpd = _maxSpeedKmh();
    final cards = [
      _HistKpi(
        label: 'Frota Monitorada',
        value: '${_vehicles.length}',
        sub: _selectedVehicle?['plate']?.toString() ?? 'Selecione',
        icon: Icons.two_wheeler_rounded,
        color: _cyanAccent,
      ),
      _HistKpi(
        label: 'Viagens no Período',
        value: '${_trips.length}',
        sub: '${_stops.length} parada(s) detectada(s)',
        icon: Icons.timeline_rounded,
        color: _purpleAccent,
      ),
      _HistKpi(
        label: 'Distância',
        value: '${dist.toStringAsFixed(1)} km',
        sub: '${_routePoints.length} pontos GPS',
        icon: Icons.straighten_rounded,
        color: _emeraldAccent,
      ),
      _HistKpi(
        label: 'Velocidade Máx.',
        value: '${maxSpd.toStringAsFixed(0)} km/h',
        sub: _selectedTripId != null ? 'Viagem selecionada' : 'Todo o período',
        icon: Icons.speed_rounded,
        color: _amberAccent,
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 10),
          ],
        ],
      );
    }
    return SizedBox(
      height: 80,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => SizedBox(width: 165, child: cards[i]),
      ),
    );
  }

  Widget _buildWorkspace(bool isWide) {
    if (!isWide) {
      return Column(
        children: [
          SizedBox(height: 150, child: _buildVehiclesPanel()),
          const SizedBox(height: 10),
          SizedBox(height: 280, child: _buildMapPanel()),
          const SizedBox(height: 10),
          Expanded(child: _buildTimelinePanel()),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: 265, child: _buildVehiclesPanel()),
        const SizedBox(width: 12),
        SizedBox(width: 300, child: _buildTimelinePanel()),
        const SizedBox(width: 12),
        Expanded(child: _buildMapPanel()),
      ],
    );
  }

  Widget _buildVehiclesPanel() {
    final list = _filteredVehicles;
    return Container(
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: TextField(
              controller: _searchCtrl,
              style: GoogleFonts.inter(color: Colors.white, fontSize: 12.5),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Placa, modelo ou dono...',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                prefixIcon: const Icon(Icons.search, size: 17, color: _cyanAccent),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.04),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final v = list[i];
                final id = (v['_id'] ?? v['id'])?.toString();
                final sel = id == (_selectedVehicle?['_id'] ?? _selectedVehicle?['id'])?.toString();
                final ignition = v['ignition'] == true;
                final owner = v['client'] is Map ? v['client']['name']?.toString() : null;
                final rawImg = (v['imageUrl'] ?? v['image_url'] ?? '').toString().trim();
                final imgUrl = normalizeUrl(rawImg);

                return InkWell(
                  onTap: () => _selectVehicle(v),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: sel ? _bgSurface : Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: sel
                            ? _cyanAccent.withValues(alpha: 0.7)
                            : Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _vehicleThumb(imgUrl),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      v['plate']?.toString() ?? 'Sem placa',
                                      style: GoogleFonts.inter(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: ignition ? _emeraldAccent : Colors.white24,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '${v['brand'] ?? ''} ${v['model'] ?? ''}'.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white54, fontSize: 11),
                              ),
                              if (owner != null && owner.isNotEmpty)
                                Text(
                                  owner,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: _cyanAccent, fontSize: 10.5),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelinePanel() {
    return Container(
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: _tabBtn(0, 'Viagens (${_trips.length})', _purpleAccent),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _tabBtn(1, 'Paradas (${_stops.length})', _amberAccent),
                ),
              ],
            ),
          ),
          if (_selectedTripId != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    if (_selectedVehicle != null) _selectVehicle(_selectedVehicle!);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _cyanAccent,
                    side: BorderSide(color: _cyanAccent.withValues(alpha: 0.4)),
                  ),
                  icon: const Icon(Icons.layers_clear_rounded, size: 15),
                  label: const Text('Ver período completo', style: TextStyle(fontSize: 11.5)),
                ),
              ),
            ),
          Expanded(
            child: _isLoadingHistory
                ? const Center(child: CircularProgressIndicator(color: _cyanAccent))
                : _timelineTab == 0
                    ? _buildTripsList()
                    : _buildStopsList(),
          ),
        ],
      ),
    );
  }

  Widget _tabBtn(int index, String label, Color color) {
    final sel = _timelineTab == index;
    return InkWell(
      onTap: () => setState(() => _timelineTab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: sel ? color.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: sel ? color.withValues(alpha: 0.65) : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            color: sel ? color : Colors.white60,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildTripsList() {
    if (_trips.isEmpty) {
      return Center(
        child: Text(
          'Nenhuma viagem registrada neste período.',
          style: GoogleFonts.inter(color: Colors.white38, fontSize: 12.5),
          textAlign: TextAlign.center,
        ),
      );
    }
    final fmt = DateFormat('dd/MM HH:mm');
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      itemCount: _trips.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final t = _trips[i];
        final id = (t['_id'] ?? t['id'])?.toString() ?? '';
        final sel = id == _selectedTripId;
        final st = _parseTs(t['startTime'] ?? t['start_time']);
        final et = _parseTs(t['endTime'] ?? t['end_time']);
        final dist = _tripDistanceKm(t, st, et);
        final maxSpd = ((t['maxSpeed'] ?? t['max_speed'] ?? 0) as num).toDouble();

        return InkWell(
          onTap: () => _selectTrip(t),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: sel ? _bgSurface : Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: sel
                    ? _purpleAccent.withValues(alpha: 0.7)
                    : Colors.white.withValues(alpha: 0.07),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.route_rounded, size: 14, color: _purpleAccent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        st != null ? fmt.format(st.toLocal()) : '-',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    Text(
                      '${dist.toStringAsFixed(1)} km',
                      style: GoogleFonts.inter(
                        color: _emeraldAccent,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Até ${et != null ? fmt.format(et.toLocal()) : 'em andamento'}  •  Máx: ${maxSpd.toStringAsFixed(0)} km/h',
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStopsList() {
    if (_stops.isEmpty) {
      return Center(
        child: Text(
          'Nenhuma parada detectada neste período.',
          style: GoogleFonts.inter(color: Colors.white38, fontSize: 12.5),
          textAlign: TextAlign.center,
        ),
      );
    }
    final fmt = DateFormat('dd/MM HH:mm');
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      itemCount: _stops.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final s = _stops[i];
        final lat = (s['latitude'] as num?)?.toDouble();
        final lng = (s['longitude'] as num?)?.toDouble();
        final st = _parseTs(s['startTime'] ?? s['start_time']);
        final mins = (s['durationMinutes'] ?? s['duration_minutes'] ?? 0).toString();

        return InkWell(
          onTap: () {
            if (lat != null && lng != null) {
              _mapController?.animateCamera(
                CameraUpdate.newLatLngZoom(LatLng(lat, lng), 17),
              );
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _amberAccent.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                const Icon(Icons.local_parking_rounded, size: 18, color: _amberAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Parada de $mins min',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        st != null ? fmt.format(st.toLocal()) : '-',
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.my_location_rounded, size: 15, color: Colors.white38),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMapPanel() {
    final pts = _routePoints.map(_toLatLng).whereType<LatLng>().toList();
    final markers = <Marker>{};
    final polylines = <Polyline>{};

    if (pts.isNotEmpty) {
      polylines.add(
        Polyline(
          polylineId: const PolylineId('history_route'),
          points: pts,
          color: _cyanAccent,
          width: 4,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
        ),
      );
      markers.add(
        Marker(
          markerId: const MarkerId('start_pt'),
          position: pts.first,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
          infoWindow: const InfoWindow(title: 'Início do Trajeto'),
        ),
      );
      markers.add(
        Marker(
          markerId: const MarkerId('end_pt'),
          position: pts.last,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: const InfoWindow(title: 'Fim do Trajeto'),
        ),
      );
      if (_replayIndex >= 0 && _replayIndex < _routePoints.length) {
        final curPt = _routePoints[_replayIndex];
        final curLl = _toLatLng(curPt);
        if (curLl != null) {
          final spd = ((curPt['speed'] as num?)?.toDouble() ?? 0).toStringAsFixed(0);
          markers.add(
            Marker(
              markerId: const MarkerId('replay_pt'),
              position: curLl,
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
              infoWindow: InfoWindow(title: '$spd km/h'),
            ),
          );
        }
      }
    }

    for (var i = 0; i < _stops.length; i++) {
      final s = _stops[i];
      final lat = (s['latitude'] as num?)?.toDouble();
      final lng = (s['longitude'] as num?)?.toDouble();
      if (lat != null && lng != null) {
        markers.add(
          Marker(
            markerId: MarkerId('stop_$i'),
            position: LatLng(lat, lng),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
            infoWindow: InfoWindow(
              title: 'Parada (${s['durationMinutes'] ?? s['duration_minutes'] ?? 0} min)',
            ),
          ),
        );
      }
    }

    final initialTarget = pts.isNotEmpty
        ? pts.first
        : (_toLatLng(_selectedVehicle ?? {}) ?? const LatLng(-3.489, -39.589));

    final curPoint = (_replayIndex >= 0 && _replayIndex < _routePoints.length)
        ? _routePoints[_replayIndex]
        : null;
    final curTs = curPoint != null ? _parseTs(curPoint['timestamp']) : null;
    final curSpd = ((curPoint?['speed'] as num?)?.toDouble() ?? 0).toStringAsFixed(0);

    return Container(
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: initialTarget, zoom: 14),
            mapType: _satelliteMode ? MapType.hybrid : MapType.normal,
            markers: markers,
            polylines: polylines,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            onMapCreated: (c) {
              _mapController = c;
              _fitMapToPoints(_routePoints, fallbackVehicle: _selectedVehicle);
            },
          ),
          Positioned(
            top: 12,
            right: 12,
            child: InkWell(
              onTap: () => setState(() => _satelliteMode = !_satelliteMode),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1115).withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _cyanAccent.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _satelliteMode ? Icons.satellite_alt_rounded : Icons.map_rounded,
                      size: 15,
                      color: _cyanAccent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _satelliteMode ? 'Satélite' : 'Padrão',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_routePoints.length >= 2)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1115).withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _cyanAccent.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _toggleReplay,
                      icon: Icon(
                        _isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
                        color: _cyanAccent,
                        size: 32,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Text(
                                curTs != null
                                    ? DateFormat('dd/MM HH:mm:ss').format(curTs.toLocal())
                                    : 'Replay do Trajeto',
                                style: GoogleFonts.jetBrainsMono(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '$curSpd km/h',
                                style: GoogleFonts.inter(
                                  color: _emeraldAccent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: _replayIndex.toDouble().clamp(0, (_routePoints.length - 1).toDouble()),
                            min: 0,
                            max: (_routePoints.length - 1).toDouble(),
                            activeColor: _cyanAccent,
                            inactiveColor: Colors.white12,
                            onChanged: (v) {
                              setState(() => _replayIndex = v.round());
                            },
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        setState(() {
                          _replaySpeed = _replaySpeed == 1
                              ? 2
                              : _replaySpeed == 2
                                  ? 5
                                  : 1;
                        });
                        if (_isPlaying) {
                          _stopReplay();
                          _toggleReplay();
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _cyanAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_replaySpeed}x',
                          style: GoogleFonts.inter(
                            color: _cyanAccent,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _vehicleThumb(String imgUrl, {double size = 40}) {
    Widget fallbackIcon() => Container(
          width: size,
          height: size,
          color: _cyanAccent.withValues(alpha: 0.10),
          alignment: Alignment.center,
          child: Icon(
            Icons.two_wheeler_rounded,
            color: _cyanAccent,
            size: size * 0.55,
          ),
        );

    Widget assetFallback() => Image.asset(
          'assets/MOTOS/broz2016.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => fallbackIcon(),
        );

    if (imgUrl.isEmpty) return assetFallback();
    return Image.network(
      imgUrl,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => assetFallback(),
    );
  }

  double _tripDistanceKm(Map<String, dynamic> t, DateTime? st, DateTime? et) {
    final direct = ((t['distanceKm'] ?? t['distance_km'] ?? 0) as num).toDouble();
    if (direct > 0) return direct;
    if (st == null || et == null || _routePoints.length < 2) return 0;

    double meters = 0;
    LatLng? prev;
    for (final p in _routePoints) {
      final ts = _parseTs(p['timestamp'] ?? p['created_at'] ?? p['serverTime'] ?? p['time']);
      if (ts == null || ts.isBefore(st) || ts.isAfter(et)) continue;
      final ll = _toLatLng(p);
      if (ll == null) continue;
      if (prev != null) {
        meters += _haversineMeters(prev, ll);
      }
      prev = ll;
    }
    return meters / 1000.0;
  }

  DateTime? _parseTs(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) {
      final n = raw.toInt();
      if (n <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(n < 1000000000000 ? n * 1000 : n);
    }
    return DateTime.tryParse(raw.toString());
  }
}

class _HistKpi extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final IconData icon;
  final Color color;

  const _HistKpi({
    required this.label,
    required this.value,
    required this.sub,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10.5), overflow: TextOverflow.ellipsis),
                Text(value, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                Text(sub, style: TextStyle(color: color.withValues(alpha: 0.85), fontSize: 10, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
