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
    extends ConsumerState<TriforceVpsMonitorScreen>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  Timer? _clock;
  DateTime? _lastUpdate;
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);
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
    // Re-renderiza a cada segundo para atualizar o "há Xs" do header.
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock?.cancel();
    _pulse.dispose();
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
          _lastUpdate = DateTime.now();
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

  // ───────────────────────── Helpers visuais ─────────────────────────

  static const _kGreen = Color(0xFF10B981);
  static const _kAmber = Color(0xFFF59E0B);
  static const _kRed = Color(0xFFEF4444);

  /// Cor de severidade: verde (<60%), âmbar (60–85%), vermelho (>85%).
  Color _levelColor(double ratio) {
    if (ratio >= 0.85) return _kRed;
    if (ratio >= 0.60) return _kAmber;
    return _kGreen;
  }

  double _num(dynamic v, [double fallback = 0]) =>
      v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? fallback);

  BoxDecoration _cardDecoration({Color? accent}) => BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accent != null ? accent.withValues(alpha: 0.35) : kAlnBorder,
        ),
      );

  Widget _iconBadge(IconData icon, Color color, {double size = 18}) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: color, size: size),
    );
  }

  Widget _bar(double ratio, Color color, {double height = 8}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: ratio.clamp(0.0, 1.0),
        backgroundColor: Colors.white.withValues(alpha: 0.06),
        color: color,
        minHeight: height,
      ),
    );
  }

  Widget _chip(String text, {IconData? icon, Color color = kAlnTextSec}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            style: TextStyle(
              color: color == kAlnTextSec ? Colors.white70 : color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  /// Distribui [children] em colunas responsivas, com altura definida pelo conteúdo.
  Widget _responsiveGrid({
    required List<Widget> children,
    required int wideCols,
    required int narrowCols,
    double gap = 14,
    double breakpoint = 900,
  }) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= breakpoint ? wideCols : narrowCols;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final ch in children) SizedBox(width: w, child: ch)],
        );
      },
    );
  }

  // ───────────────────────── Build ─────────────────────────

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
                ? _buildSkeleton()
                : _errorMsg != null && _metrics == null
                    ? _buildErrorView()
                    : RefreshIndicator(
                        onRefresh: () => _fetchMetrics(silent: false),
                        color: _kAmber,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildUptimeBanner(),
                              const SizedBox(height: 16),
                              _buildMetricsGrid(),
                              const SizedBox(height: 16),
                              if (_num(_metrics?['memory']?['swapTotalMb']) > 0) ...[
                                _buildSwapCard(),
                                const SizedBox(height: 24),
                              ] else
                                const SizedBox(height: 8),
                              _buildPm2Section(),
                              const SizedBox(height: 28),
                              _buildActionsSection(),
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
    final hasError = _errorMsg != null;
    final liveColor = hasError ? _kRed : _kGreen;
    final ago = _lastUpdate == null
        ? '—'
        : 'há ${DateTime.now().difference(_lastUpdate!).inSeconds}s';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: kAlnSurface,
        border: Border(bottom: BorderSide(color: kAlnBorder)),
      ),
      child: Row(
        children: [
          _iconBadge(Icons.dns_rounded, _kAmber, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    const Text(
                      'Operação · Monitor VPS',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: _kAmber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: _kAmber.withValues(alpha: 0.4)),
                      ),
                      child: const Text(
                        'DEVOPS & INFRA',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: _kAmber,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                const Text(
                  'Métricas em tempo real de CPU, RAM, Disco, rede TCP e processos PM2',
                  style: TextStyle(fontSize: 11, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Pílula AO VIVO
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: liveColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: liveColor.withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FadeTransition(
                  opacity: Tween<double>(begin: 0.3, end: 1).animate(_pulse),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: liveColor, shape: BoxShape.circle),
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  hasError ? 'SEM CONEXÃO' : 'AO VIVO · $ago',
                  style: TextStyle(
                    color: liveColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: _isLoading ? null : () => _fetchMetrics(silent: false),
            tooltip: 'Atualizar métricas agora',
            icon: _isLoading && _metrics != null
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: _kAmber),
                  )
                : const Icon(Icons.refresh_rounded, color: kAlnTextSec, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeleton() {
    Widget box(double h) => Container(
          height: h,
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kAlnBorder),
          ),
        );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          box(52),
          const SizedBox(height: 16),
          _responsiveGrid(
            wideCols: 4,
            narrowCols: 2,
            children: List.generate(4, (_) => box(132)),
          ),
          const SizedBox(height: 16),
          box(72),
          const SizedBox(height: 16),
          box(84),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 440),
          padding: const EdgeInsets.all(28),
          decoration: _cardDecoration(accent: _kRed),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _iconBadge(Icons.cloud_off_rounded, _kRed, size: 32),
              const SizedBox(height: 16),
              const Text(
                'Erro ao conectar à API da VPS',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                _errorMsg ?? 'Falha de comunicação',
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white60, fontSize: 13),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => _fetchMetrics(silent: false),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Tentar Novamente'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kAmber,
                  foregroundColor: Colors.black,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────────── Uptime ─────────────────────────

  /// Converte a saída crua do `uptime` em (tempo online, load average).
  /// Cada campo é null se não for possível interpretar.
  ({String? online, String? load}) _parseUptime(String raw) {
    String? online;
    final upMatch = RegExp(r'up\s+(.+?),\s+\d+\s+users?', caseSensitive: false).firstMatch(raw);
    final part = upMatch?.group(1);
    if (part != null) {
      final days = RegExp(r'(\d+)\s+days?').firstMatch(part)?.group(1);
      final hm = RegExp(r'(\d+):(\d+)').firstMatch(part);
      final mins = RegExp(r'(\d+)\s+min').firstMatch(part)?.group(1);
      final out = <String>[];
      if (days != null) out.add('${days}d');
      if (hm != null) {
        out.add('${int.parse(hm.group(1)!)}h');
        out.add('${int.parse(hm.group(2)!)}min');
      } else if (mins != null) {
        out.add('${mins}min');
      }
      if (out.isNotEmpty) online = out.join(' ');
    }
    String? load;
    final loadMatch = RegExp(r'load averages?:\s*([\d.,\s]+)', caseSensitive: false).firstMatch(raw);
    final loadRaw = loadMatch?.group(1);
    if (loadRaw != null) {
      final vals = loadRaw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      if (vals.isNotEmpty) load = vals.join(' · ');
    }
    return (online: online, load: load);
  }

  Widget _buildUptimeBanner() {
    final raw = (_metrics?['uptime'] ?? '').toString();
    final parsed = _parseUptime(raw);
    final parsedOk = parsed.online != null || parsed.load != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: _cardDecoration(accent: _kGreen),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: [
          const Icon(Icons.check_circle_rounded, color: _kGreen, size: 18),
          const Text(
            'SERVIDOR ONLINE',
            style: TextStyle(
              color: _kGreen,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
          if (parsedOk) ...[
            if (parsed.online != null)
              _chip('Ativo há ${parsed.online}', icon: Icons.schedule_rounded),
            if (parsed.load != null)
              _chip('Load ${parsed.load}', icon: Icons.speed_rounded),
          ] else
            Text(
              raw.isEmpty ? 'Carregando...' : raw,
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }

  // ───────────────────────── Métricas ─────────────────────────

  Widget _buildMetricsGrid() {
    final cpu = _num(_metrics?['cpu']?['usedPercent']) / 100;
    final ramUsed = _num(_metrics?['memory']?['usedMb']);
    final ramTotal = _num(_metrics?['memory']?['totalMb'], 1);
    final ram = ramTotal > 0 ? ramUsed / ramTotal : 0.0;
    final disk = _num(_metrics?['disk']?['usePercent']) / 100;
    final tcp = _num(_metrics?['tcpConnections']).toInt();

    return _responsiveGrid(
      wideCols: 4,
      narrowCols: 2,
      children: [
        _buildProgressMetricCard(
          title: 'Uso de CPU',
          icon: Icons.developer_board_rounded,
          ratio: cpu,
          bigText: '${(cpu * 100).toStringAsFixed(1)}%',
          subText: 'Processamento total',
        ),
        _buildProgressMetricCard(
          title: 'Uso de RAM',
          icon: Icons.memory_rounded,
          ratio: ram,
          bigText: '${(ram * 100).toStringAsFixed(0)}%',
          subText: '${ramUsed.toStringAsFixed(0)} MB de ${ramTotal.toStringAsFixed(0)} MB',
        ),
        _buildProgressMetricCard(
          title: 'Espaço em Disco',
          icon: Icons.storage_rounded,
          ratio: disk,
          bigText: '${(disk * 100).toStringAsFixed(0)}%',
          subText: '${_metrics?['disk']?['used'] ?? '—'} de ${_metrics?['disk']?['size'] ?? '—'}',
        ),
        _buildTrackersCard(tcp),
      ],
    );
  }

  Widget _buildProgressMetricCard({
    required String title,
    required IconData icon,
    required double ratio,
    required String bigText,
    required String subText,
  }) {
    final color = _levelColor(ratio);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _iconBadge(icon, color, size: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: kAlnTextSec, fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            bigText,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: kAlnTextSec, fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          _bar(ratio, color),
        ],
      ),
    );
  }

  Widget _buildTrackersCard(int tcp) {
    const accent = Color(0xFFA855F7);
    final active = tcp > 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _iconBadge(Icons.radar_rounded, accent, size: 16),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Rastreadores Online',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: kAlnTextSec, fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$tcp',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(width: 6),
              const Text('ativos', style: TextStyle(color: kAlnTextSec, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Escutando porta TCP 5000',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: kAlnTextSec, fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: active ? _kGreen : kAlnTextSec,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  active ? 'Recebendo conexões' : 'Nenhuma conexão no momento',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: active ? _kGreen : kAlnTextSec,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSwapCard() {
    final used = _num(_metrics?['memory']?['swapUsedMb']);
    final total = _num(_metrics?['memory']?['swapTotalMb'], 1);
    final ratio = total > 0 ? used / total : 0.0;
    final color = _levelColor(ratio);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconBadge(Icons.shield_outlined, color, size: 16),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Memória Swap',
                      style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'Proteção contra quedas por falta de memória (OOM)',
                      style: TextStyle(color: kAlnTextSec, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Text(
                '${(ratio * 100).toStringAsFixed(0)}%',
                style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _bar(ratio, color),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Usado: ${used.toStringAsFixed(0)} MB',
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
              ),
              Text(
                'Total: ${total.toStringAsFixed(0)} MB',
                style: const TextStyle(color: kAlnTextSec, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ───────────────────────── PM2 ─────────────────────────

  Widget _buildPm2Section() {
    final processes = (_metrics?['pm2'] as List? ?? []);
    final online = processes.where((p) => p['status'] == 'online').length;
    final problems = processes.length - online;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.terminal_rounded, size: 16, color: kAlnTextSec),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'PROCESSOS GERENCIADOS PELO PM2',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: kAlnTextSec,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            const Spacer(),
            if (processes.isNotEmpty) ...[
              _chip('$online online', color: _kGreen),
              if (problems > 0) ...[
                const SizedBox(width: 6),
                _chip('$problems com problema', color: _kRed, icon: Icons.warning_amber_rounded),
              ],
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (processes.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: _cardDecoration(),
            child: const Center(
              child: Text(
                'Nenhum processo PM2 em execução reportado.',
                style: TextStyle(color: kAlnTextSec, fontSize: 13),
              ),
            ),
          )
        else
          _responsiveGrid(
            wideCols: 2,
            narrowCols: 1,
            gap: 12,
            children: [for (final p in processes) _buildPm2ProcessCard(p)],
          ),
      ],
    );
  }

  String _formatUptime(int sec) {
    if (sec >= 86400) return '${(sec / 86400).toStringAsFixed(1)}d';
    if (sec >= 3600) return '${(sec / 3600).toStringAsFixed(1)}h';
    if (sec >= 60) return '${(sec / 60).toStringAsFixed(0)}min';
    return '${sec}s';
  }

  Widget _buildPm2ProcessCard(dynamic p) {
    final status = (p['status'] ?? 'unknown').toString();
    final isOnline = status == 'online';
    final statusColor = isOnline ? _kGreen : _kRed;
    final uptimeSec = _num(p['uptime']).toInt();
    final restarts = _num(p['restarts']).toInt();
    final mem = _num(p['memory']);
    final cpu = _num(p['cpu']);
    final ramTotal = _num(_metrics?['memory']?['totalMb'], 1);
    // RAM relativa à VPS; cor por severidade com limiar mais sensível (um processo
    // sozinho raramente passa de 30% da máquina).
    final ramRatio = ramTotal > 0 ? mem / ramTotal : 0.0;
    final cpuRatio = cpu / 100;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(accent: isOnline ? null : _kRed),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _iconBadge(Icons.dns_rounded, statusColor, size: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  (p['name'] ?? '').toString().toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: TextStyle(color: statusColor, fontSize: 10.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _chip(_formatUptime(uptimeSec), icon: Icons.schedule_rounded),
              _chip(
                '$restarts restarts',
                icon: Icons.restart_alt_rounded,
                color: restarts > 3 ? _kAmber : kAlnTextSec,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _pm2Meter('RAM', '${mem.toStringAsFixed(0)} MB', ramRatio, _levelColor(ramRatio * 3)),
          const SizedBox(height: 10),
          _pm2Meter('CPU', '${cpu.toStringAsFixed(1)}%', cpuRatio, _levelColor(cpuRatio)),
        ],
      ),
    );
  }

  Widget _pm2Meter(String label, String value, double ratio, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 32,
          child: Text(
            label,
            style: const TextStyle(color: kAlnTextSec, fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
        Expanded(child: _bar(ratio, color, height: 6)),
        SizedBox(
          width: 64,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── Ações ─────────────────────────

  Widget _buildActionsSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(accent: _kRed),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Zona de ação',
                  style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 3),
                Text(
                  'Reiniciar o servidor TCP derruba temporariamente a conexão dos rastreadores.',
                  style: TextStyle(color: kAlnTextSec, fontSize: 11.5, height: 1.35),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: _isRestarting ? null : _restartVpsService,
            icon: _isRestarting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(color: _kRed, strokeWidth: 2),
                  )
                : const Icon(Icons.restart_alt_rounded, size: 19),
            label: Text(
              _isRestarting ? 'REINICIANDO...' : 'REINICIAR SERVIDOR TCP',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 0.9),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: _kRed,
              side: BorderSide(color: _kRed.withValues(alpha: 0.6)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}
