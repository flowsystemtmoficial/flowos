import 'package:flutter/material.dart';

import '../../data/meses.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show corScore;

/// Painel estratégico do mês (mesmo padrão dos dias e do ano): KPIs, mapa das semanas,
/// evolução semanal e pilares.
class MesEstrategicoPainel extends StatelessWidget {
  final MesRegistro m;
  final ValueChanged<String>? onSelectSemana;

  const MesEstrategicoPainel({super.key, required this.m, this.onSelectSemana});

  static const _verde = Color(0xFF10B981);
  static const _vermelho = Color(0xFFF87171);
  static const _roxo = Color(0xFF8B5CF6);
  static const _ciano = Color(0xFF22D3EE);
  static const _amarelo = Color(0xFFFBBF24);
  static const _azul = Color(0xFF60A5FA);

  static num? _n(dynamic x) => x is num ? x : null;

  static String _brl(num? x) {
    if (x == null) return '—';
    final s = x.abs().toStringAsFixed(2).split('.');
    final inteiro = s[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => '.',
    );
    return '${x < 0 ? '-' : ''}R\$ $inteiro,${s[1]}';
  }

  static String _pct(num? x) => x == null ? '—' : '${x.round()}%';

  @override
  Widget build(BuildContext context) {
    final semanas = m.l('semanas');
    final pilares = m.l('pilaresLista');
    final prog = m.m('progressoChecklist');
    final feitos = _n(prog['feitos']) ?? 0;
    final total = _n(prog['total']) ?? 0;
    final fin = m.financas;
    final balanco = m.n('balanco');
    final efMensal = m.n('efetividadeMensal');
    final perfSem = m.n('performanceSemanal');
    final mediaPilares = m.n('mediaPilares');
    final comDados = semanas
        .where((s) => s['efetividade'] != null || s['performance'] != null)
        .length;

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
                  label: 'Efetividade Mensal',
                  value: _pct(efMensal),
                  sub: 'centrais + execução',
                  color: corScore(efMensal?.round()),
                ),
                _KpiTile(
                  width: w,
                  emoji: '⚡',
                  label: 'Performance Semanal',
                  value: _pct(perfSem),
                  sub: 'Efetividade ${_pct(m.n('efetividadeSemanal'))}',
                  color: _ciano,
                ),
                _KpiTile(
                  width: w,
                  emoji: '🏛',
                  label: 'Média de Pilares',
                  value: mediaPilares == null
                      ? '—'
                      : '${mediaPilares.toStringAsFixed(1)}/10',
                  sub: m.s('statusPilares') ?? '',
                  color: _roxo,
                ),
                _KpiTile(
                  width: w,
                  emoji: '💰',
                  label: 'Balanço Mensal',
                  value: _brl(balanco),
                  sub: fin?['score'] != null
                      ? 'Saúde financeira ${fin!['score']}/100'
                      : 'Sem lançamentos',
                  color: (balanco ?? 0) >= 0 ? _verde : _vermelho,
                ),
                _KpiTile(
                  width: w,
                  emoji: '🛍',
                  label: 'Vendas',
                  value: '${m.n('totalVendas')?.round() ?? '—'}',
                  sub: 'Lucro ${_brl(m.n('lucroTotal'))}',
                  color: _amarelo,
                ),
                _KpiTile(
                  width: w,
                  emoji: '✨',
                  label: 'Gratidão',
                  value: '${m.n('gratidaoTotal') ?? 0}',
                  sub: 'registros no mês',
                  color: _amarelo,
                ),
                _KpiTile(
                  width: w,
                  emoji: '🗓️',
                  label: 'Semanas Vividas',
                  value: '${semanas.length}',
                  sub: '$comDados com dados',
                  color: _azul,
                ),
                _KpiTile(
                  width: w,
                  emoji: '🧭',
                  label: 'Revisão Mensal',
                  value: '${feitos.round()}/${total.round()}',
                  sub: m.revisado ? 'revisado ✅' : 'checklist da estrutura',
                  color: m.revisado ? _verde : _azul,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),

