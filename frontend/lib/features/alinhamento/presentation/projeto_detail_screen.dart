import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/alinhamento_repository.dart';
import '../data/projeto.dart';
import '../data/visao.dart' show toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'planos_screen.dart';
import 'habval_widgets.dart';
import 'coerencia_widgets.dart';
import 'execucao_widgets.dart';
import 'segundo_cerebro_screen.dart' show NotasRefSecao;
import 'zona_screen.dart' show virarTarefa;
import 'registros_widgets.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);
const _laranja = Color(0xFFE8913A);

/// Página do projeto: indicadores, expectativas/revisão e todas as seções de execução.
class ProjetoDetailScreen extends ConsumerWidget {
  final String projetoId;
  const ProjetoDetailScreen({super.key, required this.projetoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void recarregar() {
      ref.invalidate(projetoProvider(projetoId));
      invalidarExecucao(ref);
    }

    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_rounded),
            onPressed: () async {
              await context.push('/alinhamento/projetos/$projetoId/editar');
              recarregar();
            },
          ),
        ],
      ),
      body: ref
          .watch(projetoProvider(projetoId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(projetoProvider(projetoId))),
            data: (d) => _Pagina(d: d, recarregar: recarregar),
          ),
    );
  }
}

class _Pagina extends ConsumerWidget {
  final ProjetoDetalhe d;
  final VoidCallback recarregar;
  const _Pagina({required this.d, required this.recarregar});

