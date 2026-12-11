import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import '../data/forcas.dart';
import '../data/visao.dart' show toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show corScore;

const kCorForcas = Color(0xFFF5C542);

void invalidarForcas(WidgetRef ref) {
  ref.invalidate(tresForcasProvider);
  ref.invalidate(contribuicoesProvider);
  ref.invalidate(triforceProvider);
}

/// As 3 Forças Internas (Motivação Autônoma): triângulo com as notas, sequências do cultivo diário e o que fazer.
class TresForcasCard extends ConsumerWidget {
  const TresForcasCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tresForcasProvider).value;
    if (t == null) return const SizedBox.shrink();
    final a = t.forca('autonomia');
    final c = t.forca('competencia');
    final p = t.forca('pertencimento');
    Widget vertice(ForcaInterna? f) => f == null
        ? const SizedBox.shrink()
        : Column(
            children: [
              Text(f.emoji, style: const TextStyle(fontSize: 22)),
              Text(f.titulo, style: alnText(12.5, weight: FontWeight.w800)),
              Text(
                '${f.score}%',
                style: alnText(15, weight: FontWeight.w900, color: corScore(f.score)),
              ),
              if (f.sequencia > 0) Text('🔥 ${f.sequencia}d', style: alnText(11, color: kAlnTextSec)),
              for (final pl in f.pilares) Text(pl, style: alnText(10.5, color: kAlnTextSec)),
            ],
          );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kCorForcas.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '🎯 AS 3 FORÇAS INTERNAS',
                  style: alnText(11, weight: FontWeight.w900, color: kCorForcas, spacing: 1.2),
                ),
              ),
              Text(
                '${t.score}%',
                style: alnText(20, weight: FontWeight.w900, color: corScore(t.score)),
              ),
            ],
          ),
          Text(
            'Cultive as 3 forças no dia a dia e use esse poder para o crescimento pessoal e de uma tribo.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),
          // Triângulo: autonomia e competência no topo, pertencimento na base.
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              vertice(a),
              Text('▲', style: TextStyle(fontSize: 40, color: kCorForcas.withValues(alpha: 0.5))),
              vertice(c),
            ],
          ),
          const SizedBox(height: 4),
          Center(child: vertice(p)),
          const SizedBox(height: 10),
          Text(
            t.recomendacao,
            style: alnText(12.5, weight: FontWeight.w700, color: const Color(0xFFE8913A)),
          ),
          const SizedBox(height: 4),
          for (final f in t.forcas)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('${f.emoji} ${f.titulo} · ${f.score}%', style: alnText(13.5, weight: FontWeight.w800)),
                subtitle: Text(f.descricao, style: alnText(11.5, color: kAlnTextSec)),
                children: [
                  for (final c in f.componentes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Text(c.emoji, style: const TextStyle(fontSize: 13)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.titulo, style: alnText(12.5, weight: FontWeight.w600)),
                                Text(c.detalhe, style: alnText(11, color: kAlnTextSec)),
                              ],
                            ),
                          ),
                          Text(
                            '${c.pontos}/${c.max}',
                            style: alnText(
                              12,
                              weight: FontWeight.w800,
                              color: corScore(c.max == 0 ? 0 : c.pontos * 100 ~/ c.max),
                            ),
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
  }
}

