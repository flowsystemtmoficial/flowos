import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/mentor_repository.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

class TriforceApiUsageScreen extends ConsumerStatefulWidget {
  const TriforceApiUsageScreen({super.key});

  @override
  ConsumerState<TriforceApiUsageScreen> createState() =>
      _TriforceApiUsageScreenState();
}

class _TriforceApiUsageScreenState
    extends ConsumerState<TriforceApiUsageScreen> {
  int _days = 30;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;

  static const _usdToBrl = 5.80;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await ref.read(mentorRepositoryProvider).analytics(days: _days);
      if (!mounted) return;
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  double _estimateUsd(String model, int inputTokens, int outputTokens) {
    final m = model.toLowerCase();
    double inPer1M = 0.15;
    double outPer1M = 0.60;
    if (m.contains('pro')) {
      inPer1M = 1.25;
      outPer1M = 10.0;
    } else if (m.contains('lite')) {
      inPer1M = 0.075;
      outPer1M = 0.30;
    }
    return (inputTokens / 1000000.0) * inPer1M +
        (outputTokens / 1000000.0) * outPer1M;
  }

  String _fmtNum(num value) {
    final n = value.toDouble();
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(2)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
    return value.toInt().toString();
  }

  String _fmtDay(String iso) {
    final parts = iso.split('-');
    if (parts.length != 3) return iso;
    return '${parts[2]}/${parts[1]}';
  }

  String _fmtDateTime(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m $h:$min';
  }

  int _asInt(dynamic v) => (v as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      navIndex: AlnBottomNav.vps,
      mostrarAssistente: false,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _loading && _data == null
                ? const Center(
                    child: CircularProgressIndicator(color: kAlnPrimary),
                  )
                : _error != null && _data == null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline_rounded,
                                color: Color(0xFFF87171), size: 36),
                            const SizedBox(height: 10),
                            Text('Falha ao carregar consumo: $_error',
                                style: alnText(13, color: Colors.white70)),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _load,
                              child: const Text('Tentar novamente'),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: kAlnPrimary,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(20),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1180),
                              child: _buildBody(),
                            ),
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
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: kAlnPrimary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.query_stats_rounded,
                    color: kAlnPrimary, size: 20),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text('Operação · Consumo de API',
                              overflow: TextOverflow.ellipsis,
                              style: alnText(16, weight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: kAlnPrimary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                                color: kAlnPrimary.withValues(alpha: 0.45)),
                          ),
                          child: Text(
                            'JARVIS / GEMINI',
                            style: alnText(10,
                                weight: FontWeight.w800, color: kAlnPrimary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tokens, requisições, pesquisas web e estimativa de custo do Mentor IA',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final d in const [7, 30, 90])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text('${d}d'),
                    selected: _days == d,
                    onSelected: (_) {
                      if (_days == d) return;
                      setState(() => _days = d);
                      _load();
                    },
                    selectedColor: kAlnPrimary.withValues(alpha: 0.25),
                    backgroundColor: kAlnSurfaceAlt,
                    labelStyle: alnText(
                      12,
                      weight: FontWeight.w700,
                      color: _days == d ? Colors.white : kAlnTextSec,
                    ),
                    side: BorderSide(
                      color: _days == d ? kAlnPrimary : kAlnBorder,
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Atualizar',
                onPressed: _loading ? null : _load,
                icon: _loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: kAlnPrimary),
                      )
                    : const Icon(Icons.refresh_rounded,
                        size: 20, color: Colors.white70),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final summary =
        Map<String, dynamic>.from(_data?['summary'] as Map? ?? const {});
    final allTime =
        Map<String, dynamic>.from(_data?['allTime'] as Map? ?? const {});
    final byDay = ((_data?['byDay'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final byModel = ((_data?['byModel'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final recent = ((_data?['recentRequests'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    final daily = _asInt(summary['daily']);
    final dailyLimit = _asInt(summary['dailyLimit']).clamp(1, 100000);
    final monthly = _asInt(summary['monthly']);
    final monthlyLimit = _asInt(summary['monthlyLimit']).clamp(1, 100000);
    final monthIn = _asInt(summary['input_tokens']);
    final monthOut = _asInt(summary['output_tokens']);
    final allIn = _asInt(allTime['input_tokens']);
    final allOut = _asInt(allTime['output_tokens']);
    final researchDaily = _asInt(summary['research_daily']);
    final researchDailyLimit =
        _asInt(summary['researchDailyLimit']).clamp(1, 100000);
    final researchMonthly = _asInt(summary['research_monthly']);
    final researchMonthlyLimit =
        _asInt(summary['researchMonthlyLimit']).clamp(1, 100000);
    final totalSearchQueries = _asInt(summary['search_queries']);

    double periodUsd = 0;
    for (final m in byModel) {
      periodUsd += _estimateUsd(
        m['model']?.toString() ?? '',
        _asInt(m['input_tokens']),
        _asInt(m['output_tokens']),
      );
    }
    final periodBrl = periodUsd * _usdToBrl;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 1020
                ? 4
                : (constraints.maxWidth >= 640 ? 2 : 1);
            final cardWidth =
                (constraints.maxWidth - (cols - 1) * 14) / cols;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _kpiCard(
                  width: cardWidth,
                  title: 'Requisições Hoje',
                  value: '$daily / $dailyLimit',
                  subtitle: 'Modelo ativo: ${summary['model'] ?? 'gemini-2.5-flash'}',
                  progress: (daily / dailyLimit).clamp(0.0, 1.0),
                  color: kAlnPrimary,
                  icon: Icons.bolt_rounded,
                ),
                _kpiCard(
                  width: cardWidth,
                  title: 'Requisições no Mês',
                  value: '$monthly / $monthlyLimit',
                  subtitle:
                      'Total histórico: ${_asInt(allTime['total_requests'])} reqs',
                  progress: (monthly / monthlyLimit).clamp(0.0, 1.0),
                  color: const Color(0xFF22D3EE),
                  icon: Icons.calendar_month_rounded,
                ),
                _kpiCard(
                  width: cardWidth,
                  title: 'Tokens (Mês Atual)',
                  value: _fmtNum(monthIn + monthOut),
                  subtitle:
                      'In: ${_fmtNum(monthIn)} · Out: ${_fmtNum(monthOut)} · Geral: ${_fmtNum(allIn + allOut)}',
                  color: const Color(0xFF10B981),
                  icon: Icons.token_rounded,
                ),
                _kpiCard(
                  width: cardWidth,
                  title: 'Custo Estimado (${_days}d)',
                  value: 'R\$ ${periodBrl.toStringAsFixed(2)}',
                  subtitle:
                      'US\$ ${periodUsd.toStringAsFixed(4)} · Web hoje: $researchDaily/$researchDailyLimit ($totalSearchQueries queries/mês)',
                  progress:
                      (researchMonthly / researchMonthlyLimit).clamp(0.0, 1.0),
                  color: const Color(0xFFF59E0B),
                  icon: Icons.payments_outlined,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCols = constraints.maxWidth >= 860;
            final left = _buildDailyChartCard(byDay);
            final right = _buildModelsCard(byModel);
            if (!twoCols) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [left, const SizedBox(height: 16), right],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: left),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: right),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        _buildRecentRequestsCard(recent),
      ],
    );
  }

  Widget _kpiCard({
    required double width,
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    required IconData icon,
    double? progress,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(12, color: kAlnTextSec)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(value, style: alnText(22, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          if (progress != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: Colors.white.withValues(alpha: 0.06),
                color: color,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Text(subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: alnText(11, color: kAlnTextSec)),
        ],
      ),
    );
  }

  Widget _buildDailyChartCard(List<Map<String, dynamic>> byDay) {
    final ordered = byDay.reversed.toList();
    final maxTokens = ordered.fold<int>(
      1,
      (m, r) {
        final tot = _asInt(r['input_tokens']) + _asInt(r['output_tokens']);
        return tot > m ? tot : m;
      },
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Consumo Diário (Tokens & Requisições)',
              style: alnText(14, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Últimos $_days dias (horário de Brasília)',
              style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 16),
          if (ordered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text('Nenhuma requisição registrada neste período.',
                    style: alnText(12.5, color: kAlnTextSec)),
              ),
            )
          else
            SizedBox(
              height: 170,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: ordered.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final row = ordered[index];
                  final tot =
                      _asInt(row['input_tokens']) + _asInt(row['output_tokens']);
                  final reqs = _asInt(row['requests']);
                  final frac = (tot / maxTokens).clamp(0.06, 1.0);
                  return Tooltip(
                    message:
                        '${_fmtDay(row['day'].toString())}: $reqs reqs · ${_fmtNum(tot)} tokens',
                    child: SizedBox(
                      width: 34,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('$reqs',
                              style: alnText(10, color: kAlnTextSec)),
                          const SizedBox(height: 4),
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: frac,
                                child: Container(
                                  width: 20,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [kAlnPrimary, Color(0xFF6366F1)],
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _fmtDay(row['day'].toString()),
                            style: alnText(9.5, color: kAlnTextSec),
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

  Widget _buildModelsCard(List<Map<String, dynamic>> byModel) {
    final totalTokensAll = byModel.fold<int>(
      1,
      (s, m) => s + _asInt(m['input_tokens']) + _asInt(m['output_tokens']),
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Consumo por Modelo',
              style: alnText(14, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Distribuição de tokens e custo estimado',
              style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 14),
          if (byModel.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text('Sem dados por modelo.',
                    style: alnText(12.5, color: kAlnTextSec)),
              ),
            )
          else
            for (final m in byModel) ...[
              Builder(builder: (_) {
                final name = m['model']?.toString() ?? 'desconhecido';
                final reqs = _asInt(m['requests']);
                final inTok = _asInt(m['input_tokens']);
                final outTok = _asInt(m['output_tokens']);
                final usd = _estimateUsd(name, inTok, outTok);
                final frac = ((inTok + outTok) / totalTokensAll).clamp(0.0, 1.0);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(name,
                                overflow: TextOverflow.ellipsis,
                                style: alnText(12.5, weight: FontWeight.w700)),
                          ),
                          Text(
                            '$reqs reqs · R\$ ${(usd * _usdToBrl).toStringAsFixed(2)}',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: frac,
                          minHeight: 6,
                          backgroundColor: Colors.white.withValues(alpha: 0.06),
                          color: name.contains('pro')
                              ? const Color(0xFFF59E0B)
                              : kAlnPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'In: ${_fmtNum(inTok)} · Out: ${_fmtNum(outTok)}',
                        style: alnText(10.5, color: kAlnTextSec),
                      ),
                    ],
                  ),
                );
              }),
            ],
        ],
      ),
    );
  }

  Widget _buildRecentRequestsCard(List<Map<String, dynamic>> recent) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Últimas Requisições ao Jarvis',
              style: alnText(14, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Histórico das 25 chamadas mais recentes',
              style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 14),
          if (recent.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text('Nenhuma chamada registrada ainda.',
                    style: alnText(12.5, color: kAlnTextSec)),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recent.length,
              separatorBuilder: (_, _) =>
                  const Divider(color: kAlnBorder, height: 14),
              itemBuilder: (context, index) {
                final r = recent[index];
                final status = r['status']?.toString() ?? 'unknown';
                final model = r['model']?.toString() ?? '-';
                final inTok = _asInt(r['input_tokens']);
                final outTok = _asInt(r['output_tokens']);
                final latencyMs = r['latency_ms'] as int?;
                final hasResearch = r['research_requested'] == true;
                final statusColor = switch (status) {
                  'success' => const Color(0xFF10B981),
                  'pending' => const Color(0xFFF59E0B),
                  _ => const Color(0xFFF87171),
                };

                return Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(_fmtDateTime(r['created_at']?.toString()),
                            style: alnText(12, color: kAlnTextSec)),
                        const SizedBox(width: 10),
                        Text(model,
                            style: alnText(12.5, weight: FontWeight.w600)),
                        if (hasResearch) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF22D3EE)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text('WEB',
                                style: alnText(9.5,
                                    weight: FontWeight.w800,
                                    color: const Color(0xFF22D3EE))),
                          ),
                        ],
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'In ${_fmtNum(inTok)} · Out ${_fmtNum(outTok)}',
                          style: alnText(12, color: Colors.white70),
                        ),
                        if (latencyMs != null) ...[
                          const SizedBox(width: 12),
                          Text(
                            '${(latencyMs / 1000).toStringAsFixed(1)}s',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                        ],
                      ],
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
