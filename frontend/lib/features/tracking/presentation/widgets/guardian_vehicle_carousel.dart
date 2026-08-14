import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../domain/tracking_provider.dart';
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
  static const double _cardWidthWithMargin = 336.0; // 320 card width + 16 margin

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
    final asyncTrackers = ref.watch(trackingStreamProvider);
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
    final isConnected = tracker?.status == 'online';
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
      height: 220,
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
            _buildVehicleCard(
              brand: brand,
              model: model,
              isConnected: isConnected,
              imagePath: imagePath,
              summary: dailySummary,
            ),
            _buildTelemetryAndLockCard(
              tracker: tracker,
              isConnected: isConnected,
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
          ],
        ),
      ),
    );
  }


  Widget _buildVehicleCard({
    required String brand,
    required String model,
    required bool isConnected,
    required String imagePath,
    required DailySummary summary,
  }) {
    final statusColor = isConnected ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    final statusText = isConnected ? 'Conectada' : 'Desconectada';

    return Container(
      width: 320,
      margin: const EdgeInsets.only(right: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C), // Fundo escuro igual aos outros cards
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
      ),
      child: Stack(
        children: [
          // Vehicle Image (Top-Right side, elegant layout)
          Positioned(
            top: 20,
            right: 0,
            child: !imagePath.startsWith('assets/') 
              ? Image.network(
                  normalizeUrl(imagePath),
                  width: 135,
                  height: 90,
                  fit: BoxFit.contain,
                )
              : Image.asset(
                  imagePath,
                  width: 135,
                  height: 90, 
                  fit: BoxFit.contain,
                ),
          ),
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top: Brand, Model & Status
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1.5),
                          ),
                          child: const Center(
                            child: Icon(Icons.motorcycle, size: 10, color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          brand,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      model,
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Connection Status Chip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: statusColor.withValues(alpha: 0.25), width: 0.8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: statusColor, 
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            statusText,
                            style: GoogleFonts.inter(
                              color: statusColor,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Bottom: Compact Summary Panel (Resumo do Dia)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.02),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildCompactSummaryItem('Distância', '${summary.distance}', 'km', Icons.route),
                      _buildCompactSummaryItem('Tempo Uso', summary.usageTime, '', Icons.timer),
                      _buildCompactSummaryItem('Vel. Máx', '${summary.maxSpeed}', 'km/h', Icons.speed),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactSummaryItem(String label, String value, String suffix, IconData icon) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: const Color(0xFF3B82F6), size: 14),
        const SizedBox(width: 4),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value, 
                  style: GoogleFonts.inter(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)
                ),
                if (suffix.isNotEmpty) ...[
                  const SizedBox(width: 1),
                  Text(
                    suffix, 
                    style: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.5), fontSize: 8)
                  ),
                ],
              ],
            ),
            Text(
              label, 
              style: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.4), fontSize: 8)
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTelemetryAndLockCard({
    required TrackerModel? tracker,
    required bool isConnected,
    required int speed,
    required int batteryLevel,
    required String gsmSignal,
    required bool isLocked,
  }) {
    final statusColor = isLocked ? const Color(0xFFEF4444) : const Color(0xFF10B981);
    final statusText = isLocked ? 'BLOQUEADO' : 'PRONTO';
    final statusIcon = isLocked ? Icons.lock : Icons.lock_open;
    final isIgnitionOn = tracker?.ignition ?? false;
    
    Color batteryColor = batteryLevel > 50 ? const Color(0xFF10B981) : const Color(0xFFF59E0B);
    if (batteryLevel < 20) batteryColor = const Color(0xFFEF4444);

    return Container(
      width: 320,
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
      ),
      child: Stack(
        children: [
          // Background Glow based on engine lock status
          Positioned(
            top: -50,
            right: -50,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: statusColor.withValues(alpha: 0.05),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top Row: Title & Engine State Chip
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF00F0FF).withValues(alpha: 0.2),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        'TELEMETRIA & MOTOR',
                        style: GoogleFonts.inter(
                          color: const Color(0xFF00F0FF),
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    // Motor State Chip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.2),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(statusIcon, color: statusColor, size: 10),
                          const SizedBox(width: 4),
                          Text(
                            statusText,
                            style: GoogleFonts.inter(
                              color: statusColor,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Center: Speed (Left) & Telemetry Details (Right)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Speed Indicator
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$speed',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 44,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -1.5,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Text(
                            'km/h',
                            style: GoogleFonts.inter(
                              color: Colors.white.withValues(alpha: 0.6),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    
                    // Compact Telemetry Info (Battery + GSM)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // Battery Info
                        Row(
                          children: [
                            Icon(Icons.battery_charging_full, color: batteryColor, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              '$batteryLevel%',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        // GSM Signal
                        Row(
                          children: [
                            const Icon(Icons.signal_cellular_alt, color: Color(0xFFA855F7), size: 14),
                            const SizedBox(width: 4),
                            Text(
                              gsmSignal,
                              style: GoogleFonts.inter(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        // Ignição (Ligado/Desligado)
                        Row(
                          children: [
                            Icon(
                              Icons.key_rounded,
                              color: isIgnitionOn ? const Color(0xFF10B981) : Colors.white.withValues(alpha: 0.4),
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isIgnitionOn ? 'Ligado' : 'Desligado',
                              style: GoogleFonts.inter(
                                color: isIgnitionOn ? const Color(0xFF10B981) : Colors.white.withValues(alpha: 0.6),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),

                // Bottom: Action Lock/Unlock Button
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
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
                      borderRadius: BorderRadius.circular(16),
                      child: Ink(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_isSending)
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            else
                              Icon(
                                isLocked ? Icons.power_settings_new : Icons.block, 
                                color: Colors.white.withValues(alpha: 0.7), 
                                size: 16,
                              ),
                            const SizedBox(width: 8),
                            Text(
                              isLocked ? 'Desbloquear Veículo' : 'Bloquear Veículo',
                              style: GoogleFonts.inter(
                                color: Colors.white.withValues(alpha: 0.9),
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
        statusText = 'GPS ON • Movendo';
      } else {
        statusText = 'GPS ON • Parado';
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
            // Top Row: Title & GPS Status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFA855F7).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFA855F7).withValues(alpha: 0.25),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    'LOCALIZAÇÃO INTEGRADA',
                    style: GoogleFonts.inter(
                      color: const Color(0xFFD8B4FE),
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                // GPS Status Chip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.25),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(statusIcon, color: statusColor, size: 10),
                      const SizedBox(width: 4),
                      Text(
                        statusText,
                        style: GoogleFonts.inter(
                          color: statusColor,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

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










}
