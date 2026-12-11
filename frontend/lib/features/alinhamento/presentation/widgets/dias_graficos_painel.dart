import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../data/dias.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show corScore;

/// Painel épico de gráficos e telemetria para a tela Histórico de Dias.
class DiasGraficosPainel extends StatelessWidget {
  final List<DiaCiclo> dias;
  final MetasDia metas;
  final ValueChanged<DiaCiclo>? onSelectDia;

  const DiasGraficosPainel({
    super.key,
    required this.dias,
    required this.metas,
    this.onSelectDia,
  });

  @override
  Widget build(BuildContext context) {
    // Ordena do mais antigo para o mais recente para leitura cronológica (esq → dir)
    final ordenados = [...dias]..sort((a, b) => a.dia.compareTo(b.dia));
    final registrados = ordenados.where((d) => d.registrado).toList();
    final comScore = registrados.where((d) => d.scoreDia != null).toList();
    final comSono = registrados.where((d) => d.horasSono != null).toList();

    final scoreMedio = comScore.isEmpty
        ? null
        : (comScore.map((d) => d.scoreDia!).reduce((a, b) => a + b) / comScore.length).round();
    final sonoMedio = comSono.isEmpty
        ? null
        : comSono.map((d) => d.horasSono!).reduce((a, b) => a + b) / comSono.length;
    final acaoMedia = registrados.isEmpty
        ? null
        : (registrados.map((d) => d.scoreAcao).reduce((a, b) => a + b) / registrados.length).round();
    final totalProdMin = registrados.fold<int>(0, (acc, d) => acc + d.tempoProdutivo);

    String fmtHm(int min) => '${min ~/ 60}h${(min % 60).toString().padLeft(2, '0')}';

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
                  label: 'Score Médio',
                  value: scoreMedio == null ? '—' : '$scoreMedio',
                  sub: '${registrados.length}/${ordenados.length} dias registrados',
                  color: corScore(scoreMedio),
                ),
                _KpiTile(
                  width: w,
                  emoji: '🌙',
                  label: 'Sono Médio',
                  value: sonoMedio == null ? '—' : '${sonoMedio.toStringAsFixed(1)}h',
                  sub: 'Meta: ${metas.metaSonoH.toStringAsFixed(1)}h/noite',
                  color: const Color(0xFF818CF8),
                ),
                _KpiTile(
                  width: w,
                  emoji: '⚡',
                  label: 'Ação Média',
                  value: acaoMedia == null ? '—' : '$acaoMedia%',
                  sub: 'Execução diária',
                  color: const Color(0xFF22D3EE),
                ),
                _KpiTile(
                  width: w,
                  emoji: '⏱️',
                  label: 'Tempo Produtivo',
                  value: fmtHm(totalProdMin),
                  sub: registrados.isEmpty ? 'Sem registros' : 'Média ${fmtHm(totalProdMin ~/ registrados.length)}/dia',
                  color: const Color(0xFF10B981),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),

        // 2. HEATMAP DE CONSISTÊNCIA (28 DIAS)
        Container(
          padding: const EdgeInsets.all(14),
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
                  Text('🔥 Mapa de Consistência', style: alnText(13.5, weight: FontWeight.w800)),
                  const Spacer(),
                  Text(
                    '${registrados.length} ativos',
                    style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in ordenados)
                    Tooltip(
                      message: d.registrado
                          ? '${d.dia.day.toString().padLeft(2, '0')}/${d.dia.month.toString().padLeft(2, '0')} · Score ${d.scoreDia ?? '—'} · Ação ${d.scoreAcao}%'
                          : '${d.dia.day.toString().padLeft(2, '0')}/${d.dia.month.toString().padLeft(2, '0')} · Sem registro',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(7),
                        onTap: onSelectDia == null ? null : () => onSelectDia!(d),
                        child: Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: d.registrado
                                ? corScore(d.scoreDia).withValues(alpha: 0.24)
                                : kAlnSurfaceAlt.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: d.registrado ? corScore(d.scoreDia) : kAlnBorder,
                              width: d.registrado ? 1.3 : 1,
                            ),
                          ),
                          child: Text(
                            '${d.dia.day}',
                            style: alnText(
                              10.5,
                              weight: FontWeight.w800,
                              color: d.registrado ? Colors.white : kAlnTextSec,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. GRÁFICOS LADO A LADO (EVOLUÇÃO SCORE + SONO)
        LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth >= 720;
            final chartScore = _ChartCard(
              title: '📈 Evolução: Score do Dia vs Ação (%)',
              legend: const [
                _LegendDot(color: Color(0xFF8B5CF6), label: 'Score do Dia'),
                _LegendDot(color: Color(0xFF22D3EE), label: 'Ação %'),
              ],
              child: SizedBox(
                height: 165,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _ScoreLinePainter(dias: ordenados),
                ),
              ),
            );
            final chartSono = _ChartCard(
              title: '🌙 Sono por Noite (Meta: ${metas.metaSonoH.toStringAsFixed(1)}h)',
              legend: const [
                _LegendDot(color: Color(0xFF10B981), label: 'Na meta'),
                _LegendDot(color: Color(0xFFF5C542), label: 'Curto/Excesso'),
                _LegendDot(color: Color(0xFFF87171), label: 'Privação'),
              ],
              child: SizedBox(
                height: 165,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _SonoBarPainter(dias: ordenados, metaSono: metas.metaSonoH),
                ),
              ),
            );