  Future<void> _atualizar(BuildContext context, WidgetRef ref, Map<String, dynamic> dados) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).updateProjeto(d.projeto.id, dados);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    recarregar();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = d.projeto;
    final s = p.stats;
    final escopo = EscopoRegistro(projectId: p.id, visionId: p.visionId, onChanged: recarregar);
    Widget itens(TipoItemProjeto t, {String? titulo, String? emoji, Color? cor, String? pergunta}) => _ItensProjeto(
      projetoId: p.id,
      tipo: t,
      itens: d.de(t),
      titulo: titulo ?? t.label,
      emoji: emoji ?? t.emoji,
      cor: cor ?? kAlnPrimary,
      pergunta: pergunta ?? '',
      recarregar: recarregar,
    );
    Widget grade(List<Widget> blocos, {int maxCols = 3}) => LayoutBuilder(
      builder: (context, c) {
        var cols = c.maxWidth >= 960 ? 3 : (c.maxWidth >= 620 ? 2 : 1);
        if (cols > maxCols) cols = maxCols;
        const gap = 28.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: 34,
          children: [for (final b in blocos) SizedBox(width: w, child: b)],
        );
      },
    );

    return ListView(
      padding: const EdgeInsets.only(bottom: 60),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(p.icone ?? p.tipo.emoji, style: const TextStyle(fontSize: 34)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(p.titulo, style: alnText(26, weight: FontWeight.w800, spacing: -0.5)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ActionChip(
                    avatar: Text(p.status.emoji),
                    label: Text(p.status.label),
                    labelStyle: alnText(12, weight: FontWeight.w700),
                    backgroundColor: kAlnSurface,
                    side: const BorderSide(color: kAlnBorder),
                    onPressed: () => _mudarStatus(context, ref),
                  ),
                  FilterChip(
                    selected: p.foco,
                    label: Text(p.foco ? '🎯 Em foco' : '🎯 Colocar em foco'),
                    labelStyle: alnText(12, weight: FontWeight.w700),
                    selectedColor: kCorFoco.withValues(alpha: 0.3),
                    backgroundColor: kAlnSurface,
                    showCheckmark: false,
                    onSelected: (v) => alternarFocoProjeto(context, ref, p.id, v),
                  ),
                  AlnPill(label: '${p.tipo.emoji} ${p.tipo.label}', color: kAlnTextSec),
                  if (p.prioridade != null)
                    AlnPill(label: '${p.prioridade!.emoji} Prioridade ${p.prioridade!.label}', color: kAlnTextSec),
                  if ((p.responsavel ?? '').isNotEmpty) AlnPill(label: '👤 ${p.responsavel}', color: kAlnTextSec),
                ],
              ),
              const SizedBox(height: 18),
              _Painel(p: p),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _Callout(
                      titulo: 'EXPECTATIVAS',
                      cor: kAlnPrimary,
                      texto: p.expectativas,
                      vazio: 'O que precisa ser verdade quando este projeto terminar?',
                      onSalvar: (t) => _atualizar(context, ref, {'expectativas': t}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _Callout(
                titulo: 'REVISÃO DE PERFORMANCE',
                cor: kAlnGold,
                texto: p.revisao,
                vazio: 'O que funcionou, o que travou e o que muda no próximo ciclo?',
                onSalvar: (t) => _atualizar(context, ref, {'revisao': t}),
              ),
              const SizedBox(height: 36),

              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await context.push('/alinhamento/tarefas?projeto=${p.id}&visao=kanban');
                    recarregar();
                  },
                  icon: const Icon(Icons.view_kanban_rounded, size: 18),
                  label: const Text('Quadro do projeto (kanban)'),
                ),
              ),
              const SizedBox(height: 24),
              ChecklistPlanoCard(projectId: p.id),
              const SizedBox(height: 24),
              // ── Batalhas Vitais: cada batalha com suas tarefas, progresso e próxima ação ──
              _BatalhasSecao(d: d, recarregar: recarregar),
              const SizedBox(height: 36),

              // ── Execução ──
              grade([
                TarefasSecao(
                  escopo: escopo,
                  tarefas: d.tarefasDaBatalha(null),
                  filtroVital: null,
                  novaVital: true,
                  titulo: 'Tarefas Vitais',
                  emoji: '✅',
                  cor: kCorTarefas,
                  pergunta:
                      '${s.statusTarefas} · ${s.tarefasFeitas}/${s.totalTarefas} feitas no projeto. Aqui: as que não pertencem a uma batalha.',
                  hint: 'Nova tarefa vital',
                ),
                itens(
                  TipoItemProjeto.insight,
                  cor: kAlnGold,
                  pergunta: 'Aprendizados e ideias que surgiram no caminho.',
                ),
                itens(
                  TipoItemProjeto.vitoria,
                  cor: _verde,
                  pergunta: 'Cada passo vencido, registrado (${s.totalVitorias}).',
                ),
              ]),
              const SizedBox(height: 36),
              grade([
                itens(TipoItemProjeto.desafio, cor: _vermelho, pergunta: 'Os 3 maiores obstáculos a vencer.'),
                itens(TipoItemProjeto.melhoria, cor: _laranja, pergunta: 'O que melhorar na forma de executar.'),
              ]),
              const SizedBox(height: 36),

              // ── Resultados ──
              grade([
                _SonhoConectado(p: p, onSalvar: (id) => _atualizar(context, ref, {'visionId': id})),
                MetasSecao(
                  escopo: escopo,
                  metas: d.metas,
                  pergunta: '${s.statusMetas}${s.mediaMetas != null ? ' · média ${s.mediaMetas}%' : ''}',
                ),
                ConquistasSecao(
                  escopo: escopo,
                  conquistas: d.conquistas,
                  titulo: 'Conquistas da Jornada',
                  pergunta: 'As conquistas e marcos que este projeto gerou.',
                ),
                HabilidadesNecessariasSecao(projectId: p.id),
                DiarioProjetoSecao(projectId: p.id),
              ]),
              const SizedBox(height: 36),

              // ── Operação ──
              grade([
                itens(
                  TipoItemProjeto.produto,
                  titulo: 'Produtos e Serviços',
                  cor: _laranja,
                  pergunta: 'O que este projeto entrega ao mundo.',
                ),
                itens(TipoItemProjeto.reuniao, cor: kAlnPrimary, pergunta: 'Pautas, decisões e próximos passos.'),
                itens(
                  TipoItemProjeto.sprint,
                  cor: kAlnPrimary,
                  pergunta: 'Ciclos curtos de execução (objetivo + período).',
                ),
              ]),
              const SizedBox(height: 36),
              grade([
                itens(
                  TipoItemProjeto.pop,
                  cor: kCorHabilidades,
                  pergunta: 'Procedimentos operacionais padrão (passo a passo).',
                ),
                itens(
                  TipoItemProjeto.checklist,
                  cor: kCorHabilidades,
                  pergunta: s.checklistTotal == 0
                      ? 'Itens a conferir.'
                      : '${s.checklistFeitos}/${s.checklistTotal} conferidos',
                ),
              ], maxCols: 2),
              const SizedBox(height: 36),
              _Documentos(d: d, recarregar: recarregar),
              const SizedBox(height: 36),
              NotasRefSecao(refTipo: 'projeto', refId: p.id, refTitulo: p.titulo),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _mudarStatus(BuildContext context, WidgetRef ref) async {
    final novo = await showModalBottomSheet<StatusProjeto>(
      context: context,
      backgroundColor: kAlnSurfaceAlt,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final st in StatusProjeto.values)
              ListTile(
                leading: Text(st.emoji, style: const TextStyle(fontSize: 18)),
                title: Text(st.label, style: alnText(14, weight: FontWeight.w600)),
                selected: st == d.projeto.status,
                onTap: () => Navigator.pop(ctx, st),
              ),
          ],
        ),
      ),
    );
    if (novo == null || !context.mounted) return;
    await _atualizar(context, ref, {
      'status': novo.api,
      if (novo == StatusProjeto.concluido) 'conclusao': toApiDate(DateTime.now()),
    });
  }
}

