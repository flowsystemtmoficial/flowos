import 'package:flutter/material.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'market_editor.dart';

/// Modal para visualização rápida da Linha de Raciocínio / Tese do Mercado (1 a 5).
Future<void> showMarketThesisDialog(BuildContext context, CompanyRow market) {
  return showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0F1117),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.3)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF6366F1).withValues(alpha: 0.15),
                blurRadius: 30,
                spreadRadius: 2,
              ),
            ],
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header do Dialog
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4F46E5).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF6366F1)),
                    ),
                    child: const Icon(Icons.alt_route_rounded, color: Color(0xFF818CF8), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${market['name']}',
                          style: alnText(16, weight: FontWeight.w700, color: Colors.white),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Linha de Raciocínio & Tese de Mercado',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close, color: Colors.white70),
                    tooltip: 'Fechar',
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Flexible(
                child: SingleChildScrollView(
                  child: MarketThesisTimeline(market: market),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      editBusinessMarket(context, market);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Editar Etapas'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF4F46E5),
                    ),
                    child: const Text('Concluído'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Linha de raciocínio visual conectada (1 Mercado -> 2 Problema -> 3 Causa -> 4 Mecanismo -> 5 Resultado).
class MarketThesisTimeline extends StatelessWidget {
  final CompanyRow market;
  final bool compact;

  const MarketThesisTimeline({
    super.key,
    required this.market,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final details = companyRow(market['details']);
    final fallbackName = '${market['name'] ?? ''}';
    final thesis = MarketThesis.fromDetails(details, fallbackName);
    final items = thesis.toItems();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < items.length; i++)
          _ThesisStepRow(
            item: items[i],
            isLast: i == items.length - 1,
            compact: compact,
          ),
      ],
    );
  }
}

class _ThesisStepRow extends StatelessWidget {
  final MarketThesisItem item;
  final bool isLast;
  final bool compact;

  const _ThesisStepRow({
    required this.item,
    required this.isLast,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    const badgeColor = Color(0xFF4F46E5);
    const badgeBorderColor = Color(0xFF6366F1);
    const lineColor = Color(0xFF4338CA);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Coluna com o Badge Numerado e Linha Vertical Conectora
          SizedBox(
            width: compact ? 34 : 44,
            child: Column(
              children: [
                // Número em destaque (estilo da imagem)
                Container(
                  width: compact ? 28 : 34,
                  height: compact ? 28 : 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(compact ? 8 : 10),
                    border: Border.all(color: badgeBorderColor.withValues(alpha: 0.6), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: badgeColor.withValues(alpha: 0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    '${item.step}',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 13 : 15,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
                // Linha vertical conectora (se não for o último)
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2.5,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: lineColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          // Conteúdo: Título e Descrição
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : (compact ? 16 : 22)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: alnText(
                      compact ? 14 : 16,
                      weight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (item.isHighlight && item.description.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        item.description,
                        style: alnText(
                          compact ? 12 : 14,
                          weight: FontWeight.w600,
                          color: const Color(0xFFE0F2FE),
                        ),
                      ),
                    )
                  else
                    Text(
                      item.description,
                      style: alnText(
                        compact ? 12 : 14,
                        color: const Color(0xFFCBD5E1),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
