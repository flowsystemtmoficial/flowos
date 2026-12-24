import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'habval_widgets.dart';
import '../../cerebro/presentation/hierarquia_screen.dart' show ArvoreSkillSecao;
import 'coerencia_widgets.dart';
import 'registros_widgets.dart' show AlnSubSecao, kCorHabilidades;
import 'segundo_cerebro_screen.dart' show NotasRefSecao;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _ouro = Color(0xFFD8A73A);
const _ciano = Color(0xFF22B8CF);
const _verde = Color(0xFF10B981);

/// Página da Habilidade Valiosa: propósito, consumo, XP e as 3 seções de aprendizado.
class HabilidadeDetailScreen extends ConsumerWidget {
  final String habilidadeId;
  const HabilidadeDetailScreen({super.key, required this.habilidadeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void recarregar() {
      ref.invalidate(habilidadeProvider(habilidadeId));
      ref.invalidate(habilidadesProvider);
    }

    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_rounded),
            onPressed: () async {
              await context.push('/alinhamento/habilidades/$habilidadeId/editar');
              recarregar();
            },
          ),
          IconButton(
            tooltip: 'Excluir',
            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: kAlnSurfaceAlt,
                  title: Text('Excluir habilidade?', style: alnText(17, weight: FontWeight.w800)),
                  content: Text(
                    'Livros, cursos, pesquisas, mentores e tópicos desta habilidade também serão apagados.',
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
              await ref.read(alinhamentoRepositoryProvider).removeRegistro('habilidade', habilidadeId);
              ref.invalidate(habilidadesProvider);
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      body: ref
          .watch(habilidadeProvider(habilidadeId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(habilidadeProvider(habilidadeId))),
            data: (d) => _Pagina(d: d, recarregar: recarregar),
          ),
    );
  }
}

class _Pagina extends ConsumerWidget {
  final HabilidadeDetalhe d;
  final VoidCallback recarregar;
  const _Pagina({required this.d, required this.recarregar});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = d.habilidade;
    final s = h.stats!;
    final pct = s.progressoConsumo;
    Widget lista(TipoSkillItem t, String titulo, String emoji, Color cor, String pergunta) => _ListaItens(
      skillId: h.id,
      tipo: t,
      itens: d.de(t),
      titulo: titulo,
      emoji: emoji,
      cor: cor,
      pergunta: pergunta,
      recarregar: recarregar,
    );

