import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../cerebro/data/cerebro_repository.dart' show bibliotecaProvider, cerebroRepositoryProvider;
import '../../cerebro/presentation/cerebro_theme.dart' show ContaLivroBadge, LivroCapaWidget;
import '../data/agua_lembretes.dart';
import '../data/alinhamento_repository.dart' hide bibliotecaProvider;
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'rotina_widgets.dart';
import 'habitos_fluidos_widgets.dart';
import 'carga_rotina_widget.dart';
import 'coerencia_widgets.dart';

/// Hábitos e Rotina: agenda por bloco de tempo, tempo ideal x prática e qualidade.
class HabitosScreen extends ConsumerStatefulWidget {
  const HabitosScreen({super.key});

  @override
  ConsumerState<HabitosScreen> createState() => _HabitosScreenState();
}

class _HabitosScreenState extends ConsumerState<HabitosScreen> {
  bool _mostrarInativos = false;

  void _abrirModalWidgetIphone(BuildContext context, HabitosDados d) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _DialogWidgetIphone(dados: d),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dados = ref.watch(habitosProvider);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.acao),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Hábitos e Rotina', style: alnText(20, weight: FontWeight.w800, spacing: -0.4)),
        actions: [
          if (dados.valueOrNull != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFC4B5FD),
                  backgroundColor: kAlnPrimary.withValues(alpha: 0.14),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: kAlnPrimary.withValues(alpha: 0.4)),
                  ),
                ),
                onPressed: () => _abrirModalWidgetIphone(context, dados.valueOrNull!),
                icon: const Icon(Icons.phone_iphone_rounded, size: 16),
                label: Text('Widget iPhone', style: alnText(11.5, color: Colors.white, weight: FontWeight.w700)),
              ),
            ),
        ],
      ),
      body: dados.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  e.toString(),
                  textAlign: TextAlign.center,
                  style: alnText(13, color: kAlnTextSec),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                  onPressed: () => ref.invalidate(habitosProvider),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
        ),
        data: (d) {
          final ativos = d.habitos.where((h) => h.ativo).toList();
          final inativos = d.habitos.where((h) => !h.ativo).toList();
          // Agrupa por bloco de tempo, ordenando pelo horário.
          final blocos = <BlocoTempo?, List<Tarefa>>{};
          for (final h in ativos) {
            blocos.putIfAbsent(h.bloco, () => []).add(h);
          }
          for (final l in blocos.values) {
            l.sort((a, b) => (a.horario ?? '99').compareTo(b.horario ?? '99'));
          }
          final ordem = [...BlocoTempo.values, null];

          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => ref.invalidate(habitosProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1280),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Resumo(r: d.resumo),
                        const SizedBox(height: 12),
                        CargaRotinaPainel(carga: d.carga),
                        const SizedBox(height: 24),
                        if (d.habitos.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            child: Text(
                              'Nenhum hábito ainda. Comece pequeno: qual é a menor ação diária que sustenta '
                              'quem você quer ser?',
                              textAlign: TextAlign.center,
                              style: alnText(14, color: kAlnTextSec),
                            ),
                          ),
                        for (final b in ordem)
                          if (blocos[b]?.isNotEmpty ?? false) ...[
                            Row(
                              children: [
                                Text(
                                  b == null ? '📋 Sem bloco definido' : '${b.emoji} ${b.label}',
                                  style: alnText(16.5, weight: FontWeight.w800),
                                ),
                                const SizedBox(width: 8),
                                AlnPill(
                                  label: '${blocos[b]!.length}',
                                  color: kAlnPrimary,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _HabitosGrid(habitos: blocos[b]!, livros: d.livros),
                            const SizedBox(height: 22),
                          ],
                        if (inativos.isNotEmpty) ...[
                          TextButton.icon(
                            onPressed: () => setState(() => _mostrarInativos = !_mostrarInativos),
                            icon: Icon(
                              _mostrarInativos ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                              color: kAlnTextSec,
                            ),
                            label: Text('Desativados (${inativos.length})', style: alnText(13.5, color: kAlnTextSec)),
                          ),
                          if (_mostrarInativos) ...[
                            const SizedBox(height: 8),
                            _HabitosGrid(habitos: inativos, livros: d.livros),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HabitosGrid extends StatelessWidget {
  final List<Tarefa> habitos;
  final List<dynamic> livros;

  const _HabitosGrid({required this.habitos, required this.livros});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 1080 ? 3 : (w >= 680 ? 2 : 1);
        const gap = 14.0;
        final cardW = cols == 1 ? w : (w - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final h in habitos)
              SizedBox(
                width: cardW,
                child: _HabitoCard(h: h, livros: livros.cast()),
              ),
          ],
        );
      },
    );
  }
}

class _Resumo extends StatelessWidget {
  final HabitosResumo r;
  const _Resumo({required this.r});

  @override
  Widget build(BuildContext context) {
    final itens = [
      ('Tempo total em hábitos', duracaoMin(r.tempoTotalMin), kAlnPrimary),
      ('Tempo médio por hábito', r.tempoMedioMin == null ? '—' : duracaoMin(r.tempoMedioMin!), kAlnGold),
      (
        'Tempo de qualidade (7 dias)',
        r.qualidadePct == null ? '—' : '${r.qualidadePct}%',
        r.qualidadePct == null ? kAlnTextSec : coerenciaColor(r.qualidadePct!),
      ),
      ('Hoje', '${r.feitosHoje}/${r.programadosHoje} · ideal ${duracaoMin(r.idealHojeMin)}', const Color(0xFF10B981)),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 760 ? 4 : 2;
        const gap = 10.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (label, valor, cor) in itens)
              Container(
                width: w,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kAlnBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      valor,
                      style: alnText(19, weight: FontWeight.w900, color: cor),
                    ),
                    const SizedBox(height: 2),
                    Text(label, style: alnText(11.5, color: kAlnTextSec)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _HabitoCard extends ConsumerWidget {
  final Tarefa h;
  final List<LivroHabitoInfo> livros;
  const _HabitoCard({required this.h, this.livros = const []});

  bool get _ehHabitoLeitura =>
      h.livroInfo != null ||
      h.livroId != null ||
      h.unidadeHabito == 'páginas' ||
      RegExp(r'\b(ler|leitura|livro|páginas|paginas)\b', caseSensitive: false).hasMatch(h.titulo);

  bool get _ehHabitoAgua =>
      h.unidadeHabito == 'L' ||
      h.unidadeHabito == 'ml' ||
      RegExp(r'\b([aá]gua|hidrat)\b', caseSensitive: false).hasMatch(h.titulo);

  String get _prefGarrafa => 'agua_garrafa_ml_${h.id}';

  Future<int> _garrafaMl() async {
    final p = await SharedPreferences.getInstance();
    return p.getInt(_prefGarrafa) ?? 750;
  }

  /// Soma uma garrafa cheia (tamanho configurável; toque longo para trocar).
  Future<void> _addGarrafa(BuildContext context, WidgetRef ref) async {
    final ml = await _garrafaMl();
    if (!context.mounted) return;
    final repo = ref.read(alinhamentoRepositoryProvider);
    await _run(context, ref, () async {
      final rec = await repo.marcarHoje(h.id, true, addMl: ml);
      if (context.mounted) alnRecompensa(context, rec);
    });
  }

  Future<void> _configurarGarrafa(BuildContext context) async {
    final atual = await _garrafaMl();
    if (!context.mounted) return;
    final ctrl = TextEditingController(text: '$atual');
    final novo = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Tamanho da sua garrafa', style: alnText(15, weight: FontWeight.w800)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: alnText(16),
          decoration: alnInputDecoration(label: 'Garrafa em ml', hint: 'Ex: 750'),
          onSubmitted: (v) => Navigator.pop(ctx, int.tryParse(v.trim())),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (novo == null || novo < 100 || novo > 5000) return;
    final p = await SharedPreferences.getInstance();
    await p.setInt(_prefGarrafa, novo);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Garrafa de $novo ml salva.')));
    }
  }

  Future<void> _configurarLembretes(BuildContext context, int mlAlvo) async {
    final lem = AguaLembretes.instance;
    if (!lem.suportado) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lembretes funcionam no app Android e iPhone.')),
      );
      return;
    }
    final atual = await lem.carregar(h.id);
    if (!context.mounted) return;
    var ativo = atual?.ativo ?? false;
    final horas = {...(atual?.horas ?? AguaLembreteConfig.horasPadrao)};
    final salvar = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text('🔔 Lembretes de água', style: alnText(15, weight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Ativar lembretes', style: alnText(13, weight: FontWeight.w700)),
                  subtitle: Text(
                    'A notificação traz botões +300 ml e +500 ml para registrar sem abrir o app.',
                    style: alnText(11, color: Colors.white70),
                  ),
                  value: ativo,
                  onChanged: (v) => setSt(() => ativo = v),
                ),
                const SizedBox(height: 8),
                Text('Horários', style: alnText(12, weight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final hr in const [8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21])
                      FilterChip(
                        label: Text('${hr}h'),
                        selected: horas.contains(hr),
                        onSelected: (v) => setSt(() => v ? horas.add(hr) : horas.remove(hr)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (salvar != true || !context.mounted) return;
    if (ativo && !await lem.pedirPermissao()) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Permissão de notificações negada. Ative nas configurações do aparelho.')),
        );
      }
      return;
    }
    final ordenadas = horas.toList()..sort();
    await lem.salvar(h.id, AguaLembreteConfig(ativo: ativo && ordenadas.isNotEmpty, horas: ordenadas, alvoMl: mlAlvo));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ativo ? 'Lembretes ativados às ${ordenadas.map((e) => '${e}h').join(', ')}.' : 'Lembretes desativados.')),
      );
    }
  }

  /// Fechamento retroativo: leva o total do dia até [alvoMl] (só soma, nunca reduz).
  Future<void> _fecharDiaAgua(BuildContext context, WidgetRef ref, int alvoMl, int mlHoje) async {
    final falta = alvoMl - mlHoje;
    if (falta <= 0) return;
    final repo = ref.read(alinhamentoRepositoryProvider);
    await _run(context, ref, () async {
      final rec = await repo.marcarHoje(h.id, true, addMl: falta);
      if (context.mounted) alnRecompensa(context, rec);
    });
  }

  /// Meta parcial esperada agora, distribuída entre 7h e 21h.
  int _esperadoAgoraMl(int mlAlvo) {
    final agora = DateTime.now();
    final horas = agora.hour + agora.minute / 60.0;
    final frac = ((horas - 7) / 14).clamp(0.0, 1.0);
    return (mlAlvo * frac).round();
  }

  Future<void> _digitarMlAgua(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ml = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Row(
          children: [
            const Icon(Icons.water_drop_rounded, color: Color(0xFF38BDF8), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Quantos ml de água você bebeu?',
                style: alnText(15, weight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: alnText(16),
          decoration: alnInputDecoration(
            label: 'Quantidade em ml',
            hint: 'Ex: 350',
          ),
          onSubmitted: (v) => Navigator.pop(ctx, int.tryParse(v.trim())),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0284C7)),
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: const Text('Adicionar ml'),
          ),
        ],
      ),
    );
    if (ml == null || ml <= 0 || !context.mounted) return;
    final repo = ref.read(alinhamentoRepositoryProvider);
    await _run(context, ref, () async {
      final rec = await repo.marcarHoje(h.id, true, addMl: ml);
      if (context.mounted) alnRecompensa(context, rec);
    });
  }

  Future<void> _selecionarLivroModal(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final escolhido = await showModalBottomSheet<String?>(
      context: context,
      backgroundColor: kAlnSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 10),
                child: Row(
                  children: [
                    const Icon(Icons.menu_book_rounded, color: kAlnPrimary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Conectar Livro ao Hábito "${h.titulo}"',
                            style: alnText(15, weight: FontWeight.w800),
                          ),
                          Text(
                            'Escolha qual livro da sua Biblioteca você está lendo neste hábito:',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        context.go('/cerebro/biblioteca');
                      },
                      icon: const Icon(Icons.open_in_new_rounded, size: 15),
                      label: const Text('Abrir Biblioteca'),
                    ),
                  ],
                ),
              ),
              const Divider(color: kAlnBorder, height: 1),
              if (livros.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      const Icon(Icons.auto_stories_outlined, size: 44, color: kAlnPrimary),
                      const SizedBox(height: 12),
                      Text(
                        'Nenhum livro na Biblioteca ainda.',
                        style: alnText(14, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                        onPressed: () {
                          Navigator.pop(ctx);
                          context.go('/cerebro/biblioteca');
                        },
                        icon: const Icon(Icons.menu_book_rounded, size: 16),
                        label: const Text('Ir para Biblioteca de Livros'),
                      ),
                    ],
                  ),
                )
              else
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    children: [
                      if (h.livroId != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFF87171),
                              side: BorderSide(color: const Color(0xFFF87171).withValues(alpha: 0.4)),
                            ),
                            onPressed: () => Navigator.pop(ctx, '__remover__'),
                            icon: const Icon(Icons.link_off_rounded, size: 16),
                            label: const Text('Desconectar livro atual'),
                          ),
                        ),
                      for (final l in livros)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => Navigator.pop(ctx, l.id),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: h.livroId == l.id
                                    ? kAlnPrimary.withValues(alpha: 0.16)
                                    : kAlnSurfaceAlt,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: h.livroId == l.id ? kAlnPrimary : kAlnBorder,
                                ),
                              ),
                              child: Row(
                                children: [
                                  LivroCapaWidget(
                                    titulo: l.titulo,
                                    autor: l.autor,
                                    capaUrl: l.capaUrl,
                                    camada: l.camadaAprendizado,
                                    width: 48,
                                    height: 70,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          l.titulo,
                                          style: alnText(13.5, weight: FontWeight.w800),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (l.autor != null)
                                          Text(
                                            l.autor!,
                                            style: alnText(11.5, color: kAlnTextSec),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        const SizedBox(height: 5),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            AlnPill(
                                              label: l.status == 'lendo'
                                                  ? '📖 Lendo (${l.progresso}%)'
                                                  : l.status == 'lido'
                                                      ? '✅ Lido'
                                                      : '📌 Quero ler',
                                              color: l.status == 'lendo'
                                                  ? kAlnGold
                                                  : l.status == 'lido'
                                                      ? const Color(0xFF10B981)
                                                      : const Color(0xFF60A5FA),
                                            ),
                                            if (l.conta != null && l.conta!.isNotEmpty)
                                              ContaLivroBadge(conta: l.conta!),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (h.livroId == l.id)
                                    const Icon(Icons.check_circle_rounded, color: kAlnPrimary, size: 22)
                                  else
                                    const Icon(Icons.add_link_rounded, color: kAlnTextSec, size: 20),
                                ],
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
      ),
    );
    if (escolhido == null || !context.mounted) return;
    await _run(
      context,
      ref,
      () => repo.updateRegistro('tarefa', h.id, {
        'livroId': escolhido == '__remover__' ? null : escolhido,
      }),
    );
    ref.invalidate(bibliotecaProvider);
  }

  Future<void> _atualizarPaginasLivro(
    BuildContext context,
    WidgetRef ref,
    LivroHabitoInfo l,
  ) async {
    final paginasCtrl = TextEditingController(text: '${l.paginasLidas}');
    final totalCtrl = TextEditingController(
      text: l.totalPaginas != null ? '${l.totalPaginas}' : '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Row(
          children: [
            const Icon(Icons.auto_stories_rounded, color: kAlnPrimary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Progresso · ${l.titulo}',
                style: alnText(15, weight: FontWeight.w800),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: paginasCtrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              style: alnText(15),
              decoration: alnInputDecoration(
                label: 'Páginas lidas até agora',
                hint: 'Ex: 45',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: totalCtrl,
              keyboardType: TextInputType.number,
              style: alnText(14),
              decoration: alnInputDecoration(
                label: 'Total de páginas do livro (opcional)',
                hint: 'Ex: 240',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar páginas'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final lidas = int.tryParse(paginasCtrl.text.trim()) ?? l.paginasLidas;
    final total = int.tryParse(totalCtrl.text.trim());
    await _run(context, ref, () async {
      final cerRepo = ref.read(cerebroRepositoryProvider);
      if (total != null && total != l.totalPaginas) {
        await cerRepo.updateLivro(l.id, {'totalPaginas': total});
      }
      await cerRepo.updateProgresso(l.id, lidas);
      ref.invalidate(bibliotecaProvider);
    });
  }

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    ref.invalidate(habitosProvider);
    ref.invalidate(hojeProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = h.habito;
    final repo = ref.read(alinhamentoRepositoryProvider);
    final hoje = DateTime.now();
    final hojeD = DateTime(hoje.year, hoje.month, hoje.day);
    String dia(DateTime? d) {
      if (d == null) return '—';
      final diff = d.difference(hojeD).inDays;
      if (diff == 0) return 'hoje';
      if (diff == 1) return 'amanhã';
      if (diff == -1) return 'ontem';
      return dataLonga(d).substring(0, 5);
    }

    final accentColor = h.mauHabito
        ? const Color(0xFFEF4444)
        : h.feitaHoje
        ? const Color(0xFF10B981)
        : kAlnPrimary;

    return Opacity(
      opacity: h.ativo ? 1 : 0.55,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accentColor.withValues(alpha: h.feitaHoje ? 0.14 : 0.08),
              kAlnSurface,
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: h.feitaHoje ? const Color(0x7710B981) : accentColor.withValues(alpha: 0.25),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () async {
              await context.push('/alinhamento/habitos/${h.id}/estatisticas');
              ref.invalidate(habitosProvider);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: accentColor.withValues(alpha: 0.35)),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          h.mauHabito
                              ? '🛡️'
                              : h.vital
                              ? '⚔️'
                              : '⚡',
                          style: const TextStyle(fontSize: 17),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              h.titulo,
                              style: alnText(15.5, weight: FontWeight.w800),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                h.agendaLabel,
                                if (h.horario != null) h.horario!,
                              ].join(' · '),
                              style: alnText(12, color: kAlnTextSec),
                            ),
                            if (h.mauHabito && h.gatilhoRecaida != null && h.gatilhoRecaida!.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                '⚠️ Gatilho: ${h.gatilhoRecaida}',
                                style: alnText(11.5, color: const Color(0xFFFCA5A5)),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (h.sequencia > 0)
                        Padding(
                          padding: const EdgeInsets.only(right: 2, top: 4),
                          child: AlnPill(
                            label: '🔥 ${h.sequencia}d',
                            color: kAlnGold,
                          ),
                        ),
                      IconButton(
                        tooltip: 'Editar hábito',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.edit_outlined, size: 17, color: kAlnTextSec),
                        onPressed: () async {
                          await context.push('/alinhamento/habitos/${h.id}');
                          ref.invalidate(habitosProvider);
                        },
                      ),
                      Switch(
                        value: h.ativo,
                        activeThumbColor: kAlnPrimary,
                        onChanged: (v) => _run(context, ref, () => repo.updateRegistro('tarefa', h.id, {'ativo': v})),
                      ),
                    ],
                  ),
                  if (s != null && s.qualidadePct != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text('Qualidade', style: alnText(11, color: kAlnTextSec)),
                        const Spacer(),
                        Text(
                          '${s.qualidadePct}%',
                          style: alnText(11, weight: FontWeight.w800, color: coerenciaColor(s.qualidadePct!)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (s.qualidadePct! / 100).clamp(0.0, 1.0),
                        minHeight: 4,
                        backgroundColor: kAlnSurfaceAlt,
                        valueColor: AlwaysStoppedAnimation<Color>(coerenciaColor(s.qualidadePct!)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  _DiasFixos(h: h),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      const AlnPill(label: '📊 Estatísticas', color: Color(0xFF22D3EE)),
                      if (h.mauHabito) const AlnPill(label: '🛡️ Anti-Hábito', color: Color(0xFFEF4444)),
                      if (h.pilaresInfo.isNotEmpty)
                        for (final p in h.pilaresInfo)
                          AlnPill(label: '${p.icone ?? '🏛️'} ${p.titulo}', color: kAlnTextSec)
                      else if (h.pilarTitulo != null)
                        AlnPill(label: '${h.pilarIcone ?? '🏛️'} ${h.pilarTitulo}', color: kAlnTextSec),
                      if (h.identidadeTitulo != null)
                        AlnPill(label: '${h.identidadeIcone ?? '🧬'} ${h.identidadeTitulo}', color: kAlnPrimary),
                      if (s != null && s.statusTempo.isNotEmpty) AlnPill(label: s.statusTempo, color: kAlnGold),
                    ],
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    _info(
                      'Ideal',
                      h.valorIdealHabito > 0
                          ? (h.habitoPorTempo
                                ? duracaoMin(h.minutos)
                                : Tarefa.fmtQtdHabito(h.valorIdealHabito, h.unidadeHabito))
                          : '—',
                    ),
                    _info(
                      'Mini',
                      (h.valorMiniHabito ?? 0) > 0
                          ? (h.habitoPorTempo
                                ? duracaoMin(h.versaoMini!)
                                : Tarefa.fmtQtdHabito(h.valorMiniHabito!, h.unidadeHabito))
                          : '—',
                    ),
                    if (s != null) ...[
                      if (h.habitoPorTempo) ...[
                        _info('Prática', duracaoMin(s.praticaMin)),
                        _info('Média', s.mediaMin == null ? '—' : duracaoMin(s.mediaMin!)),
                      ] else ...[
                        _info('Check-ins', '${s.execucoesTotal}×'),
                      ],
                      _info('Última', dia(s.ultimaVez)),
                      _info('Próxima', h.ativo ? dia(s.proxima) : '—'),
                      if (h.frequenciaSemanal != null && h.diasFixos.isEmpty)
                        _info('Semana', '${s.feitosNaSemanaAtual}/${h.frequenciaSemanal}'),
                    ],
                  ],
                ),
                HabitoAnatomia(h: h),
                HabitoFluidoResumo(h: h),
                if (_ehHabitoAgua) ...[
                  const SizedBox(height: 10),
                  _buildPainelAgua(context, ref),
                ],
                if (_ehHabitoLeitura) ...[
                  const SizedBox(height: 10),
                  _buildPainelLivroConectado(context, ref),
                ],
                if (h.ativo && s != null && (s.programadoHoje || h.feitaHoje)) ...[
                  const SizedBox(height: 12),
                  if (h.feitaHoje)
                    Row(
                      children: [
                        AlnPill(
                          label: h.mauHabito
                              ? '🛡️ Dia limpo hoje (resistido)'
                              : h.miniHoje
                              ? '½ Versão mini feita hoje'
                              : '✓ Feito hoje',
                          color: const Color(0xFF10B981),
                        ),
                        TextButton(
                          onPressed: () => _run(context, ref, () => repo.marcarHoje(h.id, false)),
                          child: const Text('Desfazer'),
                        ),
                      ],
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(
                            h.valorIdealHabito > 0
                                ? 'Completo · ${h.habitoPorTempo ? duracaoMin(h.minutos) : Tarefa.fmtQtdHabito(h.valorIdealHabito, h.unidadeHabito)}'
                                : 'Completo',
                          ),
                          onPressed: () => _run(context, ref, () async {
                            final rec = await repo.marcarHoje(h.id, true);
                            if (context.mounted) alnRecompensa(context, rec);
                          }),
                        ),
                        if ((h.valorMiniHabito ?? 0) > 0)
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: kAlnBorder),
                            ),
                            onPressed: () => _run(context, ref, () async {
                              final rec = await repo.marcarHoje(h.id, true, mini: true);
                              if (context.mounted) alnRecompensa(context, rec);
                            }),
                            child: Text(
                              '½ Mini · ${h.habitoPorTempo ? duracaoMin(h.versaoMini!) : Tarefa.fmtQtdHabito(h.valorMiniHabito!, h.unidadeHabito)}',
                            ),
                          ),
                      ],
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildPainelAgua(BuildContext context, WidgetRef ref) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final un = h.unidadeHabito;
    final ideal = h.valorIdealHabito > 0 ? h.valorIdealHabito : 2.0;
    final mlHoje = un == 'L' ? (h.qtdHoje * 1000).round() : h.qtdHoje.round();
    final mlAlvo = un == 'L' ? (ideal * 1000).round() : ideal.round();
    final pct = mlAlvo > 0 ? ((mlHoje / mlAlvo) * 100).clamp(0, 100).round() : 0;
    final faltamMl = (mlAlvo - mlHoje).clamp(0, mlAlvo);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0284C7).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.water_drop_rounded, color: Color(0xFF38BDF8), size: 18),
              const SizedBox(width: 6),
              Text(
                '💧 Hidratação de Hoje: $mlHoje ml / $mlAlvo ml ($pct%)',
                style: alnText(12.5, color: Colors.white, weight: FontWeight.w800),
              ),
              const Spacer(),
              Text(
                faltamMl > 0 ? 'Faltam $faltamMl ml' : '🏆 Meta de ${ideal.toStringAsFixed(0)}L batida!',
                style: alnText(
                  11,
                  color: faltamMl > 0 ? const Color(0xFF7DD3FC) : const Color(0xFF10B981),
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (pct.clamp(0, 100)) / 100,
              minHeight: 7,
              backgroundColor: kAlnBorder,
              valueColor: AlwaysStoppedAnimation(
                pct >= 100 ? const Color(0xFF10B981) : const Color(0xFF38BDF8),
              ),
            ),
          ),
          Builder(builder: (_) {
            final esperado = _esperadoAgoraMl(mlAlvo);
            final atrasoMl = esperado - mlHoje;
            final linhas = <String>[
              if (pct < 100 && esperado > 0)
                atrasoMl > 150
                    ? '⏰ Até agora o ideal seria ~$esperado ml: você está $atrasoMl ml atrás.'
                    : '✅ No ritmo (ideal agora: ~$esperado ml).',
              if (h.gatilho != null && h.gatilho!.trim().isNotEmpty) '🔗 Gatilho: ${h.gatilho}',
            ];
            if (linhas.isEmpty) return const SizedBox(height: 10);
            return Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 2),
              child: Text(
                linhas.join('\n'),
                style: alnText(11, color: const Color(0xFF7DD3FC), weight: FontWeight.w600),
              ),
            );
          }),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              GestureDetector(
                onLongPress: () => _configurarGarrafa(context),
                child: ActionChip(
                  backgroundColor: const Color(0xFF0284C7).withValues(alpha: 0.38),
                  side: const BorderSide(color: Color(0xFF38BDF8)),
                  avatar: const Icon(Icons.water_drop_rounded, size: 14, color: Colors.white),
                  label: Text(
                    '+ Garrafa (segure p/ ajustar)',
                    style: alnText(11.5, color: Colors.white, weight: FontWeight.w800),
                  ),
                  onPressed: () => _addGarrafa(context, ref),
                ),
              ),
              for (final (ml, rotulo) in const [
                (200, '🥤 +200 ml'),
                (300, '🥛 +300 ml'),
                (500, '🍼 +500 ml'),
              ])
                ActionChip(
                  backgroundColor: const Color(0xFF0284C7).withValues(alpha: 0.22),
                  side: BorderSide(color: const Color(0xFF38BDF8).withValues(alpha: 0.45)),
                  label: Text(
                    rotulo,
                    style: alnText(11.5, color: Colors.white, weight: FontWeight.w700),
                  ),
                  onPressed: () => _run(context, ref, () async {
                    final rec = await repo.marcarHoje(h.id, true, addMl: ml);
                    if (context.mounted) alnRecompensa(context, rec);
                  }),
                ),
              ActionChip(
                backgroundColor: Colors.white.withValues(alpha: 0.06),
                side: const BorderSide(color: kAlnBorder),
                avatar: const Icon(Icons.edit_rounded, size: 13, color: Color(0xFF38BDF8)),
                label: Text(
                  'Digitar ml...',
                  style: alnText(11.5, color: const Color(0xFF7DD3FC), weight: FontWeight.w700),
                ),
                onPressed: () => _digitarMlAgua(context, ref),
              ),
              ActionChip(
                backgroundColor: Colors.white.withValues(alpha: 0.06),
                side: const BorderSide(color: kAlnBorder),
                avatar: const Icon(Icons.notifications_active_rounded, size: 13, color: Color(0xFF38BDF8)),
                label: Text(
                  'Lembretes',
                  style: alnText(11.5, color: const Color(0xFF7DD3FC), weight: FontWeight.w700),
                ),
                onPressed: () => _configurarLembretes(context, mlAlvo),
              ),
              if (pct < 100)
                PopupMenuButton<double>(
                  tooltip: 'Fechar o dia',
                  color: kAlnSurfaceAlt,
                  onSelected: (f) => _fecharDiaAgua(context, ref, (mlAlvo * f).round(), mlHoje),
                  itemBuilder: (_) => [
                    for (final (f, r) in const [
                      (0.5, 'Pouco (~50% da meta)'),
                      (0.75, 'Médio (~75% da meta)'),
                      (1.0, 'Bati a meta'),
                    ])
                      if ((mlAlvo * f).round() > mlHoje) PopupMenuItem(value: f, child: Text(r)),
                  ],
                  child: Chip(
                    backgroundColor: Colors.white.withValues(alpha: 0.06),
                    side: const BorderSide(color: kAlnBorder),
                    avatar: const Icon(Icons.nightlight_round, size: 13, color: Color(0xFF38BDF8)),
                    label: Text(
                      'Fechar o dia',
                      style: alnText(11.5, color: const Color(0xFF7DD3FC), weight: FontWeight.w700),
                    ),
                  ),
                ),
              if (mlHoje > 0)
                ActionChip(
                  backgroundColor: Colors.transparent,
                  side: BorderSide(color: const Color(0xFFF87171).withValues(alpha: 0.4)),
                  label: Text(
                    'Zerar hoje',
                    style: alnText(11, color: const Color(0xFFF87171), weight: FontWeight.w600),
                  ),
                  onPressed: () => _run(context, ref, () => repo.marcarHoje(h.id, false)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPainelLivroConectado(BuildContext context, WidgetRef ref) {
    final l = h.livroInfo;
    if (l == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: kAlnPrimary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kAlnPrimary.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.menu_book_rounded, size: 17, color: Color(0xFFA78BFA)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Qual livro da sua Biblioteca você está lendo neste hábito?',
                style: alnText(12, color: const Color(0xFFC4B5FD), weight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: kAlnPrimary.withValues(alpha: 0.24),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => _selecionarLivroModal(context, ref),
              icon: const Icon(Icons.add_link_rounded, size: 15),
              label: Text('Conectar livro', style: alnText(11.5, weight: FontWeight.w700)),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LivroCapaWidget(
            titulo: l.titulo,
            autor: l.autor,
            capaUrl: l.capaUrl,
            camada: l.camadaAprendizado,
            width: 50,
            height: 74,
            onTap: () => context.push('/cerebro/biblioteca/${l.id}'),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: kAlnPrimary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        l.status == 'lido' ? '✅ LIVRO CONCLUÍDO' : '📖 LENDO AGORA',
                        style: alnText(9, color: const Color(0xFFC4B5FD), weight: FontWeight.w800),
                      ),
                    ),
                    if (l.conta != null && l.conta!.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Flexible(child: ContaLivroBadge(conta: l.conta!)),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: () => context.push('/cerebro/biblioteca/${l.id}'),
                  child: Text(
                    l.titulo,
                    style: alnText(13.5, weight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (l.autor != null && l.autor!.isNotEmpty)
                  Text(
                    l.autor!,
                    style: alnText(11, color: kAlnTextSec),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (l.progresso.clamp(0, 100)) / 100,
                          minHeight: 5,
                          backgroundColor: kAlnBorder,
                          valueColor: AlwaysStoppedAnimation(
                            l.progresso >= 100 ? const Color(0xFF10B981) : kAlnPrimary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l.totalPaginas != null
                          ? '${l.paginasLidas}/${l.totalPaginas} págs (${l.progresso}%)'
                          : '${l.paginasLidas} págs lidas',
                      style: alnText(10.5, color: kAlnTextSec, weight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _atualizarPaginasLivro(context, ref, l),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: kAlnPrimary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: kAlnPrimary.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.edit_note_rounded, size: 13, color: Color(0xFFC4B5FD)),
                            const SizedBox(width: 4),
                            Text('Atualizar páginas', style: alnText(10.5, color: Colors.white, weight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _selecionarLivroModal(context, ref),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: kAlnBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.swap_horiz_rounded, size: 13, color: kAlnTextSec),
                            const SizedBox(width: 4),
                            Text('Trocar livro', style: alnText(10.5, color: kAlnTextSec, weight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _info(String label, String valor) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$label ',
          style: alnText(11.5, color: kAlnTextSec),
        ),
        TextSpan(
          text: valor,
          style: alnText(11.5, weight: FontWeight.w700),
        ),
      ],
    ),
  );
}

/// Os 7 dias da semana, destacando os dias fixos do hábito.
class _DiasFixos extends StatelessWidget {
  final Tarefa h;
  const _DiasFixos({required this.h});

  @override
  Widget build(BuildContext context) {
    final todos = h.diasFixos.isEmpty && (h.frequenciaSemanal == null || h.frequenciaSemanal! >= 7);
    final hoje = (DateTime.now().weekday + 6) % 7;
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(right: 5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (todos || h.diasFixos.contains(i)) ? kAlnPrimary.withValues(alpha: 0.3) : kAlnSurfaceAlt,
              border: Border.all(color: i == hoje ? kAlnGold : Colors.transparent, width: 1.5),
            ),
            child: Text(
              kDiasSemanaLetra[i],
              style: alnText(
                11,
                weight: FontWeight.w800,
                color: (todos || h.diasFixos.contains(i)) ? Colors.white : const Color(0xFF6B7280),
              ),
            ),
          ),
      ],
    );
  }
}

class _DialogWidgetIphone extends StatefulWidget {
  final HabitosDados dados;
  const _DialogWidgetIphone({required this.dados});

  @override
  State<_DialogWidgetIphone> createState() => _DialogWidgetIphoneState();
}

class _DialogWidgetIphoneState extends State<_DialogWidgetIphone> {
  int _aba = 0; // 0 = Widget Geral (com Água em ml); 1 = Widget Exclusivo de Água 2L; 2 = Atalhos iOS

  String _gerarScriptableJs() {
    final email = widget.dados.widgetOwner;
    final key = widget.dados.widgetKey;
    return '''// ==========================================================
// 🔱 TRIFORCE · WIDGET DE HÁBITOS + ÁGUA + NOTIFICAÇÕES (SCRIPTABLE)
// ==========================================================
const API_BASE = "https://api.fgaos.com.br/api";
const OWNER_EMAIL = ${jsonEncode(email)};
const WIDGET_KEY = ${jsonEncode(key)};
const RUN_URL = "scriptable:///run/" + encodeURIComponent(Script.name());
const NOTIF_KEY = "triforce_hab_notif_on";

function notifAtiva() {
  return !Keychain.contains(NOTIF_KEY) || Keychain.get(NOTIF_KEY) === "1";
}

async function carregarDados() {
  const req = new Request(API_BASE + "/query");
  req.method = "POST";
  req.headers = { "Content-Type": "application/json" };
  req.body = JSON.stringify({
    path: "alinhamento:widgetHabitos",
    args: { email: OWNER_EMAIL, key: WIDGET_KEY }
  });
  const res = await req.loadJSON();
  return res.value || res;
}

async function marcarHabito(taskId, modo, ml = null) {
  const req = new Request(API_BASE + "/mutation");
  req.method = "POST";
  req.headers = { "Content-Type": "application/json" };
  req.body = JSON.stringify({
    path: "alinhamento:widgetCheckinHabito",
    args: { email: OWNER_EMAIL, key: WIDGET_KEY, taskId, modo, ...(ml ? { ml } : {}) }
  });
  const res = await req.loadJSON();
  return res.value || res;
}

function horarioPadraoHabito(h, idx) {
  if (h.horario && /^\\d{1,2}:\\d{2}\$/.test(h.horario)) {
    const [hh, mm] = h.horario.split(":").map(Number);
    return { hh, mm };
  }
  if (h.bloco === "manha") return { hh: 8, mm: (idx * 10) % 50 };
  if (h.bloco === "tarde") return { hh: 14, mm: (idx * 10) % 50 };
  if (h.bloco === "noite") return { hh: 20, mm: 30 };
  return { hh: 9, mm: 0 };
}

async function sincronizarNotificacoes(habitos) {
  try {
    const pendentes = await Notification.allPending();
    for (const n of pendentes) {
      if (n.identifier && n.identifier.startsWith("triforce_hab_")) {
        await n.remove();
      }
    }
    if (!notifAtiva()) return;
    for (let i = 0; i < habitos.length; i++) {
      const h = habitos[i];
      if (h.ehAgua) continue; // Água tem os lembretes próprios de 2 em 2h
      const { hh, mm } = horarioPadraoHabito(h, i);
      const n = new Notification();
      n.identifier = "triforce_hab_" + h.id;
      n.title = "🔱 Hora do Hábito: " + h.titulo;
      n.body = (h.livro ? "📖 " + h.livro + " · " : "") +
        (h.metaLabel ? "Meta: " + h.metaLabel : "Toque para fazer check-in no Triforce") +
        (h.sequencia > 0 ? " · 🔥 " + h.sequencia + "d seguidos!" : "");
      n.sound = "default";
      n.openURL = RUN_URL + "?taskId=" + encodeURIComponent(h.id);
      n.setDailyTrigger(hh, mm, true);
      await n.schedule();
    }
  } catch (e) {
    console.log("Erro ao sincronizar notificações: " + e);
  }
}

async function menuNotificacoes(habitos) {
  const ativo = notifAtiva();
  const linhas = habitos
    .filter(h => !h.ehAgua)
    .map((h, i) => {
      const { hh, mm } = horarioPadraoHabito(h, i);
      const str = String(hh).padStart(2, "0") + ":" + String(mm).padStart(2, "0");
      return "• " + str + " → " + h.titulo;
    })
    .join("\\n");
  const m = new Alert();
  m.title = "🔔 Notificações de Hábitos";
  m.message = "Status: " + (ativo ? "✅ ATIVADAS" : "🔕 PAUSADAS") +
    "\\n\\nHorários diários programados no iPhone:\\n" + (linhas || "Nenhum hábito ativo");
  m.addAction("📲 Enviar Notificação de Teste (em 5s)");
  m.addAction(ativo ? "🔕 Pausar Notificações" : "🔔 Ativar Notificações");
  m.addCancelAction("Voltar");
  const op = await m.presentSheet();
  if (op === 0) {
    const t = new Notification();
    t.identifier = "triforce_hab_teste_" + Date.now();
    t.title = "🔱 Triforce · Lembrete de Hábito";
    t.body = "Suas notificações do iPhone estão funcionando! Toque para abrir seus hábitos.";
    t.sound = "default";
    t.openURL = RUN_URL;
    t.setTriggerDate(new Date(Date.now() + 5000));
    await t.schedule();
    const ok = new Alert();
    ok.title = "✅ Teste agendado!";
    ok.message = "Bloqueie a tela ou volte para o início: a notificação vai chegar em 5 segundos.";
    ok.addAction("OK");
    await ok.presentAlert();
  } else if (op === 1) {
    Keychain.set(NOTIF_KEY, ativo ? "0" : "1");
    await sincronizarNotificacoes(habitos);
  }
}

async function menuAgua(h) {
  const sub = new Alert();
  sub.title = "💧 " + h.titulo;
  sub.message = "Hidratação hoje: " + (h.mlHoje || 0) + " ml / " + (h.mlAlvo || 2000) + " ml\\nQuanto você acabou de beber?";
  sub.addAction("🥤 +200 ml (Copo)");
  sub.addAction("🥛 +300 ml (Caneca)");
  sub.addAction("🍼 +500 ml (Garrafa)");
  sub.addAction("✏️ Digitar quantidade em ml...");
  sub.addAction("✅ Completar 2 L (2000 ml)");
  if ((h.mlHoje || 0) > 0 || h.feitaHoje) sub.addDestructiveAction("🔄 Zerar água de hoje");
  sub.addCancelAction("Cancelar");
  const op = await sub.presentSheet();
  if (op === 0) await marcarHabito(h.id, "add_ml", 200);
  else if (op === 1) await marcarHabito(h.id, "add_ml", 300);
  else if (op === 2) await marcarHabito(h.id, "add_ml", 500);
  else if (op === 3) {
    const prompt = new Alert();
    prompt.title = "💧 Quantos ml você bebeu?";
    prompt.addTextField("Ex: 350", "");
    prompt.addAction("Adicionar");
    prompt.addCancelAction("Cancelar");
    const r = await prompt.presentAlert();
    if (r === 0) {
      const val = parseInt(prompt.textFieldValue(0), 10);
      if (val > 0) await marcarHabito(h.id, "add_ml", val);
    }
  } else if (op === 4) {
    await marcarHabito(h.id, "completo");
  } else if (op === 5) {
    await marcarHabito(h.id, "desfazer");
  }
}

async function interagirComHabito(escolhido) {
  if (escolhido.ehAgua) {
    await menuAgua(escolhido);
  } else if (escolhido.feitaHoje) {
    await marcarHabito(escolhido.id, "desfazer");
  } else if (escolhido.miniLabel) {
    const sub = new Alert();
    sub.title = escolhido.titulo;
    sub.addAction("✅ Completo (" + escolhido.metaLabel + ")");
    sub.addAction("½ Versão Mini (" + escolhido.miniLabel + ")");
    sub.addCancelAction("Cancelar");
    const m = await sub.presentAlert();
    if (m === 0) await marcarHabito(escolhido.id, "completo");
    if (m === 1) await marcarHabito(escolhido.id, "mini");
  } else {
    await marcarHabito(escolhido.id, "completo");
  }
}

const dados = await carregarDados();
const habitos = dados.habitos || [];
const resumo = dados.resumo || { feitosHoje: 0, programadosHoje: 0, pctHoje: 0, maiorSequencia: 0 };

// Quando você toca no widget na tela inicial do iPhone (ou aperta Play no Scriptable):
if (!config.runsInWidget) {
  const paramTaskId = (args.queryParameters && args.queryParameters.taskId) || null;
  const direto = paramTaskId ? habitos.find(h => h.id === paramTaskId) : null;
  if (direto) {
    await interagirComHabito(direto);
  } else {
    const alert = new Alert();
    alert.title = "🔱 Hábitos de Hoje (" + resumo.feitosHoje + "/" + resumo.programadosHoje + ")";
    alert.message = habitos.length > 0
      ? "Toque em um hábito para registrar:"
      : "Nenhum hábito encontrado hoje.";
    for (const h of habitos) {
      const status = h.ehAgua
        ? (h.feitaHoje ? "✅💧 " : "💧 ")
        : (h.feitaHoje ? (h.miniHoje ? "½ " : "✅ ") : "⭕ ");
      const meta = h.metaLabel ? " · " + h.metaLabel : "";
      alert.addAction(status + h.titulo + meta);
    }
    alert.addAction("🔔 Configurar / Testar Notificações");
    alert.addCancelAction("Fechar");
    const idx = await alert.presentSheet();
    if (idx >= 0 && idx < habitos.length) {
      await interagirComHabito(habitos[idx]);
    } else if (idx === habitos.length) {
      await menuNotificacoes(habitos);
    }
  }
  await sincronizarNotificacoes(habitos);
  Script.complete();
  return;
}

// Renderização visual do Widget na Tela Inicial do iPhone
const w = new ListWidget();
w.backgroundColor = new Color("#0E0E13");
w.setPadding(12, 14, 12, 14);

const header = w.addStack();
header.layoutHorizontally();
header.centerAlignContent();

const title = header.addText("🔱 TRIFORCE · HÁBITOS");
title.font = Font.boldSystemFont(11);
title.textColor = new Color("#A78BFA");
header.addSpacer();

const badge = header.addText(
  resumo.feitosHoje + "/" + resumo.programadosHoje + " (" + resumo.pctHoje + "%)" +
  (resumo.maiorSequencia > 0 ? " · 🔥" + resumo.maiorSequencia + "d" : "")
);
badge.font = Font.boldSystemFont(11);
badge.textColor = resumo.pctHoje >= 100 ? new Color("#10B981") : new Color("#FBBF24");

w.addSpacer(8);

const maxRows = config.widgetFamily === "large" ? 7 : (config.widgetFamily === "small" ? 3 : 4);
const mostrar = habitos.slice(0, maxRows);

if (mostrar.length === 0) {
  const vazio = w.addText("Nenhum hábito pendente hoje.");
  vazio.font = Font.systemFont(12);
  vazio.textColor = new Color("#9CA3AF");
} else {
  for (const h of mostrar) {
    const row = w.addStack();
    row.layoutHorizontally();
    row.centerAlignContent();
    row.url = RUN_URL + "?taskId=" + encodeURIComponent(h.id);

    const icone = h.ehAgua
      ? (h.feitaHoje && !h.miniHoje ? "✅" : "💧")
      : (h.feitaHoje ? (h.miniHoje ? "½" : "✅") : (h.vital ? "⚔️" : "⭕"));
    const txt = row.addText(icone + " " + h.titulo + (h.livro ? " (" + h.livro + ")" : ""));
    txt.font = h.feitaHoje ? Font.systemFont(12) : Font.boldSystemFont(12);
    txt.textColor = h.feitaHoje ? new Color("#10B981") : (h.ehAgua && (h.mlHoje || 0) > 0 ? new Color("#38BDF8") : Color.white());
    txt.lineLimit = 1;

    row.addSpacer();

    if (h.metaLabel) {
      const meta = row.addText(h.metaLabel + (h.sequencia > 0 ? " 🔥" + h.sequencia : ""));
      meta.font = Font.systemFont(10.5);
      meta.textColor = h.ehAgua && (h.mlHoje || 0) > 0 ? new Color("#38BDF8") : new Color("#9CA3AF");
    }
    w.addSpacer(5);
  }
}

w.addSpacer();
Script.setWidget(w);
Script.complete();
''';
  }

  String _gerarScriptableAguaJs() {
    final email = widget.dados.widgetOwner;
    final key = widget.dados.widgetKey;
    return '''// ==========================================================
// 💧 TRIFORCE · WIDGET DE ÁGUA 2L + NOTIFICAÇÕES (SCRIPTABLE)
// ==========================================================
const API_BASE = "https://api.fgaos.com.br/api";
const OWNER_EMAIL = ${jsonEncode(email)};
const WIDGET_KEY = ${jsonEncode(key)};
const RUN_URL = "scriptable:///run/" + encodeURIComponent(Script.name());
const AGUA_NOTIF_KEY = "triforce_agua_notif_on";
const AGUA_INTERVAL_KEY = "triforce_agua_interval_h";

function notifAguaAtiva() {
  return !Keychain.contains(AGUA_NOTIF_KEY) || Keychain.get(AGUA_NOTIF_KEY) === "1";
}

function intervaloHoras() {
  if (!Keychain.contains(AGUA_INTERVAL_KEY)) return 2;
  return parseInt(Keychain.get(AGUA_INTERVAL_KEY), 10) || 2;
}

async function carregarDados() {
  const req = new Request(API_BASE + "/query");
  req.method = "POST";
  req.headers = { "Content-Type": "application/json" };
  req.body = JSON.stringify({
    path: "alinhamento:widgetHabitos",
    args: { email: OWNER_EMAIL, key: WIDGET_KEY }
  });
  const res = await req.loadJSON();
  return res.value || res;
}

async function acaoAgua(taskId, modo, ml = null) {
  const req = new Request(API_BASE + "/mutation");
  req.method = "POST";
  req.headers = { "Content-Type": "application/json" };
  req.body = JSON.stringify({
    path: "alinhamento:widgetCheckinHabito",
    args: { email: OWNER_EMAIL, key: WIDGET_KEY, taskId, modo, ...(ml ? { ml } : {}) }
  });
  const res = await req.loadJSON();
  return res.value || res;
}

async function sincronizarNotificacoesAgua(mlHoje, mlAlvo) {
  try {
    const pendentes = await Notification.allPending();
    for (const n of pendentes) {
      if (n.identifier && n.identifier.startsWith("triforce_agua_")) {
        await n.remove();
      }
    }
    if (!notifAguaAtiva()) return;
    const step = intervaloHoras();
    const faltam = Math.max(0, mlAlvo - mlHoje);
    for (let h = 9; h <= 21; h += step) {
      const n = new Notification();
      n.identifier = "triforce_agua_" + h;
      n.title = "💧 Hora de beber água! (" + mlHoje + " / " + mlAlvo + " ml)";
      n.body = faltam > 0
        ? "Faltam " + faltam + " ml para bater seus 2L hoje. Toque para somar +200ml, +300ml ou +500ml!"
        : "Lembrete diário de hidratação 2L · Toque para registrar sua água!";
      n.sound = "default";
      n.openURL = RUN_URL;
      n.setDailyTrigger(h, 0, true);
      await n.schedule();
    }
  } catch (e) {
    console.log("Erro ao agendar lembretes de água: " + e);
  }
}

async function menuNotificacoesAgua(mlHoje, mlAlvo) {
  const ativo = notifAguaAtiva();
  const step = intervaloHoras();
  const horarios = [];
  for (let h = 9; h <= 21; h += step) horarios.push(String(h).padStart(2, "0") + ":00");
  const m = new Alert();
  m.title = "🔔 Lembretes de Hidratação (2L)";
  m.message = "Status: " + (ativo ? "✅ ATIVADOS (a cada " + step + "h)" : "🔕 PAUSADOS") +
    "\\nHorários: " + horarios.join(" · ");
  m.addAction("📲 Enviar Notificação de Teste (em 5s)");
  m.addAction("⏱️ Lembrar a cada 1 hora (09h às 21h)");
  m.addAction("⏱️ Lembrar a cada 2 horas (09h às 21h)");
  m.addAction("⏱️ Lembrar a cada 3 horas (09h às 21h)");
  m.addAction(ativo ? "🔕 Pausar Lembretes de Água" : "🔔 Ativar Lembretes de Água");
  m.addCancelAction("Voltar");
  const op = await m.presentSheet();
  if (op === 0) {
    const t = new Notification();
    t.identifier = "triforce_agua_teste_" + Date.now();
    t.title = "💧 Hora de beber água! (" + mlHoje + " / " + mlAlvo + " ml)";
    t.body = "Toque nesta notificação para somar +200ml, +300ml ou +500ml direto no seu hábito!";
    t.sound = "default";
    t.openURL = RUN_URL;
    t.setTriggerDate(new Date(Date.now() + 5000));
    await t.schedule();
    const ok = new Alert();
    ok.title = "✅ Notificação de Teste Agendada!";
    ok.message = "Bloqueie a tela do iPhone ou saia do app: ela vai chegar em 5 segundos!";
    ok.addAction("OK");
    await ok.presentAlert();
  } else if (op === 1) {
    Keychain.set(AGUA_INTERVAL_KEY, "1");
    Keychain.set(AGUA_NOTIF_KEY, "1");
    await sincronizarNotificacoesAgua(mlHoje, mlAlvo);
  } else if (op === 2) {
    Keychain.set(AGUA_INTERVAL_KEY, "2");
    Keychain.set(AGUA_NOTIF_KEY, "1");
    await sincronizarNotificacoesAgua(mlHoje, mlAlvo);
  } else if (op === 3) {
    Keychain.set(AGUA_INTERVAL_KEY, "3");
    Keychain.set(AGUA_NOTIF_KEY, "1");
    await sincronizarNotificacoesAgua(mlHoje, mlAlvo);
  } else if (op === 4) {
    Keychain.set(AGUA_NOTIF_KEY, ativo ? "0" : "1");
    await sincronizarNotificacoesAgua(mlHoje, mlAlvo);
  }
}

const dados = await carregarDados();
const habitos = dados.habitos || [];
const habAgua = habitos.find(h => h.ehAgua) || habitos[0];

if (!habAgua) {
  if (!config.runsInWidget) {
    const err = new Alert();
    err.title = "💧 Hábito de Água";
    err.message = "Crie um hábito de água em Litros (L) no Triforce.";
    err.addAction("OK");
    await err.presentAlert();
    Script.complete();
    return;
  }
  const w = new ListWidget();
  w.backgroundColor = new Color("#0E0E13");
  const t = w.addText("Crie um hábito de água em Litros (L) no Triforce.");
  t.textColor = Color.white();
  Script.setWidget(w);
  Script.complete();
  return;
}

let mlHoje = habAgua.mlHoje || 0;
const mlAlvo = habAgua.mlAlvo || 2000;
let pct = Math.min(100, Math.round((mlHoje / mlAlvo) * 100));
let faltam = Math.max(0, mlAlvo - mlHoje);

// Ao tocar no Widget de Água na tela inicial do iPhone (ou apertar Play no Scriptable):
if (!config.runsInWidget) {
  const alert = new Alert();
  alert.title = "💧 " + habAgua.titulo;
  alert.message = "Hoje: " + mlHoje + " ml / " + mlAlvo + " ml (" + pct + "%)\\n" +
    (faltam > 0 ? "Faltam " + faltam + " ml para bater os 2L!" : "🏆 Meta de 2L batida hoje!");
  alert.addAction("🥤 +200 ml (Copo)");
  alert.addAction("🥛 +300 ml (Caneca)");
  alert.addAction("🍼 +500 ml (Garrafa)");
  alert.addAction("✏️ Digitar quantos ml bebi...");
  alert.addAction("✅ Completar 2 L (2000 ml)");
  alert.addAction("🔔 Configurar / Testar Notificações");
  if (mlHoje > 0) alert.addDestructiveAction("🔄 Zerar água de hoje");
  alert.addCancelAction("Fechar");
  const op = await alert.presentSheet();
  let res = null;
  if (op === 0) res = await acaoAgua(habAgua.id, "add_ml", 200);
  else if (op === 1) res = await acaoAgua(habAgua.id, "add_ml", 300);
  else if (op === 2) res = await acaoAgua(habAgua.id, "add_ml", 500);
  else if (op === 3) {
    const p = new Alert();
    p.title = "💧 Quantos ml de água você bebeu?";
    p.addTextField("Ex: 350", "");
    p.addAction("Somar no Hábito");
    p.addCancelAction("Cancelar");
    if ((await p.presentAlert()) === 0) {
      const v = parseInt(p.textFieldValue(0), 10);
      if (v > 0) res = await acaoAgua(habAgua.id, "add_ml", v);
    }
  } else if (op === 4) res = await acaoAgua(habAgua.id, "completo");
  else if (op === 5) await menuNotificacoesAgua(mlHoje, mlAlvo);
  else if (op === 6) res = await acaoAgua(habAgua.id, "desfazer");

  if (res && typeof res.mlHoje === "number") {
    mlHoje = res.mlHoje;
  }
  await sincronizarNotificacoesAgua(mlHoje, mlAlvo);
  Script.complete();
  return;
}

await sincronizarNotificacoesAgua(mlHoje, mlAlvo);

// Visual do Widget Exclusivo de Água (Pequeno ou Médio)
const w = new ListWidget();
w.backgroundColor = new Color("#0B111E");
w.setPadding(12, 14, 12, 14);

const top = w.addText("💧 HIDRATAÇÃO · TRIFORCE");
top.font = Font.boldSystemFont(10);
top.textColor = new Color("#38BDF8");
w.addSpacer(6);

const big = w.addText(mlHoje + " ml");
big.font = Font.boldSystemFont(24);
big.textColor = pct >= 100 ? new Color("#10B981") : Color.white();

const sub = w.addText("de " + mlAlvo + " ml (" + pct + "%)");
sub.font = Font.systemFont(11.5);
sub.textColor = new Color("#7DD3FC");
w.addSpacer(8);

const blocos = 10;
const cheios = Math.round((pct / 100) * blocos);
const barra = "█".repeat(cheios) + "░".repeat(Math.max(0, blocos - cheios));
const barTxt = w.addText(barra);
barTxt.font = Font.boldMonospacedSystemFont(12);
barTxt.textColor = pct >= 100 ? new Color("#10B981") : new Color("#38BDF8");
w.addSpacer(6);

const rodape = w.addText(
  faltam > 0 ? "Toque p/ +ml · faltam " + faltam + "ml" : "🏆 Hábito de 2L batido hoje!"
);
rodape.font = Font.systemFont(10.5);
rodape.textColor = pct >= 100 ? new Color("#10B981") : new Color("#9CA3AF");

Script.setWidget(w);
Script.complete();
''';
  }

  String _gerarScriptableLivroJs() {
    final email = widget.dados.widgetOwner;
    final key = widget.dados.widgetKey;
    return '''// ==========================================================
// 📖 TRIFORCE · WIDGET EXCLUSIVO DE LIVRO & LEITURA (SCRIPTABLE)
// ==========================================================
const API_BASE = "https://api.fgaos.com.br/api";
const OWNER_EMAIL = ${jsonEncode(email)};
const WIDGET_KEY = ${jsonEncode(key)};
const RUN_URL = "scriptable:///run/" + encodeURIComponent(Script.name());

async function carregarDados() {
  const req = new Request(API_BASE + "/query");
  req.method = "POST";
  req.headers = { "Content-Type": "application/json" };
  req.body = JSON.stringify({
    path: "alinhamento:widgetHabitos",
    args: { email: OWNER_EMAIL, key: WIDGET_KEY }
  });
  const res = await req.loadJSON();
  return res.value || res;
}

async function acaoLeitura(livroId, modo, paginas = null) {
  const req = new Request(API_BASE + "/mutation");
  req.method = "POST";
  req.headers = { "Content-Type": "application/json" };
  req.body = JSON.stringify({
    path: "alinhamento:widgetRegistrarLeitura",
    args: { email: OWNER_EMAIL, key: WIDGET_KEY, livroId, modo, ...(paginas != null ? { paginas } : {}) }
  });
  const res = await req.loadJSON();
  return res.value || res;
}

async function carregarImagem(url) {
  if (!url) return null;
  try {
    const req = new Request(url);
    req.timeoutInterval = 5;
    return await req.loadImage();
  } catch (e) {
    return null;
  }
}

const dados = await carregarDados();
const livro = dados.leituraAtual || (dados.livros && dados.livros[0]) || null;

if (!livro) {
  if (!config.runsInWidget) {
    const err = new Alert();
    err.title = "📖 Leitura Triforce";
    err.message = "Adicione livros na Biblioteca do Triforce para acompanhar no widget.";
    err.addAction("OK");
    await err.presentAlert();
    Script.complete();
    return;
  }
  const w = new ListWidget();
  w.backgroundColor = new Color("#110E1B");
  const t = w.addText("Adicione livros na Biblioteca do Triforce.");
  t.textColor = Color.white();
  Script.setWidget(w);
  Script.complete();
  return;
}

const total = livro.totalPaginas || 0;
let lidas = livro.paginasLidas || 0;
let pct = livro.progresso || (total > 0 ? Math.min(100, Math.round((lidas / total) * 100)) : 0);
let faltam = livro.faltamPaginas != null ? livro.faltamPaginas : (total > 0 ? Math.max(0, total - lidas) : null);

// Ao tocar no Widget na tela inicial do iPhone (ou apertar Play no Scriptable):
if (!config.runsInWidget) {
  const alert = new Alert();
  alert.title = "📖 " + livro.titulo;
  alert.message = (livro.autor ? "Autor: " + livro.autor + "\\n" : "") +
    "Progresso: pág " + lidas + (total > 0 ? " de " + total + " (" + pct + "%)" : " lidas") +
    (faltam != null && faltam > 0 ? "\\nFaltam " + faltam + " páginas para concluir!" : (pct >= 100 ? "\\n🏆 Livro concluído!" : ""));
  alert.addAction("📖 +10 páginas lidas hoje");
  alert.addAction("📖 +20 páginas lidas hoje");
  alert.addAction("📖 +30 páginas lidas hoje");
  alert.addAction("✏️ Digitar quantas páginas li hoje...");
  alert.addAction("🎯 Atualizar página atual (estou na pág X)...");
  alert.addAction("🏆 Concluir Livro (100%)");
  alert.addCancelAction("Fechar");
  const op = await alert.presentSheet();
  let res = null;
  if (op === 0) res = await acaoLeitura(livro.id, "add_paginas", 10);
  else if (op === 1) res = await acaoLeitura(livro.id, "add_paginas", 20);
  else if (op === 2) res = await acaoLeitura(livro.id, "add_paginas", 30);
  else if (op === 3) {
    const p = new Alert();
    p.title = "📖 Quantas páginas você leu hoje?";
    p.addTextField("Ex: 15", "");
    p.addAction("Somar no Livro e Hábito");
    p.addCancelAction("Cancelar");
    if ((await p.presentAlert()) === 0) {
      const v = parseInt(p.textFieldValue(0), 10);
      if (v > 0) res = await acaoLeitura(livro.id, "add_paginas", v);
    }
  } else if (op === 4) {
    const p = new Alert();
    p.title = "🎯 Em qual página você está agora?";
    p.message = "Página atual gravada: " + lidas + (total > 0 ? " / " + total : "");
    p.addTextField(String(lidas || ""), "");
    p.addAction("Atualizar Página");
    p.addCancelAction("Cancelar");
    if ((await p.presentAlert()) === 0) {
      const v = parseInt(p.textFieldValue(0), 10);
      if (v >= 0) res = await acaoLeitura(livro.id, "set_pagina", v);
    }
  } else if (op === 5) {
    res = await acaoLeitura(livro.id, "concluir");
  }

  Script.complete();
  App.close();
  return;
}

// Visual do Widget no iPhone
const w = new ListWidget();
w.backgroundColor = new Color("#0F0C1B");
w.setPadding(10, 12, 10, 12);

const header = w.addStack();
header.layoutHorizontally();
header.centerAlignContent();
const topTag = header.addText("📖 LEITURA · TRIFORCE");
topTag.font = Font.boldSystemFont(9.5);
topTag.textColor = new Color("#C084FC");
header.addSpacer();
if (livro.conta) {
  const contaTag = header.addText(livro.conta);
  contaTag.font = Font.systemFont(9);
  contaTag.textColor = new Color("#9CA3AF");
}

w.addSpacer(6);

const row = w.addStack();
row.layoutHorizontally();
row.centerAlignContent();

let imgObj = null;
if (livro.capaUrl) {
  imgObj = await carregarImagem(livro.capaUrl);
}

if (imgObj) {
  const imgWidget = row.addImage(imgObj);
  imgWidget.imageSize = new Size(40, 58);
  imgWidget.cornerRadius = 4;
  imgWidget.borderWidth = 1;
  imgWidget.borderColor = new Color("#6B21A8");
  row.addSpacer(8);
} else {
  const bookIcon = row.addText("📕");
  bookIcon.font = Font.systemFont(30);
  row.addSpacer(8);
}

const infoCol = row.addStack();
infoCol.layoutVertically();

const titleTxt = infoCol.addText(livro.titulo);
titleTxt.font = Font.boldSystemFont(11.5);
titleTxt.textColor = Color.white();
titleTxt.lineLimit = 2;

if (livro.autor) {
  infoCol.addSpacer(2);
  const autorTxt = infoCol.addText(livro.autor);
  autorTxt.font = Font.systemFont(9.5);
  autorTxt.textColor = new Color("#D8B4FE");
  autorTxt.lineLimit = 1;
}

infoCol.addSpacer(3);
const pagsTxt = infoCol.addText("Pág " + lidas + (total > 0 ? " / " + total : "") + " (" + pct + "%)");
pagsTxt.font = Font.boldSystemFont(10.5);
pagsTxt.textColor = pct >= 100 ? new Color("#10B981") : new Color("#FBBF24");

w.addSpacer(6);

const blocos = 10;
const cheios = Math.round((pct / 100) * blocos);
const barra = "█".repeat(cheios) + "░".repeat(Math.max(0, blocos - cheios));
const barTxt = w.addText(barra);
barTxt.font = Font.boldMonospacedSystemFont(10.5);
barTxt.textColor = pct >= 100 ? new Color("#10B981") : new Color("#A855F7");

w.addSpacer(4);
const rodape = w.addText(
  faltam != null && faltam > 0 ? "Toque p/ somar págs · faltam " + faltam + "p" : (pct >= 100 ? "🏆 Livro lido e concluído!" : "Toque p/ registrar leitura")
);
rodape.font = Font.systemFont(9);
rodape.textColor = pct >= 100 ? new Color("#10B981") : new Color("#9CA3AF");

Script.setWidget(w);
Script.complete();
''';
  }

  @override
  Widget build(BuildContext context) {
    final ativos = widget.dados.habitos.where((h) => h.ativo).toList();
    final r = widget.dados.resumo;
    final pct = r.programadosHoje > 0 ? ((r.feitosHoje / r.programadosHoje) * 100).round() : 100;

    return AlertDialog(
      backgroundColor: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: kAlnBorder),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 16, 10),
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      title: Row(
        children: [
          const Icon(Icons.phone_iphone_rounded, color: kAlnPrimary, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Widget de Hábitos para iPhone 8 Plus', style: alnText(16, weight: FontWeight.w800)),
                Text(
                  'Coloque seus hábitos do Triforce direto na tela inicial do iPhone (com check-in de 1 toque)',
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 540),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Preview Real do Widget no iPhone ──────────────────────
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E0E13),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kAlnPrimary.withValues(alpha: 0.45), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '🔱 TRIFORCE · HÁBITOS',
                          style: alnText(10.5, color: const Color(0xFFA78BFA), weight: FontWeight.w900, spacing: 0.6),
                        ),
                        const Spacer(),
                        Text(
                          '${r.feitosHoje}/${r.programadosHoje} ($pct%)',
                          style: alnText(
                            11,
                            color: pct >= 100 ? const Color(0xFF10B981) : kAlnGold,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final h in ativos.take(4))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          children: [
                            Text(
                              h.feitaHoje
                                  ? (h.miniHoje ? '½ ' : '✅ ')
                                  : (h.vital ? '⚔️ ' : '⭕ '),
                              style: const TextStyle(fontSize: 12),
                            ),
                            Expanded(
                              child: Text(
                                '${h.titulo}${h.livroInfo != null ? ' (${h.livroInfo!.titulo})' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: alnText(
                                  12,
                                  weight: h.feitaHoje ? FontWeight.w500 : FontWeight.w700,
                                  color: h.feitaHoje ? const Color(0xFF10B981) : Colors.white,
                                ),
                              ),
                            ),
                            Text(
                              h.habitoPorTempo
                                  ? duracaoMin(h.minutos)
                                  : Tarefa.fmtQtdHabito(h.valorIdealHabito, h.unidadeHabito),
                              style: alnText(11, color: kAlnTextSec),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ── Seletor de Modo (Scriptable) ──────────────────────────
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('1. Widget Hábitos + Notificações'),
                    selected: _aba == 0,
                    onSelected: (_) => setState(() => _aba = 0),
                    selectedColor: kAlnPrimary.withValues(alpha: 0.28),
                    backgroundColor: kAlnSurfaceAlt,
                    labelStyle: alnText(12, weight: FontWeight.w700, color: _aba == 0 ? Colors.white : kAlnTextSec),
                  ),
                  ChoiceChip(
                    label: const Text('2. 💧 Widget Água 2L + Notificações'),
                    selected: _aba == 1,
                    onSelected: (_) => setState(() => _aba = 1),
                    selectedColor: const Color(0xFF0284C7).withValues(alpha: 0.32),
                    backgroundColor: kAlnSurfaceAlt,
                    labelStyle: alnText(12, weight: FontWeight.w700, color: _aba == 1 ? Colors.white : kAlnTextSec),
                  ),
                  ChoiceChip(
                    label: const Text('3. 📖 Widget Livro & Leitura'),
                    selected: _aba == 2,
                    onSelected: (_) => setState(() => _aba = 2),
                    selectedColor: const Color(0xFF9333EA).withValues(alpha: 0.32),
                    backgroundColor: kAlnSurfaceAlt,
                    labelStyle: alnText(12, weight: FontWeight.w700, color: _aba == 2 ? const Color(0xFFD8B4FE) : kAlnTextSec),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_aba == 0) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: kAlnSurfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Widget Geral de Hábitos + Notificações Nativas no iPhone (Scriptable):', style: alnText(13, weight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text(
                        '• Agenda automaticamente notificações diárias no iPhone no horário de cada hábito (ou por turno Manhã/Tarde/Noite).\n'
                        '• Ao tocar na notificação na Tela Bloqueada do iPhone, ele abre direto o check-in daquele hábito!\n'
                        '• No menu do widget, toque em "🔔 Configurar / Testar Notificações" para disparar um teste em 5 segundos ou pausar/ativar.',
                        style: alnText(12, color: kAlnTextSec).copyWith(height: 1.45),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: kAlnPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _gerarScriptableJs()));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('📱 Código do Widget Geral + Notificações copiado!'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 17),
                          label: Text('Copiar Código do Widget Geral + Notificações', style: alnText(13, weight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (_aba == 1) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B111E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.45)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('💧 Widget Exclusivo de Água 2L + Lembretes de Hidratação (Scriptable):', style: alnText(13, weight: FontWeight.w800, color: const Color(0xFF7DD3FC))),
                      const SizedBox(height: 6),
                      Text(
                        '• Envia lembretes nativos no iPhone ao longo do dia (09h às 21h) mostrando quantos ml faltam para os 2L.\n'
                        '• Ao tocar no widget (ou na notificação), escolha +200ml, +300ml, +500ml, digite os ml ou toque em "🔔 Configurar / Testar Notificações" para escolher lembretes a cada 1h, 2h ou 3h!',
                        style: alnText(12, color: kAlnTextSec).copyWith(height: 1.45),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0284C7),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _gerarScriptableAguaJs()));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('💧 Código do Widget de Água + Notificações copiado!'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.water_drop_rounded, size: 17),
                          label: Text('Copiar Código do Widget de Água 2L + Notificações', style: alnText(13, weight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF130E22),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFA855F7).withValues(alpha: 0.45)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '📖 Widget Exclusivo de Livro & Leitura com Capa Real (Scriptable):',
                        style: alnText(13, weight: FontWeight.w800, color: const Color(0xFFD8B4FE)),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '• Mostra na Tela de Início do iPhone o livro que você está lendo, com a foto real da capa, autor, progresso de páginas lidas e barra roxa!\n'
                        '• Ao tocar no widget na tela inicial, abre o menu para lançar +10, +20, +30 páginas, digitar quantas páginas leu hoje ou definir em qual página está.\n'
                        '• Cada lançamento de páginas já dá baixa automática no hábito diário "Ler"!',
                        style: alnText(12, color: kAlnTextSec).copyWith(height: 1.45),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF9333EA),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _gerarScriptableLivroJs()));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('📖 Código do Widget de Livro & Leitura copiado! Crie o script "Livro" no Scriptable.'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.auto_stories_rounded, size: 17),
                          label: Text('Copiar Código do Widget de Livro & Leitura', style: alnText(13, weight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