/// Progresso, prazo, semanas e os indicadores de tarefas e metas.
class _Painel extends StatelessWidget {
  final Projeto p;
  const _Painel({required this.p});

  @override
  Widget build(BuildContext context) {
    final s = p.stats;
    final cor = p.status == StatusProjeto.concluido ? _verde : coerenciaColor(s.progresso);
    final kpis = [
      ('Total de tarefas', '${s.totalTarefas}'),
      ('Feitas · restantes', '${s.tarefasFeitas} · ${s.tarefasRestantes}'),
      ('Tarefas vitais', '${s.tarefasVitaisFeitas}/${s.tarefasVitais}'),
      ('Média das metas', s.mediaMetas == null ? '—' : '${s.mediaMetas}%'),
      ('Vitórias', '${s.totalVitorias}'),
      (
        'Semanas',
        s.semanas == null ? '—' : (s.semanaAtual != null ? '${s.semanaAtual} de ${s.semanas}' : '${s.semanas}'),
      ),
      ('Início', p.inicio == null ? '—' : dataLonga(p.inicio!)),
      ('Prazo', p.prazo == null ? '—' : dataLonga(p.prazo!)),
      ('Conclusão', p.conclusao == null ? '—' : dataLonga(p.conclusao!)),
      if (s.tempoConclusaoDias != null) ('Tempo de conclusão', '${s.tempoConclusaoDias} dias'),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Progresso', style: alnText(14, weight: FontWeight.w800)),
                    Text(
                      s.deadline,
                      style: alnText(12, weight: FontWeight.w700, color: s.atrasado ? _vermelho : kAlnTextSec),
                    ),
                  ],
                ),
              ),
              Text(
                '${s.progresso}%',
                style: alnText(24, weight: FontWeight.w900, color: cor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: s.progresso / 100,
              minHeight: 12,
              backgroundColor: kAlnBorder,
              valueColor: AlwaysStoppedAnimation(cor),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              AlnPill(label: s.statusTarefas, color: kCorTarefas),
              AlnPill(label: s.statusMetas, color: kCorMetas),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 18,
            runSpacing: 10,
            children: [
              for (final (label, valor) in kpis)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(valor, style: alnText(14.5, weight: FontWeight.w800)),
                    Text(label, style: alnText(11, color: kAlnTextSec)),
                  ],
                ),
            ],
          ),
          if (p.orcamento != null || p.investido != null) ...[
            const SizedBox(height: 10),
            Text(
              [
                '💰 Investido ${_brl(p.investido ?? 0)}',
                if (p.orcamento != null) 'de ${_brl(p.orcamento!)} (${s.orcamentoUsadoPct ?? 0}%)',
                if (s.custoPorResultado != null) 'custo por resultado ${_brl(s.custoPorResultado!)}',
              ].join(' · '),
              style: alnText(
                12.5,
                weight: FontWeight.w600,
                color: (s.orcamentoUsadoPct ?? 0) > 100 ? _vermelho : kAlnTextSec,
              ),
            ),
          ],
          if ((p.paraQuem ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('🤝 Para quem importa: ${p.paraQuem}', style: alnText(12.5, color: kAlnTextSec)),
          ],
          const SizedBox(height: 12),
          Text(
            s.proximaAcao == null
                ? '⚠️ Sem próxima ação — crie a próxima tarefa de uma batalha.'
                : '➡️ Próxima ação: ${s.proximaAcao!.titulo}'
                      '${s.proximaAcao!.prazo != null ? ' · ${dataLonga(s.proximaAcao!.prazo!)}' : ''}',
            style: alnText(13.5, weight: FontWeight.w700, color: s.proximaAcao == null ? kCorFoco : Colors.white),
          ),
          for (final a in s.alertas.where((a) => !a.startsWith('⚠️ Sem próxima')))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                a,
                style: alnText(12.5, weight: FontWeight.w600, color: kCorFoco),
              ),
            ),
          if (s.ultimaTarefaTitulo != null) ...[
            const SizedBox(height: 10),
            Text(
              'Última tarefa feita: ${s.ultimaTarefaTitulo}'
              '${s.ultimaTarefaData != null ? ' · ${dataLonga(s.ultimaTarefaData!)}' : ''}',
              style: alnText(12, color: kAlnTextSec),
            ),
          ],
        ],
      ),
    );
  }
}

