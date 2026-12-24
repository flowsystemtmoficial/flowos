import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/vida.dart';
import '../data/visao.dart' show toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'dias_screen.dart' show DiasDoCicloSecao;
import 'piramide_screen.dart' show corScore;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const kAlvoCiclo = 85;

String faseLabel(String fase) => switch (fase) {
  'planejamento' => '📝 Planejamento',
  'execucao' => '⚔️ Execução',
  'revisao' => '🔁 Semana de revisão',
  _ => '🏁 Encerrado',
};

/// Planejamento de 12 semanas: um ano em 12 semanas, placar semanal e revisão de ciclo.
class CiclosScreen extends ConsumerWidget {
  const CiclosScreen({super.key});

  Future<void> _novo(BuildContext context, WidgetRef ref) async {
    final titulo = TextEditingController();
    final visao = TextEditingController();
    final hoje = DateTime.now();
    var inicio = DateTime(hoje.year, hoje.month, hoje.day + ((8 - hoje.weekday) % 7)); // próxima segunda (ou hoje)
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text('🗓️ Novo ciclo de 12 semanas', style: alnText(17, weight: FontWeight.w800)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titulo,
                  autofocus: true,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Nome do ciclo', hint: 'Ex: Ciclo 4 · Lançamento'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: visao,
                  minLines: 2,
                  maxLines: 5,
                  style: alnText(14),
                  decoration: alnInputDecoration(
                    label: 'Visão do ciclo',
                    hint: 'Como estará a sua vida ao fim destas 12 semanas?',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () async {
                    final x = await showDatePicker(
                      context: ctx,
                      initialDate: inicio,
                      firstDate: DateTime(hoje.year - 1),
                      lastDate: DateTime(hoje.year + 2),
                      locale: const Locale('pt', 'BR'),
                    );
                    if (x != null) setState(() => inicio = x);
                  },
                  child: Text('Início: ${dataLonga(inicio)}'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Começar ciclo'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      final id = await ref.read(alinhamentoRepositoryProvider).createCiclo({
        'titulo': titulo.text.trim(),
        'visao': visao.text.trim(),
        'inicio': toApiDate(inicio),
      });
      ref.invalidate(ciclosProvider);
      if (context.mounted) context.push('/alinhamento/ciclos/$id');
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Ciclos de 12 semanas', style: alnText(18, weight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAlnPrimary,
        foregroundColor: Colors.white,
        onPressed: () => _novo(context, ref),
        icon: const Icon(Icons.event_repeat_rounded),
        label: const Text('Novo ciclo'),
      ),
      body: ref
          .watch(ciclosProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(ciclosProvider)),
            data: (ciclos) => ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AlnCitacao(
                        'Um ano em 12 semanas: urgência saudável, foco no que importa e um placar semanal de execução. '
                        'Alvo: executar 85% do planejado. A 13ª semana é de revisão do ciclo.',
                      ),
                      const SizedBox(height: 16),
                      if (ciclos.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            'Nenhum ciclo ainda. Comece planejando as próximas 12 semanas.',
                            textAlign: TextAlign.center,
                            style: alnText(14, color: kAlnTextSec),
                          ),
                        ),
                      for (final c in ciclos)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: kAlnSurface,
                            borderRadius: BorderRadius.circular(14),
                            child: ListTile(
                              onTap: () async {
                                await context.push('/alinhamento/ciclos/${c.id}');
                                ref.invalidate(ciclosProvider);
                              },
                              title: Text(c.titulo, style: alnText(15, weight: FontWeight.w800)),
                              subtitle: Text(
                                '${faseLabel(c.fase)} · ${dataLonga(c.inicio)} → ${dataLonga(c.fim)}'
                                '${c.ativo && c.semanaAtual >= 1 ? ' · semana ${c.semanaAtual.clamp(1, 13)}/12' : ''}',
                                style: alnText(12, color: kAlnTextSec),
                              ),
                              trailing: Text(
                                c.scoreMedio == null ? '—' : '${c.scoreMedio}%',
                                style: alnText(17, weight: FontWeight.w900, color: corScore(c.scoreMedio)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
    );
  }
}

class CicloDetailScreen extends ConsumerWidget {
  final String cicloId;
  const CicloDetailScreen({super.key, required this.cicloId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void recarregar() {
      ref.invalidate(cicloProvider(cicloId));
      ref.invalidate(ciclosProvider);
      ref.invalidate(horizontesProvider);
    }

    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Excluir ciclo',
            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: kAlnSurfaceAlt,
                  title: Text('Excluir ciclo?', style: alnText(17, weight: FontWeight.w800)),
                  content: Text(
                    'Metas e projetos continuam existindo, só saem do ciclo.',
                    style: alnText(14, color: kAlnTextSec),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
                    ),
                  ],
                ),
              );
              if (ok != true) return;
              await ref.read(alinhamentoRepositoryProvider).removeCiclo(cicloId);
              ref.invalidate(ciclosProvider);
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      body: ref
          .watch(cicloProvider(cicloId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(cicloProvider(cicloId))),
            data: (d) => _CicloPagina(d: d, recarregar: recarregar),
          ),
    );
  }
}

