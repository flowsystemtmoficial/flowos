import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/habval.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

const _corHard = Color(0xFF60A5FA);
const _corSoft = Color(0xFFF472B6);

Color corTipoSkill(TipoSkill? t) => switch (t) {
  TipoSkill.hard => _corHard,
  TipoSkill.soft => _corSoft,
  null => kAlnTextSec,
};

void invalidarHabilidades(WidgetRef ref) {
  ref.invalidate(habilidadesProvider);
  ref.invalidate(habilidadesValiosasProvider);
}

/// Painel do Horizonte 3: hard × soft, alertas e habilidades agrupadas pelo campo de atuação de cada ID.
class HabilidadesValiosasPainel extends ConsumerWidget {
  const HabilidadesValiosasPainel({super.key});

  Future<void> _editarCampo(BuildContext context, WidgetRef ref, GrupoHabilidades g) async {
    final r = await alnEditarTexto(
      context,
      titulo: 'Campo primário de atuação · ${g.titulo}',
      texto: g.campoAtuacao ?? '',
    );
    if (r == null) return;
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarCampoAtuacao(g.identityId, r);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    ref.invalidate(habilidadesValiosasProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(habilidadesValiosasProvider).valueOrNull;
    if (v == null) return const SizedBox.shrink();
    String nomes(List<SkillRef> l) => l.isEmpty ? '—' : l.map((s) => s.nome).join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Uma habilidade valiosa melhora seu desempenho na execução de metas, hábitos e tarefas vitais — o que te '
          'gera melhores resultados rumo aos seus sonhos e visão.',
          style: alnText(12.5, color: kAlnTextSec).copyWith(height: 1.4),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AlnPill(label: '🛠️ ${v.hard} hard skills', color: _corHard),
            AlnPill(label: '💛 ${v.soft} soft skills', color: _corSoft),
            if (v.semTipo > 0) AlnPill(label: '🏷️ ${v.semTipo} sem tipo', color: kAlnTextSec),
          ],
        ),
        for (final a in v.alertas)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(a, style: alnText(12.5, color: const Color(0xFFE8913A))),
          ),
        if (v.grupos.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('Por campo de atuação', style: alnText(13.5, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final g in v.grupos)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
              decoration: BoxDecoration(
                color: kAlnSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kAlnBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${g.icone ?? '👤'} ${g.titulo}${(g.campoAtuacao ?? '').isNotEmpty ? ' → ${g.campoAtuacao}' : ''}',
                          style: alnText(13.5, weight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Campo primário de atuação',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.edit_rounded, size: 16, color: kAlnTextSec),
                        onPressed: () => _editarCampo(context, ref, g),
                      ),
                    ],
                  ),
                  if ((g.campoAtuacao ?? '').isEmpty)
                    Text(
                      'Defina o campo primário de atuação (ex.: CEO de uma empresa da educação).',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  Text('🛠️ Hard: ${nomes(g.hard)}', style: alnText(12.5, color: _corHard)),
                  Text('💛 Soft: ${nomes(g.soft)}', style: alnText(12.5, color: _corSoft)),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// Onde a habilidade é aplicada: meta, hábitos e tarefas vitais que ela exercita.
class AplicacaoHabilidadeSecao extends ConsumerWidget {
  final String habilidadeId;
  const AplicacaoHabilidadeSecao({super.key, required this.habilidadeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(aplicacaoHabilidadeProvider(habilidadeId)).valueOrNull;
    if (a == null) return const SizedBox.shrink();
    Widget linha(String texto, String rota) => InkWell(
      onTap: () => context.push(rota),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Text(texto, style: alnText(13)),
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🎯 Onde é aplicada', style: alnText(15, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            a.vazia
                ? 'Ainda não melhora nenhuma execução. Ligue-a a uma meta, a um hábito ou a uma tarefa vital.'
                : '${a.feitos30} execução(ões) usando esta habilidade nos últimos 30 dias.',
            style: alnText(12.5, color: a.vazia ? const Color(0xFFE8913A) : kAlnTextSec),
          ),
          const SizedBox(height: 6),
          for (final m in a.metas)
            linha('🎯 ${m.titulo} · ${m.atingida ? 'atingida' : '${m.progresso}%'}', '/alinhamento/metas/${m.id}'),
          for (final h in a.habitos)
            linha('🔁 ${h.titulo} · ${h.feitos30}× em 30 dias', '/alinhamento/habitos/${h.id}'),
          for (final t in a.tarefas)
            linha('${t.feita ? '✅' : (t.vital ? '⚔️' : '▫️')} ${t.titulo}', '/alinhamento/tarefas/${t.id}'),
          const SizedBox(height: 6),
          TextButton.icon(
            icon: const Icon(Icons.psychology_alt_rounded, size: 18),
            label: const Text('🧠 Nível de aprendizado, prática deliberada e maestria'),
            onPressed: () => context.push(
              Uri(path: '/cerebro/nivel', queryParameters: {'tipo': 'habilidade', 'id': habilidadeId}).toString(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Escolha da habilidade que um hábito ou tarefa exercita.
class HabilidadeSelector extends ConsumerWidget {
  final String? skillId;
  final ValueChanged<String?> onChanged;
  const HabilidadeSelector({super.key, required this.skillId, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habs = ref.watch(habilidadesProvider).valueOrNull?.habilidades ?? const <Habilidade>[];
    final visiveis = habs.where((h) => h.status != StatusHabilidade.pausada || h.id == skillId).toList();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final h in visiveis)
          ChoiceChip(
            selected: skillId == h.id,
            onSelected: (s) => onChanged(s ? h.id : null),
            label: Text('${h.tipo?.emoji ?? '🧠'} ${h.nome}'),
            showCheckmark: false,
          ),
      ],
    );
  }
}

/// Card da tarefa vital: qual habilidade ela exercita.
class HabilidadeExercitaSecao extends StatelessWidget {
  final String? skillId;
  final Future<void> Function(Map<String, dynamic>) atualizar;
  const HabilidadeExercitaSecao({super.key, required this.skillId, required this.atualizar});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
    decoration: BoxDecoration(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kAlnBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('🧠 Habilidade que exercita', style: alnText(14, weight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Executar esta tarefa desenvolve qual habilidade valiosa?', style: alnText(12, color: kAlnTextSec)),
        const SizedBox(height: 8),
        HabilidadeSelector(skillId: skillId, onChanged: (id) => atualizar({'skillId': id})),
      ],
    ),
  );
}

/// Projeto: quais habilidades você precisa adquirir para vencê-lo?
class HabilidadesNecessariasSecao extends ConsumerWidget {
  final String projectId;
  const HabilidadesNecessariasSecao({super.key, required this.projectId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(habilidadesNecessariasProvider(projectId)).valueOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AlnSecaoTitulo(titulo: 'Habilidades necessárias', emoji: '🧠', cor: _corHard, fontSize: 18),
        const SizedBox(height: 8),
        if (d?.alerta != null) Text(d!.alerta!, style: alnText(12.5, color: const Color(0xFFE8913A))),
        for (final s in d?.habilidades ?? const [])
          InkWell(
            onTap: () => context.push('/alinhamento/habilidades/${s.id}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '${s.tipo?.emoji ?? '🧠'} ${s.nome} · ${s.status.label}',
                style: alnText(13.5, color: corTipoSkill(s.tipo)),
              ),
            ),
          ),
      ],
    );
  }
}
