import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../domain/tracking_provider.dart';
import '../../data/tracking_sse_service.dart';
import '../../../../core/theme/flow_theme.dart';
import '../../../../core/network/convex_client.dart';
import '../../../../core/utils/url_helper.dart';

class GuardianVehicleCarousel extends ConsumerStatefulWidget {
  const GuardianVehicleCarousel({super.key});

  @override
  ConsumerState<GuardianVehicleCarousel> createState() => _GuardianVehicleCarouselState();
}

class _GuardianVehicleCarouselState extends ConsumerState<GuardianVehicleCarousel> {
  late final ScrollController _scrollController;
  Timer? _timer;
  static const double _cardWidthWithMargin = 356.0; // 340 card width + 16 margin

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _startAutoPlay();
  }

  void _startAutoPlay() {
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!mounted || !_scrollController.hasClients) return;

      final maxScroll = _scrollController.position.maxScrollExtent;
      final currentOffset = _scrollController.offset;

      double targetOffset = currentOffset + _cardWidthWithMargin;

      // Se chegamos no final (ou muito perto dele), volta para o início
      if (currentOffset >= maxScroll - 10) {
        targetOffset = 0.0;
      } else if (targetOffset > maxScroll) {
        targetOffset = maxScroll;
      }

      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  bool _isSending = false;

  Future<void> _sendCommand(TrackerModel tracker, {
    required String type, 
    required String label,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: FlowTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Confirmar $label', style: const TextStyle(color: Colors.white)),
        content: Text(
          'Deseja enviar o comando de $label para o veículo ${tracker.plate}?',
          style: const TextStyle(color: FlowTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: type == 'block_engine' ? FlowTheme.errorRed : const Color(0xFF00F0FF),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              label,
              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isSending = true);

    try {
      final convex = ref.read(convexClientProvider);
      
      await convex.mutation('gt_commands:send', {
        'trackerId': tracker.id,
        'commandType': type,
        'notes': 'Enviado via App Cliente (Painel Principal)',
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Comando $label enviado!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao enviar comando: $e'), 
            backgroundColor: FlowTheme.errorRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncTrackers = ref.watch(installedTrackingStreamProvider);
    final trackers = asyncTrackers.valueOrNull ?? [];
    final selectedId = ref.watch(selectedTrackerIdProvider);
    
    TrackerModel? tracker;
    if (trackers.isNotEmpty) {
      if (selectedId != null) {
        tracker = trackers.firstWhere(
          (t) => t.id == selectedId,
          orElse: () => trackers.first,
        );
      } else {
        tracker = trackers.first;
      }
    }
    
    final brand = tracker?.brand ?? 'Desconhecida';
    final model = tracker?.vehicleModel ?? 'Desconhecido';
    final plate = tracker?.plate ?? '---';
    final isConnected = tracker?.status == 'online' || tracker?.status == 'sleeping';
    final speed = tracker?.speed.toInt() ?? 0;
    final batteryLevel = tracker?.batteryLevel ?? 100;
    final signalStrength = tracker?.signalStrength;
    final gsmSignal = signalStrength == null
        ? (isConnected ? 'Bom' : 'Sem Sinal')
        : (signalStrength >= 4 ? 'Excelente' : (signalStrength >= 2 ? 'Bom' : 'Fraco'));
    final isLocked = tracker?.isBlocked ?? false;
    
    String timeStr = 'Desconhecido';
    if (tracker?.lastSeenAt != null) {
      final dt = DateTime.fromMillisecondsSinceEpoch(tracker!.lastSeenAt!);
      timeStr = DateFormat("dd/MM/yyyy, HH:mm").format(dt);
    }
    
    final lat = tracker?.latitude ?? 0.0;
    final lng = tracker?.longitude ?? 0.0;
    final coordinates = '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';

    String addressText = 'Buscando endereço...';
    if (lat != 0.0 && lng != 0.0) {
      final addressAsync = ref.watch(geocodeProvider((latitude: lat, longitude: lng)));
      addressText = addressAsync.when(
        data: (addr) => addr,
        loading: () => 'Buscando endereço...',
        error: (err, stack) => 'Erro ao obter endereço',
      );
    } else {
      addressText = 'Sem sinal GPS';
    }
    
    final dailySummary = ref.watch(dailySummaryProvider);
    final imagePath = tracker?.imageUrl ?? 'assets/MOTOS/broz2016.png';

    return SizedBox(
      height: 318,
      child: NotificationListener<ScrollNotification>(
        onNotification: (ScrollNotification notification) {
          if (notification is ScrollStartNotification) {
            _timer?.cancel();
          } else if (notification is ScrollEndNotification) {
            _startAutoPlay();
          }
          return false;
        },
        child: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          children: [
            _buildCommandCockpitCard(
              tracker: tracker,
              brand: brand,
              model: model,
              plate: plate,
              isConnected: isConnected,
              imagePath: imagePath,
              summary: dailySummary,
              speed: speed,
              batteryLevel: batteryLevel,
              gsmSignal: gsmSignal,
              isLocked: isLocked,
            ),
            _buildUnifiedLocationCard(
              tracker: tracker,
              isConnected: isConnected,
              time: timeStr,
              address: addressText,
              coordinates: coordinates,
              lat: lat,
              lng: lng,
            ),
            _buildAlertsCard(),
          ],
        ),
      ),
    );
  }


  Widget _buildCommandCockpitCard({
    required TrackerModel? tracker,
    required String brand,
    required String model,
    required String plate,
    required bool isConnected,
    required String imagePath,
    required DailySummary summary,
    required int speed,
    required int batteryLevel,
    required String gsmSignal,
    required bool isLocked,
  }) {
    const cyan = Color(0xFF00F0FF);
    final lockColor = isLocked ? const Color(0xFFEF4444) : const Color(0xFF10B981);
    final connectionColor = isConnected ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    final isIgnitionOn = tracker?.ignition ?? false;
    final isSleeping = tracker?.status == 'sleeping';

    Color batteryColor = batteryLevel > 50 ? const Color(0xFF10B981) : const Color(0xFFF59E0B);
    if (batteryLevel < 20) batteryColor = const Color(0xFFEF4444);

    final speedRatio = (speed / 120.0).clamp(0.0, 1.0);

    return Container(
      width: 340,
      height: 318,
      margin: const EdgeInsets.only(right: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cyan.withValues(alpha: 0.18), width: 1),
        boxShadow: [
          BoxShadow(
            color: cyan.withValues(alpha: 0.08),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // Fundo gradiente cockpit
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF0D1117),
                      const Color(0xFF16161C),
                      lockColor.withValues(alpha: 0.06),
                    ],
                  ),
                ),
              ),
            ),
            // Grid sutil HUD (linhas decorativas via gradiente)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        cyan.withValues(alpha: 0.03),
                        Colors.transparent,
                        Colors.transparent,
                      ],
                      stops: const [0, 0.4, 1],
                    ),
                  ),
                ),
              ),
            ),
            // Glow lateral cyan
            Positioned(
              left: -40,
              top: 40,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cyan.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header: identidade + chips de status ──
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              plate.toUpperCase(),
                              style: GoogleFonts.jetBrainsMono(
                                color: cyan,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              brand,
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              model,
                              style: GoogleFonts.inter(
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _cockpitChip(
                            label: isSleeping ? 'Descanso' : (isConnected ? 'Online' : 'Offline'),
                            color: isSleeping ? const Color(0xFFF59E0B) : connectionColor,
                            icon: isSleeping ? Icons.bedtime_rounded : Icons.circle,
                          ),
                          const SizedBox(height: 8),
                          _cockpitChip(
                            label: isLocked ? 'Bloqueado' : 'Liberado',
                            color: lockColor,
                            icon: isLocked ? Icons.lock : Icons.lock_open,
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // ── Corpo: moto + velocímetro + telemetria ──
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Veículo com anel neon
                        SizedBox(
                          width: 92,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final ringSize = (constraints.maxHeight * 0.88).clamp(56.0, 76.0);
                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: ringSize,
                                    height: ringSize,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: (isIgnitionOn ? cyan : Colors.white24).withValues(alpha: 0.5),
                                        width: 1.5,
                                      ),
                                      boxShadow: isIgnitionOn
                                          ? [BoxShadow(color: cyan.withValues(alpha: 0.25), blurRadius: 12)]
                                          : null,
                                    ),
                                  ),
                                  !imagePath.startsWith('assets/')
                                      ? Image.network(
                                          normalizeUrl(imagePath),
                                          width: ringSize * 0.95,
                                          height: ringSize * 0.65,
                                          fit: BoxFit.contain,
                                        )
                                      : Image.asset(
                                          imagePath,
                                          width: ringSize * 0.95,
                                          height: ringSize * 0.65,
                                          fit: BoxFit.contain,
                                        ),
                                ],
                              );
                            },
                          ),
                        ),

                        const SizedBox(width: 4),

                        // Velocímetro circular — escala com o espaço disponível
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final gaugeSize = (constraints.maxHeight * 0.92).clamp(52.0, 80.0);
                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  SizedBox(
                                    width: gaugeSize,
                                    height: gaugeSize,
                                    child: CircularProgressIndicator(
                                      value: speedRatio,
                                      strokeWidth: 3,
                                      backgroundColor: Colors.white.withValues(alpha: 0.06),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        speed > 80 ? const Color(0xFFEF4444) : cyan,
                                      ),
                                    ),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '$speed',
                                          style: GoogleFonts.jetBrainsMono(
                                            color: Colors.white,
                                            fontSize: 26,
                                            fontWeight: FontWeight.bold,
                                            height: 1,
                                          ),
                                        ),
                                        Text(
                                          'km/h',
                                          style: GoogleFonts.inter(
                                            color: Colors.white.withValues(alpha: 0.45),
                                            fontSize: 9,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),

                        // Telemetria compacta
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _telemetryRow(Icons.battery_charging_full, '$batteryLevel%', batteryColor),
                              const SizedBox(height: 10),
                              _telemetryRow(Icons.signal_cellular_alt, gsmSignal, const Color(0xFFA855F7)),
                              const SizedBox(height: 10),
                              _telemetryRow(
                                Icons.key_rounded,
                                isIgnitionOn ? 'Ligado' : 'Desligado',
                                isIgnitionOn ? const Color(0xFF10B981) : Colors.white38,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ── Resumo do dia (faixa integrada) ──
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: _summaryPill('${summary.distance} km', 'Hoje', Icons.route)),
                        Container(width: 1, height: 28, color: Colors.white.withValues(alpha: 0.08)),
                        Expanded(child: _summaryPill(summary.usageTime, 'Uso', Icons.timer_outlined)),
                        Container(width: 1, height: 28, color: Colors.white.withValues(alpha: 0.08)),
                        Expanded(child: _summaryPill('${summary.maxSpeed}', 'Máx', Icons.speed)),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ── Ação de bloqueio ──
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: tracker == null || _isSending
                            ? null
                            : () => _sendCommand(
                                  tracker,
                                  type: isLocked ? 'unblock_engine' : 'block_engine',
                                  label: isLocked ? 'Desbloquear Veículo' : 'Bloquear Veículo',
                                ),
                        child: Ink(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: isLocked
                                  ? [lockColor.withValues(alpha: 0.2), lockColor.withValues(alpha: 0.08)]
                                  : [Colors.white.withValues(alpha: 0.06), Colors.white.withValues(alpha: 0.02)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isLocked ? lockColor.withValues(alpha: 0.35) : Colors.white.withValues(alpha: 0.08),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_isSending)
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              else
                                Icon(
                                  isLocked ? Icons.power_settings_new : Icons.block,
                                  color: isLocked ? lockColor : Colors.white70,
                                  size: 15,
                                ),
                              const SizedBox(width: 8),
                              Text(
                                isLocked ? 'Desbloquear Veículo' : 'Bloquear Veículo',
                                style: GoogleFonts.inter(
                                  color: isLocked ? lockColor : Colors.white.withValues(alpha: 0.9),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cockpitChip({required String label, required Color color, required IconData icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 8, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.inter(color: color, fontSize: 8, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _telemetryRow(IconData icon, String value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 6),
        Text(
          value,
          style: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.85), fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _summaryPill(String value, String label, IconData icon) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: const Color(0xFF00F0FF).withValues(alpha: 0.7)),
            const SizedBox(width: 5),
            Text(
              value,
              style: GoogleFonts.jetBrainsMono(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.35), fontSize: 9),
        ),
      ],
    );
  }

  Widget _buildUnifiedLocationCard({
    required TrackerModel? tracker,
    required bool isConnected,
    required String time,
    required String address,
    required String coordinates,
    required double lat,
    required double lng,
  }) {
    final gpsOn = tracker?.status == 'online';
    final isMoving = gpsOn && tracker!.speed > 2;

    String statusText = 'GPS OFF';
    Color statusColor = const Color(0xFFEF4444);
    IconData statusIcon = Icons.gps_off;

    if (gpsOn) {
      statusColor = const Color(0xFF10B981);
      statusIcon = Icons.gps_fixed;
      if (isMoving) {
        statusText = 'MOVENDO';
      } else {
        statusText = 'PARADO';
      }
    }

    final imageAsync = ref.watch(streetViewImageProvider((latitude: lat, longitude: lng)));
    final imageUrl = imageAsync.when(
      data: (url) => url,
      loading: () => 'https://images.unsplash.com/photo-1494522855154-9297ac14b55f?q=80&w=600&auto=format&fit=crop',
      error: (err, stack) => 'https://images.unsplash.com/photo-1494522855154-9297ac14b55f?q=80&w=600&auto=format&fit=crop',
    );

    final displayAddress = address.isNotEmpty ? address : 'Buscando endereço...';

    return Container(
      width: 320,
      height: 318,
      margin: const EdgeInsets.only(right: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
        image: DecorationImage(
          image: imageUrl.startsWith('http')
              ? NetworkImage(normalizeUrl(imageUrl)) as ImageProvider
              : const AssetImage('assets/capas/guardian/cover_settings.jpg'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: 0.72), BlendMode.darken),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [

            // Center: Real Address and Metadata
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayAddress,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.access_time, color: Colors.white.withValues(alpha: 0.5), size: 12),
                    const SizedBox(width: 4),
                    Text(
                      time,
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(Icons.my_location, color: Colors.white.withValues(alpha: 0.5), size: 12),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        coordinates,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // Bottom Action Bar: Side-by-side action buttons
            Row(
              children: [
                // Button 1: Ver no Mapa
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => context.push('/map'),
                        child: Ink(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.map, color: Colors.white70, size: 14),
                              const SizedBox(width: 6),
                              Text(
                                'Ver no Mapa',
                                style: GoogleFonts.inter(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Button 2: Street View
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: lat == 0.0 && lng == 0.0
                            ? null
                            : () async {
                                final url = Uri.parse('https://www.google.com/maps/@?api=1&map_action=pano&viewpoint=$lat,$lng');
                                if (await canLaunchUrl(url)) {
                                  await launchUrl(url, mode: LaunchMode.externalApplication);
                                }
                              },
                        child: Ink(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.streetview, color: Colors.white70, size: 14),
                              const SizedBox(width: 6),
                              Text(
                                'Street View',
                                style: GoogleFonts.inter(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  String _formatAlertAgo(int timestampMs) {
    final diff = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(timestampMs));
    if (diff.inMinutes < 1) return 'agora';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }

  Color _alertSeverityColor(String severity) {
    switch (severity) {
      case 'critical':
        return const Color(0xFFEF4444);
      case 'warning':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF00F0FF);
    }
  }

  ({IconData icon, String label}) _alertTypeMeta(String alertType) {
    switch (alertType) {
      case 'ignition_on':
        return (icon: Icons.power_settings_new, label: 'Ignição ligada');
      case 'ignition_off':
        return (icon: Icons.power_off, label: 'Ignição desligada');
      case 'speed':
      case 'speed_exceeded':
        return (icon: Icons.speed, label: 'Velocidade');
      case 'fence_enter':
      case 'geofence_enter':
        return (icon: Icons.login, label: 'Entrada na cerca');
      case 'fence_exit':
      case 'geofence_exit':
        return (icon: Icons.logout, label: 'Saída da cerca');
      case 'sos':
        return (icon: Icons.sos, label: 'SOS');
      case 'low_battery':
        return (icon: Icons.battery_alert, label: 'Bateria baixa');
      case 'power_cut':
        return (icon: Icons.power_off, label: 'Energia cortada');
      case 'tow':
        return (icon: Icons.local_shipping, label: 'Reboque');
      case 'signal_lost':
        return (icon: Icons.signal_cellular_off, label: 'Sinal perdido');
      default:
        return (icon: Icons.notifications_none, label: 'Alerta');
    }
  }

  Widget _buildAlertsCard() {
    const accent = Color(0xFFF59E0B);
    final alertsAsync = ref.watch(recentAlertsProvider);
    final trackers = ref.watch(mergedTrackingStreamProvider).valueOrNull ?? [];
    final lastUpdate = trackers.isNotEmpty
        ? trackers.map((t) => t.lastSeenAt ?? 0).reduce((a, b) => a > b ? a : b)
        : null;

    return Container(
      width: 340,
      height: 318,
      margin: const EdgeInsets.only(right: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accent.withValues(alpha: 0.22), width: 1),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.1),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF0D1117),
                      const Color(0xFF16161C),
                      accent.withValues(alpha: 0.08),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: -40,
              right: -20,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accent.withValues(alpha: 0.15),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              accent.withValues(alpha: 0.25),
                              accent.withValues(alpha: 0.08),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: accent.withValues(alpha: 0.35)),
                        ),
                        child: const Icon(Icons.notifications_active_rounded, color: accent, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Central de Alertas',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              'Eventos do veículo em tempo real',
                              style: GoogleFonts.inter(
                                color: Colors.white.withValues(alpha: 0.4),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      alertsAsync.maybeWhen(
                        data: (alerts) {
                          if (alerts.isEmpty) return const SizedBox.shrink();
                          final critical = alerts.where((a) => a.severity == 'critical').length;
                          final badgeColor = critical > 0 ? const Color(0xFFEF4444) : accent;
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
                            ),
                            child: Text(
                              '${alerts.length}',
                              style: GoogleFonts.jetBrainsMono(
                                color: badgeColor,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        },
                        orElse: () => const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: alertsAsync.when(
                      loading: () => Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: accent.withValues(alpha: 0.8),
                          ),
                        ),
                      ),
                      error: (_, __) => _alertsEmptyState(accent, 'Não foi possível carregar alertas'),
                      data: (alerts) {
                        if (alerts.isEmpty) {
                          return _alertsEmptyState(accent, 'Nenhum alerta recente');
                        }
                        return ListView.separated(
                          padding: EdgeInsets.zero,
                          physics: const BouncingScrollPhysics(),
                          itemCount: alerts.take(4).length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final alert = alerts[index];
                            final severityColor = _alertSeverityColor(alert.severity);
                            final meta = _alertTypeMeta(alert.alertType);
                            return Container(
                              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: severityColor.withValues(alpha: 0.18)),
                              ),
                              child: IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Container(
                                      width: 3,
                                      decoration: BoxDecoration(
                                        color: severityColor,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: severityColor.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: severityColor.withValues(alpha: 0.25)),
                                      ),
                                      child: Icon(meta.icon, size: 16, color: severityColor),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            meta.label,
                                            style: GoogleFonts.inter(
                                              color: Colors.white.withValues(alpha: 0.9),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            alert.message,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              color: Colors.white.withValues(alpha: 0.55),
                                              fontSize: 10,
                                              height: 1.3,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.05),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        _formatAlertAgo(alert.createdAt),
                                        style: GoogleFonts.jetBrainsMono(
                                          color: Colors.white.withValues(alpha: 0.45),
                                          fontSize: 9,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.sync, size: 11, color: Colors.white.withValues(alpha: 0.3)),
                      const SizedBox(width: 5),
                      Text(
                        lastUpdate != null
                            ? 'Telemetria ${_formatAlertAgo(lastUpdate)} atrás'
                            : 'Aguardando telemetria',
                        style: GoogleFonts.inter(
                          color: Colors.white.withValues(alpha: 0.35),
                          fontSize: 10,
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => context.push('/geofences'),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Áreas seguras',
                              style: GoogleFonts.inter(
                                color: accent.withValues(alpha: 0.85),
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Icon(Icons.chevron_right, size: 14, color: accent.withValues(alpha: 0.85)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _alertsEmptyState(Color accent, String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.08),
              border: Border.all(color: accent.withValues(alpha: 0.2)),
            ),
            child: Icon(Icons.verified_user_outlined, color: accent.withValues(alpha: 0.7), size: 28),
          ),
          const SizedBox(height: 12),
          Text(
            'Tudo tranquilo',
            style: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
          ),
        ],
      ),
    );
  }
}