    return ListView(
      padding: const EdgeInsets.only(bottom: 60),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HABILIDADE VALIOSA',
                style: alnText(10.5, weight: FontWeight.w800, color: kCorHabilidades, spacing: 1.3),
              ),
              const SizedBox(height: 4),
              Text(h.nome, style: alnText(26, weight: FontWeight.w800, spacing: -0.5)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  AlnPill(label: h.status.label, color: h.status == StatusHabilidade.ativa ? _verde : kAlnTextSec),
                  if (h.importancia != null)
                    AlnPill(label: '${h.importancia!.emoji} Importância ${h.importancia!.label}', color: kAlnTextSec),
                  if (h.inicio != null) AlnPill(label: 'Desde ${dataLonga(h.inicio!)}', color: kAlnTextSec),
                ],
              ),
              if ((h.proposito ?? '').isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                  decoration: const BoxDecoration(
                    border: Border(left: BorderSide(color: kCorHabilidades, width: 3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PROPÓSITO',
                        style: alnText(9.5, weight: FontWeight.w800, color: kCorHabilidades, spacing: 1.2),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        h.proposito!,
                        style: alnText(
                          15,
                          color: const Color(0xFFD1D5DB),
                        ).copyWith(fontStyle: FontStyle.italic, height: 1.45),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),

              // ── Painel: consumo e conhecimento ──
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kCorHabilidades.withValues(alpha: 0.4)),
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
                              Text('Progresso de consumo', style: alnText(13.5, weight: FontWeight.w800)),
                              Text(s.statusConsumo, style: alnText(12, color: kAlnTextSec)),
                            ],
                          ),
                        ),
                        Text(
                          pct == null ? '—' : '$pct%',
                          style: alnText(
                            22,
                            weight: FontWeight.w900,
                            color: pct == null ? kAlnTextSec : coerenciaColor(pct),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: (pct ?? 0) / 100,
                        minHeight: 10,
                        backgroundColor: kAlnBorder,
                        valueColor: AlwaysStoppedAnimation(pct == null ? kAlnTextSec : coerenciaColor(pct)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 18,
                      runSpacing: 10,
                      children: [
                        _kpi('Livros lidos', '${s.livrosLidos}/${s.totalLivros}'),
                        _kpi('Cursos concluídos', '${s.cursosConcluidos}/${s.totalCursos}'),
                        _kpi('Mídia consumida', '${s.midiaConsumida}/${s.totalMidia}'),
                        _kpi('Pesquisas', '${s.pesquisasConcluidas}/${s.totalPesquisas}'),
                        _kpi('Experts', '${s.totalExperts}'),
                        _kpi('Tópicos', '${s.totalTopicos}'),
                        _kpi('Horas', numeroCurto(s.horasTotal)),
                      ],
                    ),
                    const Divider(color: kAlnBorder, height: 24),
                    Row(
                      children: [
                        Text(
                          '${s.xpConhecimento}',
                          style: alnText(22, weight: FontWeight.w900, color: kAlnGold),
                        ),
                        const SizedBox(width: 6),
                        Text('XP de conhecimento', style: alnText(12, color: kAlnTextSec)),
                        const SizedBox(width: 6),
                        const Tooltip(
                          message:
                              'Hora de estudo/prática +5 · Livro lido +40 · Curso concluído +60 · Pesquisa +10 · '
                              'Mídia +5 · Habilidade dominada +100.',
                          child: Icon(Icons.info_outline_rounded, size: 14, color: kAlnTextSec),
                        ),
                        const Spacer(),
                        AlnPill(label: s.statusXp, color: kCorHabilidades),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (h.visaoTitulo != null)
                    _conexao(
                      context,
                      h.visaoIcone ?? '🚀',
                      'Grande sonho',
                      h.visaoTitulo!,
                      '/alinhamento/visoes/${h.visionId}',
                    ),
                  if (h.pilarTitulo != null)
                    _conexao(
                      context,
                      h.pilarIcone ?? '🏛️',
                      'Pilar',
                      h.pilarTitulo!,
                      '/alinhamento/pilares/${h.pillarId}',
                    ),
                  if (h.identidadeTitulo != null)
                    _conexao(
                      context,
                      h.identidadeIcone ?? '🧬',
                      'ID Pessoal',
                      h.identidadeTitulo!,
                      '/alinhamento/ids/${h.identityId}',
                    ),
                ],
              ),
              const SizedBox(height: 36),

              AplicacaoHabilidadeSecao(habilidadeId: h.id),
              const SizedBox(height: 16),
              ArvoreSkillSecao(skillId: h.id),
              const SizedBox(height: 40),

              // ── 1. Mentores & Experts ──
              const AlnSecaoTitulo(titulo: '1. Mentores & Experts', emoji: '🧙🏻‍♂️', cor: kCorHabilidades),
              const SizedBox(height: 8),
              Text(
                'Quem são as pessoas que podem me ajudar a elevar meu nível de jogo?',
                style: alnText(13.5, color: kAlnTextSec).copyWith(fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 18),
              _grade([
                lista(
                  TipoSkillItem.expert,
                  'Mentores & Experts',
                  '🧙🏻‍♂️',
                  kCorHabilidades,
                  'Pessoas que já dominam o que você quer aprender.',
                ),
                lista(
                  TipoSkillItem.inspiracao,
                  'Fontes de inspiração',
                  '✨',
                  _ouro,
                  'Quem ou o que te inspira a continuar nesta habilidade.',
                ),
              ], maxCols: 2),
              const SizedBox(height: 40),

              // ── 2. Materiais Épicos ──
              const AlnSecaoTitulo(titulo: '2. Materiais Épicos', emoji: '💎', cor: _ciano),
              const SizedBox(height: 8),
              Text(
                'Quais são os melhores materiais que eu posso consumir e encontrar as informações valiosas de que '
                'preciso para avançar no meu aprendizado?',
                style: alnText(13.5, color: kAlnTextSec).copyWith(fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 18),
              _grade([
                lista(TipoSkillItem.livro, 'Biblioteca', '📚', _ciano, 'Livros que aceleram esta habilidade.'),
                lista(TipoSkillItem.curso, 'Cursos', '🎓', _ciano, 'Formações e treinamentos.'),
                lista(TipoSkillItem.pesquisa, 'Pesquisas', '🔎', _ciano, 'Artigos, estudos e investigações.'),
                lista(TipoSkillItem.midia, 'Mídia', '🎧', _ciano, 'Vídeos, podcasts e conteúdos curtos.'),
              ], maxCols: 2),
              const SizedBox(height: 40),

              // ── 3. Tópicos & Conceitos ──
              const AlnSecaoTitulo(titulo: '3. Tópicos & Conceitos Essenciais', emoji: '💎', cor: kAlnGold),
              const SizedBox(height: 8),
              Text(
                'Quais os principais conceitos e suas definições e como posso aplicar esses conceitos em minha vida?',
                style: alnText(13.5, color: kAlnTextSec).copyWith(fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 18),
              lista(TipoSkillItem.topico, 'Tópicos', '💎', kAlnGold, 'Conceito · definição · como aplico.'),
              const SizedBox(height: 36),
              NotasRefSecao(refTipo: 'habilidade', refId: h.id, refTitulo: h.nome),
            ],
          ),
        ),
      ],
    );
  }

  Widget _grade(List<Widget> blocos, {int maxCols = 2}) => LayoutBuilder(
    builder: (context, c) {
      var cols = c.maxWidth >= 700 ? 2 : 1;
      if (cols > maxCols) cols = maxCols;
      const gap = 28.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: 32,
        children: [for (final b in blocos) SizedBox(width: w, child: b)],
      );
    },
  );

  Widget _kpi(String label, String valor) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(valor, style: alnText(15, weight: FontWeight.w800)),
      Text(label, style: alnText(11, color: kAlnTextSec)),
    ],
  );

  Widget _conexao(BuildContext context, String icone, String rotulo, String valor, String rota) => ActionChip(
    avatar: Text(icone),
    label: Text('$rotulo: $valor', overflow: TextOverflow.ellipsis),
    labelStyle: alnText(12, weight: FontWeight.w600),
    backgroundColor: kAlnSurface,
    side: const BorderSide(color: kAlnBorder),
    onPressed: () => context.push(rota),
  );
}

