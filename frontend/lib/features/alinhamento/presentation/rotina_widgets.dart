import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import '../data/rotina.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;

const kCorRotina = Color(0xFF14B8A6);

/// 4º estágio do hábito: mostra a recompensa logo após o check.
void alnRecompensa(BuildContext context, String? recompensa) {
  if (recompensa == null || recompensa.isEmpty) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(backgroundColor: const Color(0xFF065F46), content: Text('🎁 Sua recompensa: $recompensa')));
}

/// Anatomia do hábito no card da lista: gatilho → hábito → recompensa, simplicidade e diagnóstico Fogg.
class HabitoAnatomia extends StatelessWidget {
  final Tarefa h;
  const HabitoAnatomia({super.key, required this.h});

  @override
  Widget build(BuildContext context) {
    final indice = indiceSimplicidade(h.simplicidade);
    final diag = diagnosticoHabito(
      gatilho: h.gatilho,
      recompensa: h.recompensa,
      motivacao: h.motivacao,
      simplicidade: h.simplicidade,
      qualidadePct: h.habito?.qualidadePct,
      versaoMini: h.versaoMini,
    );
    final temAnatomia = (h.gatilho ?? '').isNotEmpty || (h.recompensa ?? '').isNotEmpty || indice != null;
    if (!temAnatomia && diag.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((h.gatilho ?? '').isNotEmpty)
            Text(
              '🔔 ${h.gatilho} → ${h.titulo}',
              style: alnText(12.5, weight: FontWeight.w600, color: kCorRotina),
            ),
          if ((h.recompensa ?? '').isNotEmpty) Text('🎁 ${h.recompensa}', style: alnText(12, color: kAlnTextSec)),
          if (indice != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '🪶 Simplicidade $indice%${h.motivacao != null ? ' · 🔥 motivação ${h.motivacao}/5' : ''}',
                style: alnText(12, color: indice >= 60 ? const Color(0xFF10B981) : const Color(0xFFE8913A)),
              ),
            ),
          for (final d in diag.take(2))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(d, style: alnText(11.5, color: kAlnTextSec)),
            ),
        ],
      ),
    );
  }
}

/// Editor dos 6 elementos da simplicidade (1 = simples … 5 = difícil).
class SimplicidadeEditor extends StatelessWidget {
  final Map<String, int> valores;
  final ValueChanged<Map<String, int>> onChanged;
  const SimplicidadeEditor({super.key, required this.valores, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final indice = indiceSimplicidade(valores);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in ElementoSimplicidade.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 150,
                  child: Text('${e.emoji} ${e.label}', style: alnText(12.5, weight: FontWeight.w600)),
                ),
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    children: [
                      for (var n = 1; n <= 5; n++)
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          selected: valores[e.api] == n,
                          onSelected: (s) {
                            final novo = {...valores};
                            s ? novo[e.api] = n : novo.remove(e.api);
                            onChanged(novo);
                          },
                          label: Text('$n'),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Text(
          indice == null
              ? '1 = muito simples · 5 = muito difícil. Para agir, agir tem que ser mais fácil do que pensar.'
              : 'Índice de simplicidade: $indice%${elementoMaisPesado(valores) != null ? ' · ${elementoMaisPesado(valores)!.dica}' : ''}',
          style: alnText(12, color: kAlnTextSec),
        ),
      ],
    );
  }
}

/// Escolha da rotina de pré-performance (ritual) de um hábito ou tarefa.
class RitualSelector extends ConsumerWidget {
  final String? ritualId;
  final ValueChanged<String?> onChanged;
  const RitualSelector({super.key, required this.ritualId, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rituais = ref.watch(rituaisProvider).valueOrNull ?? const <Ritual>[];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final r in rituais.where((r) => r.ativo || r.id == ritualId))
          ChoiceChip(
            selected: ritualId == r.id,
            onSelected: (s) => onChanged(s ? r.id : null),
            label: Text('${r.icone ?? '🎬'} ${r.titulo}'),
            showCheckmark: false,
          ),
        ActionChip(
          avatar: const Icon(Icons.add_rounded, size: 14),
          label: const Text('Novo ritual'),
          onPressed: () async {
            await context.push('/alinhamento/rituais/novo');
            ref.invalidate(rituaisProvider);
          },
        ),
      ],
    );
  }
}

/// Tarefa vital: escolher o ritual e fazer a transição Ritual → Execução.
class RitualTarefaSecao extends ConsumerWidget {
  final String taskId;
  final String titulo;
  final String? ritualId;
  final Future<void> Function(Map<String, dynamic>) atualizar;
  const RitualTarefaSecao({
    super.key,
    required this.taskId,
    required this.titulo,
    required this.ritualId,
    required this.atualizar,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kCorRotina.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '🎬 Rotina de pré-performance',
            style: alnText(14, weight: FontWeight.w800, color: kCorRotina),
          ),
          const SizedBox(height: 4),
          Text(
            'Prepare a mente antes de executar: uma transição fluida do planejar para o performar.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 8),
          RitualSelector(ritualId: ritualId, onChanged: (id) => atualizar({'ritualId': id})),
          if (ritualId != null) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kCorRotina),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Ritual → Execução'),
              onPressed: () => context.push(
                Uri(
                  path: '/alinhamento/rituais/$ritualId/executar',
                  queryParameters: {'tarefa': taskId, 'titulo': titulo},
                ).toString(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Mudando seu ID em 2 etapas: 1) decida quem quer ser; 2) prove com pequenas vitórias diárias.
class MudarIdCard extends StatelessWidget {
  final String identityId;
  final List<Tarefa> tarefas;
  const MudarIdCard({super.key, required this.identityId, required this.tarefas});

  @override
  Widget build(BuildContext context) {
    final habitos = tarefas.where((t) => t.diaria && t.ativo).toList();
    final vitorias = habitos.fold<int>(0, (a, h) => a + h.diasSemana);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCorRotina.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kCorRotina.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '🧬 Mudando seu ID em 2 etapas',
            style: alnText(14, weight: FontWeight.w800, color: kCorRotina),
          ),
          const SizedBox(height: 6),
          Text('1. ✅ Decida que tipo de pessoa quer ser — este ID.', style: alnText(12.5)),
          Text(
            habitos.isEmpty
                ? '2. ⬜ Prove isso para si mesmo com pequenas vitórias diárias.'
                : '2. ✅ ${habitos.length} hábito(s) provam este ID · $vitorias vitória(s) nos últimos 7 dias.',
            style: alnText(12.5),
          ),
          const SizedBox(height: 6),
          Text(
            'Mudar o que você faz é a maneira mais prática de mudar quem você é. Consistência > quantidade.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          if (habitos.isEmpty) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: kCorRotina,
                side: const BorderSide(color: kCorRotina),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Criar o primeiro hábito mínimo'),
              onPressed: () => abrirAssistente(context, fluxo: 'habito', preset: {'identidade': identityId}),
            ),
          ],
        ],
      ),
    );
  }
}