class _Callout extends StatelessWidget {
  final String titulo;
  final Color cor;
  final String? texto;
  final String vazio;
  final ValueChanged<String> onSalvar;
  const _Callout({
    required this.titulo,
    required this.cor,
    required this.texto,
    required this.vazio,
    required this.onSalvar,
  });

  @override
  Widget build(BuildContext context) {
    final semTexto = (texto ?? '').trim().isEmpty;
    return Material(
      color: cor.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cor.withValues(alpha: 0.3)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final ctrl = TextEditingController(text: texto);
          final t = await showDialog<String>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: kAlnSurfaceAlt,
              title: Text(titulo, style: alnText(16, weight: FontWeight.w800)),
              content: SizedBox(
                width: 520,
                child: TextField(
                  controller: ctrl,
                  autofocus: true,
                  minLines: 5,
                  maxLines: 12,
                  textCapitalization: TextCapitalization.sentences,
                  style: alnText(14),
                  decoration: alnInputDecoration(hint: vazio),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                  onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                  child: const Text('Salvar'),
                ),
              ],
            ),
          );
          if (t != null) onSalvar(t);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      titulo,
                      style: alnText(11, weight: FontWeight.w900, color: cor, spacing: 1.1),
                    ),
                  ),
                  const Icon(Icons.edit_rounded, size: 14, color: kAlnTextSec),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                semTexto ? vazio : texto!,
                style: alnText(
                  14,
                  color: semTexto ? const Color(0xFF6B7280) : Colors.white,
                ).copyWith(height: 1.5, fontStyle: semTexto ? FontStyle.italic : null),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SonhoConectado extends ConsumerWidget {
  final Projeto p;
  final ValueChanged<String?> onSalvar;
  const _SonhoConectado({required this.p, required this.onSalvar});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnSubSecao(
      titulo: 'Grandes Sonhos',
      emoji: '🚀',
      cor: const Color(0xFFF472B6),
      pergunta: 'O sonho que este projeto aproxima.',
      children: [
        if (p.sonhoTitulo != null)
          AlnLinha(
            lead: Text(p.sonhoIcone ?? '🚀', style: const TextStyle(fontSize: 15)),
            texto: p.sonhoTitulo!,
            onTap: () => context.push('/alinhamento/visoes/${p.visionId}'),
            trailing: IconButton(
              tooltip: 'Desconectar',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.link_off_rounded, size: 16, color: kAlnTextSec),
              onPressed: () => onSalvar(null),
            ),
          ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: kAlnTextSec, padding: EdgeInsets.zero),
          icon: const Icon(Icons.add_link_rounded, size: 18),
          label: Text(
            p.sonhoTitulo == null ? 'Conectar grande sonho' : 'Trocar',
            style: alnText(13.5, color: kAlnTextSec),
          ),
          onPressed: () async {
            final sonhos = (await ref.read(projetosProvider.future)).sonhos;
            if (!context.mounted) return;
            final id = await showModalBottomSheet<String>(
              context: context,
              backgroundColor: kAlnSurfaceAlt,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
              builder: (ctx) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (sonhos.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text('Nenhum grande sonho criado ainda.', style: alnText(13, color: kAlnTextSec)),
                      ),
                    for (final s in sonhos)
                      ListTile(
                        leading: Text(s.icone ?? '🚀', style: const TextStyle(fontSize: 20)),
                        title: Text(s.titulo, style: alnText(14, weight: FontWeight.w600)),
                        onTap: () => Navigator.pop(ctx, s.id),
                      ),
                  ],
                ),
              ),
            );
            if (id != null) onSalvar(id);
          },
        ),
      ],
    );
  }
}

