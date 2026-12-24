import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/config/app_config.dart';

import '../data/cerebro_repository.dart';
import '../data/curso.dart';
import 'aprendizado_screen.dart' show ColoqueEmPratica;
import 'cerebro_theme.dart';
import 'pclr_screen.dart' show MetaAnualSelector;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _verde = Color(0xFF10B981);
const _azul = Color(0xFF60A5FA);
const _ouro = Color(0xFFFBBF24);

String _brl(double v) {
  final p = v.toStringAsFixed(2).split('.');
  final inteiro = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
  return 'R\$ $inteiro,${p[1]}';
}

Color corStatusCurso(StatusCurso s) => switch (s) {
  StatusCurso.queroFazer => _azul,
  StatusCurso.fazendo => _ouro,
  StatusCurso.pausado => kCerTextSec,
  StatusCurso.concluido => _verde,
  StatusCurso.abandonado => const Color(0xFFF87171),
};

void invalidarCursos(WidgetRef ref) {
  ref.invalidate(cursosProvider);
  ref.invalidate(cursoProvider);
}

InputDecoration _dec(String label, {String? hint}) => InputDecoration(
  labelText: label,
  hintText: hint,
  labelStyle: const TextStyle(color: kCerTextSec),
  hintStyle: TextStyle(color: kCerTextSec.withValues(alpha: 0.6), fontSize: 13),
  filled: true,
  fillColor: kCerSurface,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: kCerBorder),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: kCerBorder),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: kCerPrimary),
  ),
);

const _txt = TextStyle(color: Colors.white, fontSize: 14);

/// Navegação do Segundo Cérebro: Biblioteca · Cursos.
class CerBottomNav extends ConsumerWidget {
  final int index;
  const CerBottomNav({super.key, required this.index});

  static const _rotas = [
    '/cerebro/zona',
    '/cerebro/biblioteca',
    '/cerebro/cursos',
    '/cerebro/pesquisas',
    '/cerebro/mais',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(appConfigProvider).flavor == Flavor.alinhamento) {
      return const SizedBox.shrink();
    }
    return NavigationBar(
    selectedIndex: index,
    backgroundColor: kCerSurface,
    indicatorColor: kCerPrimary.withValues(alpha: 0.3),
    height: 64,
    onDestinationSelected: (i) {
      if (i != index) context.go(_rotas[i]);
    },
    destinations: const [
      NavigationDestination(
        icon: Icon(Icons.psychology_outlined, color: kCerTextSec),
        selectedIcon: Icon(Icons.psychology_rounded, color: Colors.white),
        label: 'Zona',
      ),
      NavigationDestination(
        icon: Icon(Icons.menu_book_outlined, color: kCerTextSec),
        selectedIcon: Icon(Icons.menu_book_rounded, color: Colors.white),
        label: 'Biblioteca',
      ),
      NavigationDestination(
        icon: Icon(Icons.school_outlined, color: kCerTextSec),
        selectedIcon: Icon(Icons.school_rounded, color: Colors.white),
        label: 'Cursos',
      ),
      NavigationDestination(
        icon: Icon(Icons.search_rounded, color: kCerTextSec),
        selectedIcon: Icon(Icons.manage_search_rounded, color: Colors.white),
        label: 'Pesquisas',
      ),
      NavigationDestination(
        icon: Icon(Icons.grid_view_outlined, color: kCerTextSec),
        selectedIcon: Icon(Icons.grid_view_rounded, color: Colors.white),
        label: 'Mais',
      ),
    ],
    );
  }
}

/// Barra de progresso + "X de Y aulas · Z%".
class ProgressoCurso extends StatelessWidget {
  final Curso c;
  final double altura;
  const ProgressoCurso({super.key, required this.c, this.altura = 6});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ProgressoBar(progresso: c.progressoPct, height: altura),
      const SizedBox(height: 4),
      Text(
        c.totalAulas == null
            ? '${c.aulasAssistidas} aula(s) assistida(s) · total não informado'
            : '${c.aulasAssistidas} de ${c.totalAulas} aulas · ${c.progressoPct}%',
        style: const TextStyle(color: kCerTextSec, fontSize: 12),
      ),
    ],
  );
}

