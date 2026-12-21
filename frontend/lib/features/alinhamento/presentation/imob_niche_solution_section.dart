import 'package:flutter/material.dart';

import '../data/business_market.dart';
import 'alinhamento_theme.dart';
import 'imob_ai_io_dialogs.dart';
import 'imob_epic_widgets.dart';

const _kSol = Color(0xFF34D399);
const _kPilot = Color(0xFF38BDF8);
const _kAi = Color(0xFFA78BFA);

/// Capítulos "Solução" e "Piloto" do nicho em foco, na tela Mecanismo / Oferta.
/// Os dados são do nicho ([MarketNicheSolution]); quem chama salva o mercado.
class ImobNicheSolutionSection extends StatelessWidget {
  final MarketNiche niche;
  final int firstNumber;
  final ValueChanged<MarketNiche> onSave;
  const ImobNicheSolutionSection({
    super.key,
    required this.niche,
    required this.firstNumber,
    required this.onSave,
  });

  Future<void> _editSolution(BuildContext context) async {
    final s = niche.solution;
    final v = await showImobFieldsDialog(
      context,
      title: 'Solução',
      fields: [
        ('O que vender', s.whatToSell, true),
        for (final step in s.operationSteps) ('${step.code} · ${step.title}', step.description, true),
      ],
    );
    if (v == null) return;
    onSave(
      niche.copyWith(
        solution: s.copyWith(
          whatToSell: v[0],
          operationSteps: [
            for (var i = 0; i < s.operationSteps.length; i++) s.operationSteps[i].copyWith(description: v[1 + i]),
          ],
        ),
      ),
    );
  }

  Future<void> _editPilot(BuildContext context) async {
    final s = niche.solution;
    final v = await showImobFieldsDialog(
      context,
      title: 'Piloto',
      fields: [
        ('Recorte inicial', s.startWithCut, true),
        ('Métricas: como medir o resultado', s.trackResult, true),
      ],
    );
    if (v == null) return;
    onSave(niche.copyWith(solution: s.copyWith(startWithCut: v[0], trackResult: v[1])));
  }

  Widget _card(String label, String value, Color color) => Container(
        padding: const EdgeInsets.all(18),
        decoration: imobPanel(color),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          imobLabel(label, color),
          const SizedBox(height: 6),
          Text(value, style: alnText(14, weight: FontWeight.w700).copyWith(height: 1.4)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final s = niche.solution;
    final steps = s.operationSteps.where((e) => e.description.isNotEmpty).toList();
    final ideas = [
      for (final l in niche.opportunity.valueLosses)
        if (l.aiInvestigation.isNotEmpty) (l.title, l.aiInvestigation),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ImobChapter(
        number: firstNumber,
        title: 'A solução',
        subtitle: 'O que vender e como opera · nicho ${niche.name}',
        color: _kSol,
        onEdit: () => _editSolution(context),
        child: s.whatToSell.isEmpty && steps.isEmpty && ideas.isEmpty
            ? const ImobChapterHint('Solução ainda não definida.')
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (s.whatToSell.isNotEmpty) _card('O que vender', s.whatToSell, _kSol),
                if (steps.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  imobGrid(min: 240, [
                    for (final step in steps) _card('${step.code} · ${step.title}', step.description, _kSol),
                  ]),
                ],
                if (ideas.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  imobLabel('Ideias de IA', kAlnTextSec),
                  const SizedBox(height: 10),
                  imobGrid(min: 300, [for (final (title, idea) in ideas) _card(title, idea, _kAi)]),
                ],
              ]),
      ),
      ImobChapter(
        number: firstNumber + 1,
        title: 'O piloto',
        subtitle: 'Recorte inicial e métricas de validação',
        color: _kPilot,
        onEdit: () => _editPilot(context),
        child: s.startWithCut.isEmpty && s.trackResult.isEmpty
            ? const ImobChapterHint('Piloto ainda não definido.')
            : imobGrid(min: 300, [
                if (s.startWithCut.isNotEmpty) _card('Recorte inicial', s.startWithCut, _kPilot),
                if (s.trackResult.isNotEmpty) _card('Como medir', s.trackResult, _kPilot),
              ]),
      ),
    ]);
  }
}