/// Lista de itens de um tipo (materiais com status; mentores, inspirações e tópicos com notas).
class _ListaItens extends ConsumerWidget {
  final String skillId;
  final TipoSkillItem tipo;
  final List<SkillItem> itens;
  final String titulo;
  final String emoji;
  final Color cor;
  final String pergunta;
  final VoidCallback recarregar;

  const _ListaItens({
    required this.skillId,
    required this.tipo,
    required this.itens,
    required this.titulo,
    required this.emoji,
    required this.cor,
    required this.pergunta,
    required this.recarregar,
  });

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
    final concluidos = itens.where((i) => i.status == StatusSkillItem.concluido).length;
    return AlnSubSecao(
      titulo: titulo,
      emoji: emoji,
      cor: cor,
      pergunta: tipo.material && itens.isNotEmpty ? '$pergunta  ($concluidos/${itens.length} concluídos)' : pergunta,
      children: [
        for (final i in itens)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () async {
              final r = await editarSkillItem(context, i);
              if (r == null || !context.mounted) return;
              await _run(context, () => r.isEmpty ? repo.removeSkillItem(i.id) : repo.updateSkillItem(i.id, r));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (tipo.material)
                    // Toque no status avança: Quero → Consumindo → Concluído.
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _run(context, () => repo.updateSkillItem(i.id, {'status': i.status.proximo.api})),
                      child: Tooltip(
                        message: '${i.status.label} — toque para avançar',
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8, top: 1),
                          child: Text(i.status.emoji, style: const TextStyle(fontSize: 16)),
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(right: 8, top: 1),
                      child: Text(tipo.emoji, style: const TextStyle(fontSize: 15)),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          i.titulo,
                          style: alnText(
                            14,
                            weight: FontWeight.w600,
                            color: i.status == StatusSkillItem.concluido && tipo.material ? kAlnTextSec : Colors.white,
                          ),
                        ),
                        if ((i.autor ?? '').isNotEmpty) Text(i.autor!, style: alnText(11.5, color: kAlnTextSec)),
                        if (tipo.material && i.status == StatusSkillItem.consumindo && i.progresso > 0) ...[
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: i.progresso / 100,
                              minHeight: 3,
                              backgroundColor: kAlnBorder,
                              valueColor: AlwaysStoppedAnimation(cor),
                            ),
                          ),
                        ],
                        if ((i.notas ?? '').isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              i.notas!,
                              maxLines: tipo == TipoSkillItem.topico ? 4 : 2,
                              overflow: TextOverflow.ellipsis,
                              style: alnText(12, color: const Color(0xFFD1D5DB)).copyWith(height: 1.35),
                            ),
                          ),
                        if ((i.aplicacao ?? '').isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              '→ ${i.aplicacao}',
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: alnText(12, color: kAlnGold).copyWith(height: 1.35),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if ((i.link ?? '').isNotEmpty)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Abrir link',
                      icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
                      onPressed: () => launchUrl(Uri.parse(i.link!), mode: LaunchMode.externalApplication),
                    ),
                ],
              ),
            ),
          ),
        if (tipo != TipoSkillItem.curso && tipo != TipoSkillItem.pesquisa)
        AlnAddField(
          hint: switch (tipo) {
            TipoSkillItem.livro => 'Novo livro',
            TipoSkillItem.curso => 'Novo curso',
            TipoSkillItem.pesquisa => 'Nova pesquisa',
            TipoSkillItem.midia => 'Novo vídeo, podcast ou artigo',
            TipoSkillItem.expert => 'Novo mentor / expert',
            TipoSkillItem.inspiracao => 'Nova fonte de inspiração',
            TipoSkillItem.topico => 'Novo conceito',
          },
          onAdd: (t) => _run(context, () => repo.addSkillItem(skillId, tipo, {'titulo': t})),
        ),
      ],
    );
  }
}