// ── Lista ────────────────────────────────────────────────────────────────────

class CursosScreen extends ConsumerStatefulWidget {
  const CursosScreen({super.key});

  @override
  ConsumerState<CursosScreen> createState() => _CursosScreenState();
}

class _CursosScreenState extends ConsumerState<CursosScreen> {
  StatusCurso? _filtro;
  final _buscaCtrl = TextEditingController();

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  Future<void> _aula(Curso c, int delta) async {
    try {
      await ref.read(cerebroRepositoryProvider).registrarAula(c.id, delta: delta);
      if (mounted && delta > 0 && c.totalAulas != null && c.aulasAssistidas + 1 >= c.totalAulas!) {
        showCerSnack(context, '🎓 "${c.titulo}" concluído!');
      }
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
    invalidarCursos(ref);
  }

  Widget _kpi(String label, String valor, String sub, Color cor, IconData icon) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: kCerSurface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: cor.withValues(alpha: 0.35)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: cor),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label, style: const TextStyle(color: kCerTextSec, fontSize: 11.5), overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(valor, style: TextStyle(color: cor, fontSize: 19, fontWeight: FontWeight.w900)),
        Text(sub, style: TextStyle(color: kCerTextSec.withValues(alpha: 0.75), fontSize: 10.5), maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(cursosProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      bottomNavigationBar: const CerBottomNav(index: 2),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCerPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo curso'),
        onPressed: () async {
          await context.push('/cerebro/cursos/novo');
          invalidarCursos(ref);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(cursosProvider)),
        data: (d) {
          final q = _buscaCtrl.text.trim().toLowerCase();
          final lista = d.cursos.where((c) {
            if (_filtro != null && c.status != _filtro) return false;
            if (q.isEmpty) return true;
            final hay = '${c.titulo} ${c.criador ?? ""} ${c.plataforma ?? ""} ${c.topicos.join(" ")}'.toLowerCase();
            return hay.contains(q);
          }).toList();

          return RefreshIndicator(
            color: kCerPrimary,
            onRefresh: () async => invalidarCursos(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 96),
              children: [
                LayoutBuilder(
                  builder: (context, c) {
                    final cards = [
                      _kpi('Fazendo', '${d.fazendo}', 'Em andamento', _ouro, Icons.play_circle_outline_rounded),
                      _kpi('Concluídos', '${d.concluidos}/${d.total}', 'Cursos finalizados', _verde, Icons.verified_rounded),
                      _kpi('Aulas Assistidas', '${d.aulasAssistidas}', 'Total acumulado', _azul, Icons.ondemand_video_rounded),
                      _kpi('Progresso Médio', d.progressoMedio == null ? '—' : '${d.progressoMedio}%', 'Média da carteira', kCerPrimary, Icons.trending_up_rounded),
                      _kpi('Investido', _brl(d.investido), 'Formação contínua', const Color(0xFFEC4899), Icons.payments_outlined),
                    ];
                    if (c.maxWidth >= 760) {
                      return Row(
                        children: [
                          for (var i = 0; i < cards.length; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Expanded(child: cards[i]),
                          ],
                        ],
                      );
                    }
                    final half = (c.maxWidth - 10) / 2;
                    return Wrap(spacing: 10, runSpacing: 10, children: [for (final k in cards) SizedBox(width: half, child: k)]);
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _buscaCtrl,
                  onChanged: (_) => setState(() {}),
                  style: _txt,
                  decoration: _dec('Buscar curso, instrutor, plataforma ou tópico...').copyWith(
                    prefixIcon: const Icon(Icons.search_rounded, color: kCerPrimary),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      selected: _filtro == null,
                      onSelected: (_) => setState(() => _filtro = null),
                      label: Text('Todos (${d.cursos.length})'),
                      showCheckmark: false,
                    ),
                    for (final s in StatusCurso.values)
                      ChoiceChip(
                        selected: _filtro == s,
                        onSelected: (v) => setState(() => _filtro = v ? s : null),
                        label: Text('${s.emoji} ${s.label} (${d.cursos.where((c) => c.status == s).length})'),
                        showCheckmark: false,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (lista.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: kCerSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: kCerBorder),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.school_rounded, size: 42, color: kCerPrimary),
                        const SizedBox(height: 12),
                        const Text(
                          'Nenhum curso encontrado',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Toque em "Novo curso" ou converse com o chatbot Tri.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: kCerTextSec, fontSize: 13),
                        ),
                      ],
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, c) {
                      final cols = c.maxWidth >= 980 ? 3 : (c.maxWidth >= 620 ? 2 : 1);
                      const gap = 12.0;
                      final cardW = (c.maxWidth - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final curso in lista)
                            SizedBox(
                              width: cardW,
                              child: CerCard(
                                onTap: () async {
                                  await context.push('/cerebro/cursos/${curso.id}');
                                  invalidarCursos(ref);
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: corStatusCurso(curso.status).withValues(alpha: 0.16),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            '${curso.status.emoji} ${curso.status.label}',
                                            style: TextStyle(color: corStatusCurso(curso.status), fontSize: 10.5, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                        const Spacer(),
                                        if (curso.valor != null)
                                          Text(_brl(curso.valor!), style: const TextStyle(color: _verde, fontSize: 11.5, fontWeight: FontWeight.w800)),
                                        if (curso.feito) ...[
                                          const SizedBox(width: 6),
                                          const Icon(Icons.check_circle_rounded, color: _verde, size: 18),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      curso.titulo,
                                      style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (curso.comunidadeNome != null) ...[
                                      const SizedBox(height: 3),
                                      Text('👥 ${curso.comunidadeNome}', style: const TextStyle(color: kCerPrimary, fontSize: 11.5, fontWeight: FontWeight.w700)),
                                    ],
                                    if (curso.criador != null || curso.plataforma != null) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        [if (curso.criador != null) curso.criador, if (curso.plataforma != null) curso.plataforma].join(' · '),
                                        style: const TextStyle(color: kCerTextSec, fontSize: 12),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    ProgressoCurso(c: curso),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        if (curso.tarefasAbertas > 0)
                                          Text('⚔️ ${curso.tarefasAbertas} tarefa(s)', style: const TextStyle(color: _ouro, fontSize: 11, fontWeight: FontWeight.w700)),
                                        const Spacer(),
                                        if (!curso.feito)
                                          FilledButton.tonalIcon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: kCerPrimary.withValues(alpha: 0.16),
                                              foregroundColor: kCerPrimary,
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                              minimumSize: Size.zero,
                                            ),
                                            onPressed: () => _aula(curso, 1),
                                            icon: const Icon(Icons.play_arrow_rounded, size: 16),
                                            label: const Text('+1 aula', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                          ),
                                      ],
                                    ),
                                    if (curso.emailConta != null || (curso.emailEndereco != null && curso.emailEndereco!.isNotEmpty)) ...[
                                      const SizedBox(height: 6),
                                      TagWrap(
                                        tags: [curso.emailConta?.endereco ?? curso.emailEndereco!],
                                        color: _azul,
                                        icon: Icons.alternate_email_rounded,
                                      ),
                                    ],
                                    if (curso.habilidades.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      TagWrap(
                                        tags: [for (final h in curso.habilidades) h.nome],
                                        color: _ouro,
                                        icon: Icons.psychology_rounded,
                                      ),
                                    ],
                                    if (curso.topicos.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      TagWrap(tags: curso.topicos, icon: Icons.tag_rounded),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Detalhe ──────────────────────────────────────────────────────────────────

class CursoDetailScreen extends ConsumerWidget {
  final String id;
  const CursoDetailScreen({super.key, required this.id});

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (context.mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
    invalidarCursos(ref);
  }

  Future<void> _novaTarefa(BuildContext context, WidgetRef ref, Curso c) async {
    final titulo = TextEditingController();
    var vital = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          backgroundColor: kCerSurfaceAlt,
          title: const Text('Nova tarefa do curso', style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titulo,
                autofocus: true,
                style: _txt,
                decoration: _dec('Tarefa', hint: 'Ex: Assistir o módulo 3 e aplicar no projeto'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: vital,
                onChanged: (v) => set(() => vital = v),
                title: const Text('⚔️ Batalha vital', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Criar')),
          ],
        ),
      ),
    );
    if (ok == true && titulo.text.trim().isNotEmpty && context.mounted) {
      await _run(
        context,
        ref,
        () => ref.read(cerebroRepositoryProvider).criarTarefaCurso(c.id, titulo.text.trim(), vital: vital),
      );
    }
    titulo.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(cursoProvider(id));
    final repo = ref.read(cerebroRepositoryProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('Curso', style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_rounded, color: Colors.white),
            onPressed: () async {
              await context.push('/cerebro/cursos/$id/editar');
              invalidarCursos(ref);
            },
          ),
          IconButton(
            tooltip: 'Excluir',
            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: kCerSurfaceAlt,
                  title: const Text('Excluir curso?', style: TextStyle(color: Colors.white)),
                  content: const Text(
                    'As tarefas criadas no Triforce continuam existindo.',
                    style: TextStyle(color: kCerTextSec),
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
              await repo.excluirCurso(id);
              invalidarCursos(ref);
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(cursoProvider(id))),
        data: (d) {
          final c = d.curso;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              Text(
                c.titulo,
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
              ),
              if (c.comunidadeNome != null)
                Text('👥 ${c.comunidadeNome}', style: const TextStyle(color: kCerPrimary, fontSize: 13, fontWeight: FontWeight.w700)),
              if (c.criador != null || c.plataforma != null)
                Text(
                  [if (c.criador != null) 'por ${c.criador}', if (c.plataforma != null) c.plataforma!].join(' · '),
                  style: const TextStyle(color: kCerTextSec, fontSize: 13.5),
                ),
              const SizedBox(height: 14),
              CerCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${c.status.emoji} ${c.status.label}',
                          style: TextStyle(color: corStatusCurso(c.status), fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        Text(
                          '${c.progressoPct}%',
                          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ProgressoCurso(c: c, altura: 10),
                    const SizedBox(height: 4),
                    Text(c.statusProgresso, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        IconButton.outlined(
                          tooltip: '−1 aula',
                          icon: const Icon(Icons.remove_rounded, color: Colors.white),
                          onPressed: c.aulasAssistidas > 0
                              ? () => _run(context, ref, () => repo.registrarAula(c.id, delta: -1))
                              : null,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: kCerPrimary),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('+1 aula assistida'),
                            onPressed: c.feito
                                ? null
                                : () => _run(context, ref, () => repo.registrarAula(c.id, delta: 1)),
                          ),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: _verde,
                      value: c.feito,
                      onChanged: (v) => _run(
                        context,
                        ref,
                        () => repo.salvarCurso({'id': c.id, 'feito': v, if (!v) 'status': 'fazendo'}),
                      ),
                      title: const Text(
                        '✅ Feito',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  if (c.valor != null) Text('💰 ${_brl(c.valor!)}', style: const TextStyle(color: Colors.white)),
                  if (c.dataInicio != null)
                    Text('▶️ Início ${dataLonga(c.dataInicio!)}', style: const TextStyle(color: kCerTextSec)),
                  if (c.dataConclusao != null)
                    Text('🏁 Concluído ${dataLonga(c.dataConclusao!)}', style: const TextStyle(color: kCerTextSec)),
                  if (c.ultimaEdicao != null)
                    Text('✏️ Última edição ${dataHora(c.ultimaEdicao!)}', style: const TextStyle(color: kCerTextSec)),
                ],
              ),
              if (c.emailConta != null || (c.emailEndereco != null && c.emailEndereco!.isNotEmpty)) ...[
                const SizedBox(height: 12),
                CerCard(
                  child: Row(
                    children: [
                      const Icon(Icons.alternate_email_rounded, color: _azul, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.emailHerdado
                                  ? 'E-mail de Acesso · da comunidade'
                                  : (c.emailConta?.nomeRotulo?.isNotEmpty == true
                                        ? 'E-mail de Acesso · ${c.emailConta!.nomeRotulo}'
                                        : 'E-mail de Acesso'),
                              style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
                            ),
                            SelectableText(
                              c.emailConta?.endereco ?? c.emailEndereco!,
                              style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copiar e-mail',
                        icon: const Icon(Icons.copy_rounded, size: 18, color: _azul),
                        onPressed: () async {
                          final addr = c.emailConta?.endereco ?? c.emailEndereco!;
                          await Clipboard.setData(ClipboardData(text: addr));
                          if (context.mounted) showCerSnack(context, 'E-mail copiado: $addr');
                        },
                      ),
                      if (c.emailConta?.senha != null && c.emailConta!.senha!.isNotEmpty)
                        IconButton(
                          tooltip: 'Copiar senha',
                          icon: const Icon(Icons.key_rounded, size: 18, color: _ouro),
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: c.emailConta!.senha!));
                            if (context.mounted) showCerSnack(context, 'Senha copiada!');
                          },
                        ),
                    ],
                  ),
                ),
              ],
              if (c.link != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('Abrir o curso'),
                    onPressed: () => launchUrl(Uri.parse(c.link!), mode: LaunchMode.externalApplication),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              if (c.feito || c.status == StatusCurso.fazendo)
                ColoqueEmPratica(
                  topicos: c.topicos,
                  habilidades: [for (final h in c.habilidades) (id: h.id, nome: h.nome)],
                ),
              MetaAnualSelector(tipo: 'curso', id: c.id),
              const SizedBox(height: 18),
              const SecaoTitulo('Habilidades valiosas (conexão)', icon: Icons.psychology_rounded),
              if (c.habilidades.isEmpty)
                const Text(
                  'Que habilidade este curso desenvolve? Conecte em Editar.',
                  style: TextStyle(color: kCerTextSec, fontSize: 13),
                ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final h in c.habilidades)
                    ActionChip(
                      avatar: Text(h.tipo == 'soft' ? '💛' : (h.tipo == 'hard' ? '🛠️' : '🧠')),
                      label: Text(h.nome),
                      onPressed: () => context.push('/alinhamento/habilidades/${h.id}'),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              SecaoTitulo(
                'Tarefas (relação)',
                icon: Icons.task_alt_rounded,
                trailing: TextButton(onPressed: () => _novaTarefa(context, ref, c), child: const Text('+ Nova')),
              ),
              if (c.tarefas.isEmpty)
                const Text(
                  'Transforme o curso em ação: crie tarefas (ex.: aplicar o módulo no seu projeto).',
                  style: TextStyle(color: kCerTextSec, fontSize: 13),
                ),
              for (final t in c.tarefas)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    t.feita ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    color: t.feita ? _verde : kCerTextSec,
                  ),
                  title: Text(
                    '${t.vital ? '⚔️ ' : ''}${t.titulo}',
                    style: TextStyle(
                      color: t.feita ? kCerTextSec : Colors.white,
                      decoration: t.feita ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Desconectar',
                    icon: const Icon(Icons.link_off_rounded, size: 18, color: kCerTextSec),
                    onPressed: () => _run(
                      context,
                      ref,
                      () => repo.salvarCurso({
                        'id': c.id,
                        'tarefas': [
                          for (final x in c.tarefas)
                            if (x.id != t.id) x.id,
                        ],
                      }),
                    ),
                  ),
                  onTap: () => context.push('/alinhamento/tarefas/${t.id}'),
                ),
              if (c.topicos.isNotEmpty) ...[
                const SizedBox(height: 18),
                const SecaoTitulo('Tópicos', icon: Icons.tag_rounded),
                TagWrap(tags: c.topicos),
              ],
              if ((c.notas ?? '').isNotEmpty) ...[
                const SizedBox(height: 18),
                const SecaoTitulo('Notas', icon: Icons.notes_rounded),
                Text(c.notas!, style: const TextStyle(color: Colors.white, height: 1.5)),
              ],
            ],
          );
        },
      ),
    );
  }
}

// ── Formulário ───────────────────────────────────────────────────────────────

class CursoFormScreen extends ConsumerWidget {
  final String id; // 'novo' cria um curso.
  final String? comunidadeId;
  const CursoFormScreen({super.key, required this.id, this.comunidadeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(cursosProvider);
    final detalhe = id == 'novo' ? null : ref.watch(cursoProvider(id));
    if (lista.isLoading || (detalhe?.isLoading ?? false)) {
      return const Scaffold(
        backgroundColor: kCerBg,
        body: Center(child: CircularProgressIndicator(color: kCerPrimary)),
      );
    }
    final d = lista.valueOrNull;
    return _CursoForm(
      curso: detalhe?.valueOrNull?.curso,
      comunidadeInicial: comunidadeId,
      opcoes: detalhe?.valueOrNull?.opcoes ?? d?.opcoes ?? const OpcoesCurso([], []),
      criadores: d?.criadores ?? const [],
      topicosSugeridos: d?.topicos ?? const [],
    );
  }
}

class _CursoForm extends ConsumerStatefulWidget {
  final Curso? curso;
  final OpcoesCurso opcoes;
  final List<String> criadores;
  final List<String> topicosSugeridos;
  final String? comunidadeInicial;
  const _CursoForm({
    required this.curso,
    this.comunidadeInicial,
    required this.opcoes,
    required this.criadores,
    required this.topicosSugeridos,
  });

  @override
  ConsumerState<_CursoForm> createState() => _CursoFormState();
}

class _CursoFormState extends ConsumerState<_CursoForm> {
  Curso? get c => widget.curso;
  late final _titulo = TextEditingController(text: c?.titulo);
  late final _criador = TextEditingController(text: c?.criador);
  late final _plataforma = TextEditingController(text: c?.plataforma);
  late final _link = TextEditingController(text: c?.link);
  late final _assistidas = TextEditingController(text: '${c?.aulasAssistidas ?? 0}');
  late final _total = TextEditingController(text: c?.totalAulas?.toString() ?? '');
  late final _valor = TextEditingController(
    text: c?.valor == null ? '' : c!.valor!.toStringAsFixed(2).replaceAll('.', ','),
  );
  late final _notas = TextEditingController(text: c?.notas);
  final _topicoNovo = TextEditingController();
  late StatusCurso _status = c?.status ?? StatusCurso.queroFazer;
  late bool _feito = c?.feito ?? false;
  late String? _emailId = c?.emailId;
  late String? _comunidadeId = c?.comunidadeId ?? widget.comunidadeInicial;
  late String? _emailEndereco = c?.emailEndereco ?? c?.emailConta?.endereco;
  late final Set<String> _habilidades = {for (final h in c?.habilidades ?? const <HabilidadeRef>[]) h.id};
  late final Set<String> _tarefas = {for (final t in c?.tarefas ?? const <TarefaRef>[]) t.id};
  late final List<String> _topicos = [...?c?.topicos];
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    for (final x in [_assistidas, _total]) {
      x.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final x in [_titulo, _criador, _plataforma, _link, _assistidas, _total, _valor, _notas, _topicoNovo]) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_titulo.text.trim().isEmpty) {
      showCerSnack(context, 'Dê um nome ao curso.', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).salvarCurso({
        'id': ?c?.id,
        'titulo': _titulo.text.trim(),
        'criador': _criador.text.trim(),
        'plataforma': _plataforma.text.trim(),
        'link': _link.text.trim(),
        'status': _status.api,
        'feito': _feito,
        'aulasAssistidas': int.tryParse(_assistidas.text.trim()) ?? 0,
        'totalAulas': int.tryParse(_total.text.trim()),
        'valor': _valor.text.trim().replaceAll('.', '').replaceAll(',', '.'),
        'emailId': _emailId,
        'comunidadeId': _comunidadeId,
        'emailEndereco': _emailEndereco,
        'habilidades': _habilidades.toList(),
        'tarefas': _tarefas.toList(),
        'topicos': _topicos,
        'notas': _notas.text.trim(),
      });
      invalidarCursos(ref);
      if (!mounted) return;
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  void _addTopico(String t) {
    final v = t.trim();
    if (v.isEmpty || _topicos.any((x) => x.toLowerCase() == v.toLowerCase())) return;
    setState(() => _topicos.add(v));
    _topicoNovo.clear();
  }

  Widget _secao(String t) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      t.toUpperCase(),
      style: const TextStyle(color: kCerPrimary, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final assistidas = int.tryParse(_assistidas.text.trim()) ?? 0;
    final total = int.tryParse(_total.text.trim());
    final pct = _feito ? 100 : (total != null && total > 0 ? (assistidas * 100 / total).round().clamp(0, 100) : 0);
    final tarefasOpcoes = {
      for (final t in c?.tarefas ?? const <TarefaRef>[]) t.id: '${t.vital ? '⚔️ ' : ''}${t.titulo}',
      for (final t in widget.opcoes.tarefas) t.id: '${t.vital ? '⚔️ ' : ''}${t.titulo}',
    };
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(c == null ? 'Novo curso' : 'Editar curso', style: const TextStyle(color: Colors.white)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          TextField(
            controller: _titulo,
            style: _txt,
            decoration: _dec('Curso', hint: 'Ex: Copywriting que vende'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(controller: _criador, style: _txt, decoration: _dec('Criador')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _plataforma,
                  style: _txt,
                  decoration: _dec('Plataforma', hint: 'Hotmart, Udemy…'),
                ),
              ),
            ],
          ),
          if (widget.criadores.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 6,
                children: [
                  for (final cr in widget.criadores.take(8))
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(cr, style: const TextStyle(fontSize: 12)),
                      onPressed: () => setState(() => _criador.text = cr),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          TextField(
            controller: _link,
            keyboardType: TextInputType.url,
            style: _txt,
            decoration: _dec('Link (opcional)', hint: 'https://…'),
          ),
          _secao('Comunidade'),
          DropdownButtonFormField<String?>(
            initialValue: widget.opcoes.comunidades.any((x) => x.id == _comunidadeId) ? _comunidadeId : null,
            dropdownColor: kCerSurface,
            style: _txt,
            decoration: _dec('Comunidade (opcional)'),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Curso avulso (sem comunidade)')),
              for (final x in widget.opcoes.comunidades) DropdownMenuItem<String?>(value: x.id, child: Text(x.nome, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _comunidadeId = v),
          ),
          _secao('E-mail vinculado (conta da plataforma)'),
          if (_emailId == null && widget.opcoes.comunidades.any((x) => x.id == _comunidadeId && x.emailId != null))
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Sem e-mail próprio: usa o e-mail da comunidade.', style: TextStyle(color: kCerTextSec, fontSize: 12.5)),
            ),
          if (widget.opcoes.emails.isEmpty)
            const Text(
              'Nenhum e-mail cadastrado ainda em Segundo Cérebro → E-mails.',
              style: TextStyle(color: kCerTextSec, fontSize: 12.5),
            )
          else
            DropdownButtonFormField<String?>(
              initialValue: widget.opcoes.emails.any((e) => e.id == _emailId) ? _emailId : null,
              dropdownColor: kCerSurface,
              style: _txt,
              decoration: _dec('E-mail de acesso'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Nenhum e-mail vinculado')),
                for (final e in widget.opcoes.emails)
                  DropdownMenuItem<String?>(
                    value: e.id,
                    child: Text(
                      e.nomeRotulo?.isNotEmpty == true ? '${e.endereco} (${e.nomeRotulo})' : e.endereco,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) {
                setState(() {
                  _emailId = v;
                  _emailEndereco = v == null
                      ? null
                      : widget.opcoes.emails.where((e) => e.id == v).map((e) => e.endereco).firstOrNull;
                });
              },
            ),
          _secao('Status'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in StatusCurso.values)
                ChoiceChip(
                  selected: _status == s,
                  onSelected: (_) => setState(() {
                    _status = s;
                    _feito = s == StatusCurso.concluido;
                  }),
                  label: Text('${s.emoji} ${s.label}'),
                  showCheckmark: false,
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: _verde,
            value: _feito,
            onChanged: (v) => setState(() {
              _feito = v;
              _status = v ? StatusCurso.concluido : (assistidas > 0 ? StatusCurso.fazendo : StatusCurso.queroFazer);
            }),
            title: const Text(
              '✅ Feito',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
          _secao('Progresso'),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _assistidas,
                  keyboardType: TextInputType.number,
                  style: _txt,
                  decoration: _dec('Aulas assistidas'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _total,
                  keyboardType: TextInputType.number,
                  style: _txt,
                  decoration: _dec('Total de aulas'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ProgressoBar(progresso: pct, height: 8),
          const SizedBox(height: 4),
          Text('Progresso: $pct%', style: const TextStyle(color: kCerTextSec, fontSize: 12.5)),
          _secao('Valor'),
          TextField(
            controller: _valor,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: _txt,
            decoration: _dec('Valor pago (R\$)'),
          ),
          _secao('Habilidades valiosas (conexão)'),
          if (widget.opcoes.habilidades.isEmpty)
            const Text(
              'Nenhuma habilidade cadastrada no Triforce ainda.',
              style: TextStyle(color: kCerTextSec, fontSize: 13),
            ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in widget.opcoes.habilidades)
                FilterChip(
                  selected: _habilidades.contains(h.id),
                  onSelected: (s) => setState(() => s ? _habilidades.add(h.id) : _habilidades.remove(h.id)),
                  label: Text('${h.tipo == 'soft' ? '💛' : (h.tipo == 'hard' ? '🛠️' : '🧠')} ${h.nome}'),
                ),
            ],
          ),
          _secao('Tópicos'),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _topicoNovo,
                  style: _txt,
                  decoration: _dec('Novo tópico', hint: 'Ex: gatilhos mentais'),
                  onSubmitted: _addTopico,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_rounded, color: kCerPrimary),
                onPressed: () => _addTopico(_topicoNovo.text),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in _topicos) InputChip(label: Text(t), onDeleted: () => setState(() => _topicos.remove(t))),
              for (final t in widget.topicosSugeridos.where((t) => !_topicos.contains(t)).take(10))
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 14),
                  label: Text(t, style: const TextStyle(fontSize: 12)),
                  onPressed: () => _addTopico(t),
                ),
            ],
          ),
          _secao('Tarefas (relação)'),
          if (tarefasOpcoes.isEmpty)
            const Text(
              'Nenhuma tarefa aberta no Triforce. Depois de salvar, crie tarefas direto no curso.',
              style: TextStyle(color: kCerTextSec, fontSize: 13),
            ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in tarefasOpcoes.entries)
                FilterChip(
                  selected: _tarefas.contains(e.key),
                  onSelected: (s) => setState(() => s ? _tarefas.add(e.key) : _tarefas.remove(e.key)),
                  label: Text(e.value, overflow: TextOverflow.ellipsis),
                ),
            ],
          ),
          _secao('Notas'),
          TextField(controller: _notas, minLines: 3, maxLines: 10, style: _txt, decoration: _dec('Anotações do curso')),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary, minimumSize: const Size.fromHeight(50)),
            onPressed: _salvando ? null : _salvar,
            child: Text(_salvando ? 'Salvando…' : 'Salvar curso'),
          ),
        ],
      ),
    );
  }
}
