import 'package:flutter/material.dart';

import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'instagram_hero.dart';
import 'instagram_prompt_card.dart';

/// Campos da estratégia: chave, título, pergunta-guia, exemplo, ícone e cor.
const kIgCamposEstrategia = [
  (
    chave: 'objetivo',
    titulo: 'Objetivo do perfil',
    pergunta: 'O que o perfil precisa gerar para o negócio?',
    dica: 'Ex.: gerar conversas no Direct com donos de restaurante',
    icone: Icons.flag_rounded,
    cor: Color(0xFFF472B6),
  ),
  (
    chave: 'publico',
    titulo: 'Público-alvo',
    pergunta: 'Quem você quer atrair?',
    dica: 'Ex.: donos de barbearia com 2 a 5 cadeiras',
    icone: Icons.groups_rounded,
    cor: Color(0xFF60A5FA),
  ),
  (
    chave: 'pilares',
    titulo: 'Pilares de conteúdo',
    pergunta: 'Sobre o que você sempre fala?',
    dica: 'Ex.: bastidores, provas, opinião',
    icone: Icons.view_column_rounded,
    cor: Color(0xFFA78BFA),
  ),
  (
    chave: 'frequencia',
    titulo: 'Frequência semanal',
    pergunta: 'Quanto você consegue manter toda semana?',
    dica: 'Ex.: 3 reels e 2 carrosséis',
    icone: Icons.event_repeat_rounded,
    cor: Color(0xFF34D399),
  ),
  (
    chave: 'tom',
    titulo: 'Tom de voz',
    pergunta: 'Como você soa?',
    dica: 'Ex.: direto, sem jargão',
    icone: Icons.record_voice_over_rounded,
    cor: Color(0xFFFBBF24),
  ),
  (
    chave: 'cta',
    titulo: 'Chamada para ação',
    pergunta: 'O que a pessoa deve fazer depois?',
    dica: 'Ex.: mandar "quero" no Direct',
    icone: Icons.ads_click_rounded,
    cor: Color(0xFF22D3EE),
  ),
];

/// "Mapa da estratégia": um card por decisão.
class InstagramStrategyTab extends StatelessWidget {
  const InstagramStrategyTab({
    super.key,
    required this.campos,
    required this.salvos,
    required this.salvando,
    required this.onSalvar,
  });

  final Map<String, TextEditingController> campos;

  /// Valores já gravados, para avisar o que ainda não foi salvo.
  final Map<String, String> salvos;
  final bool salvando;
  final VoidCallback onSalvar;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ListenableBuilder(
        listenable: Listenable.merge(campos.values.toList()),
        builder: (context, _) {
          final preenchidos = kIgCamposEstrategia.where((c) => campos[c.chave]!.text.trim().isNotEmpty).length;
          final alterado = campos.entries.any((c) => c.value.text.trim() != (salvos[c.key] ?? ''));
          return IgCartao(
            titulo: 'Mapa da estratégia',
            icone: Icons.map_rounded,
            acao: AlnPill(
              label: '$preenchidos de ${kIgCamposEstrategia.length} definidos',
              color: preenchidos == kIgCamposEstrategia.length ? const Color(0xFF10B981) : kAlnPrimary,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, c) {
                    final colunas = c.maxWidth >= 640 ? 2 : 1;
                    final largura = (c.maxWidth - 12 * (colunas - 1)) / colunas;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [for (final campo in kIgCamposEstrategia) SizedBox(width: largura, child: _card(campo))],
                    );
                  },
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: salvando ? null : onSalvar,
                      icon: const Icon(Icons.save_outlined, size: 16),
                      label: Text(salvando ? 'Salvando…' : 'Salvar estratégia'),
                    ),
                    if (alterado) Text('● Alterações não salvas', style: alnText(12, color: kAlnGold)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
      const InstagramPromptCard(),
    ],
  );

  Widget _card(
    ({String chave, String titulo, String pergunta, String dica, IconData icone, Color cor}) campo,
  ) {
    final controller = campos[campo.chave]!;
    final ok = controller.text.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ok ? campo.cor.withValues(alpha: 0.5) : kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: campo.cor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(campo.icone, size: 17, color: campo.cor),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(campo.titulo, style: alnText(13.5, weight: FontWeight.w800))),
              Icon(
                ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: ok ? campo.cor : kAlnTextSec,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(campo.pergunta, style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            minLines: 2,
            maxLines: 4,
            maxLength: 1000,
            style: alnText(13.5),
            decoration: alnInputDecoration(hint: campo.dica).copyWith(counterText: ''),
          ),
        ],
      ),
    );
  }
}
