import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/widgets/flow_header.dart';
import '../domain/tracking_provider.dart';
import 'route_detail_screen.dart'; // Vamos criar esta tela a seguir

class GuardianHistoryScreen extends ConsumerStatefulWidget {
  const GuardianHistoryScreen({super.key});

  @override
  ConsumerState<GuardianHistoryScreen> createState() => _GuardianHistoryScreenState();
}

class _GuardianHistoryScreenState extends ConsumerState<GuardianHistoryScreen> {
  @override
  Widget build(BuildContext context) {
    final period = ref.watch(historyPeriodProvider);
    final customDate = ref.watch(customHistoryDateProvider);
    final tripsAsync = ref.watch(vehicleTripsProvider);
    final trackersAsync = ref.watch(installedTrackingStreamProvider);
    final selectedId = ref.watch(selectedTrackerIdProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: FlowHeader(
        title: 'HISTÓRICO',
        icon: Icons.history_rounded,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: Stack(
        children: [
          // Background Gradient (Glow)
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF00F0FF).withValues(alpha: 0.05),
              ),
            ),
          ),
          
          Column(
            children: [
              const SizedBox(height: kToolbarHeight + 40),
              
              // Seletor de Período
              _buildPeriodSelector(period, customDate),
              
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Row(
                  children: [
                    Icon(Icons.route_outlined, color: Color(0xFF00F0FF), size: 18),
                    SizedBox(width: 8),
                    Text(
                      'DIÁRIO DE VIAGENS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              // Lista de Viagens
              Expanded(
                child: tripsAsync.when(
                  data: (trips) {
                    if (trips.isEmpty) {
                      return _buildEmptyState('Nenhuma rota encontrada neste período.');
                    }
                    
                    final tracker = trackersAsync.maybeWhen(
                      data: (list) => list.firstWhere((t) => t.id == selectedId, orElse: () => list.first),
                      orElse: () => null,
                    );

                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                      itemCount: trips.length,
                      itemBuilder: (context, index) {
                        final trip = trips[index];
                        return _buildTripListItem(trip, tracker);
                      },
                    );
                  },
                  loading: () => const Center(child: CircularProgressIndicator(color: Color(0xFF00F0FF))),
                  error: (e, _) => _buildEmptyState('Erro ao carregar histórico.'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTripListItem(TripModel trip, TrackerModel? tracker) {
    final startTime = DateFormat('HH:mm').format(DateTime.fromMillisecondsSinceEpoch(trip.startTime));
    final endTime = trip.endTime != null 
        ? DateFormat('HH:mm').format(DateTime.fromMillisecondsSinceEpoch(trip.endTime!)) 
        : 'Em curso';
    
    final duration = trip.endTime != null 
        ? ((trip.endTime! - trip.startTime) / 60000).round()
        : ((DateTime.now().millisecondsSinceEpoch - trip.startTime) / 60000).round();

    // Gerar URL do mapa estático
    const apiKey = 'AIzaSyDMd6E1EffyWCQG9lCOrnRxI3hB_r5WzSA';
    String mapUrl = '';
    if (trip.startLatitude != null && trip.startLongitude != null) {
      final startMarker = 'markers=color:green%7Clabel:A%7C${trip.startLatitude},${trip.startLongitude}';
      final endMarker = trip.endLatitude != null && trip.endLongitude != null
          ? '&markers=color:red%7Clabel:B%7C${trip.endLatitude},${trip.endLongitude}'
          : '';
      final pathLine = trip.endLatitude != null && trip.endLongitude != null
          ? '&path=color:0x00f0ff|weight:4|${trip.startLatitude},${trip.startLongitude}|${trip.endLatitude},${trip.endLongitude}'
          : '';
      mapUrl = 'https://maps.googleapis.com/maps/api/staticmap?size=600x250&maptype=satellite&$startMarker$endMarker$pathLine&key=$apiKey';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: FlowTheme.surface.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      clipBehavior: Clip.antiAlias, // Garante que a imagem siga o border radius do card
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (tracker != null) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => RouteDetailScreen(trip: trip, tracker: tracker),
                ),
              );
            }
          },
          borderRadius: BorderRadius.circular(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Mapa de Capa
              if (mapUrl.isNotEmpty)
                Container(
                  height: 150,
                  decoration: const BoxDecoration(
                    color: Colors.black12,
                  ),
                  child: Image.network(
                    mapUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: Colors.white.withValues(alpha: 0.02),
                      child: const Center(
                        child: Icon(Icons.map_outlined, color: Colors.white24, size: 40),
                      ),
                    ),
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: Colors.white.withValues(alpha: 0.02),
                        child: const Center(
                          child: CircularProgressIndicator(color: Color(0xFF00F0FF), strokeWidth: 2),
                        ),
                      );
                    },
                  ),
                )
              else
                Container(
                  height: 120,
                  color: Colors.white.withValues(alpha: 0.02),
                  child: const Center(
                    child: Icon(Icons.map_outlined, color: Colors.white24, size: 40),
                  ),
                ),
              
              // Informações da Viagem
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Indicador de Viagem
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.navigation_rounded, color: Color(0xFF00F0FF), size: 20),
                    ),
                    const SizedBox(width: 14),
                    
                    // Horário e Detalhes
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$startTime - $endTime',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _buildMiniBadge(Icons.timer_outlined, '${duration}min'),
                              const SizedBox(width: 16),
                              _buildMiniBadge(Icons.straighten_rounded, '${(trip.distance / 1000).toStringAsFixed(1)} km'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    
                    // Botão Ir
                    const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white24, size: 16),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniBadge(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 12, color: Colors.white38),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11)),
      ],
    );
  }

  Widget _buildPeriodSelector(HistoryPeriod period, DateTime? customDate) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          _buildChip('Hoje', period == HistoryPeriod.today, () {
            ref.read(historyPeriodProvider.notifier).state = HistoryPeriod.today;
            ref.invalidate(vehicleTripsProvider);
          }),
          const SizedBox(width: 8),
          _buildChip('Ontem', period == HistoryPeriod.yesterday, () {
            ref.read(historyPeriodProvider.notifier).state = HistoryPeriod.yesterday;
            ref.invalidate(vehicleTripsProvider);
          }),
          const SizedBox(width: 8),
          _buildChip('Calendário', period == HistoryPeriod.custom, () async {
            final now = DateTime.now();
            final firstAvailableDate = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 7));
            final picked = await showDatePicker(
              context: context, 
              initialDate: now, 
              firstDate: firstAvailableDate, 
              lastDate: now
            );
            if (picked != null) {
              ref.read(customHistoryDateProvider.notifier).state = picked;
              ref.read(historyPeriodProvider.notifier).state = HistoryPeriod.custom;
              ref.invalidate(vehicleTripsProvider);
            }
          }),
        ],
      ),
    );
  }

  Widget _buildChip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF00F0FF).withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? const Color(0xFF00F0FF).withValues(alpha: 0.5) : Colors.transparent),
        ),
        child: Text(
          label, 
          style: TextStyle(
            color: selected ? const Color(0xFF00F0FF) : Colors.white54, 
            fontSize: 12, 
            fontWeight: FontWeight.bold
          )
        ),
      ),
    );
  }

  Widget _buildEmptyState(String msg) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.history_toggle_off_rounded, size: 64, color: Colors.white10),
          const SizedBox(height: 16),
          Text(msg, style: const TextStyle(color: Colors.white38)),
        ],
      ),
    );
  }
}
