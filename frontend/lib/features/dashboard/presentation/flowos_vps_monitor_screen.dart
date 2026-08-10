import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';

class FlowOSVPSMonitorScreen extends ConsumerStatefulWidget {
  const FlowOSVPSMonitorScreen({super.key});

  @override
  ConsumerState<FlowOSVPSMonitorScreen> createState() => _FlowOSVPSMonitorScreenState();
}

class _FlowOSVPSMonitorScreenState extends ConsumerState<FlowOSVPSMonitorScreen> {
  Timer? _timer;
  bool _isLoading = true;
  String? _errorMsg;
  Map<String, dynamic>? _metrics;
  bool _isRestarting = false;

  @override
  void initState() {
    super.initState();
    _fetchMetrics();
    // Atualiza a cada 5 segundos em tempo real
    _timer = Timer.periodic(const Duration(seconds: 5), (t) => _fetchMetrics());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchMetrics() async {
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('system:getVpsMetrics', {});
      if (mounted) {
        setState(() {
          _metrics = result as Map<String, dynamic>?;
          _isLoading = false;
          _errorMsg = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _restartVpsService() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1F2833),
        title: const Text('Reiniciar Servidor TCP', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Tem certeza que deseja reiniciar o processo do servidor J16 (PM2)? Os rastreadores conectados temporariamente perderão a conexão até reconectarem.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCELAR', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('REINICIAR', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isRestarting = true);

    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.mutation('system:restartVpsService', {}) as Map<String, dynamic>?;
      if (mounted) {
        final success = result?['success'] ?? false;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success ? 'Servidor TCP reiniciado com sucesso!' : 'Erro ao reiniciar.'),
            backgroundColor: success ? Colors.green : Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRestarting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const accentColor = Color(0xFF007788); // Verde Cyber FlowOS
    const cardBgColor = Color(0xFF1F2833);

    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      appBar: const FlowHeader(
        title: 'MONITOR DO SERVIDOR VPS',
        icon: Icons.dns,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: accentColor))
            : _errorMsg != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline, color: Colors.redAccent, size: 60),
                          const SizedBox(height: 16),
                          Text(
                            'Erro ao conectar à API da VPS:\n$_errorMsg',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.redAccent, fontSize: 16),
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton(
                            onPressed: () {
                              setState(() => _isLoading = true);
                              _fetchMetrics();
                            },
                            style: ElevatedButton.styleFrom(backgroundColor: cardBgColor),
                            child: const Text('Tentar Novamente', style: TextStyle(color: Colors.white)),
                          )
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Uptime do Sistema
                        Text(
                          'UPTIME DO SERVIDOR: ${_metrics?['uptime'] ?? 'Carregando...'}',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Grid de Métricas Principais (CPU, Memória, Disco, TCP) Responsivo
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final isWide = constraints.maxWidth > 800;
                            return GridView.count(
                              crossAxisCount: isWide ? 4 : 2,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                              childAspectRatio: isWide ? 1.4 : 1.2,
                              children: [
                                _buildProgressMetricCard(
                                  title: 'Uso de CPU',
                                  icon: Icons.developer_board,
                                  value: (_metrics?['cpu']?['usedPercent'] ?? 0.0).toDouble() / 100,
                                  labelText: '${(_metrics?['cpu']?['usedPercent'] ?? 0.0).toStringAsFixed(1)}%',
                                  accentColor: Colors.amberAccent,
                                ),
                                _buildProgressMetricCard(
                                  title: 'Uso de RAM',
                                  icon: Icons.memory,
                                  value: (_metrics?['memory']?['usedMb'] ?? 0).toDouble() /
                                      ((_metrics?['memory']?['totalMb'] ?? 1).toDouble()),
                                  labelText: '${_metrics?['memory']?['usedMb'] ?? 0}MB / ${_metrics?['memory']?['totalMb'] ?? 0}MB',
                                  accentColor: accentColor,
                                ),
                                _buildProgressMetricCard(
                                  title: 'Espaço em Disco',
                                  icon: Icons.storage,
                                  value: (_metrics?['disk']?['usePercent'] ?? 0.0).toDouble() / 100,
                                  labelText: '${_metrics?['disk']?['used'] ?? ''} / ${_metrics?['disk']?['size'] ?? ''} (${_metrics?['disk']?['usePercent'] ?? 0}%)',
                                  accentColor: Colors.blueAccent,
                                ),
                                _buildSimpleMetricCard(
                                  title: 'Rastreadores Online',
                                  icon: Icons.radar,
                                  labelText: '${_metrics?['tcpConnections'] ?? 0} ativos',
                                  subLabelText: 'Escutando porta TCP 5000',
                                  accentColor: Colors.purpleAccent,
                                ),
                              ],
                            );
                          }
                        ),
                        const SizedBox(height: 24),

                        // Métricas de Memória Swap (Se houver)
                        if (_metrics?['memory']?['swapTotalMb'] != null && _metrics?['memory']?['swapTotalMb'] > 0) ...[
                          _buildSwapSection(cardBgColor, accentColor),
                          const SizedBox(height: 24),
                        ],

                        // Lista de Processos PM2
                        const Text(
                          'PROCESSOS GERENCIADOS PELO PM2',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...(_metrics?['pm2'] as List? ?? []).map((p) => _buildPm2ProcessCard(p, cardBgColor, accentColor)),
                        const SizedBox(height: 32),

                        // Botão de reiniciar
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton.icon(
                            onPressed: _isRestarting ? null : _restartVpsService,
                            icon: _isRestarting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                                  )
                                : const Icon(Icons.restart_alt_rounded, color: Colors.black),
                            label: Text(
                              _isRestarting ? 'REINICIANDO...' : 'REINICIAR SERVIDOR TCP',
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.redAccent,
                              disabledBackgroundColor: Colors.redAccent.withValues(alpha: 0.3),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildProgressMetricCard({
    required String title,
    required IconData icon,
    required double value,
    required String labelText,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2833),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Spacer(),
          Center(
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: value.clamp(0.0, 1.0),
                    backgroundColor: Colors.white.withValues(alpha: 0.05),
                    color: accentColor,
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  labelText,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _buildSimpleMetricCard({
    required String title,
    required IconData icon,
    required String labelText,
    required String subLabelText,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2833),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Spacer(),
          Text(
            labelText,
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            subLabelText,
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _buildSwapSection(Color cardBgColor, Color accentColor) {
    final double swapVal = (_metrics?['memory']?['swapUsedMb'] ?? 0).toDouble() /
        ((_metrics?['memory']?['swapTotalMb'] ?? 1).toDouble());
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.shield_outlined, color: Colors.blueAccent, size: 20),
              SizedBox(width: 8),
              Text(
                'Memória Swap (Proteção contra Quedas OOM)',
                style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: swapVal.clamp(0.0, 1.0),
              backgroundColor: Colors.white.withValues(alpha: 0.05),
              color: Colors.blueAccent,
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Usado: ${_metrics?['memory']?['swapUsedMb'] ?? 0} MB',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Text(
                'Total: ${_metrics?['memory']?['swapTotalMb'] ?? 0} MB',
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildPm2ProcessCard(dynamic p, Color cardBgColor, Color accentColor) {
    final isOnline = p['status'] == 'online';
    final statusColor = isOnline ? accentColor : Colors.redAccent;
    final int uptimeSec = p['uptime'] ?? 0;
    
    String uptimeText = '${uptimeSec}s';
    if (uptimeSec > 3600) {
      uptimeText = '${(uptimeSec / 3600).toStringAsFixed(1)}h';
    } else if (uptimeSec > 60) {
      uptimeText = '${(uptimeSec / 60).toStringAsFixed(1)}m';
    }

    return Card(
      color: cardBgColor,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: statusColor.withValues(alpha: 0.1),
          child: Icon(Icons.dns, color: statusColor),
        ),
        title: Text(
          (p['name'] ?? '').toString().toUpperCase(),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6.0),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                p['status'] ?? 'unknown',
                style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 12),
              const Text('|', style: TextStyle(color: Colors.white24)),
              const SizedBox(width: 12),
              Text(
                'Uptime: $uptimeText',
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
              const SizedBox(width: 12),
              const Text('|', style: TextStyle(color: Colors.white24)),
              const SizedBox(width: 12),
              Text(
                'Restarts: ${p['restarts'] ?? 0}',
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ],
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'RAM: ${p['memory'] ?? 0}MB',
              style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'CPU: ${p['cpu'] ?? 0}%',
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
