import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/semanas.dart';
import '../aln_page_widgets.dart';
import '../alinhamento_theme.dart';

// SemanasRevisaoCards 🗓 — Carrossel de cards semanais na Revisão de Ciclos
// Estilo fiel ao Tracker de Hábitos & Anti-Hábitos e Checklist/Review da Semana

class SemanasRevisaoCards extends ConsumerStatefulWidget {
  final DateTime hoje;
  const SemanasRevisaoCards({super.key, required this.hoje});

  @override
  ConsumerState<SemanasRevisaoCards> createState() => _SemanasRevisaoCardsState();
}

class _SemanasRevisaoCardsState extends ConsumerState<SemanasRevisaoCards> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _navegar(double distancia) {
    if (!_scroll.hasClients) return;
    final destino = (_scroll.offset + distancia).clamp(0.0, _scroll.position.maxScrollExtent);
    _scroll.animateTo(destino, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final semanasAsync = ref.watch(semanasProvider);

    return semanasAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(color: kAlnPrimary),
        ),
      ),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Erro ao carregar semanas: $e', style: alnText(12, color: kAlnTextSec)),
        ),
      ),
      data: (payload) {
        final semanas = payload.semanas;
        if (semanas.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kAlnBorder),
            ),
            child: Text('Nenhuma semana encontrada.', style: alnText(13, color: kAlnTextSec)),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text('Arraste para ver os cards da semana', style: alnText(12, color: kAlnTextSec)),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Semanas anteriores no carrossel',
                      onPressed: () => _navegar(-380),
                      icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
                    ),
                    IconButton(
                      tooltip: 'Próximas semanas no carrossel',
                      onPressed: () => _navegar(380),
                      icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
                    ),
                  ],
                ),
                ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                      PointerDeviceKind.stylus,
                    },
                  ),
                  child: Scrollbar(
                    controller: _scroll,
                    thumbVisibility: true,
                    scrollbarOrientation: ScrollbarOrientation.bottom,
                    child: SingleChildScrollView(
                      controller: _scroll,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final s in semanas.take(4)) ...[
                            // Card 1: Tracker Semanal de Hábitos & Anti-Hábitos
                            Padding(
                              padding: const EdgeInsets.only(right: 14),
                              child: SizedBox(
                                width: 380,
                                child: _CardTrackerSemanal(
                                  key: ValueKey('tracker_${s.inicio}'),
                                  s: s,
                                  onAtualizar: () {
                                    ref.invalidate(semanasProvider);
                                    ref.invalidate(semanaRegistroProvider(s.inicio));
                                    ref.invalidate(zonaRevisaoProvider);
                                  },
                                ),
                              ),
                            ),
                            // Card 2: Checklist & Review da Semana
                            Padding(
                              padding: const EdgeInsets.only(right: 20),
                              child: SizedBox(
                                width: 330,
                                child: _CardGestaoSemana(
                                  key: ValueKey('gestao_${s.inicio}'),
                                  s: s,
                                  onAtualizar: () {
                                    ref.invalidate(semanasProvider);
                                    ref.invalidate(semanaRegistroProvider(s.inicio));
                                    ref.invalidate(zonaRevisaoProvider);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

// ── Card 1: Tracker Semanal de Hábitos & Anti-Hábitos ──

class _CardTrackerSemanal extends ConsumerWidget {
  final SemanaRegistro s;
  final VoidCallback onAtualizar;
  const _CardTrackerSemanal({super.key, required this.s, required this.onAtualizar});

  Future<void> _toggleHabito(WidgetRef ref, BuildContext context, String habitoId, String dia, bool feito) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia('toggleCheckinHabitoDia', {
        'habitoId': habitoId,
        'dia': dia,
        'feito': feito,
      });
      onAtualizar();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habitos = s.habitosPositivosGrid;
    final maus = s.mausHabitosGrid;
    final cabecalho = s.diasCabecalhoGrid;
    final letras = cabecalho.isNotEmpty
        ? cabecalho.map((d) => (d['letra'] as String?) ?? 'D').toList()
        : ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(s.atual ? '▣ Semana Atual 👊' : s.titulo, style: alnText(13.5, weight: FontWeight.w700)),
            const Spacer(),
            InkWell(
              onTap: () => context.push('/alinhamento/semanas/${s.inicio}'),
              child: Text('Abrir ↗', style: alnText(11.5, color: kAlnTextSec)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF131A18),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF1E2824), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cabeçalho: 💎 Set 11 ⇒ 17 <<
              Row(
                children: [
                  const Text('💎', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  Text(
                    s.periodoTitulo,
                    style: alnText(15.5, weight: FontWeight.w700, color: Colors.white),
                  ),
                ],
              ),
              // Linha dos Dias: 📅  D · S · T · Q · Q · S · S
              Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 8),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 38,
                      child: Text('📅', style: TextStyle(fontSize: 15)),
                    ),
                    for (var i = 0; i < 7; i++) ...[
                      if (i > 0)
                        const SizedBox(
                          width: 4,
                          child: Center(
                            child: Text(
                              '·',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFD4A373),
                              ),
                            ),
                          ),
                        ),
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Center(
                          child: Text(
                            i < letras.length ? letras[i] : 'D',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFD4A373),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Hábitos Positivos
              for (final h in habitos)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 38,
                        child: Row(
                          children: [
                            Text('${h['emoji'] ?? '✨'}', style: const TextStyle(fontSize: 15)),
                            const SizedBox(width: 3),
                            Text(':', style: alnText(13, color: const Color(0xFF6B7280), weight: FontWeight.w700)),
                          ],
                        ),
                      ),
                      for (var i = 0; i < 7; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        _buildCaixinhaHabito(ref, context, h, i < (h['dias'] as List).length ? Map<String, dynamic>.from((h['dias'] as List)[i] as Map) : null),
                      ],
                      if (h['obs'] != null && '${h['obs']}'.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '| ${h['obs']}',
                            style: alnText(12, color: const Color(0xFF9CA3AF)),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              // Divisor: 🚨  EVITE ISSO  👎
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF451818),
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🚨', style: TextStyle(fontSize: 13)),
                    const SizedBox(width: 8),
                    Text(
                      'EVITE ISSO',
                      style: alnText(12, weight: FontWeight.w900, color: Colors.white, spacing: 0.8),
                    ),
                    const SizedBox(width: 8),
                    const Text('👎', style: TextStyle(fontSize: 13)),
                  ],
                ),
              ),
              // Anti-Hábitos (Maus Hábitos)
              for (final m in maus)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 38,
                        child: Row(
                          children: [
                            Text('${m['emoji'] ?? '🍕'}', style: const TextStyle(fontSize: 15)),
                            const SizedBox(width: 3),
                            Text(':', style: alnText(13, color: const Color(0xFF6B7280), weight: FontWeight.w700)),
                          ],
                        ),
                      ),
                      for (var i = 0; i < 7; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        _buildCaixinhaMauHabito(ref, context, m, i < (m['dias'] as List).length ? Map<String, dynamic>.from((m['dias'] as List)[i] as Map) : null),
                      ],
                      if (m['titulo'] != null && '${m['titulo']}'.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '| ${m['titulo']}',
                            style: alnText(12.5, color: const Color(0xFFD1D5DB)),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCaixinhaHabito(WidgetRef ref, BuildContext context, Map<String, dynamic> hab, Map<String, dynamic>? diaInfo) {
    final feito = diaInfo?['feito'] == true;
    final data = diaInfo?['data'] as String?;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: data == null ? null : () => _toggleHabito(ref, context, hab['id'].toString(), data, !feito),
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: feito ? const Color(0xFF16A34A) : const Color(0xFF1A2320),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: feito ? const Color(0xFF22C55E) : const Color(0xFF2C3933),
            width: 1.2,
          ),
        ),
        alignment: Alignment.center,
        child: feito ? const Icon(Icons.check_rounded, size: 13, color: Colors.white) : null,
      ),
    );
  }

  Widget _buildCaixinhaMauHabito(WidgetRef ref, BuildContext context, Map<String, dynamic> hab, Map<String, dynamic>? diaInfo) {
    final falhou = diaInfo?['falhou'] == true;
    final data = diaInfo?['data'] as String?;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: data == null ? null : () => _toggleHabito(ref, context, hab['id'].toString(), data, !falhou),
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: falhou ? const Color(0xFFDC2626) : const Color(0xFF1A2320),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: falhou ? const Color(0xFFEF4444) : const Color(0xFF2C3933),
            width: 1.2,
          ),
        ),
      ),
    );
  }
}