        // 2. MAPA DAS SEMANAS
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '🔥 Mapa do Mês',
                    style: alnText(13.5, weight: FontWeight.w800),
                  ),
                  const Spacer(),
                  Text(
                    '$comDados/${semanas.length} semanas ativas',
                    style: alnText(
                      11.5,
                      color: kAlnTextSec,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (semanas.isEmpty)
                Text(
                  'Sem semanas vividas neste mês ainda.',
                  style: alnText(12.5, color: kAlnTextSec),
                )
              else
                LayoutBuilder(
                  builder: (context, c) {
                    const gap = 8.0;
                    final cols = c.maxWidth >= 520 ? 5 : 3;
                    final w = (c.maxWidth - gap * (cols - 1)) / cols;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final (i, s) in semanas.indexed)
                          _SemanaCelula(
                            width: w,
                            n: i + 1,
                            perf: _n(s['performance']),
                            gratidao: _n(s['gratidao']),
                            onTap: onSelectSemana == null || s['inicio'] == null
                                ? null
                                : () => onSelectSemana!('${s['inicio']}'),
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. EVOLUÇÃO SEMANAL + PILARES
        LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth >= 720;
            final evolucao = _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '📈 Evolução: Efetividade vs Performance',
                    style: alnText(13, weight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Wrap(
                    spacing: 12,
                    children: [
                      _LegendDot(color: _roxo, label: 'Efetividade %'),
                      _LegendDot(color: _ciano, label: 'Performance %'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (semanas.isEmpty)
                    Text(
                      'Sem dados semanais.',
                      style: alnText(12, color: kAlnTextSec),
                    )
                  else
                    SizedBox(
                      height: 130,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final (i, s) in semanas.indexed)
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        _Coluna(
                                          valor: _n(s['efetividade']),
                                          cor: _roxo,
                                        ),
                                        const SizedBox(width: 3),
                                        _Coluna(
                                          valor: _n(s['performance']),
                                          cor: _ciano,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'S${i + 1}',
                                    style: alnText(9.5, color: kAlnTextSec),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            );
            final pilaresCard = _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '🏛 Pilares do Mês',
                    style: alnText(13, weight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  if (pilares.isEmpty)
                    Text(
                      'Avalie cada pilar nas semanas.',
                      style: alnText(12, color: kAlnTextSec),
                    )
                  else
                    for (final p in pilares)
                      _Barra(
                        label: '${p['emoji'] ?? ''} ${p['nome']}',
                        valor: _n(p['media']) == null
                            ? null
                            : _n(p['media'])! * 10,
                        texto: _n(p['media']) == null
                            ? '—'
                            : '${_n(p['media'])!.toStringAsFixed(1)}/10',
                        cor: corScore(
                          _n(p['media']) == null
                              ? null
                              : (_n(p['media'])! * 10).round(),
                        ),
                      ),
                ],
              ),
            );
            if (!wide) {
              return Column(
                children: [evolucao, const SizedBox(height: 12), pilaresCard],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: evolucao),
                const SizedBox(width: 12),
                Expanded(child: pilaresCard),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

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
          Text(
            '$emoji $label',
            style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: alnText(22, weight: FontWeight.w900, color: color),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: alnText(10.5, color: kAlnTextSec),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ),
  );
}

class _SemanaCelula extends StatelessWidget {
  final double width;
  final int n;
  final num? perf;
  final num? gratidao;
  final VoidCallback? onTap;

  const _SemanaCelula({
    required this.width,
    required this.n,
    required this.perf,
    required this.gratidao,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ativo = perf != null;
    final cor = ativo ? corScore(perf!.round()) : kAlnBorder;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: ativo
              ? cor.withValues(alpha: 0.22)
              : kAlnSurfaceAlt.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cor, width: ativo ? 1.3 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Semana $n',
              style: alnText(11, color: kAlnTextSec, weight: FontWeight.w700),
            ),
            Text(
              ativo ? '${perf!.round()}%' : '—',
              style: alnText(
                17,
                weight: FontWeight.w900,
                color: ativo ? Colors.white : kAlnTextSec,
              ),
            ),
            Text(
              '✨ ${gratidao ?? 0}',
              style: alnText(10.5, color: kAlnTextSec),
            ),
          ],
        ),
      ),
    );
  }
}

class _Coluna extends StatelessWidget {
  final num? valor;
  final Color cor;
  const _Coluna({required this.valor, required this.cor});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final v = (valor ?? 0).clamp(0, 100) / 100;
      return Container(
        width: 12,
        height: valor == null ? 2 : 4 + (c.maxHeight - 4) * v,
        decoration: BoxDecoration(
          color: valor == null ? kAlnBorder : cor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        ),
      );
    },
  );
}

class _Barra extends StatelessWidget {
  final String label;
  final num? valor;
  final String texto;
  final Color cor;

  const _Barra({
    required this.label,
    required this.valor,
    required this.texto,
    required this.cor,
  });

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
              texto,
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
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: alnText(10.5, color: kAlnTextSec)),
    ],
  );
}
