import 'package:flutter/material.dart';

import '../../data/meses.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show corScore;

/// Painel estratégico do ano (mesmo padrão do painel dos dias): KPIs, mapa dos 12 meses,
/// pilares da performance e saldo mensal.
class AnoEstrategicoPainel extends StatelessWidget {
  final AnoRegistro a;
  final ValueChanged<int>? onSelectMes;

  const AnoEstrategicoPainel({super.key, required this.a, this.onSelectMes});

  static const _verde = Color(0xFF10B981);
  static const _vermelho = Color(0xFFF87171);
  static const _roxo = Color(0xFF8B5CF6);
  static const _ciano = Color(0xFF22D3EE);
  static const _amarelo = Color(0xFFFBBF24);

  static num? _n(dynamic x) => x is num ? x : null;

  static String _brl(num? x) {
    if (x == null) return '—';
    final s = x.abs().toStringAsFixed(2).split('.');
    final inteiro = s[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
    return '${x < 0 ? '-' : ''}R\$ $inteiro,${s[1]}';
  }

  static String _pct(num? x) => x == null ? '—' : '${x.round()}%';

  @override
  Widget build(BuildContext context) {
    final perf = a.m('performanceDetalhe');
    final hab = _n(perf['habitos']);
    final exe = _n(perf['execucao']);
    final metas = _n(perf['metas']);
    final partes = [hab, exe, metas].whereType<num>().toList();
    final geral = partes.isEmpty ? null : (partes.reduce((x, y) => x + y) / partes.length).round();

    final fin = a.m('financas');
    final saldoAnual = _n(fin['saldoAnual']);
    final saldos = ((fin['meses'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final livros = a.m('livros');
    final corr = a.m('corridas');
    final grat = a.m('gratidao');
    final mesesKpi = a.n('mesesComKpis') ?? 0;
    final progresso = a.atual ? (a.n('progressoAno') ?? 0) : 100;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. KPI RIBBON
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth >= 720 ? 4 : 2;
            const gap = 10.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                _KpiTile(
                  width: w,
                  emoji: '🏆',
                  label: 'Performance do Ano',
                  value: geral == null ? '—' : '$geral%',
                  sub: 'hábitos · execução · metas',
                  color: corScore(geral),
                ),
                _KpiTile(
                  width: w,
                  emoji: '💰',
                  label: 'Saldo Anual',
                  value: _brl(saldoAnual),
                  sub: 'Média ${_brl(_n(fin['saldoMedioMensal']))}/mês',
                  color: (saldoAnual ?? 0) >= 0 ? _verde : _vermelho,
                ),
                _KpiTile(
                  width: w,
                  emoji: '📚',
                  label: 'Livros Lidos',
                  value: '${livros['lidos'] ?? 0}',
                  sub: '${livros['total'] ?? 0} no ano',
                  color: _roxo,
                ),
                _KpiTile(
                  width: w,
                  emoji: '🏃',
                  label: 'Corrida',
                  value: '${_n(corr['km'])?.toStringAsFixed(0) ?? 0} km',
                  sub: '${corr['registros'] ?? 0} registros',
                  color: _ciano,
                ),
                _KpiTile(
                  width: w,
                  emoji: '✨',
                  label: 'Gratidão',
                  value: '${grat['total'] ?? 0}',
                  sub: '${grat['dias'] ?? 0} dias com gratidão',
                  color: _amarelo,
                ),
                _KpiTile(
                  width: w,
                  emoji: '🗓️',
                  label: 'Tempo do Ano',
                  value: '${progresso.round()}%',
                  sub: a.n('diasRestantes') != null ? 'faltam ${a.n('diasRestantes')} dias' : 'ano encerrado',
                  color: _amarelo,
                ),
                _KpiTile(
                  width: w,
                  emoji: '📊',
                  label: 'Meses com KPIs',
                  value: '$mesesKpi/12',
                  sub: 'Meses → KPIs',
                  color: _ciano,
                ),
                _KpiTile(
                  width: w,
                  emoji: '💪',
                  label: 'Hábitos',
                  value: _pct(hab),
                  sub: a.s('statusHabitos') ?? '',
                  color: corScore(hab?.round()),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),

        // 2. MAPA DOS 12 MESES (saldo lançado = mês ativo)
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('🔥 Mapa do Ano', style: alnText(13.5, weight: FontWeight.w800)),
                  const Spacer(),
                  Text(
                    '${saldos.where((s) => s['saldo'] != null).length}/12 meses ativos',
                    style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, c) {
                  const gap = 6.0;
                  final cols = c.maxWidth >= 520 ? 12 : 6;
                  final w = (c.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (var i = 0; i < 12; i++)
                        _MesCelula(
                          width: w,
                          mes: i + 1,
                          saldo: i < saldos.length ? _n(saldos[i]['saldo']) : null,
                          onTap: onSelectMes == null ? null : () => onSelectMes!(i + 1),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. PILARES + SALDO MENSAL
        LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth >= 720;
            final pilares = _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('🧭 Pilares da Performance', style: alnText(13, weight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  _Barra(label: '💪 Hábitos', valor: hab, cor: _verde),
                  _Barra(label: '⚡ Execução', valor: exe, cor: _ciano),
                  _Barra(label: '🎯 Metas anuais', valor: metas, cor: _roxo),
                  _Barra(label: '🗓️ Tempo do ano', valor: progresso, cor: _amarelo),
                ],
              ),
            );
            final maxAbs = saldos.fold<double>(1, (m, s) {
              final v = (_n(s['saldo'])?.abs().toDouble()) ?? 0;
              return v > m ? v : m;
            });
            final saldoCard = _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('💰 Saldo por Mês', style: alnText(13, weight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    children: const [
                      _LegendDot(color: _verde, label: 'Positivo'),
                      _LegendDot(color: _vermelho, label: 'Negativo'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 120,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < 12; i++)
                          Expanded(
                            child: Builder(
                              builder: (_) {
                                final s = i < saldos.length ? _n(saldos[i]['saldo']) : null;
                                return GestureDetector(
                                  onTap: onSelectMes == null ? null : () => onSelectMes!(i + 1),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Container(
                                        height: s == null ? 2 : 4 + 92 * (s.abs() / maxAbs),
                                        margin: const EdgeInsets.symmetric(horizontal: 2),
                                        decoration: BoxDecoration(
                                          color: s == null ? kAlnBorder : (s >= 0 ? _verde : _vermelho),
                                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(_mesAbrev[i], style: alnText(9.5, color: kAlnTextSec)),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
            if (!wide) {
              return Column(children: [pilares, const SizedBox(height: 12), saldoCard]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: pilares),
                const SizedBox(width: 12),
                Expanded(child: saldoCard),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

const _mesAbrev = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];
const _mesNome = ['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'];

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kAlnBorder),
    ),
    child: child,
  );
}

class _KpiTile extends StatelessWidget {
  final double width;
  final String emoji;
  final String label;
  final String value;
  final String sub;
  final Color color;

  const _KpiTile({
    required this.width,
    required this.emoji,
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.14), kAlnSurface],
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$emoji $label', style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: alnText(22, weight: FontWeight.w900, color: color)),
          ),
          const SizedBox(height: 2),
          Text(sub, style: alnText(10.5, color: kAlnTextSec), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    ),
  );
}

class _MesCelula extends StatelessWidget {
  final double width;
  final int mes;
  final num? saldo;
  final VoidCallback? onTap;

  const _MesCelula({required this.width, required this.mes, required this.saldo, this.onTap});

  @override
  Widget build(BuildContext context) {
    final ativo = saldo != null;
    final cor = !ativo
        ? kAlnBorder
        : (saldo! >= 0 ? AnoEstrategicoPainel._verde : AnoEstrategicoPainel._vermelho);
    return Tooltip(
      message: '${_mesNome[mes - 1]} · ${ativo ? AnoEstrategicoPainel._brl(saldo) : 'Sem lançamentos'}',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: width,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: ativo ? cor.withValues(alpha: 0.24) : kAlnSurfaceAlt.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: cor, width: ativo ? 1.3 : 1),
          ),
          child: Text(
            _mesNome[mes - 1],
            style: alnText(11, weight: FontWeight.w800, color: ativo ? Colors.white : kAlnTextSec),
          ),
        ),
      ),
    );
  }
}

class _Barra extends StatelessWidget {
  final String label;
  final num? valor;
  final Color cor;

  const _Barra({required this.label, required this.valor, required this.cor});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: alnText(12))),
            Text(
              AnoEstrategicoPainel._pct(valor),
              style: alnText(12, weight: FontWeight.w800, color: cor),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ((valor ?? 0) / 100).clamp(0.0, 1.0).toDouble(),
            minHeight: 7,
            color: cor,
            backgroundColor: kAlnSurfaceAlt,
          ),
        ),
      ],
    ),
  );
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 5),
      Text(label, style: alnText(10.5, color: kAlnTextSec)),
    ],
  );
}