/// Lista genérica de itens do projeto (vitórias, insights, batalhas, reuniões, sprints, POPs…).
class _ItensProjeto extends ConsumerWidget {
  final String projetoId;
  final TipoItemProjeto tipo;
  final List<ProjetoItem> itens;
  final String titulo;
  final String emoji;
  final Color cor;
  final String pergunta;
  final VoidCallback recarregar;

  const _ItensProjeto({
    required this.projetoId,
    required this.tipo,
    required this.itens,
    required this.titulo,
    required this.emoji,
    required this.cor,
    required this.pergunta,
    required this.recarregar,
  });

  bool get _marcavel => tipo == TipoItemProjeto.checklist || tipo == TipoItemProjeto.sprint;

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
    final repo = ref.read(alinhamentoRepositoryProvider);
    final numerado = tipo == TipoItemProjeto.batalha || tipo == TipoItemProjeto.desafio;
    return AlnSubSecao(
      titulo: titulo,
      emoji: emoji,
      cor: cor,
      pergunta: pergunta,
      children: [
        for (var n = 0; n < itens.length; n++)
          () {
            final i = itens[n];
            final sub = [
              if (i.data != null && i.dataFim != null)
                '${dataLonga(i.data!)} → ${dataLonga(i.dataFim!)}'
              else if (i.data != null)
                dataLonga(i.data!),
              if (i.execucao != null && i.execucao!.tarefas > 0)
                '✅ ${i.execucao!.feitas}/${i.execucao!.tarefas} tarefas',
              if ((i.texto ?? '').isNotEmpty) i.texto!,
            ].join(' · ');
            return AlnLinha(
              lead: _marcavel
                  ? SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        value: i.concluido,
                        side: const BorderSide(color: kAlnTextSec, width: 1.5),
                        activeColor: cor,
                        onChanged: (v) => _run(context, () => repo.updateProjetoItem(i.id, {'concluido': v == true})),
                      ),
                    )
                  : (numerado
                        ? Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Text(
                              '${n + 1}.',
                              style: alnText(14, weight: FontWeight.w800, color: cor),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Text(emoji, style: const TextStyle(fontSize: 14)),
                          )),
              texto: i.titulo,
              riscado: _marcavel && i.concluido,
              subtitulo: sub.isEmpty ? null : sub,
              trailing: tipo == TipoItemProjeto.melhoria && !i.concluido
                  ? TextButton(
                      onPressed: () async {
                        await virarTarefa(context, ref, melhoriaId: i.id, titulo: i.titulo, projectId: projetoId);
                        recarregar();
                      },
                      child: const Text('Virar tarefa'),
                    )
                  : (i.link ?? '').isNotEmpty
                  ? IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
                      onPressed: () => launchUrl(Uri.parse(i.link!), mode: LaunchMode.externalApplication),
                    )
                  : null,
              onTap: () async {
                final r = await editarItemProjeto(context, i);
                if (r == null || !context.mounted) return;
                await _run(context, () => r.isEmpty ? repo.removeProjetoItem(i.id) : repo.updateProjetoItem(i.id, r));
              },
            );
          }(),
        AlnAddField(
          hint: numerado ? '${tipo.hint} ${itens.length + 1}' : tipo.hint,
          onAdd: (t) => _run(context, () => repo.addProjetoItem(projetoId, tipo, {'titulo': t})),
        ),
      ],
    );
  }
}

