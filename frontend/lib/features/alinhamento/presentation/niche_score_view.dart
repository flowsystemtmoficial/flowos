import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/business_market.dart';
import 'alinhamento_theme.dart';

/// Definição de cada um dos 10 critérios do Niche Score.
class NicheScoreCriterionMeta {
  final String key;
  final String shortLabel;
  final String fullTitle;
  final String description;

  const NicheScoreCriterionMeta({
    required this.key,
    required this.shortLabel,
    required this.fullTitle,
    required this.description,
  });
}

const kNicheScoreCriteria = <NicheScoreCriterionMeta>[
  NicheScoreCriterionMeta(
    key: 'mercado_grande',
    shortLabel: 'Tamanho',
    fullTitle: '1. Mercado grande',
    description:
        'Tamanho total do mercado endereçável e volume de empresas atuantes no segmento.',
  ),
  NicheScoreCriterionMeta(
    key: 'mercado_crescendo',
    shortLabel: 'Crescimento',
    fullTitle: '2. Mercado crescendo',
    description:
        'Setor em expansão contínua com entrada constante de novos players e investimentos.',
  ),
  NicheScoreCriterionMeta(
    key: 'capacidade_financeira',
    shortLabel: 'Capacidade',
    fullTitle: '3. Capacidade financeira',
    description:
        'Capacidade real das empresas de pagar por soluções de alto valor e investir.',
  ),
  NicheScoreCriterionMeta(
    key: 'dor_frequente',
    shortLabel: 'Frequência',
    fullTitle: '4. Dor frequente',
    description:
        'Problema diário ou semanal recorrente que consome tempo e recursos da equipe.',
  ),
  NicheScoreCriterionMeta(
    key: 'dor_relevante',
    shortLabel: 'Impacto',
    fullTitle: '5. Dor financeiramente relevante',
    description:
        'Impacto direto no faturamento e no caixa quando o problema ocorre (custo elevado).',
  ),
  NicheScoreCriterionMeta(
    key: 'facil_encontrar',
    shortLabel: 'Acesso',
    fullTitle: '6. Fácil de encontrar empresas',
    description:
        'Canais públicos, bases, mapeamentos e facilidade de mapear os decisores.',
  ),
  NicheScoreCriterionMeta(
    key: 'facil_reunioes',
    shortLabel: 'Reuniões',
    fullTitle: '7. Fácil de gerar reuniões',
    description:
        'Abertura e receptividade dos tomadores de decisão para conversas comerciais.',
  ),
  NicheScoreCriterionMeta(
    key: 'valor_mensuravel',
    shortLabel: 'Medição',
    fullTitle: '8. Valor gerado é mensurável',
    description:
        'Retorno sobre investimento (ROI) claro em receita adicional ou horas economizadas.',
  ),
  NicheScoreCriterionMeta(
    key: 'ia_fecha_gap',
    shortLabel: 'Aderência IA',
    fullTitle: '9. IA consegue fechar o gap',
    description:
        'Automações e agentes inteligentes conseguem resolver o gargalo de ponta a ponta.',
  ),
  NicheScoreCriterionMeta(
    key: 'potencial_recorrencia',
    shortLabel: 'Recorrência',
    fullTitle: '10. Potencial de recorrência',
    description:
        'Necessidade contínua de acompanhamento, otimização e receita mensal previsível.',
  ),
];

/// Widget principal da aba de Niche Score (com Radar Chart e critérios de avaliação de 1 a 5).
class NicheScoreTabView extends StatelessWidget {
  final String nicheName;
  final MarketNicheScore score;
  final ValueChanged<MarketNicheScore> onScoreChanged;
  final VoidCallback? onScrollToCriteria;

  const NicheScoreTabView({
    super.key,
    required this.nicheName,
    required this.score,
    required this.onScoreChanged,
    this.onScrollToCriteria,
  });

  List<int> _extractValues() {
    return [
      score.mercadoGrande,
      score.mercadoCrescendo,
      score.capacidadeFinanceira,
      score.dorFrequente,
      score.dorRelevante,
      score.facilEncontrar,
      score.facilReunioes,
      score.valorMensuravel,
      score.iaFechaGap,
      score.potencialRecorrencia,
    ];
  }