/// Cria/edita uma contribuição para a tribo (giving back).
Future<void> editarContribuicao(BuildContext context, WidgetRef ref, {Contribuicao? c}) async {
  final descricao = TextEditingController(text: c?.descricao);
  final tribo = TextEditingController(text: c?.tribo);
  var tipo = c?.tipo ?? TipoContribuicao.apoio;
  String? pessoaId = c?.pessoaId;
  String? pillarId = c?.pillarId;
  final pilares = ref.read(pilaresProvider).value?.pilares ?? const [];
  final pessoas = ref.read(pessoasProvider).value?.pessoas ?? const [];
  final tribos = ref.read(contribuicoesProvider).value?.tribos ?? const [];
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('🤲 Contribuição para a tribo', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: descricao,
                  autofocus: c == null,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  style: alnText(14),
                  decoration: alnInputDecoration(
                    label: 'Como você contribuiu?',
                    hint: 'Ex: mentorei o João no primeiro projeto',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final t in TipoContribuicao.values)
                      ChoiceChip(
                        selected: tipo == t,
                        onSelected: (_) => setState(() => tipo = t),
                        label: Text('${t.emoji} ${t.label}'),
                        showCheckmark: false,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tribo,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Tribo', hint: 'Alunos, clientes, comunidade, família…'),
                ),
                if (tribos.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final t in tribos.take(8))
                        ActionChip(label: Text(t), onPressed: () => setState(() => tribo.text = t)),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: pessoas.any((p) => p.id == pessoaId) ? pessoaId : null,
                  isExpanded: true,
                  dropdownColor: kAlnSurfaceAlt,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Pessoa (opcional)'),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text('— Nenhuma', style: alnText(14, color: kAlnTextSec)),
                    ),
                    for (final p in pessoas)
                      DropdownMenuItem<String?>(value: p.id, child: Text('${p.icone ?? '👤'} ${p.nome}')),
                  ],
                  onChanged: (v) => setState(() => pessoaId = v),
                ),
                if (pilares.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('Pilar (ex.: Carreira)', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final pl in pilares)
                        ChoiceChip(
                          selected: pillarId == pl.pilar.id,
                          onSelected: (s) => setState(() => pillarId = s ? pl.pilar.id : null),
                          label: Text('${pl.pilar.icone ?? '🏛️'} ${pl.pilar.titulo}'),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          if (c != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'excluir'),
              child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, 'salvar'),
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (r == null || !context.mounted) return;
  final repo = ref.read(alinhamentoRepositoryProvider);
  try {
    if (r == 'excluir') {
      await repo.removeContribuicao(c!.id);
    } else {
      await repo.salvarContribuicao({
        'id': ?c?.id,
        'descricao': descricao.text,
        'tipo': tipo.api,
        'tribo': tribo.text,
        'pessoaId': pessoaId,
        'pillarId': pillarId,
        'dia': toApiDate(c?.dia ?? DateTime.now()),
      });
    }
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
  invalidarForcas(ref);
}

/// Lista de contribuições (Tribo).
class ContribuicoesSecao extends ConsumerWidget {
  const ContribuicoesSecao({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(contribuicoesProvider).value;
    ref.watch(pessoasProvider);
    final lista = d?.contribuicoes ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: AlnSecaoTitulo(titulo: 'Contribuições para a tribo', emoji: '🤲', cor: kCorForcas, fontSize: 18),
            ),
            IconButton(
              tooltip: 'Nova contribuição',
              icon: const Icon(Icons.add_circle_outline_rounded, color: kCorForcas),
              onPressed: () => editarContribuicao(context, ref),
            ),
          ],
        ),
        Text(
          'Pertencimento é contribuir para o desenvolvimento de uma tribo — e conseguir aliados que te ajudem a crescer.',
          style: alnText(12.5, color: kAlnTextSec),
        ),
        const SizedBox(height: 8),
        if (lista.isEmpty) Text('Nenhuma contribuição registrada.', style: alnText(12.5, color: kAlnTextSec)),
        for (final c in lista.take(30))
          AlnLinha(
            lead: Text(c.tipo.emoji, style: const TextStyle(fontSize: 15)),
            texto: c.descricao,
            subtitulo: [
              if (c.dia != null) dataLonga(c.dia!),
              if (c.tribo != null) '👥 ${c.tribo}',
              if (c.pessoa != null) '👤 ${c.pessoa}',
              if (c.pilar != null) '🏛️ ${c.pilar}',
            ].join(' · '),
            onTap: () => editarContribuicao(context, ref, c: c),
          ),
      ],
    );
  }
}
