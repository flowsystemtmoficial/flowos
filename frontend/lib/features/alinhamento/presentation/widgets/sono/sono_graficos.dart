import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../data/sono_estrategico.dart';
import '../../alinhamento_theme.dart';
import 'sono_ui.dart';

FlGridData _grade() => FlGridData(
  show: true,
  drawVerticalLine: false,
  getDrawingHorizontalLine: (_) => const FlLine(color: Color(0x1FFFFFFF), strokeWidth: 1),
);

Widget _rotulo(String t) => Text(t, style: alnText(9.5, color: kAlnTextSec));

/// Rótulos do eixo X (datas) mostrados só a cada `passo` noites.
SideTitles _datasX(List<NoiteEstrategica> l) {
  final passo = (l.length / 6).ceil().clamp(1, 999);
  return SideTitles(
    showTitles: true,
    reservedSize: 22,
    interval: 1,
    getTitlesWidget: (v, meta) {
      final i = v.toInt();
      if (i < 0 || i >= l.length || i % passo != 0) return const SizedBox.shrink();
      return SideTitleWidget(axisSide: meta.axisSide, child: _rotulo(sonoDdmm(l[i].dia)));
    },
  );
}

AxisTitles _esquerda({double reserved = 30, String Function(double)? fmt}) => AxisTitles(
  sideTitles: SideTitles(
    showTitles: true,
    reservedSize: reserved,
    getTitlesWidget: (v, meta) => SideTitleWidget(
      axisSide: meta.axisSide,
      child: _rotulo(fmt == null ? v.toStringAsFixed(0) : fmt(v)),
    ),
  ),
);

const _semTitulos = AxisTitles(sideTitles: SideTitles(showTitles: false));

/// Dívida de sono acumulada no período (acima de 0 = devendo; abaixo = crédito).
class SonoDividaChart extends StatelessWidget {
  final List<NoiteEstrategica> serie;
  const SonoDividaChart({super.key, required this.serie});