  void _updateValue(int index, int value) {
    switch (index) {
      case 0:
        onScoreChanged(score.copyWith(mercadoGrande: value));
        break;
      case 1:
        onScoreChanged(score.copyWith(mercadoCrescendo: value));
        break;
      case 2:
        onScoreChanged(score.copyWith(capacidadeFinanceira: value));
        break;
      case 3:
        onScoreChanged(score.copyWith(dorFrequente: value));
        break;
      case 4:
        onScoreChanged(score.copyWith(dorRelevante: value));
        break;
      case 5:
        onScoreChanged(score.copyWith(facilEncontrar: value));
        break;
      case 6:
        onScoreChanged(score.copyWith(facilReunioes: value));
        break;
      case 7:
        onScoreChanged(score.copyWith(valorMensuravel: value));
        break;
      case 8:
        onScoreChanged(score.copyWith(iaFechaGap: value));
        break;
      case 9:
        onScoreChanged(score.copyWith(potencialRecorrencia: value));
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final values = _extractValues();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Card Superior: O Desenho da sua Avaliação (Radar Chart + Resumo) ──
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF0F0E17),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF2A243D), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.08),
                  blurRadius: 32,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header textual da seção
                Text(
                  'TRANSFORME INTUIÇÃO EM CRITÉRIO.',
                  style: alnText(
                    11,
                    weight: FontWeight.w800,
                    color: const Color(0xFFA78BFA).withValues(alpha: 0.9),
                  ).copyWith(letterSpacing: 1.6),
                ),
                const SizedBox(height: 6),
                Text(
                  'O desenho da sua avaliação',
                  style: alnText(
                    22,
                    weight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 24),

                // Radar Chart e Resumo Lateral
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 700;
                    final radarWidget = Center(
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: 320,
                          height: 320,
                          child: CustomPaint(
                            size: const Size(320, 320),
                            painter: NicheScoreRadarPainter(
                              values: values,
                              labels: kNicheScoreCriteria
                                  .map((c) => c.shortLabel)
                                  .toList(),
                            ),
                          ),
                        ),
                      ),
                    );

                    final summaryWidget = _buildSummaryPanel(context);

                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(flex: 5, child: radarWidget),
                          const SizedBox(width: 24),
                          Expanded(flex: 4, child: summaryWidget),
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        radarWidget,
                        const SizedBox(height: 20),
                        summaryWidget,
                      ],
                    );
                  },
                ),

                const SizedBox(height: 24),
                const Divider(color: Color(0xFF231E33), height: 1),
                const SizedBox(height: 14),

                // Legenda de rodapé
                Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: const Color(0xFFA78BFA).withValues(alpha: 0.75),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'O radar acompanha suas notas. Critérios sem nota permanecem em zero.',
                        style: alnText(
                          12,
                          color: const Color(0xFF9E8FB2),
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ── Seção dos 10 Critérios de Avaliação (Notas 1 a 5) ──
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0xFF7C3AED).withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  'CRITÉRIOS',
                  style: alnText(
                    11,
                    weight: FontWeight.w800,
                    color: const Color(0xFFC084FC),
                  ).copyWith(letterSpacing: 1.2),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Classifique cada critério de 1 a 5',
                  style: alnText(
                    15,
                    weight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Lista de cards dos 10 critérios
          for (int i = 0; i < kNicheScoreCriteria.length; i++) ...[
            _CriterionCard(
              index: i,
              meta: kNicheScoreCriteria[i],
              currentValue: values[i],
              onValueChanged: (val) => _updateValue(i, val),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryPanel(BuildContext context) {
    final title = nicheName.trim().isNotEmpty
        ? nicheName.trim()
        : 'Nicho sem título';
    final total = score.totalScore;
    final evaluated = score.evaluatedCount;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF161324).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2E2644)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'SEU NICHO',
            style: alnText(
              11,
              weight: FontWeight.w800,
              color: const Color(0xFFA78BFA),
            ).copyWith(letterSpacing: 1.2),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: alnText(
              22,
              weight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),

          // Pontuação total
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$total',
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: -1,
                  fontFamily: 'Roboto',
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '/ 50',
                style: alnText(
                  20,
                  weight: FontWeight.w700,
                  color: const Color(0xFF9E8FB2),
                ),
              ),
            ],
          ),

          const SizedBox(height: 4),
          Text(
            '$evaluated de 10 critérios avaliados',
            style: alnText(
              13,
              weight: FontWeight.w600,
              color: evaluated == 10
                  ? const Color(0xFF4ADE80)
                  : const Color(0xFFC4B5FD),
            ),
          ),

          const SizedBox(height: 14),

          // Barra de progresso do score
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: total / 50.0,
              minHeight: 6,
              backgroundColor: const Color(0xFF261E38),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFFA855F7),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Botão/Link Preencher os critérios
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: onScrollToCriteria,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'Preencher os critérios ↓',
                style: alnText(
                  13,
                  weight: FontWeight.w700,
                  color: const Color(0xFFC084FC),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card individual para avaliação de um critério de 1 a 5.
class _CriterionCard extends StatelessWidget {
  final int index;
  final NicheScoreCriterionMeta meta;
  final int currentValue;
  final ValueChanged<int> onValueChanged;

  const _CriterionCard({
    required this.index,
    required this.meta,
    required this.currentValue,
    required this.onValueChanged,
  });

  @override
  Widget build(BuildContext context) {
    final hasScore = currentValue > 0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: hasScore ? const Color(0xFF14121F) : const Color(0xFF111218),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasScore
              ? const Color(0xFF7C3AED).withValues(alpha: 0.5)
              : const Color(0xFF222634),
          width: hasScore ? 1.3 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                meta.fullTitle,
                style: alnText(
                  13.5,
                  weight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              if (hasScore)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C3AED).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Nota: $currentValue',
                    style: alnText(
                      10.5,
                      weight: FontWeight.w800,
                      color: const Color(0xFFC084FC),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            meta.description,
            style: alnText(
              12,
              color: const Color(0xFF9E8FB2),
            ),
          ),
          const SizedBox(height: 12),

          // Seletores de 1 a 5 com quebra automática (Wrap)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (int val = 1; val <= 5; val++) _buildScoreChip(val),
              if (hasScore)
                TextButton(
                  onPressed: () => onValueChanged(0),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: const Color(0xFF94A3B8),
                  ),
                  child: Text(
                    'Limpar',
                    style: alnText(11, color: const Color(0xFF94A3B8)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScoreChip(int value) {
    final isSelected = currentValue == value;
    final isCovered = currentValue >= value;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        // Se clicar no mesmo valor, alterna para 0; senão atribui o novo valor
        onValueChanged(currentValue == value ? 0 : value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 38,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF8B5CF6)
              : (isCovered
                  ? const Color(0xFF7C3AED).withValues(alpha: 0.2)
                  : const Color(0xFF1B1A28)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFC084FC)
                : (isCovered
                    ? const Color(0xFF7C3AED).withValues(alpha: 0.5)
                    : const Color(0xFF2C283C)),
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF8B5CF6).withValues(alpha: 0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          '$value',
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
            color: isSelected
                ? Colors.white
                : (isCovered
                    ? const Color(0xFFE9D5FF)
                    : const Color(0xFF94A3B8)),
          ),
        ),
      ),
    );
  }
}

