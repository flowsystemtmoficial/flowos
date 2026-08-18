import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/widgets/flow_header.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/theme/flow_theme.dart';
import '../domain/tracking_provider.dart';

class GuardianVehiclesScreen extends ConsumerStatefulWidget {
  const GuardianVehiclesScreen({super.key});

  @override
  ConsumerState<GuardianVehiclesScreen> createState() => _GuardianVehiclesScreenState();
}

class _GuardianVehiclesScreenState extends ConsumerState<GuardianVehiclesScreen> {
  @override
  Widget build(BuildContext context) {
    final trackersAsync = ref.watch(trackingStreamProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: const FlowHeader(
        title: 'VEÍCULOS',
        icon: Icons.directions_car,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _TechGridPainter(),
            ),
          ),
          // Background Glows
          Positioned(
            top: -150,
            left: -50,
            child: Container(
              width: 350,
              height: 350,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF00E5FF).withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            right: -50,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF10B981).withValues(alpha: 0.04),
              ),
            ),
          ),

          SafeArea(
            child: trackersAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: Color(0xFF00E5FF)),
              ),
              error: (err, stack) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.wifi_off_rounded, color: Colors.redAccent, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      'Erro ao carregar frota:\n$err',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 16),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () => ref.invalidate(trackingStreamProvider),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tentar Novamente'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00E5FF),
                        foregroundColor: Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
              data: (trackers) {
                return Column(
                  children: [
                    const SizedBox(height: 20),
                    // Lista de Veículos
                    Expanded(
                      child: trackers.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.directions_car_filled_outlined,
                                      color: Colors.white.withValues(alpha: 0.15), size: 80),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Nenhum veículo encontrado.',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 16),
                                  ),
                                ],
                              ),
                            )
                          : Center(
                              child: Container(
                                constraints: const BoxConstraints(maxWidth: 1200),
                                child: GridView.builder(
                                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 80),
                                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 420,
                                    crossAxisSpacing: 20,
                                    mainAxisSpacing: 20,
                                    mainAxisExtent: 220,
                                  ),
                                  itemCount: trackers.length,
                                  itemBuilder: (context, index) {
                                    return _VehicleCard(tracker: trackers[index]);
                                  },
                                ),
                              ),
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CARD DE VEÍCULO DETALHADO E ANIMADO
// ─────────────────────────────────────────────────────────────────────────────
class _VehicleCard extends ConsumerWidget {
  final TrackerModel tracker;

  const _VehicleCard({required this.tracker});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = tracker;
    final imagePath = t.imageUrl ?? 'assets/MOTOS/broz2016.png';

    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = screenWidth < 420 ? screenWidth - 40 : 380.0;
    final textWidth = (cardWidth - 185.0).clamp(155.0, 220.0);
    
    // Identificação visual de moto vs carro
    final isMoto = t.vehicleModel.toLowerCase().contains('moto') ||
        t.brand.toLowerCase().contains('moto') ||
        t.model.toLowerCase().contains('crf') ||
        t.model.toLowerCase().contains('cg') ||
        t.model.toLowerCase().contains('honda cb');
    final vehicleIcon = isMoto ? Icons.motorcycle_rounded : Icons.directions_car_rounded;

    // ── Status tri-estado ────────────────────────────────────────────────────────
    // online   → verde   → Conectada
    // sleeping → âmbar   → Em Descanso  (ignição off, modo sleep normal)
    // offline  → vermelho→ Desconectada  (problema real)
    final bool isInstalled = t.lifecycleStatus == 'instalado';

    // ── Status tri-estado (ou quad-estado com Aguardando Instalação) ──────────────
    final Color statusColor;
    final String statusText;
    final IconData? statusIcon;

    if (!isInstalled) {
      statusColor = const Color(0xFF00E5FF); // ciano neon
      statusText = 'Aguardando Instalação';
      statusIcon = Icons.pending_actions_rounded;
    } else {
      statusColor = t.isOnline
          ? const Color(0xFF10B981)   // verde
          : t.isSleeping
              ? const Color(0xFFF59E0B) // âmbar
              : const Color(0xFFEF4444); // vermelho
      statusText = t.isOnline
          ? 'Conectada'
          : t.isSleeping
              ? 'Em Descanso'
              : 'Desconectada';
      statusIcon = t.isSleeping ? Icons.bedtime_rounded : null;
    }

    return Center(
      child: Container(
        width: cardWidth,
        height: 220,
        decoration: BoxDecoration(
          color: const Color(0xFF16161C), // Fundo escuro do Command Center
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
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              // ① InkWell de fundo — PRIMEIRO no Stack = menor prioridade no hit-test
              // Só recebe toque nas áreas não cobertas por widgets interativos que vêm depois
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      if (!isInstalled) {
                        ScaffoldMessenger.of(context).clearSnackBars();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text(
                              'Instalação Pendente. Este veículo ainda não possui um rastreador físico ativo.',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                            ),
                            backgroundColor: FlowTheme.surface,
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 4),
                          ),
                        );
                        return;
                      }
                      ref.read(selectedTrackerIdProvider.notifier).state = t.id;
                      final router = GoRouter.of(context);
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        router.push('/map');
                      });
                    },
                    borderRadius: BorderRadius.circular(24),
                    excludeFromSemantics: true,
                  ),
                ),
              ),

              // ② Conteúdo textual (IgnorePointer: não captura toques, passa para o InkWell)
              Positioned(
                top: 20,
                left: 20,
                child: IgnorePointer(
                  child: SizedBox(
                    width: textWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1.5),
                              ),
                              child: Center(
                                child: Icon(vehicleIcon, size: 14, color: Colors.white),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    t.brand,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    t.vehicleModel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: Colors.white.withValues(alpha: 0.6),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Placa Mercosul estilizada
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE5E7EB),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.black26, width: 0.8),
                          ),
                          child: Text(
                            t.plate,
                            style: GoogleFonts.shareTechMono(
                              color: Colors.black,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        // Status Conexão — tri-estado
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (statusIcon != null)
                              Icon(statusIcon, size: 10, color: statusColor)
                            else
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            const SizedBox(width: 6),
                            Text(
                              statusText,
                              style: GoogleFonts.inter(
                                color: statusColor.withValues(alpha: 0.9),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Imagem do Veículo flutuando no canto inferior direito (IgnorePointer: não captura toques)
              Positioned(
                bottom: 25,
                right: 25,
                child: IgnorePointer(
                  child: !imagePath.startsWith('assets/')
                      ? Image.network(
                          normalizeUrl(imagePath),
                          height: 145,
                          width: 190,
                          fit: BoxFit.contain,
                        )
                      : Image.asset(
                          imagePath,
                          height: 145,
                          width: 190,
                          fit: BoxFit.contain,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TechGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF007788).withValues(alpha: 0.04)
      ..strokeWidth = 1.0;

    const double step = 45.0;

    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
