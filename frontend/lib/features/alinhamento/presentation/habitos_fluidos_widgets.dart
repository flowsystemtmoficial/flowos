import 'package:flutter/material.dart';
import '../data/identidade.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show alnInputDecoration;

const niveisHabito = [
  '1 · Inconsciente incompetente',
  '2 · Consciente incompetente',
  '3 · Consciente competente',
  '4 · Inconsciente competente',
];
const descricoesNivel = [
  'Reconhecer a importância do comportamento é o primeiro passo.',
  'Você reconhece a dificuldade. Aprenda com tentativas e ajustes.',
  'Você já sabe fazer, mas ainda precisa de atenção e esforço.',
  'A prática se tornou automática. Continue revisando seus padrões.',
];

class HabitoFluidoEditor extends StatefulWidget {
  final Map<String, dynamic> valores;
  final bool mauHabito;
  const HabitoFluidoEditor({super.key, required this.valores, required this.mauHabito});

  @override
  State<HabitoFluidoEditor> createState() => _HabitoFluidoEditorState();
}

class _HabitoFluidoEditorState extends State<HabitoFluidoEditor> {
  Widget campo(String chave, String label, String hint) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextFormField(
      key: ValueKey(chave),
      initialValue: widget.valores[chave] as String?,
      style: alnText(14),
      minLines: 1,
      maxLines: 3,
      decoration: alnInputDecoration(label: label, hint: hint),
      onChanged: (v) => widget.valores[chave] = v.trim().isEmpty ? null : v.trim(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final nivel = widget.valores['nivelConsciencia'] as int?;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text('Hábitos fluidos · plano e aprendizado', style: alnText(14, weight: FontWeight.w700)),
        children: [
          DropdownButtonFormField<int>(
            initialValue: nivel,
            isExpanded: true,
            decoration: alnInputDecoration(label: 'Nível de consciência'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Ainda não avaliado')),
              for (var i = 0; i < niveisHabito.length; i++)
                DropdownMenuItem(
                  value: i + 1,
                  child: Text(niveisHabito[i], style: alnText(12)),
                ),
            ],
            onChanged: (v) => setState(() => widget.valores['nivelConsciencia'] = v),
          ),
          if (nivel != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(descricoesNivel[nivel - 1], style: alnText(12, color: kAlnTextSec)),
            ),
          campo('cenarioIdeal', 'Cenário ideal', 'Com tempo e energia, o que você fará?'),
          campo('cenarioReduzido', 'Cenário reduzido', 'Com pouco tempo ou energia, como adaptar?'),
          campo('cenarioMinimo', 'Cenário mínimo', 'Em um dia difícil, qual é o menor passo possível?'),
          campo(
            'respostaRapida',
            'Resposta rápida · se / então',
            'Se surgir uma urgência, farei o mínimo e retomarei depois.',
          ),
          if (widget.mauHabito) ...[
            campo(
              'substituicao',
              'Substituição com recompensa similar',
              'Se buscar distração no celular, lerei algo interessante.',
            ),
            campo(
              'consequencia',
              'Consequência combinada (opcional)',
              'Se houver recaída, adiarei uma recompensa de lazer.',
            ),
          ],
          campo(
            'revisaoFuncionou',
            'Revisão · o que funcionou?',
            'Qual gatilho, ambiente ou estratégia ajudou nesta semana?',
          ),
          campo(
            'revisaoMelhorar',
            'Revisão · o que ajustar?',
            'O que dificultou e qual mudança você vai experimentar?',
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class HabitoFluidoResumo extends StatelessWidget {
  final Tarefa h;
  const HabitoFluidoResumo({super.key, required this.h});

  @override
  Widget build(BuildContext context) {
    final detalhes = <String, String?>{
      'Cenário ideal': h.cenarioIdeal,
      'Cenário reduzido': h.cenarioReduzido,
      'Cenário mínimo': h.cenarioMinimo,
      'Se / então': h.respostaRapida,
      if (h.mauHabito) 'Substituição': h.substituicao,
      if (h.mauHabito) 'Consequência combinada': h.consequencia,
      'Funcionou': h.revisaoFuncionou,
      'Próximo ajuste': h.revisaoMelhorar,
    }..removeWhere((_, v) => v == null || v.trim().isEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (h.alertaRetomada != null)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kAlnGold.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kAlnGold.withValues(alpha: 0.3)),
            ),
            child: Text(h.alertaRetomada!, style: alnText(12, color: kAlnGold)),
          ),
        if (h.nivelConsciencia != null || detalhes.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(
              h.nivelConsciencia == null ? 'Plano de hábitos fluidos' : niveisHabito[h.nivelConsciencia! - 1],
              style: alnText(12),
            ),
            children: [
              for (final e in detalhes.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('${e.key}: ${e.value}', style: alnText(12, color: kAlnTextSec)),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