/// CustomPainter para desenhar o Radar Chart com 10 eixos e decágonos concêntricos.
class NicheScoreRadarPainter extends CustomPainter {
  final List<int> values;
  final List<String> labels;

  const NicheScoreRadarPainter({
    required this.values,
    required this.labels,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    // Margem para os rótulos de texto ao redor
    final maxRadius = (size.width / 2) - 46.0;
    const numAxes = 10;
    const angleStep = 2 * math.pi / numAxes;
    const startAngle = -math.pi / 2; // Começa no topo (12h)

    // 1. Linhas de grade concêntricas (5 decágonos de 1 a 5)
    final gridPaint = Paint()
      ..color = const Color(0xFF4C3A6E).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (int level = 1; level <= 5; level++) {
      final r = maxRadius * (level / 5.0);
      final gridPath = Path();
      for (int i = 0; i < numAxes; i++) {
        final angle = startAngle + (i * angleStep);
        final x = center.dx + r * math.cos(angle);
        final y = center.dy + r * math.sin(angle);
        if (i == 0) {
          gridPath.moveTo(x, y);
        } else {
          gridPath.lineTo(x, y);
        }
      }
      gridPath.close();
      canvas.drawPath(gridPath, gridPaint);
    }

    // 2. Linhas radiais saindo do centro para cada vértice
    final axisPaint = Paint()
      ..color = const Color(0xFF4C3A6E).withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (int i = 0; i < numAxes; i++) {
      final angle = startAngle + (i * angleStep);
      final x = center.dx + maxRadius * math.cos(angle);
      final y = center.dy + maxRadius * math.sin(angle);
      canvas.drawLine(center, Offset(x, y), axisPaint);
    }

    // 3. Polígono dos valores preenchido e com borda
    final valuePath = Path();
    bool hasAnyValue = false;
    final points = <Offset>[];

    for (int i = 0; i < numAxes; i++) {
      final val = (i < values.length ? values[i] : 0).clamp(0, 5);
      if (val > 0) hasAnyValue = true;
      final r = maxRadius * (val / 5.0);
      final angle = startAngle + (i * angleStep);
      final pt = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      points.add(pt);
      if (i == 0) {
        valuePath.moveTo(pt.dx, pt.dy);
      } else {
        valuePath.lineTo(pt.dx, pt.dy);
      }
    }
    valuePath.close();

    if (hasAnyValue) {
      // Preenchimento violeta translúcido
      final fillPaint = Paint()
        ..color = const Color(0xFF7C3AED).withValues(alpha: 0.38)
        ..style = PaintingStyle.fill;
      canvas.drawPath(valuePath, fillPaint);

      // Contorno violeta luminoso
      final strokePaint = Paint()
        ..color = const Color(0xFFC084FC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(valuePath, strokePaint);

      // Pontos (dots) brancos nos vértices
      final dotFillPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      final dotStrokePaint = Paint()
        ..color = const Color(0xFF7C3AED)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;

      for (int i = 0; i < points.length; i++) {
        final val = (i < values.length ? values[i] : 0).clamp(0, 5);
        if (val > 0) {
          canvas.drawCircle(points[i], 4.0, dotFillPaint);
          canvas.drawCircle(points[i], 4.0, dotStrokePaint);
        }
      }
    }

    // 4. Rótulos ao redor de cada vértice
    for (int i = 0; i < numAxes && i < labels.length; i++) {
      final label = labels[i];
      final angle = startAngle + (i * angleStep);
      // Posição para o texto
      final textDistance = maxRadius + 14.0;
      final anchorX = center.dx + textDistance * math.cos(angle);
      final anchorY = center.dy + textDistance * math.sin(angle);

      final val = (i < values.length ? values[i] : 0).clamp(0, 5);
      final isScored = val > 0;

      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isScored ? FontWeight.w800 : FontWeight.w600,
            color: isScored
                ? const Color(0xFFEDE9FE)
                : const Color(0xFF9E8FB2),
            fontFamily: 'Inter',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      // Ajusta o alinhamento do texto conforme a posição angular
      double posX = anchorX;
      double posY = anchorY;

      final cosA = math.cos(angle);
      final sinA = math.sin(angle);

      if (cosA.abs() < 0.15) {
        // Posição vertical (topo ou base)
        posX -= textPainter.width / 2;
        if (sinA < 0) {
          // Topo (Tamanho)
          posY -= textPainter.height + 4;
        } else {
          // Base (Acesso)
          posY += 4;
        }
      } else if (cosA > 0) {
        // Lado direito
        posX += 4;
        posY -= textPainter.height / 2;
      } else {
        // Lado esquerdo
        posX -= textPainter.width + 4;
        posY -= textPainter.height / 2;
      }

      textPainter.paint(canvas, Offset(posX, posY));
    }
  }

  @override
  bool shouldRepaint(covariant NicheScoreRadarPainter oldDelegate) {
    if (oldDelegate.values.length != values.length) return true;
    for (int i = 0; i < values.length; i++) {
      if (oldDelegate.values[i] != values[i]) return true;
    }
    return false;
  }
}