/// Diálogo de edição do item. Retorna os campos alterados, {} para excluir, ou null se cancelar.
Future<Map<String, dynamic>?> editarSkillItem(BuildContext context, SkillItem i) {
  final titulo = TextEditingController(text: i.titulo);
  final autor = TextEditingController(text: i.autor);
  final link = TextEditingController(text: i.link);
  final notas = TextEditingController(text: i.notas);
  final aplicacao = TextEditingController(text: i.aplicacao);
  final horas = TextEditingController(text: i.horas == 0 ? '' : numeroCurto(i.horas));
  var status = i.status;
  var progresso = i.progresso.toDouble();
  final t = i.tipo;
  final rotuloAutor = switch (t) {
    TipoSkillItem.livro => 'Autor',
    TipoSkillItem.curso => 'Instrutor / plataforma',
    TipoSkillItem.pesquisa || TipoSkillItem.midia => 'Fonte',
    TipoSkillItem.expert => 'Área / onde encontrar',
    TipoSkillItem.inspiracao => 'Por que inspira',
    TipoSkillItem.topico => 'Origem (livro, curso…)',
  };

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
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Nome'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: autor,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: rotuloAutor),
                ),
                const SizedBox(height: 10),
                if (t.material) ...[
                  SegmentedButton<StatusSkillItem>(
                    segments: [
                      for (final s in StatusSkillItem.values)
                        ButtonSegment(value: s, label: Text('${s.emoji} ${s.label}')),
                    ],
                    selected: {status},
                    onSelectionChanged: (x) => setState(() {
                      status = x.first;
                      if (status == StatusSkillItem.concluido) progresso = 100;
                    }),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text('${progresso.round()}%', style: alnText(13, weight: FontWeight.w700)),
                      Expanded(
                        child: Slider(
                          value: progresso,
                          max: 100,
                          divisions: 20,
                          activeColor: kAlnPrimary,
                          onChanged: (v) => setState(() => progresso = v),
                        ),
                      ),
                    ],
                  ),
                  TextField(
                    controller: horas,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: alnText(14),
                    decoration: alnInputDecoration(label: 'Horas dedicadas'),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: notas,
                  minLines: 2,
                  maxLines: 6,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: t == TipoSkillItem.topico ? 'Definição' : 'Anotações'),
                ),
                if (t == TipoSkillItem.topico) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: aplicacao,
                    minLines: 2,
                    maxLines: 6,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: 'Como aplico na minha vida'),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: link,
                  keyboardType: TextInputType.url,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Link', hint: 'https://…'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, <String, dynamic>{}),
            child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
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
                'autor': autor.text.trim(),
                'link': l,
                'notas': notas.text.trim(),
                'aplicacao': aplicacao.text.trim(),
                if (t.material) ...{
                  'status': status.api,
                  'progresso': progresso.round(),
                  'horas': double.tryParse(horas.text.trim().replaceAll(',', '.')) ?? 0,
                },
              });
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
}