            if (!wide) {
              return Column(
                children: [
                  chartScore,
                  const SizedBox(height: 12),
                  chartSono,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: chartScore),
                const SizedBox(width: 12),
                Expanded(child: chartSono),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
      ],
    );
  }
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
  Widget build(BuildContext context) {
    return SizedBox(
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
            Text(value, style: alnText(22, weight: FontWeight.w900, color: color)),
            const SizedBox(height: 2),
            Text(sub, style: alnText(10.5, color: kAlnTextSec), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final List<Widget> legend;
  final Widget child;

  const _ChartCard({required this.title, required this.legend, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: alnText(13, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(spacing: 12, runSpacing: 4, children: legend),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(label, style: alnText(10.5, color: kAlnTextSec)),
      ],
    );
  }
}

class _ScoreLinePainter extends CustomPainter {
  final List<DiaCiclo> dias;
  _ScoreLinePainter({required this.dias});

  @override
  void paint(Canvas canvas, Size size) {
    if (dias.isEmpty) return;
    final gridPaint = Paint()
      ..color = kAlnBorder.withValues(alpha: 0.6)
      ..strokeWidth = 1;

    for (final pct in [0.25, 0.5, 0.75, 1.0]) {
      final y = size.height * (1 - pct);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final n = dias.length;
    double xAt(int i) => n == 1 ? size.width / 2 : (i / (n - 1)) * size.width;
    double yAt(num val) => size.height - (val.clamp(0, 100) / 100) * size.height;

    final acaoPath = Path();
    final scorePoints = <Offset>[];
    var startedAcao = false;

    for (var i = 0; i < n; i++) {
      final d = dias[i];
      if (!d.registrado) continue;
      final x = xAt(i);
      final yAcao = yAt(d.scoreAcao);
      if (!startedAcao) {
        acaoPath.moveTo(x, yAcao);
        startedAcao = true;
      } else {
        acaoPath.lineTo(x, yAcao);
      }
      if (d.scoreDia != null) {
        scorePoints.add(Offset(x, yAt(d.scoreDia!)));
      }
    }

    if (startedAcao) {
      final acaoPaint = Paint()
        ..color = const Color(0xFF22D3EE).withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawPath(acaoPath, acaoPaint);
    }

    if (scorePoints.isNotEmpty) {
      final linePath = Path()..moveTo(scorePoints.first.dx, scorePoints.first.dy);
      for (var i = 1; i < scorePoints.length; i++) {
        final prev = scorePoints[i - 1];
        final curr = scorePoints[i];
        final cx = (prev.dx + curr.dx) / 2;
        linePath.cubicTo(cx, prev.dy, cx, curr.dy, curr.dx, curr.dy);
      }

      if (scorePoints.length > 1) {
        final fillPath = Path.from(linePath)
          ..lineTo(scorePoints.last.dx, size.height)
          ..lineTo(scorePoints.first.dx, size.height)
          ..close();
        final fillPaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF8B5CF6).withValues(alpha: 0.35),
              const Color(0xFF8B5CF6).withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
        canvas.drawPath(fillPath, fillPaint);
      }

      final scorePaint = Paint()
        ..color = const Color(0xFF8B5CF6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(linePath, scorePaint);

      final dotPaint = Paint()..color = Colors.white;
      final dotBorder = Paint()
        ..color = const Color(0xFF8B5CF6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (final p in scorePoints) {
        canvas.drawCircle(p, 3.8, dotPaint);
        canvas.drawCircle(p, 3.8, dotBorder);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ScoreLinePainter old) => old.dias != dias;
}

class _SonoBarPainter extends CustomPainter {
  final List<DiaCiclo> dias;
  final double metaSono;
  _SonoBarPainter({required this.dias, required this.metaSono});

  @override
  void paint(Canvas canvas, Size size) {
    if (dias.isEmpty) return;
    const maxH = 12.0;

    final gridPaint = Paint()
      ..color = kAlnBorder.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    for (final h in [4.0, 8.0, 12.0]) {
      final y = size.height * (1 - h / maxH);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Linha tracejada da meta de sono
    final metaY = size.height * (1 - (metaSono.clamp(0, maxH) / maxH));
    final metaPaint = Paint()
      ..color = const Color(0xFF818CF8).withValues(alpha: 0.7)
      ..strokeWidth = 1.4;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, metaY), Offset(math.min(x + 4, size.width), metaY), metaPaint);
    }

    final n = dias.length;
    final slotW = size.width / n;
    final barW = math.max(3.0, slotW * 0.56);

    for (var i = 0; i < n; i++) {
      final h = dias[i].horasSono;
      if (h == null || h <= 0) continue;
      final barH = (h.clamp(0, maxH) / maxH) * size.height;
      final left = i * slotW + (slotW - barW) / 2;
      final top = size.height - barH;
      final Color cor;
      if (h >= metaSono - 0.5 && h <= metaSono + 1.5) {
        cor = const Color(0xFF10B981);
      } else if (h >= metaSono - 1.5) {
        cor = const Color(0xFFF5C542);
      } else {
        cor = const Color(0xFFF87171);
      }
      final rrect = RRect.fromRectAndCorners(
        Rect.fromLTWH(left, top, barW, barH),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(rrect, Paint()..color = cor);
    }
  }

  @override
  bool shouldRepaint(covariant _SonoBarPainter old) => old.dias != dias || old.metaSono != metaSono;
}

