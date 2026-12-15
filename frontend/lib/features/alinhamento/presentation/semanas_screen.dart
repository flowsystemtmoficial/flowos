import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/semanas.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'metas_planner_screen.dart' show secaoMetasCiclo;
import 'checkin_matinal_screen.dart' show CheckinSemanaCard;

// Semanas 🗓 — banco de revisão semanal: conexões (Dias · Mês · Trimestre · Gratidão), casa, revisão, tarefas,
// Vital 1-2-3, scores, vidas do avatar, sono, energia, meditação, disciplina, hábitos, pilares e a estrutura de revisão.

const _verde = Color(0xFF10B981);
const _corSemana = Color(0xFF14B8A6);

BoxDecoration _card({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

String _ddmm(String? iso) => iso == null || iso.length < 10 ? '' : '${iso.substring(8, 10)}/${iso.substring(5, 7)}';

String _horas(num? min) {
  if (min == null) return '—';
  final m = min.round();
  return '${m ~/ 60}h${(m % 60).toString().padLeft(2, '0')}';
}

String _v(num? x, {String suf = ''}) => x == null ? '—' : '${x % 1 == 0 ? x.toInt() : x}$suf';

// ── Lista ──

class SemanasScreen extends ConsumerStatefulWidget {
  const SemanasScreen({super.key});

  @override
  ConsumerState<SemanasScreen> createState() => _SemanasScreenState();
}

class _SemanasScreenState extends ConsumerState<SemanasScreen> {
  String _mes = AlnSeletorMes.atual();

  @override
  Widget build(BuildContext context) => AlnScaffold(
    backgroundColor: kAlnBackground,
    bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.revisao),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('🗓 Semanas', style: alnText(19, weight: FontWeight.w800)),
    ),
    body: ref
        .watch(semanasMesProvider(_mes))
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => Center(
            child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
          ),
          data: (d) => RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => ref.invalidate(semanasMesProvider(_mes)),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 48),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AlnSeletorMes(mes: _mes, onChanged: (m) => setState(() => _mes = m)),
                      if (d.ciclo != null)
                        Text('Trimestre: ${d.ciclo!['titulo']}', style: alnText(13, color: kAlnTextSec)),
                      const SizedBox(height: 10),
                      if (d.semanas.isEmpty) Text('Nenhuma semana neste mês.', style: alnText(13, color: kAlnTextSec)),
                      for (final s in d.semanas) _SemanaCard(s: s),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
  );
}

class _SemanaCard extends StatelessWidget {
  final SemanaRegistro s;
  const _SemanaCard({required this.s});

  @override
  Widget build(BuildContext context) {
    final tri = s.trimestre;
    final prog = s.m('progressoChecklist');
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.push('/alinhamento/semanas/${s.inicio}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: _card(borda: s.atual ? _corSemana : null),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(s.titulo, style: alnText(15, weight: FontWeight.w800)),
                ),
                if (s.atual) AlnPill(label: 'atual', color: _corSemana),
                if (s.concluida) const Padding(padding: EdgeInsets.only(left: 6), child: Text('✅')),
              ],
            ),
            Text(
              [
                if (tri != null) 'S${tri['semana']} · ${tri['titulo']}',
                s.meses.map((m) => m['titulo']).join(' / '),
                'data ${_ddmm(s.fim)}',
              ].join(' · '),
              style: alnText(11.5, color: kAlnTextSec),
            ),
            if (s.s('focoSemana') != null) ...[
              const SizedBox(height: 6),
              Text('👁 ${s.s('focoSemana')}', style: alnText(13.5, weight: FontWeight.w600)),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                Text(s.s('statusVital') ?? '', style: alnText(12)),
                Text(s.s('statusTarefas') ?? '', style: alnText(12)),
                Text(s.s('statusHabitos') ?? '', style: alnText(12)),
                Text('💤 ${s.s('statusSono') ?? ''}', style: alnText(12)),
                Text(s.s('statusVidas') ?? '', style: alnText(12)),
                Text('🏛 ${s.s('statusPilares') ?? ''}', style: alnText(12)),
                Text('📋 ${prog['feitos'] ?? 0}/${prog['total'] ?? 0}', style: alnText(12, color: kAlnTextSec)),
                if (s.correnteMausHabitos.isNotEmpty)
                  Text(
                    '⛓️ ${s.correnteMausHabitos.where((h) => h['correnteIntacta'] == true).length}/${s.correnteMausHabitos.length} correntes',
                    style: alnText(12, color: const Color(0xFF34D399)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Detalhe ──

class SemanaRegistroScreen extends ConsumerWidget {
  final String inicio;
  const SemanaRegistroScreen({super.key, required this.inicio});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AlnScaffold(
    backgroundColor: kAlnBackground,
    bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.revisao),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('🗓 Semana', style: alnText(18, weight: FontWeight.w800)),
      actions: [
        IconButton(
          tooltip: 'Todas as semanas',
          icon: const Icon(Icons.view_list_rounded, color: Colors.white),
          onPressed: () => context.push('/alinhamento/semanas'),
        ),
      ],
    ),
    body: ref
        .watch(semanaRegistroProvider(inicio))
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => Center(
            child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
          ),
          data: (s) => _Detalhe(key: ValueKey(s.inicio), s: s),
        ),
  );
}