class _CicloPagina extends ConsumerWidget {
  final CicloDetalhe d;
  final VoidCallback recarregar;
  const _CicloPagina({required this.d, required this.recarregar});

  Future<void> _run(BuildContext context, Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    recarregar();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = d.ciclo;
    final repo = ref.read(alinhamentoRepositoryProvider);
    final cor = corScore(c.scoreMedio);
    return ListView(
      padding: const EdgeInsets.only(bottom: 60),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.titulo, style: alnText(24, weight: FontWeight.w800, spacing: -0.4)),
              const SizedBox(height: 4),
              Text(
                '${faseLabel(c.fase)} · ${dataLonga(c.inicio)} → ${dataLonga(c.fim)}'
                '${c.ativo ? ' · faltam ${c.diasRestantes} dias' : ''}',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: cor.withValues(alpha: 0.45)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '📊 PLACAR DE EXECUÇÃO',
                            style: alnText(11, weight: FontWeight.w900, color: cor, spacing: 1.2),
                          ),
                        ),
                        Text(
                          c.scoreMedio == null ? '—' : '${c.scoreMedio}%',
                          style: alnText(22, weight: FontWeight.w900, color: cor),
                        ),
                      ],
                    ),
                    Text(
                      'Alvo $kAlvoCiclo% · ${c.semanasNoAlvo} semana(s) no alvo · metas do ciclo '
                      '${d.progressoMetas == null ? '—' : '${d.progressoMetas}%'}',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 110,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final s in d.semanas)
                            Expanded(
                              child: Tooltip(
                                message: s.futura
                                    ? 'Semana ${s.semana}'
                                    : 'Semana ${s.semana}: ${s.tarefasFeitas}/${s.tarefasPlanejadas} tarefas · '
                                          '${s.habitosCumpridos}/${s.habitosEsperados} hábitos',
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      s.score == null ? '' : '${s.score}',
                                      style: alnText(9.5, weight: FontWeight.w800, color: corScore(s.score)),
                                    ),
                                    const SizedBox(height: 2),
                                    Container(
                                      margin: const EdgeInsets.symmetric(horizontal: 2),
                                      height: s.score == null ? 4 : 4 + 70 * (s.score! / 100),
                                      decoration: BoxDecoration(
                                        color: s.score == null ? kAlnBorder : corScore(s.score),
                                        borderRadius: BorderRadius.circular(3),
                                        border: s.atual ? Border.all(color: Colors.white, width: 1.5) : null,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${s.semana}',
                                      style: alnText(10, color: s.atual ? Colors.white : kAlnTextSec),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Placar = (tarefas com prazo na semana feitas + hábitos cumpridos) ÷ planejado.',
                      style: alnText(11, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _Texto(
                titulo: 'VISÃO DO CICLO',
                texto: c.visao,
                vazio: 'Como estará a sua vida ao fim destas 12 semanas?',
                onSalvar: (t) => _run(context, () => repo.updateCiclo(c.id, {'visao': t})),
              ),
              const SizedBox(height: 28),
              AlnSecaoTitulo(titulo: 'Metas do ciclo', emoji: '🎯', cor: const Color(0xFF4CAF7A), fontSize: 18),
              const SizedBox(height: 6),
              Text('De 1 a 3 metas que, atingidas, fazem o ciclo valer.', style: alnText(12.5, color: kAlnTextSec)),
              const SizedBox(height: 8),
              for (final m in d.metas)
                AlnLinha(
                  lead: Text(m.calc?.atingida == true ? '🏆' : '🎯', style: const TextStyle(fontSize: 15)),
                  texto: m.titulo,
                  subtitulo: '${m.calc?.progresso ?? m.progresso}%',
                  onTap: () async {
                    await context.push('/alinhamento/metas/${m.id}');
                    recarregar();
                  },
                ),
              AlnAddField(
                hint: 'Nova meta do ciclo',
                onAdd: (t) => _run(
                  context,
                  () => repo.addRegistro('meta', {
                    'titulo': t,
                    'cicloId': c.id,
                    'ciclo': 'trimestral',
                    'dataAlvo': toApiDate(c.fim),
                  }),
                ),
              ),
              const SizedBox(height: 28),
              AlnSecaoTitulo(titulo: 'Projetos do ciclo', emoji: '📁', cor: kAlnPrimary, fontSize: 18),
              const SizedBox(height: 8),
              for (final p in d.projetos)
                AlnLinha(
                  lead: Text(p.icone ?? '📁', style: const TextStyle(fontSize: 15)),
                  texto: '${p.foco ? '🎯 ' : ''}${p.titulo}',
                  subtitulo: p.status,
                  onTap: () => context.push('/alinhamento/projetos/${p.id}'),
                  trailing: IconButton(
                    tooltip: 'Tirar do ciclo',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.link_off_rounded, size: 16, color: kAlnTextSec),
                    onPressed: () => _run(context, () => repo.updateProjeto(p.id, {'cicloId': null})),
                  ),
                ),
              if (d.projetosDisponiveis.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final p in d.projetosDisponiveis)
                      ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 14),
                        label: Text('${p.icone ?? '📁'} ${p.titulo}'),
                        labelStyle: alnText(12, color: kAlnTextSec),
                        backgroundColor: kAlnSurface,
                        onPressed: () => _run(context, () => repo.updateProjeto(p.id, {'cicloId': c.id})),
                      ),
                  ],
                ),
              const SizedBox(height: 28),
              DiasDoCicloSecao(cicloId: c.id),
              const SizedBox(height: 28),
              AlnSecaoTitulo(titulo: 'Revisão do ciclo', emoji: '🔁', cor: kAlnGold, fontSize: 18),
              const SizedBox(height: 8),
              if (c.ativo)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                    onPressed: () async {
                      await context.push('/alinhamento/ciclos/${c.id}/reforco');
                      recarregar();
                    },
                    icon: const Text('🔁'),
                    label: const Text('Revisão com Reforço (metas, sonhos, pilares → próximo ciclo)'),
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                c.fase == 'revisao' || c.fase == 'encerrado'
                    ? 'Semana 13: celebre, aprenda e decida o próximo ciclo.'
                    : 'Fica disponível a qualquer momento — o ideal é na semana 13.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 10),
              _Texto(
                titulo: 'O QUE O CICLO ENTREGOU',
                texto: c.revisao,
                vazio: 'Resultados, vitórias e o que ficou para trás.',
                onSalvar: (t) => _run(context, () => repo.updateCiclo(c.id, {'revisao': t})),
              ),
              const SizedBox(height: 10),
              _Texto(
                titulo: 'APRENDIZADOS PARA O PRÓXIMO',
                texto: c.aprendizados,
                vazio: 'O que repetir, o que parar, o que começar.',
                onSalvar: (t) => _run(context, () => repo.updateCiclo(c.id, {'aprendizados': t})),
              ),
              const SizedBox(height: 12),
              Text('Nota do ciclo', style: alnText(13, weight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (var n = 1; n <= 5; n++)
                    ChoiceChip(
                      selected: c.nota == n,
                      onSelected: (_) => _run(context, () => repo.updateCiclo(c.id, {'nota': n})),
                      label: Text('⭐' * n),
                      backgroundColor: kAlnSurface,
                      showCheckmark: false,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: c.ativo
                    ? FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: kAlnGold, foregroundColor: Colors.black),
                        onPressed: () => _run(context, () => repo.updateCiclo(c.id, {'status': 'encerrado'})),
                        icon: const Text('🏁'),
                        label: const Text('Encerrar ciclo'),
                      )
                    : OutlinedButton(
                        onPressed: () => _run(context, () => repo.updateCiclo(c.id, {'status': 'ativo'})),
                        child: const Text('Reabrir ciclo'),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Texto extends StatelessWidget {
  final String titulo;
  final String? texto;
  final String vazio;
  final ValueChanged<String> onSalvar;
  const _Texto({required this.titulo, required this.texto, required this.vazio, required this.onSalvar});

  @override
  Widget build(BuildContext context) {
    final semTexto = (texto ?? '').trim().isEmpty;
    return Material(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final t = await alnEditarTexto(context, titulo: titulo, texto: texto ?? '');
          if (t != null) onSalvar(t);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: alnText(11, weight: FontWeight.w900, color: kAlnTextSec, spacing: 1.1),
              ),
              const SizedBox(height: 6),
              Text(
                semTexto ? vazio : texto!,
                style: alnText(14, color: semTexto ? kAlnTextSec : Colors.white).copyWith(height: 1.45),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