// ── Card 2: Checklist & Review da Semana ──

class _CardGestaoSemana extends ConsumerWidget {
  final SemanaRegistro s;
  final VoidCallback onAtualizar;
  const _CardGestaoSemana({super.key, required this.s, required this.onAtualizar});

  Future<void> _toggleChecklist(WidgetRef ref, BuildContext context, String itemId, bool feito) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia('toggleChecklistItem', {
        'inicio': s.inicio,
        'itemId': itemId,
        'feito': feito,
      });
      onAtualizar();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _adicionarNovoItemDialog(WidgetRef ref, BuildContext context) async {
    final textoCtrl = TextEditingController();
    final emojiCtrl = TextEditingController(text: '🏡');
    final diaCtrl = TextEditingController();
    String tipo = 'checklist';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: const Color(0xFF131A18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF1E2824)),
          ),
          title: Text(
            tipo == 'review' ? '➕ Novo item em Review Semana' : '➕ Novo item no Checklist',
            style: alnText(16, weight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Checklist'),
                    selected: tipo == 'checklist',
                    onSelected: (v) => setD(() {
                      tipo = 'checklist';
                      emojiCtrl.text = '🏡';
                    }),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Review Semana'),
                    selected: tipo == 'review',
                    onSelected: (v) => setD(() {
                      tipo = 'review';
                      emojiCtrl.text = '💎';
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: TextField(
                      controller: emojiCtrl,
                      decoration: alnInputDecoration(label: 'Ícone'),
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: textoCtrl,
                      autofocus: true,
                      decoration: alnInputDecoration(hint: 'Ex: Limpar casa, 7 Aulas RF...'),
                      style: alnText(14),
                    ),
                  ),
                ],
              ),
              if (tipo == 'checklist') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: diaCtrl,
                  decoration: alnInputDecoration(hint: 'Dia (ex: Dom, Sex, Sáb)'),
                  style: alnText(14),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && textoCtrl.text.trim().isNotEmpty) {
      try {
        await ref.read(alinhamentoRepositoryProvider).acaoDia('adicionarItemSemana', {
          'inicio': s.inicio,
          'tipo': tipo,
          'item': {
            'texto': textoCtrl.text.trim(),
            'emoji': emojiCtrl.text.trim().isNotEmpty ? emojiCtrl.text.trim() : (tipo == 'review' ? '💎' : '📝'),
            'diaSemana': diaCtrl.text.trim().isNotEmpty ? diaCtrl.text.trim() : null,
          },
        });
        onAtualizar();
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checklist = s.checklistItens;
    final review = s.reviewItens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Tarefas & Review', style: alnText(13.5, weight: FontWeight.w700)),
            const Spacer(),
            Text('${checklist.where((c) => c['feito'] == true).length}/${checklist.length} feitos', style: alnText(11.5, color: kAlnTextSec)),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF131A18),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF1E2824), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cabeçalho
              Row(
                children: [
                  const Text('💎', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  Text(
                    s.periodoTitulo,
                    style: alnText(15.5, weight: FontWeight.w700, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Pill CHECKLIST 📝
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F2B1E),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF1C4733), width: 1),
                ),
                child: Text(
                  'CHECKLIST 📝',
                  style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFF86EFAC), spacing: 0.8),
                ),
              ),
              const SizedBox(height: 8),
              for (final it in checklist)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _toggleChecklist(ref, context, it['id'].toString(), !(it['feito'] == true)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                      child: Row(
                        children: [
                          Container(
                            width: 19,
                            height: 19,
                            decoration: BoxDecoration(
                              color: it['feito'] == true ? const Color(0xFF06B6D4) : Colors.transparent,
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(
                                color: it['feito'] == true ? const Color(0xFF0891B2) : const Color(0xFF6B7280),
                                width: 1.5,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: it['feito'] == true
                                ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Text(it['emoji'] ?? '🏡', style: const TextStyle(fontSize: 15)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${it['texto']}${it['diaSemana'] != null && '${it['diaSemana']}'.isNotEmpty ? ' (${it['diaSemana']})' : ''}',
                              style: alnText(13.5, color: const Color(0xFFE5E7EB)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              // Pill REVIEW SEMANA 📝
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F2B1E),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF1C4733), width: 1),
                ),
                child: Text(
                  'REVIEW SEMANA 📝',
                  style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFF86EFAC), spacing: 0.8),
                ),
              ),
              const SizedBox(height: 8),
              for (final it in review)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Text(it['emoji'] ?? '💎', style: const TextStyle(fontSize: 14)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${it['texto']}',
                          style: alnText(13, color: const Color(0xFFE5E7EB)),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              // Botão + New
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => _adicionarNovoItemDialog(ref, context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.add_rounded, size: 18, color: Color(0xFF9CA3AF)),
                      const SizedBox(width: 6),
                      Text(
                        'New',
                        style: alnText(13.5, color: const Color(0xFF9CA3AF), weight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