/// Documentação do projeto: anexos (upload) e links.
class _Documentos extends ConsumerStatefulWidget {
  final ProjetoDetalhe d;
  final VoidCallback recarregar;
  const _Documentos({required this.d, required this.recarregar});

  @override
  ConsumerState<_Documentos> createState() => _DocumentosState();
}

class _DocumentosState extends ConsumerState<_Documentos> {
  bool _enviando = false;

  Future<void> _anexar() async {
    final picked = await FilePicker.pickFile(type: FileType.any);
    if (picked == null) return;
    setState(() => _enviando = true);
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      final bytes = await picked.readAsBytes();
      final storageId = await repo.uploadArquivo(bytes, picked.name);
      await repo.addProjetoItem(widget.d.projeto.id, TipoItemProjeto.documento, {
        'titulo': picked.name,
        'storageId': storageId,
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao anexar: $e')));
    }
    if (mounted) setState(() => _enviando = false);
    widget.recarregar();
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final docs = widget.d.de(TipoItemProjeto.documento);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AlnSecaoTitulo(titulo: 'Documentação do projeto', emoji: '📎', cor: kAlnTextSec),
        const SizedBox(height: 12),
        for (final doc in docs)
          AlnLinha(
            lead: Text(doc.storageId != null ? '📄' : '🔗', style: const TextStyle(fontSize: 15)),
            texto: doc.titulo,
            subtitulo: (doc.texto ?? '').isEmpty ? null : doc.texto,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (doc.url != null || doc.link != null)
                  IconButton(
                    tooltip: 'Abrir',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
                    onPressed: () => launchUrl(Uri.parse(doc.url ?? doc.link!), mode: LaunchMode.externalApplication),
                  ),
              ],
            ),
            onTap: () async {
              final r = await editarItemProjeto(context, doc);
              if (r == null || !context.mounted) return;
              try {
                if (r.isEmpty) {
                  await repo.removeProjetoItem(doc.id);
                } else {
                  await repo.updateProjetoItem(doc.id, r);
                }
              } catch (e) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
              }
              widget.recarregar();
            },
          ),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: kAlnTextSec),
              onPressed: _enviando ? null : _anexar,
              icon: _enviando
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.attach_file_rounded, size: 18),
              label: Text('Anexar arquivo', style: alnText(13.5, color: kAlnTextSec)),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: kAlnTextSec),
              onPressed: () async {
                final r = await editarItemProjeto(
                  context,
                  const ProjetoItem(
                    id: '',
                    tipo: TipoItemProjeto.documento,
                    titulo: '',
                    texto: null,
                    data: null,
                    dataFim: null,
                    concluido: false,
                    storageId: null,
                    url: null,
                    link: null,
                  ),
                  novo: true,
                );
                if (r == null || r.isEmpty || !context.mounted) return;
                try {
                  await repo.addProjetoItem(widget.d.projeto.id, TipoItemProjeto.documento, r);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
                widget.recarregar();
              },
              icon: const Icon(Icons.link_rounded, size: 18),
              label: Text('Adicionar link', style: alnText(13.5, color: kAlnTextSec)),
            ),
          ],
        ),
      ],
    );
  }
}