  @override
  Widget build(BuildContext context) {
    final spots = [for (var i = 0; i < serie.length; i++) FlSpot(i.toDouble(), serie[i].divida)];
    final devendo = serie.isNotEmpty && serie.last.divida > 0;
    final cor = devendo ? kSonoLaranja : kSonoVerde;
    final vals = serie.map((n) => n.divida);
    final minY = (vals.reduce((a, b) => a < b ? a : b)).clamp(-1000.0, 0.0) - 1;
    final maxY = (vals.reduce((a, b) => a > b ? a : b)).clamp(0.0, 1000.0) + 1;
    return SizedBox(
      height: 170,
      child: LineChart(
        LineChartData(
          minY: minY,
          maxY: maxY,
          gridData: _grade(),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: _semTitulos,
            rightTitles: _semTitulos,
            leftTitles: _esquerda(fmt: (v) => '${v.toStringAsFixed(0)}h'),
            bottomTitles: AxisTitles(sideTitles: _datasX(serie)),
          ),
          extraLinesData: ExtraLinesData(
            horizontalLines: [HorizontalLine(y: 0, color: Colors.white54, strokeWidth: 1, dashArray: [6, 4])],
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF1E1E4A),
              getTooltipItems: (ts) => [
                for (final t in ts)
                  LineTooltipItem(
                    '${sonoDdmm(serie[t.spotIndex].dia)}\n${t.y > 0 ? 'dívida' : 'crédito'} ${sonoHm(t.y.abs())}',
                    alnText(11.5, weight: FontWeight.w700),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              curveSmoothness: 0.25,
              color: cor,
              barWidth: 3,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [cor.withValues(alpha: 0.35), cor.withValues(alpha: 0.02)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Horas por noite (barras coloridas pela meta) com linha tracejada da meta.
class SonoBarrasChart extends StatelessWidget {
  final List<NoiteEstrategica> serie;
  final double meta;
  const SonoBarrasChart({super.key, required this.serie, required this.meta});

  @override
  Widget build(BuildContext context) {
    final maxH = serie.map((n) => n.horas).fold<double>(meta, (a, b) => a > b ? a : b) + 1;
    final largura = serie.length > 45 ? 3.0 : (serie.length > 20 ? 6.0 : 10.0);
    return SizedBox(
      height: 190,
      child: BarChart(
        BarChartData(
          maxY: maxH,
          minY: 0,
          alignment: BarChartAlignment.spaceBetween,
          gridData: _grade(),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: _semTitulos,
            rightTitles: _semTitulos,
            leftTitles: _esquerda(fmt: (v) => '${v.toStringAsFixed(0)}h'),
            bottomTitles: AxisTitles(sideTitles: _datasX(serie)),
          ),
          extraLinesData: ExtraLinesData(
            horizontalLines: [
              HorizontalLine(
                y: meta,
                color: Colors.white70,
                strokeWidth: 1,
                dashArray: [6, 4],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  style: alnText(9.5, color: Colors.white70),
                  labelResolver: (_) => 'meta ${sonoN(meta)}h',
                ),
              ),
            ],
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF1E1E4A),
              getTooltipItem: (g, gi, r, ri) {
                final n = serie[g.x];
                return BarTooltipItem(
                  '${sonoDdmm(n.dia)} · ${sonoHm(n.horas)}\n${n.status}',
                  alnText(11.5, weight: FontWeight.w700),
                );
              },
            ),
          ),
          barGroups: [
            for (var i = 0; i < serie.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: serie[i].horas,
                    width: largura,
                    color: corNoite(serie[i].horas, meta),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Tendência: horas por noite (fina) e média móvel de 7 noites (grossa) contra a meta.
class SonoTendenciaChart extends StatelessWidget {
  final List<NoiteEstrategica> serie;
  final double meta;
  const SonoTendenciaChart({super.key, required this.serie, required this.meta});

  @override
  Widget build(BuildContext context) {
    final maxH = serie.map((n) => n.horas).fold<double>(meta, (a, b) => a > b ? a : b) + 1;
    return SizedBox(
      height: 170,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: maxH,
          gridData: _grade(),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: _semTitulos,
            rightTitles: _semTitulos,
            leftTitles: _esquerda(fmt: (v) => '${v.toStringAsFixed(0)}h'),
            bottomTitles: AxisTitles(sideTitles: _datasX(serie)),
          ),
          extraLinesData: ExtraLinesData(
            horizontalLines: [HorizontalLine(y: meta, color: Colors.white54, strokeWidth: 1, dashArray: [6, 4])],
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF1E1E4A),
              getTooltipItems: (ts) => [
                for (final t in ts)
                  LineTooltipItem(
                    t.barIndex == 0
                        ? '${sonoDdmm(serie[t.spotIndex].dia)} · ${sonoHm(t.y)}'
                        : 'média 7: ${sonoHm(t.y)}',
                    alnText(11, weight: FontWeight.w700, color: t.barIndex == 0 ? Colors.white : kSonoLua),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (var i = 0; i < serie.length; i++) FlSpot(i.toDouble(), serie[i].horas)],
              color: kSonoAzul.withValues(alpha: 0.55),
              barWidth: 1.5,
              dotData: FlDotData(
                show: serie.length <= 45,
                getDotPainter: (s, _, __, i) =>
                    FlDotCirclePainter(radius: 2.5, color: corNoite(serie[i].horas, meta), strokeWidth: 0),
              ),
            ),
            LineChartBarData(
              spots: [for (var i = 0; i < serie.length; i++) FlSpot(i.toDouble(), serie[i].mediaMovel)],
              isCurved: true,
              curveSmoothness: 0.3,
              color: kSonoLua,
              barWidth: 3.5,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [kSonoIndigo.withValues(alpha: 0.3), kSonoIndigo.withValues(alpha: 0.0)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Média de horas por dia da semana (a pior noite fica em destaque).
class SonoSemanalChart extends StatelessWidget {
  final List<MediaSemanal> semanal;
  final double meta;
  const SonoSemanalChart({super.key, required this.semanal, required this.meta});

  @override
  Widget build(BuildContext context) {
    // Começa na segunda: [Seg..Sáb, Dom].
    final ordem = [...semanal.skip(1), semanal.first];
    final comDado = ordem.where((s) => s.media != null).toList();
    final pior = comDado.length >= 3 ? comDado.reduce((a, b) => b.media! < a.media! ? b : a) : null;
    final maxH = ordem.map((s) => s.media ?? 0).fold<double>(meta, (a, b) => a > b ? a : b) + 1;
    return SizedBox(
      height: 160,
      child: BarChart(
        BarChartData(
          maxY: maxH,
          minY: 0,
          gridData: _grade(),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: _semTitulos,
            rightTitles: _semTitulos,
            leftTitles: _esquerda(fmt: (v) => '${v.toStringAsFixed(0)}h'),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                getTitlesWidget: (v, meta) {
                  final nome = ordem[v.toInt()].diaSemana;
                  return SideTitleWidget(axisSide: meta.axisSide, child: _rotulo(nome.substring(0, 3)));
                },
              ),
            ),
          ),
          extraLinesData: ExtraLinesData(
            horizontalLines: [HorizontalLine(y: meta, color: Colors.white54, strokeWidth: 1, dashArray: [6, 4])],
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF1E1E4A),
              getTooltipItem: (g, gi, r, ri) {
                final s = ordem[g.x];
                return BarTooltipItem(
                  '${s.diaSemana}\n${s.media == null ? 'sem dados' : sonoHm(s.media!)} · ${s.noites} noite(s)',
                  alnText(11.5, weight: FontWeight.w700),
                );
              },
            ),
          ),
          barGroups: [
            for (var i = 0; i < ordem.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: ordem[i].media ?? 0,
                    width: 18,
                    color: ordem[i].media == null
                        ? Colors.white12
                        : (identical(ordem[i], pior) ? kSonoVermelho : corNoite(ordem[i].media!, meta)),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Distribuição de ciclos de 90 min por noite.
class SonoCiclosChart extends StatelessWidget {
  final List<FaixaCiclos> faixas;
  final int ciclosAlvo;
  const SonoCiclosChart({super.key, required this.faixas, required this.ciclosAlvo});

  @override
  Widget build(BuildContext context) {
    final maxN = faixas.map((f) => f.noites).fold<int>(1, (a, b) => a > b ? a : b) + 1;
    return SizedBox(
      height: 140,
      child: BarChart(
        BarChartData(
          maxY: maxN.toDouble(),
          minY: 0,
          gridData: _grade(),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: _semTitulos,
            rightTitles: _semTitulos,
            leftTitles: _esquerda(reserved: 24),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  axisSide: meta.axisSide,
                  child: _rotulo('${faixas[v.toInt()].rotulo} ciclos'),
                ),
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF1E1E4A),
              getTooltipItem: (g, gi, r, ri) => BarTooltipItem(
                '${faixas[g.x].noites} noite(s)',
                alnText(11.5, weight: FontWeight.w700),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < faixas.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: faixas[i].noites.toDouble(),
                    width: 26,
                    // Faixas a partir do alvo (ex.: 5 ciclos) são as reparadoras.
                    color: i + 3 >= ciclosAlvo ? kSonoVerde : (i + 3 == ciclosAlvo - 1 ? kSonoAzul : kSonoLaranja),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
