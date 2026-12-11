import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

/// Tela de Monitoramento do Servidor VPS dentro da seção OPERAÇÃO do Triforce.
class TriforceVpsMonitorScreen extends ConsumerStatefulWidget {
  const TriforceVpsMonitorScreen({super.key});

  @override
  ConsumerState<TriforceVpsMonitorScreen> createState() =>
      _TriforceVpsMonitorScreenState();
}

class _TriforceVpsMonitorScreenState
    extends ConsumerState<TriforceVpsMonitorScreen> {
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
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _fetchMetrics(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchMetrics({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _errorMsg = null;
      });
    }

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
        backgroundColor: kAlnSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: kAlnBorder),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.restart_alt_rounded, color: Colors.redAccent, size: 22),
            ),
            const SizedBox(width: 12),
            const Text(
              'Reiniciar Servidor TCP',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ],
        ),
        content: const Text(
          'Tem certeza que deseja reiniciar o processo do servidor J16 (PM2)? '
          'Os rastreadores conectados temporariamente perderão a conexão até reconectarem.',
          style: TextStyle(color: kAlnTextSec, fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCELAR', style: TextStyle(color: kAlnTextSec, fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('REINICIAR AGORA', style: TextStyle(fontWeight: FontWeight.bold)),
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
            content: Text(success ? '✅ Servidor TCP reiniciado com sucesso!' : '❌ Erro ao reiniciar.'),
            backgroundColor: success ? const Color(0xFF10B981) : Colors.redAccent,
          ),
        );
        _fetchMetrics(silent: true);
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
    return AlnScaffold(
      navIndex: AlnBottomNav.vps,
      mostrarAssistente: false,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _isLoading && _metrics == null
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFFF59E0B)),
                  )
                : _errorMsg != null && _metrics == null
                    ? _buildErrorView()
                    : RefreshIndicator(
                        onRefresh: () => _fetchMetrics(silent: false),
                        color: const Color(0xFFF59E0B),
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildUptimeBanner(),
                              const SizedBox(height: 18),
                              _buildMetricsGrid(),
                              const SizedBox(height: 20),
                              if (_metrics?['memory']?['swapTotalMb'] != null &&
                                  (_metrics?['memory']?['swapTotalMb'] ?? 0) > 0) ...[
                                _buildSwapCard(),
                                const SizedBox(height: 20),
                              ],
                              _buildPm2Section(),
                              const SizedBox(height: 28),
                              _buildRestartButton(),
                              const SizedBox(height: 36),
                            ],
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: kAlnSurface,
        border: Border(bottom: BorderSide(color: kAlnBorder)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.dns_rounded, color: Color(0xFFF59E0B), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Operação · Monitor VPS',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                      ),
                      child: const Text(
                        'DEVOPS & INFRA',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFF59E0B),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                const Text(
                  'Métricas em tempo real de CPU, RAM, Disco, rede TCP e processos PM2',
                  style: TextStyle(
                    fontSize: 11,
                    color: kAlnTextSec,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _fetchMetrics(silent: false),
            tooltip: 'Atualizar métricas agora',
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 56),
            const SizedBox(height: 16),
            const Text(
              'Erro ao conectar à API da VPS',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMsg ?? 'Falha de comunicação',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60, fontSize: 13),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _fetchMetrics(silent: false),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Tentar Novamente'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B),
                foregroundColor: Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUptimeBanner() {
    final uptime = _metrics?['uptime'] ?? 'Carregando...';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAlnBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Color(0xFF10B981),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            'UPTIME DO SERVIDOR: ',
            style: TextStyle(
              color: kAlnTextSec,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          Expanded(
            child: Text(
              uptime.toString(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 800;
        final count = isWide ? 4 : 2;
        return GridView.count(
          crossAxisCount: count,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          childAspectRatio: isWide ? 1.45 : 1.25,
          children: [
            _buildProgressMetricCard(
              title: 'Uso de CPU',
              icon: Icons.developer_board_rounded,
              value: ((_metrics?['cpu']?['usedPercent'] ?? 0.0) as num).toDouble() / 100,
              labelText: '${((_metrics?['cpu']?['usedPercent'] ?? 0.0) as num).toStringAsFixed(1)}%',
              accentColor: const Color(0xFFFBBF24),
            ),
            _buildProgressMetricCard(
              title: 'Uso de RAM',
              icon: Icons.memory_rounded,
              value: ((_metrics?['memory']?['usedMb'] ?? 0) as num).toDouble() /
                  (((_metrics?['memory']?['totalMb'] ?? 1) as num).toDouble()),
              labelText: '${_metrics?['memory']?['usedMb'] ?? 0} MB / ${_metrics?['memory']?['totalMb'] ?? 0} MB',
              accentColor: const Color(0xFF00E5FF),
            ),
            _buildProgressMetricCard(
              title: 'Espaço em Disco',
              icon: Icons.storage_rounded,
              value: ((_metrics?['disk']?['usePercent'] ?? 0.0) as num).toDouble() / 100,
              labelText: '${_metrics?['disk']?['used'] ?? ''} / ${_metrics?['disk']?['size'] ?? ''} (${_metrics?['disk']?['usePercent'] ?? 0}%)',
              accentColor: const Color(0xFF60A5FA),
            ),
            _buildSimpleMetricCard(
              title: 'Rastreadores Online',
              icon: Icons.radar_rounded,
              labelText: '${_metrics?['tcpConnections'] ?? 0} ativos',
              subLabelText: 'Escutando porta TCP 5000',
              accentColor: const Color(0xFFA855F7),
            ),
          ],
        );
      },
    );
  }

  Widget _buildProgressMetricCard({
    required String title,
    required IconData icon,
    required double value,
    required String labelText,
    required Color accentColor,
  }) {
    final clamped = value.clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: kAlnTextSec, fontSize: 12.5, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: clamped,
                  backgroundColor: Colors.white.withValues(alpha: 0.06),
                  color: accentColor,
                  minHeight: 7,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                labelText,
                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800),
              ),
            ],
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
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 18),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(color: kAlnTextSec, fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Spacer(),
          Text(
            labelText,
            style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            subLabelText,
            style: const TextStyle(color: kAlnTextSec, fontSize: 11),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _buildSwapCard() {
    final double swapVal = (((_metrics?['memory']?['swapUsedMb'] ?? 0) as num).toDouble()) /
        ((((_metrics?['memory']?['swapTotalMb'] ?? 1) as num).toDouble()));
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.shield_outlined, color: Color(0xFF60A5FA), size: 18),
              SizedBox(width: 8),
              Text(
                'Memória Swap (Proteção contra Quedas OOM)',
                style: TextStyle(color: kAlnTextSec, fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: swapVal.clamp(0.0, 1.0),
              backgroundColor: Colors.white.withValues(alpha: 0.06),
              color: const Color(0xFF60A5FA),
              minHeight: 7,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Usado: ${_metrics?['memory']?['swapUsedMb'] ?? 0} MB',
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
              ),
              Text(
                'Total: ${_metrics?['memory']?['swapTotalMb'] ?? 0} MB',
                style: const TextStyle(color: kAlnTextSec, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPm2Section() {
    final processes = (_metrics?['pm2'] as List? ?? []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.terminal_rounded, size: 16, color: kAlnTextSec),
            SizedBox(width: 8),
            Text(
              'PROCESSOS GERENCIADOS PELO PM2',
              style: TextStyle(
                color: kAlnTextSec,
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (processes.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kAlnBorder),
            ),
            child: const Center(
              child: Text(
                'Nenhum processo PM2 em execução reportado.',
                style: TextStyle(color: kAlnTextSec, fontSize: 13),
              ),
            ),
          )
        else
          ...processes.map((p) => _buildPm2ProcessCard(p)),
      ],
    );
  }

  Widget _buildPm2ProcessCard(dynamic p) {
    final isOnline = p['status'] == 'online';
    final statusColor = isOnline ? const Color(0xFF10B981) : Colors.redAccent;
    final int uptimeSec = (p['uptime'] as num?)?.toInt() ?? 0;

    String uptimeText = '${uptimeSec}s';
    if (uptimeSec > 3600) {
      uptimeText = '${(uptimeSec / 3600).toStringAsFixed(1)}h';
    } else if (uptimeSec > 60) {
      uptimeText = '${(uptimeSec / 60).toStringAsFixed(1)}m';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: statusColor.withValues(alpha: 0.12),
            child: Icon(Icons.dns_rounded, color: statusColor, size: 16),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (p['name'] ?? '').toString().toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      p['status'] ?? 'unknown',
                      style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 10),
                    const Text('•', style: TextStyle(color: kAlnTextSec, fontSize: 10)),
                    const SizedBox(width: 10),
                    Text(
                      'Uptime: $uptimeText',
                      style: const TextStyle(color: kAlnTextSec, fontSize: 11),
                    ),
                    const SizedBox(width: 10),
                    const Text('•', style: TextStyle(color: kAlnTextSec, fontSize: 10)),
                    const SizedBox(width: 10),
                    Text(
                      'Restarts: ${p['restarts'] ?? 0}',
                      style: const TextStyle(color: kAlnTextSec, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'RAM: ${p['memory'] ?? 0} MB',
                style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              Text(
                'CPU: ${p['cpu'] ?? 0}%',
                style: const TextStyle(color: kAlnTextSec, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRestartButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: _isRestarting ? null : _restartVpsService,
        icon: _isRestarting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              )
            : const Icon(Icons.restart_alt_rounded, color: Colors.white, size: 20),
        label: Text(
          _isRestarting ? 'REINICIANDO SERVIÇO...' : 'REINICIAR SERVIDOR TCP',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFEF4444),
          disabledBackgroundColor: const Color(0xFFEF4444).withValues(alpha: 0.4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 0,
        ),
      ),
    );
  }
}