/// Edita qualquer item do projeto. Retorna os campos, {} para excluir, ou null se cancelar.
Future<Map<String, dynamic>?> editarItemProjeto(BuildContext context, ProjetoItem i, {bool novo = false}) {
  final titulo = TextEditingController(text: i.titulo);
  final texto = TextEditingController(text: i.texto);
  final link = TextEditingController(text: i.link);
  var data = i.data;
  var dataFim = i.dataFim;
  final t = i.tipo;
  final usaData = t == TipoItemProjeto.vitoria || t == TipoItemProjeto.reuniao || t == TipoItemProjeto.sprint;
  final usaLink = t == TipoItemProjeto.produto || t == TipoItemProjeto.documento || t == TipoItemProjeto.insight;
  final rotuloTexto = switch (t) {
    TipoItemProjeto.reuniao => 'Pauta e decisões',
    TipoItemProjeto.pop => 'Passo a passo',
    TipoItemProjeto.produto => 'Descrição',
    TipoItemProjeto.sprint => 'Resultado / retrospectiva',
    _ => 'Detalhes',
  };

  Future<DateTime?> escolher(BuildContext ctx, DateTime? v) => showDatePicker(
    context: ctx,
    initialDate: v ?? DateTime.now(),
    firstDate: DateTime(2000),
    lastDate: DateTime(DateTime.now().year + 10),
    locale: const Locale('pt', 'BR'),
  );

  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('${t.emoji} ${t.label}', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titulo,
                  autofocus: novo,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Título'),
                ),
                if (usaData) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final x = await escolher(ctx, data);
                            if (x != null) setState(() => data = x);
                          },
                          child: Text(data == null ? 'Data' : dataLonga(data!)),
                        ),
                      ),
                      if (t == TipoItemProjeto.sprint) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              final x = await escolher(ctx, dataFim ?? data);
                              if (x != null) setState(() => dataFim = x);
                            },
                            child: Text(dataFim == null ? 'Fim' : dataLonga(dataFim!)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: texto,
                  minLines: 2,
                  maxLines: t == TipoItemProjeto.pop ? 12 : 6,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: rotuloTexto),
                ),
                if (usaLink) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: link,
                    keyboardType: TextInputType.url,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: 'Link', hint: 'https://…'),
                  ),
                ],
                if (i.storageId != null) ...[
                  const SizedBox(height: 8),
                  Text('📄 Arquivo anexado', style: alnText(12, color: kAlnTextSec)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          if (!novo)
            TextButton(
              onPressed: () => Navigator.pop(ctx, <String, dynamic>{}),
              child: const Text('Excluir', style: TextStyle(color: _vermelho)),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () {
              if (titulo.text.trim().isEmpty) return;
              var l = link.text.trim();
              if (l.isNotEmpty && !RegExp(r'^https?://', caseSensitive: false).hasMatch(l)) l = 'https://$l';
              Navigator.pop(ctx, <String, dynamic>{
                'titulo': titulo.text.trim(),
                'texto': texto.text.trim(),
                if (usaLink) 'link': l,
                if (usaData) 'data': data == null ? null : toApiDate(data!),
                if (t == TipoItemProjeto.sprint) 'dataFim': dataFim == null ? null : toApiDate(dataFim!),
              });
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
}

/// Batalhas Vitais do projeto: cada uma agrupa as tarefas que a executam.
class _BatalhasSecao extends ConsumerWidget {
  final ProjetoDetalhe d;
  final VoidCallback recarregar;
  const _BatalhasSecao({required this.d, required this.recarregar});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batalhas = d.de(TipoItemProjeto.batalha);
    final repo = ref.read(alinhamentoRepositoryProvider);
    return AlnSubSecao(
      titulo: 'Batalhas Vitais',
      emoji: '⚔️',
      cor: kCorBatalhas,
      pergunta: 'As 3 batalhas que decidem este projeto. Cada batalha tem suas tarefas, progresso e próxima ação.',
      children: [
        for (var n = 0; n < batalhas.length; n++)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _BatalhaCard(n: n + 1, b: batalhas[n], d: d, recarregar: recarregar),
          ),
        if (batalhas.length > 3)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Mais de 3 batalhas dilui o foco. Considere vencer ou arquivar uma antes.',
              style: alnText(12, color: kCorFoco),
            ),
          ),
        const SizedBox(height: 6),
        AlnAddField(
          hint: 'Batalha vital ${batalhas.length + 1}',
          onAdd: (t) async {
            try {
              await repo.addProjetoItem(d.projeto.id, TipoItemProjeto.batalha, {'titulo': t});
            } catch (e) {
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
            }
            recarregar();
          },
        ),
      ],
    );
  }
}