class _Detalhe extends ConsumerStatefulWidget {
  final SemanaRegistro s;
  const _Detalhe({super.key, required this.s});

  @override
  ConsumerState<_Detalhe> createState() => _DetalheState();
}

class _DetalheState extends ConsumerState<_Detalhe> {
  SemanaRegistro get s => widget.s;
  late final _foco = TextEditingController(text: s.s('focoSemana'));
  late final _revisao = TextEditingController(text: s.s('revisaoSemana'));
  late final _analise = TextEditingController(text: s.s('analisePerformance'));
  late final _obs = TextEditingController(text: s.s('observacoes'));
  late final _redes = TextEditingController(text: s.n('redesSociaisMin')?.toString());
  late final _novaMetrica = TextEditingController();
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_foco, _revisao, _analise, _obs, _redes, _novaMetrica]) {
      c.dispose();
    }
    super.dispose();
  }

  void _recarregar() {
    ref.invalidate(semanaRegistroProvider);
    ref.invalidate(semanasProvider);
    ref.invalidate(semanasMesProvider);
    ref.invalidate(ciclosResultadosProvider);
  }

  Future<void> _salvar(Map<String, dynamic> dados, {String? ok}) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia('salvarSemanaRegistro', {'inicio': s.inicio, ...dados});
      _recarregar();
      if (ok != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _salvarTextos() async {
    setState(() => _salvando = true);
    await _salvar({
      'focoSemana': _foco.text,
      'revisaoSemana': _revisao.text,
      'analisePerformance': _analise.text,
      'observacoes': _obs.text,
      'redesSociaisMin': _redes.text.trim(),
    }, ok: '💾 Semana salva');
    if (mounted) setState(() => _salvando = false);
  }

  Future<void> _check(String chave, bool feito) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia('marcarChecklistSemana', {
        'inicio': s.inicio,
        'chave': chave,
        'feito': feito,
      });
      _recarregar();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _toggleHabitoDia(String habitoId, String dia, bool feito) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia('toggleCheckinHabitoDia', {
        'habitoId': habitoId,
        'dia': dia,
        'feito': feito,
      });
      _recarregar();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _toggleChecklistItem(String itemId, bool feito) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia('toggleChecklistItem', {
        'inicio': s.inicio,
        'itemId': itemId,
        'feito': feito,
      });
      _recarregar();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _adicionarNovoItemDialog(String tipoPadrao) async {
    final textoCtrl = TextEditingController();
    final emojiCtrl = TextEditingController(text: tipoPadrao == 'review' ? '💎' : '📝');
    final diaCtrl = TextEditingController();
    String tipo = tipoPadrao;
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
        _recarregar();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _escolherVitais() async {
    final p = await ref.read(planejamentoSemanalProvider(s.inicio).future);
    final opcoes = {
      if (p.central != null) p.central!.id: p.central!.titulo,
      for (final v in p.vitais) v.id: v.titulo,
      for (final c in p.candidatas) c.id: c.titulo,
    };
    final sel = <String>[for (final v in s.vitais) ?v?['_id'] as String?];
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('⚔ Vital 1 · 2 · 3 da semana', style: alnText(17, weight: FontWeight.w700)),
          content: SizedBox(
            width: 460,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final e in opcoes.entries)
                  CheckboxListTile(
                    dense: true,
                    value: sel.contains(e.key),
                    onChanged: (v) => setD(() {
                      if (v == true && sel.length < 3) {
                        sel.add(e.key);
                      } else {
                        sel.remove(e.key);
                      }
                    }),
                    title: Text(
                      '${sel.contains(e.key) ? '${sel.indexOf(e.key) + 1}. ' : ''}${e.value}',
                      style: alnText(13.5),
                    ),
                  ),
                if (opcoes.isEmpty)
                  Text('Planeje a semana para ter candidatas.', style: alnText(13, color: kAlnTextSec)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (ok == true) await _salvar({'vitalIds': sel});
  }

  Future<void> _concluir() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('✅ Planejamento concluído', style: alnText(17, weight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Crie a nova semana com o foco dela (a data será o último dia da próxima semana).',
              style: alnText(12.5, color: kAlnTextSec),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: c,
              maxLines: 2,
              style: alnText(14),
              decoration: alnInputDecoration(label: 'Foco da próxima semana'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Criar nova semana')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await ref.read(alinhamentoRepositoryProvider).plannerAcao('concluirSemanaRegistro', {
        'inicio': s.inicio,
        'focoProxima': c.text.trim(),
      });
      _recarregar();
      if (mounted && r['proxima'] != null) context.pushReplacement('/alinhamento/semanas/${r['proxima']}');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Widget _secao(String titulo, List<Widget> filhos, {Color? cor, Widget? acao}) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: _card(borda: cor?.withValues(alpha: 0.5)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(titulo, style: alnText(15, weight: FontWeight.w800)),
            ),
            ?acao,
          ],
        ),
        const SizedBox(height: 8),
        ...filhos,
      ],
    ),
  );

  Widget _item(Map<String, dynamic> it) {
    final chave = it['chave'] as String;
    final feito = s.checklist.contains(chave);
    return Row(
      children: [
        Checkbox(value: feito, activeColor: _verde, onChanged: (v) => _check(chave, v == true)),
        Expanded(
          child: Text(
            '${it['texto']}',
            style: alnText(
              13,
              color: feito ? kAlnTextSec : Colors.white,
            ).copyWith(decoration: feito ? TextDecoration.lineThrough : null),
          ),
        ),
        if (it['rota'] != null)
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
            onPressed: () => context.push('${it['rota']}'),
          ),
      ],
    );
  }

  Widget _buildVisualSemana() => LayoutBuilder(
    builder: (context, constraints) {
      final emLinha = constraints.maxWidth >= 760;
      if (emLinha) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 6, child: _buildCardTrackerSemana()),
            const SizedBox(width: 14),
            Expanded(flex: 5, child: _buildCardGestaoSemana()),
          ],
        );
      }
      return Column(
        children: [
          _buildCardTrackerSemana(),
          const SizedBox(height: 14),
          _buildCardGestaoSemana(),
        ],
      );
    },
  );

  Widget _buildCabecalhoSemana(String periodo) => Row(
    children: [
      const Text('💎', style: TextStyle(fontSize: 16)),
      const SizedBox(width: 8),
      Text(
        periodo,
        style: alnText(15.5, weight: FontWeight.w700, color: Colors.white),
      ),
    ],
  );

  Widget _buildLinhaDias() {
    final cabecalho = s.diasCabecalhoGrid;
    final letras = cabecalho.isNotEmpty
        ? cabecalho.map((d) => (d['letra'] as String?) ?? 'D').toList()
        : ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];
    return Padding(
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
    );
  }

  Widget _buildCardTrackerSemana() {
    final habitos = s.habitosPositivosGrid;
    final maus = s.mausHabitosGrid;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131A18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1E2824), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCabecalhoSemana(s.periodoTitulo),
          _buildLinhaDias(),
          for (final h in habitos) _buildLinhaHabitoPositivo(h),
          _buildDivisorEviteIsso(),
          for (final m in maus) _buildLinhaMauHabito(m),
        ],
      ),
    );
  }

  Widget _buildLinhaHabitoPositivo(Map<String, dynamic> hab) {
    final dias = (hab['dias'] as List?) ?? const [];
    final obs = hab['obs'] as String?;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: Row(
              children: [
                Text('${hab['emoji'] ?? '✨'}', style: const TextStyle(fontSize: 15)),
                const SizedBox(width: 3),
                Text(':', style: alnText(13, color: const Color(0xFF6B7280), weight: FontWeight.w700)),
              ],
            ),
          ),
          for (var i = 0; i < 7; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            _buildCaixinhaHabito(hab, i < dias.length ? Map<String, dynamic>.from(dias[i] as Map) : null),
          ],
          if (obs != null && obs.isNotEmpty) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '| $obs',
                style: alnText(12, color: const Color(0xFF9CA3AF)),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCaixinhaHabito(Map<String, dynamic> hab, Map<String, dynamic>? diaInfo) {
    final feito = diaInfo?['feito'] == true;
    final data = diaInfo?['data'] as String?;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: data == null ? null : () => _toggleHabitoDia(hab['id'].toString(), data, !feito),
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
        child: feito
            ? const Icon(Icons.check_rounded, size: 13, color: Colors.white)
            : null,
      ),
    );
  }

  Widget _buildDivisorEviteIsso() => Container(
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
  );

  Widget _buildLinhaMauHabito(Map<String, dynamic> hab) {
    final dias = (hab['dias'] as List?) ?? const [];
    final titulo = hab['titulo'] as String? ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: Row(
              children: [
                Text('${hab['emoji'] ?? '🍕'}', style: const TextStyle(fontSize: 15)),
                const SizedBox(width: 3),
                Text(':', style: alnText(13, color: const Color(0xFF6B7280), weight: FontWeight.w700)),
              ],
            ),
          ),
          for (var i = 0; i < 7; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            _buildCaixinhaMauHabito(hab, i < dias.length ? Map<String, dynamic>.from(dias[i] as Map) : null),
          ],
          if (titulo.isNotEmpty) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '| $titulo',
                style: alnText(12.5, color: const Color(0xFFD1D5DB)),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCaixinhaMauHabito(Map<String, dynamic> hab, Map<String, dynamic>? diaInfo) {
    final falhou = diaInfo?['falhou'] == true;
    final data = diaInfo?['data'] as String?;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: data == null ? null : () => _toggleHabitoDia(hab['id'].toString(), data, !falhou),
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

  Widget _buildCardGestaoSemana() {
    final checklist = s.checklistItens;
    final review = s.reviewItens;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131A18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1E2824), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCabecalhoSemana(s.periodoTitulo),
          const SizedBox(height: 14),
          // Seção CHECKLIST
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
          for (final it in checklist) _buildItemChecklist(it),
          const SizedBox(height: 16),
          // Seção REVIEW SEMANA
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
          for (final it in review) _buildItemReview(it),
          const SizedBox(height: 12),
          // Botão + New
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => _adicionarNovoItemDialog('checklist'),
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
    );
  }

  Widget _buildItemChecklist(Map<String, dynamic> it) {
    final feito = it['feito'] == true;
    final dia = it['diaSemana'] != null && '${it['diaSemana']}'.isNotEmpty ? ' (${it['diaSemana']})' : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => _toggleChecklistItem(it['id'].toString(), !feito),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
          child: Row(
            children: [
              Container(
                width: 19,
                height: 19,
                decoration: BoxDecoration(
                  color: feito ? const Color(0xFF06B6D4) : Colors.transparent,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(
                    color: feito ? const Color(0xFF0891B2) : const Color(0xFF6B7280),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: feito
                    ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 10),
              Text(it['emoji'] ?? '🏡', style: const TextStyle(fontSize: 15)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${it['texto']}$dia',
                  style: alnText(13.5, color: const Color(0xFFE5E7EB)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItemReview(Map<String, dynamic> it) => Padding(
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
  );

  @override
  Widget build(BuildContext context) {
    final tri = s.trimestre;
    final prog = s.m('progressoChecklist');
    final metricas = <(String, String, String)>[
      ('⏰ Tarefas vencidas', '${s.n('tarefasVencidas') ?? 0}', 'não feitas no prazo'),
      ('⏱ Tempo produtivo', _horas(s.n('tempoProdutivo')), 'na semana'),
      ('📋 Status de tarefas', s.s('statusTarefas') ?? '—', ''),
      ('⚔ Status Vital', s.s('statusVital') ?? '—', ''),
      ('📈 % produtividade do dia', _v(s.n('produtividadeDia'), suf: '%'), 'média dos dias'),
      ('🎯 Média do score Ação', _v(s.n('scoreAcao'), suf: '%'), ''),
      ('🏆 Performance diária', _v(s.n('performanceDiaria'), suf: '%'), 'score médio do dia'),
      ('✅ Efetividade', _v(s.n('efetividade'), suf: '%'), 'Vital 3 + tarefas'),
      ('❤️ Vidas do avatar', s.s('statusVidas') ?? '—', s.n('vidas') == null ? '' : '${s.n('vidas')}/5'),
      ('💤 Sono', s.s('statusSono') ?? '—', 'média ${_v(s.n('horasSono'), suf: 'h')}'),
      ('🔋 Nível de energia', _v(s.n('energia')), ''),
      ('🧘 Média da meditação', _v(s.n('meditacao'), suf: ' min'), ''),
      ('🛡 Média de disciplina', _v(s.n('disciplina'), suf: '/5'), ''),
      ('💪 Status de hábitos', s.s('statusHabitos') ?? '—', ''),
      ('📱 Redes sociais', _horas(s.n('redesSociaisMin')), 'na semana'),
    ];
    final secoes = s.estrutura;
    return ListView(
      padding: const EdgeInsets.only(bottom: 48),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: s.anterior == null
                        ? null
                        : () => context.pushReplacement('/alinhamento/semanas/${s.anterior}'),
                    icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(s.titulo, style: alnText(17, weight: FontWeight.w800)),
                        Text(
                          'Data: ${_ddmm(s.fim)}${s.concluida ? ' · ✅ concluída' : ''}',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: s.proxima == null
                        ? null
                        : () => context.pushReplacement('/alinhamento/semanas/${s.proxima}'),
                    icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Conexões
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in s.meses)
                    ActionChip(
                      key: ValueKey(m['mes']),
                      label: Text('📅 ${m['titulo']}', style: alnText(12)),
                      onPressed: () => context.push('/alinhamento/resultados/mes?mes=${m['mes']}'),
                    ),
                  if (tri != null)
                    ActionChip(
                      label: Text('🎯 ${tri['titulo']} · S${tri['semana']}', style: alnText(12)),
                      onPressed: () => context.push('/alinhamento/trimestre?ciclo=${tri['_id']}'),
                    ),
                  ActionChip(
                    label: Text('✨ ${s.gratidao['total'] ?? 0} gratidão(ões)', style: alnText(12)),
                    onPressed: () => context.push('/alinhamento/gratidao'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 66,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final d in s.dias)
                      GestureDetector(
                        onTap: () => context.push('/alinhamento/dias'),
                        child: Container(
                          width: 64,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: _card(borda: d['registrado'] == true ? _corSemana : null),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${d['diaSemana'] ?? ''}'.length > 3
                                    ? '${d['diaSemana']}'.substring(0, 3)
                                    : '${d['diaSemana'] ?? ''}',
                                style: alnText(10.5, color: kAlnTextSec),
                              ),
                              Text(_ddmm(d['dia'] as String?), style: alnText(12.5, weight: FontWeight.w700)),
                              Text(
                                d['scoreDia'] == null ? '—' : '${d['scoreDia']}%',
                                style: alnText(10.5, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _buildVisualSemana(),
              const SizedBox(height: 16),
              CheckinSemanaCard(inicio: s.inicio),
              _secao('🏠 Casa', [
                for (final (k, t) in const [
                  ('limparCasa', '🧹 Limpar casa'),
                  ('mercado', '🛒 Mercado'),
                  ('lavarRoupa', '🧺 Lavar roupa'),
                ])
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: s.b(k),
                    activeThumbColor: _verde,
                    onChanged: (v) => _salvar({k: v}),
                    title: Text(t, style: alnText(13.5)),
                  ),
              ]),
              _secao('👁 Foco & revisão', [
                Row(
                  children: [
                    Icon(
                      s.b('revisaoSemanal') ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      color: s.b('revisaoSemanal') ? _verde : kAlnTextSec,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        s.b('revisaoSemanal')
                            ? 'Revisão semanal feita${s.n('notaRevisao') != null ? ' · nota ${s.n('notaRevisao')}' : ''}'
                            : 'Revisão semanal pendente',
                        style: alnText(13),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final (c, l, linhas) in [
                  (_foco, '👁 Foco da semana', 2),
                  (_revisao, '🔍 Revisão da semana', 3),
                  (_analise, '📊 Análise de performance semanal', 3),
                  (_obs, '📝 Observações', 3),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextField(
                      controller: c,
                      minLines: 1,
                      maxLines: linhas,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: l),
                    ),
                  ),
                TextField(
                  controller: _redes,
                  keyboardType: TextInputType.number,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: '📱 Tempo em redes sociais (min na semana)'),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _salvando ? null : _salvarTextos,
                    child: Text(_salvando ? 'Salvando…' : 'Salvar'),
                  ),
                ),
              ], cor: kAlnPrimary),
              _secao(
                '⚔ Tarefas Vitais da semana',
                [
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Text(
                            '${i + 1}. ',
                            style: alnText(13.5, weight: FontWeight.w800, color: kAlnGold),
                          ),
                          Expanded(
                            child: Text(
                              s.vitais.length > i && s.vitais[i] != null ? '${s.vitais[i]!['titulo']}' : '— definir',
                              style: alnText(
                                13.5,
                                color: s.vitais.length > i && s.vitais[i] != null ? Colors.white : kAlnTextSec,
                              ),
                            ),
                          ),
                          if (s.vitais.length > i && s.vitais[i]?['feita'] == true)
                            const Icon(Icons.check_circle_rounded, color: _verde, size: 18),
                        ],
                      ),
                    ),
                  Text(s.s('statusVital') ?? '', style: alnText(12, color: kAlnTextSec)),
                ],
                acao: IconButton(
                  icon: const Icon(Icons.edit_rounded, color: Colors.white, size: 18),
                  onPressed: _escolherVitais,
                ),
              ),
              secaoMetasCiclo(
                '🎯 Metas da semana',
                s.metas,
                onPlanner: () => context.push('/alinhamento/metas-planner'),
                destaque: const ['processo'],
              ),
              Text('📊 Métricas da semana', style: alnText(15, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, c) {
                  final col = c.maxWidth >= 620 ? 3 : 2;
                  final w = (c.maxWidth - (col - 1) * 8) / col;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (t, v, sub) in metricas)
                        SizedBox(
                          width: w,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: _card(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t, style: alnText(11, color: kAlnTextSec)),
                                Text(v, style: alnText(14.5, weight: FontWeight.w800)),
                                if (sub.isNotEmpty) Text(sub, style: alnText(10.5, color: kAlnTextSec)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),

              // ── Corrente de Maus Hábitos / Anti-Hábitos ──
              _secao(
                '⛓️ Corrente de Maus Hábitos (Anti-Hábitos)',
                [
                  if (s.correnteMausHabitos.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: kAlnSurfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Text('🛡️', style: TextStyle(fontSize: 20)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Nenhum mau hábito monitorado nesta semana. Cadastre anti-hábitos para acompanhar sua corrente de dias limpos.',
                              style: alnText(12.5, color: kAlnTextSec),
                            ),
                          ),
                          TextButton(
                            onPressed: () => context.push('/alinhamento/habitos/novo'),
                            child: const Text('+ Anti-Hábito'),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Text(
                      'Não quebre a corrente! Cada elo representa um dia de vitória (dia limpo) contra seus vícios e impulsos.',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 12),
                    for (final hab in s.correnteMausHabitos) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: kAlnSurfaceAlt,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: hab['correnteIntacta'] == true
                                ? const Color(0xFF10B981).withValues(alpha: 0.5)
                                : const Color(0xFFEF4444).withValues(alpha: 0.3),
                          ),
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
                                      Text(
                                        '${hab['titulo'] ?? ''}',
                                        style: alnText(14.5, weight: FontWeight.w800),
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          Text(
                                            hab['correnteIntacta'] == true
                                                ? '🔗 Corrente Intacta'
                                                : '💥 Elo Quebrado',
                                            style: alnText(
                                              11.5,
                                              weight: FontWeight.w700,
                                              color: hab['correnteIntacta'] == true
                                                  ? const Color(0xFF34D399)
                                                  : const Color(0xFFF87171),
                                            ),
                                          ),
                                          Text(
                                            ' · ${hab['diasLimpos'] ?? 0}/${hab['diasPassados'] ?? 0} dias limpos',
                                            style: alnText(11.5, color: kAlnTextSec),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1F2937),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: const Color(0xFF374151)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text('🔥', style: TextStyle(fontSize: 12)),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${hab['streakAtual'] ?? 0} dias limpos',
                                        style: alnText(12, weight: FontWeight.w800, color: const Color(0xFFF59E0B)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (hab['gatilhoRecaida'] != null && '${hab['gatilhoRecaida']}'.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                '⚠️ Gatilho: ${hab['gatilhoRecaida']}',
                                style: alnText(11.5, color: const Color(0xFFFCA5A5)),
                              ),
                            ],
                            if (hab['comoEvitar'] != null && '${hab['comoEvitar']}'.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                '🛡️ Defesa: ${hab['comoEvitar']}',
                                style: alnText(11.5, color: const Color(0xFF93C5FD)),
                              ),
                            ],
                            const SizedBox(height: 12),
                            // Os 7 Elos da Semana
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                for (final (idx, d) in ((hab['dias'] as List?) ?? const []).indexed) ...[
                                  Expanded(
                                    child: Column(
                                      children: [
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: d['futuro'] == true
                                                ? Colors.white10
                                                : d['resistido'] == true
                                                    ? const Color(0xFF10B981)
                                                    : const Color(0xFFEF4444),
                                            border: Border.all(
                                              color: d['futuro'] == true
                                                  ? Colors.white24
                                                  : d['resistido'] == true
                                                      ? const Color(0xFF34D399)
                                                      : const Color(0xFFF87171),
                                              width: 1.5,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Icon(
                                            d['futuro'] == true
                                                ? Icons.hourglass_empty_rounded
                                                : d['resistido'] == true
                                                    ? Icons.shield_rounded
                                                    : Icons.close_rounded,
                                            size: 16,
                                            color: d['futuro'] == true ? kAlnTextSec : Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${d['diaSemana'] ?? ''}',
                                          style: alnText(
                                            10.5,
                                            weight: FontWeight.w600,
                                            color: d['resistido'] == true ? Colors.white : kAlnTextSec,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (idx < 6)
                                    Container(
                                      width: 8,
                                      height: 3,
                                      color: (((hab['dias'] as List)[idx]['resistido'] == true) &&
                                              ((hab['dias'] as List)[idx + 1]['resistido'] == true))
                                          ? const Color(0xFF10B981)
                                          : Colors.white24,
                                    ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
                cor: const Color(0xFF10B981),
              ),

              _secao('🏛 Pilares (1-10) · ${s.s('statusPilares') ?? ''}', [
                for (final p in s.pilares)
                  Row(
                    children: [
                      SizedBox(width: 150, child: Text('${p['emoji'] ?? ''} ${p['nome']}', style: alnText(13))),
                      Expanded(
                        child: Slider(
                          value: ((p['nota'] as num?) ?? 5).toDouble().clamp(1, 10),
                          min: 1,
                          max: 10,
                          divisions: 9,
                          activeColor: p['nota'] == null ? kAlnTextSec : kAlnPrimary,
                          label: '${p['nota'] ?? '—'}',
                          onChanged: (_) {},
                          onChangeEnd: (v) => _salvar({
                            'pilaresNotas': {p['_id']: v.round()},
                          }),
                        ),
                      ),
                      SizedBox(
                        width: 26,
                        child: Text(_v(p['nota'] as num?), style: alnText(13, weight: FontWeight.w800)),
                      ),
                    ],
                  ),
                if (s.pilares.isEmpty)
                  Text('Crie seus Pilares da Vida para avaliá-los.', style: alnText(12.5, color: kAlnTextSec)),
              ]),
              Row(
                children: [
                  Expanded(
                    child: Text('🧭 Estrutura da revisão semanal', style: alnText(16, weight: FontWeight.w800)),
                  ),
                  Text(
                    '${prog['feitos'] ?? 0}/${prog['total'] ?? 0}',
                    style: alnText(14, weight: FontWeight.w900, color: _corSemana),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _secao(
                '1. Batalhas Vitais Vencidas Essa Semana ⚔',
                [
                  if (s.batalhas.isEmpty)
                    Text('Nenhuma batalha vital vencida ainda.', style: alnText(13, color: kAlnTextSec)),
                  for (final b in s.batalhas)
                    Text('⚔ ${_ddmm(b['feitaEm'] as String?)} · ${b['titulo']}', style: alnText(13)),
                ],
                cor: kAlnGold,
                acao: TextButton(onPressed: () => context.push('/alinhamento/acao'), child: const Text('Ver 🔎')),
              ),
              for (final sec in secoes)
                _secao('${sec['n']}. ${sec['titulo']} ${sec['emoji']}', [
                  if (sec['itens'] is List)
                    for (final it in (sec['itens'] as List)) _item(Map<String, dynamic>.from(it as Map)),
                  if (sec['grupos'] is List)
                    for (final g in (sec['grupos'] as List)) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 2),
                        child: Text(
                          '${(g as Map)['titulo']}',
                          style: alnText(13, weight: FontWeight.w700, color: _corSemana),
                        ),
                      ),
                      for (final it in (g['itens'] as List)) _item(Map<String, dynamic>.from(it as Map)),
                    ],
                  if (sec['chave'] == 'metricas') ...[
                    for (final (i, e) in s.metricasExtra.indexed)
                      Row(
                        children: [
                          Checkbox(
                            value: e['feito'] == true,
                            activeColor: _verde,
                            onChanged: (v) {
                              final lista = [...s.metricasExtra];
                              lista[i] = {...e, 'feito': v == true};
                              _salvar({'metricasExtra': lista});
                            },
                          ),
                          Expanded(child: Text('${e['texto']}', style: alnText(13))),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close_rounded, size: 16, color: kAlnTextSec),
                            onPressed: () => _salvar({
                              'metricasExtra': [...s.metricasExtra]..removeAt(i),
                            }),
                          ),
                        ],
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _novaMetrica,
                            style: alnText(13),
                            decoration: alnInputDecoration(hint: '+ outra métrica para revisar'),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_rounded, color: _corSemana),
                          onPressed: () {
                            final t = _novaMetrica.text.trim();
                            if (t.isEmpty) return;
                            _novaMetrica.clear();
                            _salvar({
                              'metricasExtra': [
                                ...s.metricasExtra,
                                {'texto': t, 'feito': false},
                              ],
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ]),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _corSemana, minimumSize: const Size.fromHeight(50)),
                onPressed: _concluir,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Planejamento concluído · criar nova semana'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
