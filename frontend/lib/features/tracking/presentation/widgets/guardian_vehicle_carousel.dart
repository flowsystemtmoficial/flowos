import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    final selectedId = ref.watch(selectedTrackerIdProvider);
    final trackers = ref.watch(mergedTrackingStreamProvider).valueOrNull ?? [];
    final tracker = pickActiveTracker(trackers, selectedId);
    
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
    final dailySummary = ref.watch(dailySummaryProvider);
    final imagePath = tracker?.imageUrl ?? 'assets/MOTOS/broz2016.png';

    return SizedBox(
      height: 318,
      child: _buildCommandCockpitCard(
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
      width: double.infinity,
      height: 318,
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

}