class _BatalhaCard extends ConsumerWidget {
  final int n;
  final ProjetoItem b;
  final ProjetoDetalhe d;
  final VoidCallback recarregar;
  const _BatalhaCard({required this.n, required this.b, required this.d, required this.recarregar});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = b.batalha;
    final tarefas = d.tarefasDaBatalha(b.id)..sort((a, c) => (a.marcada ? 1 : 0) - (c.marcada ? 1 : 0));
    final repo = ref.read(alinhamentoRepositoryProvider);
    final vencida = st?.vencida ?? b.concluido;
    final cor = vencida ? _verde : (st?.parada == true ? _vermelho : kCorBatalhas);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cor.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () async {
              final r = await editarItemProjeto(context, b);
              if (r == null || !context.mounted) return;
              try {
                if (r.isEmpty) {
                  await repo.removeProjetoItem(b.id);
                } else {
                  await repo.updateProjetoItem(b.id, r);
                }
              } catch (e) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
              }
              recarregar();
            },
            child: Row(
              children: [
                Text(
                  '$n.',
                  style: alnText(16, weight: FontWeight.w900, color: cor),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    b.titulo,
                    style: alnText(
                      15,
                      weight: FontWeight.w800,
                    ).copyWith(decoration: vencida ? TextDecoration.lineThrough : null),
                  ),
                ),
                Text(
                  '${st?.progresso ?? (vencida ? 100 : 0)}%',
                  style: alnText(13, weight: FontWeight.w900, color: cor),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (st?.progresso ?? (vencida ? 100 : 0)) / 100,
              minHeight: 5,
              backgroundColor: kAlnBorder,
              valueColor: AlwaysStoppedAnimation(cor),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (st != null) st.status,
              if (st != null && st.tarefas > 0) '${st.feitas}/${st.tarefas} tarefas',
              if (st?.proximaAcao != null) '➡️ ${st!.proximaAcao!.titulo}',
            ].join(' · '),
            style: alnText(12, color: st?.parada == true ? _vermelho : kAlnTextSec),
          ),
          if ((b.texto ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(b.texto!, style: alnText(12.5, color: kAlnTextSec)),
          ],
          const SizedBox(height: 4),
          for (final t in tarefas)
            AlnLinha(
              lead: SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(
                  value: t.feita,
                  side: const BorderSide(color: kAlnTextSec, width: 1.5),
                  activeColor: cor,
                  onChanged: (v) async {
                    await concluirTarefa(
                      context,
                      ref,
                      id: t.id,
                      feito: v == true,
                      vital: t.vital,
                      titulo: t.titulo,
                      projectId: d.projeto.id,
                    );
                    recarregar();
                  },
                ),
              ),
              texto: '${t.top3 ? '⭐ ' : ''}${t.titulo}',
              riscado: t.feita,
              subtitulo: tarefaSubtitulo(t, DateTime.now()),
              onTap: () async {
                await context.push('/alinhamento/tarefas/${t.id}');
                recarregar();
              },
            ),
          if (!vencida)
            AlnAddField(
              hint: tarefas.isEmpty ? 'Primeira tarefa desta batalha' : 'Nova tarefa desta batalha',
              onAdd: (txt) async {
                try {
                  await repo.criarTarefa({'titulo': txt, 'vital': true, 'batalhaId': b.id, 'projectId': d.projeto.id});
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
                recarregar();
              },
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () async {
                try {
                  await repo.updateProjetoItem(b.id, {'concluido': !b.concluido});
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
                recarregar();
              },
              child: Text(b.concluido ? 'Reabrir batalha' : '🏆 Marcar batalha como vencida'),
            ),
          ),
        ],
      ),
    );
  }
}

String _brl(double v) {
  final partes = v.toStringAsFixed(2).split('.');
  final inteiro = partes[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
  return 'R\$ $inteiro,${partes[1]}';
}
