import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';
import '../domain/tracking_provider.dart';

class GuardianCommandsScreen extends ConsumerStatefulWidget {
  const GuardianCommandsScreen({super.key});

  @override
  ConsumerState<GuardianCommandsScreen> createState() => _GuardianCommandsScreenState();
}

class _GuardianCommandsScreenState extends ConsumerState<GuardianCommandsScreen> {
  bool _isSending = false;

  Future<void> _sendCommand(TrackerModel tracker, {
    required String type, 
    required String label, 
    String? payload,
    bool requireConfirm = true,
  }) async {
    if (requireConfirm) {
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
              child: Text(label, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() => _isSending = true);

    try {
      final convex = ref.read(convexClientProvider);
      
      final Map<String, dynamic> args = {
        'trackerId': tracker.id,
        'commandType': type,
        'notes': 'Enviado via App Cliente',
      };
      
      if (payload != null) {
        args['payload'] = payload;
      }

      await convex.mutation('gt_commands:send', args);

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
          SnackBar(content: Text('Erro: $e'), backgroundColor: FlowTheme.errorRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trackingAsync = ref.watch(trackingStreamProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: FlowHeader(
        title: 'COMANDOS',
        icon: Icons.settings_remote,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: trackingAsync.when(
        data: (trackers) {
          if (trackers.isEmpty) {
            return const Center(
              child: Text('Nenhum veículo disponível.', style: TextStyle(color: FlowTheme.textSecondary)),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, kToolbarHeight + 40, 16, 100),
            itemCount: trackers.length,
            itemBuilder: (context, index) => _buildVehiclePanel(trackers[index]),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator(color: Color(0xFF007788))),
        error: (e, _) => Center(child: Text('Erro ao carrerar veículos', style: const TextStyle(color: Colors.white))),
      ),
    );
  }

  Widget _buildVehiclePanel(TrackerModel tracker) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0B0C10).withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // HEADER: Veículo e Status
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: tracker.ignition ? const Color(0xFF00F0FF).withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          Icons.directions_bike_rounded,
                          color: tracker.ignition ? const Color(0xFF00F0FF) : FlowTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tracker.plate, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                            Text('${tracker.brand} ${tracker.vehicleModel}'.toUpperCase(), style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 10, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text('IMEI: ${tracker.imei}', style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 9, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (tracker.isBlocked) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: FlowTheme.errorRed.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: FlowTheme.errorRed.withValues(alpha: 0.3)),
                              ),
                              child: const Text(
                                'BLOQUEADO',
                                style: TextStyle(color: FlowTheme.errorRed, fontSize: 9, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          _buildStatusBadge(tracker.status),
                        ],
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1, color: Colors.white10),

                // SEÇÃO 1: SEGURANÇA (BLOQUEIO)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildMainButton(
                          label: 'BLOQUEAR',
                          icon: Icons.power_settings_new_rounded,
                          color: FlowTheme.errorRed,
                          onTap: tracker.isBlocked
                              ? null
                              : () => _sendCommand(tracker, type: 'block_engine', label: 'Bloqueio do Motor'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildMainButton(
                          label: 'DESBLOQUEAR',
                          icon: Icons.lock_open_rounded,
                          color: Colors.green,
                          onTap: !tracker.isBlocked
                              ? null
                              : () => _sendCommand(tracker, type: 'unblock_engine', label: 'Desbloqueio do Motor'),
                        ),
                      ),
                    ],
                  ),
                ),

                // SEÇÃO 2: AÇÕES RÁPIDAS
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildMiniAction(
                        icon: Icons.gps_fixed, 
                        label: 'Localizar', 
                        onTap: () => _sendCommand(tracker, type: 'request_location', label: 'Localização Atual', requireConfirm: false),
                      ),
                      _buildMiniAction(
                        icon: Icons.restart_alt_rounded, 
                        label: 'Reiniciar', 
                        onTap: () => _sendCommand(tracker, type: 'reset_device', label: 'Reiniciar Rastreador'),
                      ),
                      _buildMiniAction(
                        icon: Icons.info_outline_rounded, 
                        label: 'Status', 
                        onTap: () => _sendCommand(tracker, type: 'custom', payload: 'STATUS#', label: 'Verificar Status', requireConfirm: false),
                      ),
                    ],
                  ),
                ),

                // SEÇÃO 3: MODOS E ALARMES
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('OUTRAS FUNÇÕES', style: TextStyle(color: Colors.white30, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildModeButton(
                              label: 'MODO PERSEGUIÇÃO',
                              sublabel: 'GPS a cada 10s',
                              icon: Icons.bolt_rounded,
                              color: Colors.amber,
                              onTap: () => _sendCommand(tracker, type: 'set_interval', payload: 'TIMER,10#', label: 'Modo Perseguição'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildModeButton(
                              label: 'MODO NORMAL',
                              sublabel: 'GPS a cada 60s',
                              icon: Icons.eco_rounded,
                              color: Colors.greenAccent,
                              onTap: () => _sendCommand(tracker, type: 'set_interval', payload: 'TIMER,60#', label: 'Modo Normal'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _buildModeButton(
                              label: 'ALARME VIBRAÇÃO',
                              sublabel: 'Ativar Alerta',
                              icon: Icons.notifications_active_outlined,
                              color: const Color(0xFF9D4EDD),
                              onTap: () => _sendCommand(tracker, type: 'custom', payload: 'VIBALM,ON#', label: 'Ativar Alarme de Vibração'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildModeButton(
                              label: 'DESATIVAR ALARME',
                              sublabel: 'Silenciar sensor',
                              icon: Icons.notifications_off_outlined,
                              color: Colors.white24,
                              onTap: () => _sendCommand(tracker, type: 'custom', payload: 'VIBALM,OFF#', label: 'Desativar Alarme de Vibração'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                
                if (_isSending)
                  const ClipRRect(
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                    child: LinearProgressIndicator(
                      backgroundColor: Colors.transparent,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF007788)),
                      minHeight: 4,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final isOnline = status == 'online';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isOnline ? Colors.green.withValues(alpha: 0.1) : Colors.red.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isOnline ? Colors.green.withValues(alpha: 0.3) : Colors.red.withValues(alpha: 0.3)),
      ),
      child: Text(
        isOnline ? 'CONECTADO' : 'OFFLINE',
        style: TextStyle(color: isOnline ? Colors.green : Colors.red, fontSize: 9, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildMainButton({required String label, required IconData icon, required Color color, required VoidCallback? onTap}) {
    final bool isEnabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Opacity(
        opacity: isEnabled ? 1.0 : 0.35,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 8),
              Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 1)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniAction({required IconData icon, required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          children: [
            Icon(icon, color: Colors.white70, size: 22),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _buildModeButton({required String label, required String sublabel, required IconData icon, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                  Text(sublabel, style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 9)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
