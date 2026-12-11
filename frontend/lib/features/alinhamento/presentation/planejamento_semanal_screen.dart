import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/semana.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

// Planejamento Semanal com Camadas de Priorização 🎯 — ajuste o foco usando prioridade singular por camadas.
// Ordem de agendamento (de dentro para fora): 0 urgentes · 1 não negociáveis · 2 tarefa central · 3 vitais · 4 livres.

const _verde = Color(0xFF10B981);
const _semanaCurta = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
const _rotuloCamada = {
  'urgente': '🚨 Urgente',
  'nao_negociavel': '💎 Não negociável',
  'central': '🏆 Central',
  'vital': '✅ Vital',
  'livre': '⏳ Livre',
};

Color _cor(String camada) => Color(kCoresCamadaSemana[camada] ?? 0xFF64748B);

String _ddmm(String iso) => iso.length < 10 ? iso : '${iso.substring(8, 10)}/${iso.substring(5, 7)}';

String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

BoxDecoration _card({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

class PlanejamentoSemanalScreen extends ConsumerStatefulWidget {
  final String semana;
  const PlanejamentoSemanalScreen({super.key, this.semana = ''});

  @override
  ConsumerState<PlanejamentoSemanalScreen> createState() => _PlanejamentoSemanalScreenState();
}

class _PlanejamentoSemanalScreenState extends ConsumerState<PlanejamentoSemanalScreen> {
  late String _semana = widget.semana;

  Future<void> _acao(String nome, Map<String, dynamic> dados, {String? ok}) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia(nome, {
        'inicio': _semana.isEmpty ? null : _semana,
        ...dados,
      });
      ref.invalidate(planejamentoSemanalProvider);
      ref.invalidate(zonaAcaoProvider);
      if (ok != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _concluirTarefa(String id) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).marcarHoje(id, true);
      ref.invalidate(planejamentoSemanalProvider);
      ref.invalidate(zonaAcaoProvider);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<String?> _escolherDia(PlanejamentoSemanal p, {String titulo = 'Qual dia?'}) => showModalBottomSheet<String>(
    context: context,
    backgroundColor: kAlnSurface,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(titulo, style: alnText(15, weight: FontWeight.w700)),
          ),
          for (var i = 0; i < p.dias.length; i++)
            ListTile(
              enabled: p.dias[i].compareTo(p.hoje) >= 0,
              title: Text('${_semanaCurta[i]} · ${_ddmm(p.dias[i])}', style: alnText(14)),
              onTap: () => Navigator.pop(ctx, p.dias[i]),
            ),
        ],
      ),
    ),
  );

  Future<void> _novoBloco(PlanejamentoSemanal p, String camada) async {
    final dia = await _escolherDia(p, titulo: camada == 'central' ? '🏆 Bloco da Tarefa Central' : '⏳ Bloco livre');
    if (dia == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: camada == 'central' ? 8 : 16, minute: 0),
    );
    if (t == null || !mounted) return;
    await _acao('agendarBloco', {
      'dia': dia,
      'horario': _hhmm(t),
      'minutos': camada == 'central' ? 90 : 60,
      'camada': camada,
    });
  }

  Future<void> _definirCentral(PlanejamentoSemanal p) async {
    final titulo = TextEditingController();
    final resultado = TextEditingController(text: p.resultadoCentral);
    String? escolhida = p.central?.id;
    String? metaId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('🏆 Tarefa Central da semana', style: alnText(17, weight: FontWeight.w700)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Prioridade singular: se você só pudesse entregar UMA coisa nesta semana, qual tornaria o resto mais fácil ou desnecessário?',
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: resultado,
                    maxLines: 2,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: 'Principal resultado que quero entregar'),
                  ),
                  const SizedBox(height: 12),
                  Text('Escolha entre as candidatas', style: alnText(13, weight: FontWeight.w600)),
                  for (final c in [?p.central, ...p.candidatas.take(12)])
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        escolhida == c.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                        color: escolhida == c.id ? _cor('central') : kAlnTextSec,
                      ),
                      onTap: () => setD(() {
                        escolhida = c.id;
                        titulo.clear();
                      }),
                      title: Text(c.titulo, style: alnText(13.5)),
                      subtitle: c.contexto == null ? null : Text(c.contexto!, style: alnText(11, color: kAlnTextSec)),
                    ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: titulo,
                    style: alnText(14),
                    onChanged: (v) => setD(() => escolhida = v.trim().isEmpty ? escolhida : null),
                    decoration: alnInputDecoration(label: '…ou escreva uma nova'),
                  ),
                  if (titulo.text.trim().isNotEmpty && p.metasFoco.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final m in p.metasFoco)
                          ChoiceChip(
                            selected: metaId == m.id,
                            showCheckmark: false,
                            label: Text('🎯 ${m.titulo}'),
                            onSelected: (s) => setD(() => metaId = s ? m.id : null),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Definir')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _acao('definirTarefaCentral', {
        if (titulo.text.trim().isNotEmpty) 'titulo': titulo.text.trim() else 'taskId': escolhida,
        'resultado': resultado.text.trim(),
        'goalId': metaId,
      }, ok: '🏆 Tarefa Central definida. Agora agende os blocos dela.');
    }
  }

  Future<void> _definirVitais(PlanejamentoSemanal p) async {
    final sel = <String, String?>{for (final v in p.vitais) v.id: v.dataPrevista};
    final opcoes = [...p.vitais, ...p.candidatas.where((c) => c.id != p.central?.id)];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('✅ Tarefas Vitais da semana (${sel.length}/5)', style: alnText(17, weight: FontWeight.w700)),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Importantes, gerenciadas na semana. Dê um dia a cada uma.',
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 8),
                  for (final c in opcoes)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Checkbox(
                            value: sel.containsKey(c.id),
                            onChanged: (v) => setD(() {
                              if (v == true && sel.length < 5) {
                                sel[c.id] = c.dataPrevista != null && p.dias.contains(c.dataPrevista)
                                    ? c.dataPrevista
                                    : null;
                              } else {
                                sel.remove(c.id);
                              }
                            }),
                          ),
                          Expanded(child: Text(c.titulo, style: alnText(13.5))),
                          if (sel.containsKey(c.id))
                            DropdownButton<String>(
                              value: sel[c.id],
                              hint: Text('dia', style: alnText(12, color: kAlnTextSec)),
                              dropdownColor: kAlnSurface,
                              underline: const SizedBox.shrink(),
                              items: [
                                for (var i = 0; i < p.dias.length; i++)
                                  DropdownMenuItem(
                                    value: p.dias[i],
                                    child: Text(_semanaCurta[i], style: alnText(13)),
                                  ),
                              ],
                              onChanged: (v) => setD(() => sel[c.id] = v),
                            ),
                        ],
                      ),
                    ),
                  if (opcoes.isEmpty)
                    Text(
                      'Sem candidatas: marque tarefas como vitais ou ligue-as a planos e metas em foco.',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _acao('definirVitaisSemana', {
        'itens': [
          for (final e in sel.entries) {'id': e.key, 'dia': e.value},
        ],
      });
    }
  }

  Future<void> _naoNegociavel(PlanejamentoSemanal p, {NaoNegociavel? h, String? habitoId, String? tituloHabito}) async {
    final dias = <int>{...(h?.diasFixos ?? '0,1,2,3,4').split(',').where((x) => x.isNotEmpty).map(int.parse)};
    TimeOfDay? hora = h?.horario == null
        ? null
        : TimeOfDay(hour: int.parse(h!.horario!.split(':')[0]), minute: int.parse(h.horario!.split(':')[1]));
    final ok = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('💎 ${h?.titulo ?? tituloHabito}', style: alnText(17, weight: FontWeight.w700)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Agende primeiro, de segunda a sexta. Não negociável não se remarca.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  children: [
                    for (var i = 0; i < 7; i++)
                      FilterChip(
                        selected: dias.contains(i),
                        showCheckmark: false,
                        label: Text(_semanaCurta[i]),
                        onSelected: (s) => setD(() => s ? dias.add(i) : dias.remove(i)),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final t = await showTimePicker(
                      context: ctx,
                      initialTime: hora ?? const TimeOfDay(hour: 6, minute: 30),
                    );
                    if (t != null) setD(() => hora = t);
                  },
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text(hora == null ? 'Definir horário' : 'Horário: ${_hhmm(hora!)}'),
                ),
              ],
            ),
          ),
          actions: [
            if (h != null)
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'remover'),
                child: const Text('Deixar de ser não negociável'),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'salvar'), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (ok == null) return;
    final lista = dias.toList()..sort();
    await _acao('marcarNaoNegociavel', {
      'id': h?.id ?? habitoId,
      'naoNegociavel': ok == 'salvar',
      if (ok == 'salvar' && lista.isNotEmpty) 'diasFixos': lista.join(','),
      if (ok == 'salvar' && hora != null) 'horario': _hhmm(hora!),
    });
  }

  Future<void> _novaSecundaria() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('⏳ Tarefa secundária', style: alnText(17, weight: FontWeight.w700)),
        content: TextField(
          controller: c,
          style: alnText(14),
          decoration: alnInputDecoration(hint: 'Fica para os blocos livres'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Adicionar')),
        ],
      ),
    );
    if (ok == true && c.text.trim().isNotEmpty) await _acao('classificarSecundaria', {'titulo': c.text.trim()});
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(planejamentoSemanalProvider(_semana));
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🎯 Planejamento Semanal', style: alnText(18, weight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Ciclos de revisão',
            icon: const Icon(Icons.track_changes_rounded, color: Colors.white),
            onPressed: () => context.push('/alinhamento/revisao'),
          ),
          IconButton(
            tooltip: 'Semanas',
            icon: const Icon(Icons.view_week_rounded, color: Colors.white),
            onPressed: () => context.push('/alinhamento/semanas'),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
        ),
        data: (p) => RefreshIndicator(
          color: kAlnPrimary,
          onRefresh: () async => ref.invalidate(planejamentoSemanalProvider),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 48),
            children: [
              AlnCentro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Semana ${_ddmm(p.inicio)} – ${_ddmm(p.fim)}${p.planejado ? ' · ✅ planejada' : ''}',
                            style: alnText(14, weight: FontWeight.w700),
                          ),
                        ),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: '', label: Text('Esta')),
                            ButtonSegment(value: 'proxima', label: Text('Próxima')),
                          ],
                          selected: {_semana},
                          showSelectedIcon: false,
                          onSelectionChanged: (v) => setState(() => _semana = v.first),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ajuste o foco usando prioridade singular por camadas: agende de dentro para fora.',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 14),
                    _Alvo(p: p),
                    const SizedBox(height: 16),
                    _Indicadores(p: p),
                    const SizedBox(height: 20),
                    if (p.refinamentos.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: _card(borda: const Color(0xFFA855F7).withValues(alpha: 0.55)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('📈 Refinamentos a aplicar nesta semana', style: alnText(14, weight: FontWeight.w800)),
                            Text(
                              'Vindos do Ciclo de Resultados (etapa 4 → 1).',
                              style: alnText(11.5, color: kAlnTextSec),
                            ),
                            for (final r in p.refinamentos)
                              CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                value: false,
                                onChanged: (_) => _acao('decidirRefinamento', {
                                  'id': r.id,
                                  'status': 'aplicado',
                                }, ok: '📈 Refinamento aplicado'),
                                title: Text(r.texto, style: alnText(13)),
                              ),
                          ],
                        ),
                      ),
                    // ── 0 · Urgentes ──
                    _Camada(
                      p: p,
                      chave: 'urgente',
                      acao: null,
                      children: [
                        if (p.urgentes.isEmpty)
                          Text(
                            '✨ Nada urgente. Mente tranquila para a tarefa central.',
                            style: alnText(13, color: kAlnTextSec),
                          ),
                        for (final u in p.urgentes)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(u.titulo, style: alnText(13.5, weight: FontWeight.w600)),
                                      Text(
                                        [
                                          if (u.prazo != null)
                                            (u.prazo!.compareTo(p.hoje) < 0
                                                ? 'atrasada desde ${_ddmm(u.prazo!)}'
                                                : 'vence ${_ddmm(u.prazo!)}'),
                                          ?u.contexto,
                                        ].join(' · '),
                                        style: alnText(11.5, color: kAlnTextSec),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  color: kAlnSurface,
                                  icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
                                  onSelected: (a) => a == 'feito'
                                      ? _concluirTarefa(u.id)
                                      : _acao('resolverUrgente', {'id': u.id, 'acao': a}),
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'feito',
                                      child: Text('✅ Resolvi agora', style: alnText(13.5)),
                                    ),
                                    PopupMenuItem(
                                      value: 'hoje',
                                      child: Text('📅 Resolver hoje', style: alnText(13.5)),
                                    ),
                                    PopupMenuItem(
                                      value: 'renegociar',
                                      child: Text('↪️ Renegociar (+7 dias)', style: alnText(13.5)),
                                    ),
                                    PopupMenuItem(
                                      value: 'eliminar',
                                      child: Text('🗑 Eliminar', style: alnText(13.5)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    // ── 1 · Não negociáveis ──
                    _Camada(
                      p: p,
                      chave: 'nao_negociavel',
                      acao: p.habitos.isEmpty
                          ? null
                          : PopupMenuButton<String>(
                              color: kAlnSurface,
                              tooltip: 'Marcar hábito',
                              icon: const Icon(Icons.add_circle_outline_rounded, color: Colors.white),
                              onSelected: (id) => _naoNegociavel(
                                p,
                                habitoId: id,
                                tituloHabito: p.habitos.firstWhere((h) => h.id == id).titulo,
                              ),
                              itemBuilder: (_) => [
                                for (final h in p.habitos)
                                  PopupMenuItem(
                                    value: h.id,
                                    child: Text(h.titulo, style: alnText(13.5)),
                                  ),
                              ],
                            ),
                      children: [
                        if (p.naoNegociaveis.isEmpty)
                          Text(
                            'Marque seus hábitos valiosos como não negociáveis (botão +).',
                            style: alnText(13, color: kAlnTextSec),
                          ),
                        for (final h in p.naoNegociaveis)
                          InkWell(
                            onTap: () => _naoNegociavel(p, h: h),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(h.titulo, style: alnText(13.5, weight: FontWeight.w600)),
                                        Text(
                                          '${h.horario ?? '⚠️ sem horário'} · ${(h.diasFixos ?? '0,1,2,3,4').split(',').where((x) => x.isNotEmpty).map((d) => _semanaCurta[int.parse(d)]).join(' ')}',
                                          style: alnText(11.5, color: h.horario == null ? kAlnGold : kAlnTextSec),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${h.feitosAteHoje}/${h.ateHoje}',
                                    style: alnText(13, weight: FontWeight.w800, color: _cor('nao_negociavel')),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    // ── 2 · Tarefa Central ──
                    _Camada(
                      p: p,
                      chave: 'central',
                      acao: IconButton(
                        tooltip: 'Definir',
                        icon: const Icon(Icons.edit_rounded, color: Colors.white),
                        onPressed: () => _definirCentral(p),
                      ),
                      children: [
                        InkWell(
                          onTap: () => context.push('/alinhamento/trimestre'),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              p.projetosFocoTrimestre.isEmpty
                                  ? '📅 Nenhum projeto com foco nesta semana no Planejamento Trimestral (toque para planejar).'
                                  : '📅 Foco do trimestre${p.semanaTrimestre != null ? ' (S${p.semanaTrimestre}/12)' : ''}: '
                                        '${p.projetosFocoTrimestre.map((x) => '${x.icone ?? '✅'} ${x.titulo}').join(' · ')}',
                              style: alnText(12, color: kAlnTextSec),
                            ),
                          ),
                        ),
                        if (p.central == null)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: _cor('central')),
                            onPressed: () => _definirCentral(p),
                            icon: const Icon(Icons.emoji_events_rounded),
                            label: const Text('Escolher a Tarefa Central'),
                          )
                        else ...[
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${p.central!.feita ? '✅ ' : ''}${p.central!.titulo}',
                                  style: alnText(15, weight: FontWeight.w800),
                                ),
                              ),
                              if (!p.central!.feita)
                                TextButton(
                                  onPressed: () => _concluirTarefa(p.central!.id),
                                  child: const Text('Entregue'),
                                ),
                            ],
                          ),
                          if (p.resultadoCentral != null)
                            Text('Resultado: ${p.resultadoCentral}', style: alnText(12.5, color: kAlnTextSec)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final b in p.blocosCentral)
                                InputChip(
                                  selected: b.feito,
                                  showCheckmark: true,
                                  label: Text(
                                    '${_semanaCurta[p.dias.indexOf(b.dia).clamp(0, 6)]} ${b.horario ?? ''} · ${b.minutos}min',
                                  ),
                                  onSelected: (s) => _acao('marcarBlocoSemana', {'id': b.id, 'feito': s}),
                                  onDeleted: () => _acao('removerBloco', {'id': b.id}),
                                ),
                              ActionChip(
                                avatar: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('Bloco'),
                                onPressed: () => _novoBloco(p, 'central'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                    // ── 3 · Vitais ──
                    _Camada(
                      p: p,
                      chave: 'vital',
                      acao: IconButton(
                        tooltip: 'Escolher',
                        icon: const Icon(Icons.checklist_rounded, color: Colors.white),
                        onPressed: () => _definirVitais(p),
                      ),
                      children: [
                        if (p.vitais.isEmpty)
                          Text('Escolha até 5 vitais e dê um dia a cada uma.', style: alnText(13, color: kAlnTextSec)),
                        for (final v in p.vitais)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Icon(
                                  v.feita ? Icons.check_circle_rounded : Icons.circle_outlined,
                                  size: 18,
                                  color: v.feita ? _verde : kAlnTextSec,
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(v.titulo, style: alnText(13.5))),
                                Text(
                                  v.dataPrevista != null && p.dias.contains(v.dataPrevista)
                                      ? _semanaCurta[p.dias.indexOf(v.dataPrevista!)]
                                      : '⚠️ sem dia',
                                  style: alnText(12, color: kAlnTextSec),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    // ── 4 · Secundárias / blocos livres ──
                    _Camada(
                      p: p,
                      chave: 'secundaria',
                      acao: IconButton(
                        tooltip: 'Nova secundária',
                        icon: const Icon(Icons.add_circle_outline_rounded, color: Colors.white),
                        onPressed: _novaSecundaria,
                      ),
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final b in p.blocosLivres)
                              InputChip(
                                label: Text(
                                  '${_semanaCurta[p.dias.indexOf(b.dia).clamp(0, 6)]} ${b.horario ?? ''} · ${b.minutos}min',
                                ),
                                onDeleted: () => _acao('removerBloco', {'id': b.id}),
                              ),
                            ActionChip(
                              avatar: const Icon(Icons.add_rounded, size: 16),
                              label: const Text('Bloco livre'),
                              onPressed: () => _novoBloco(p, 'livre'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        for (final s in p.secundarias)
                          Row(
                            children: [
                              Icon(
                                s.feita ? Icons.check_circle_rounded : Icons.hourglass_empty_rounded,
                                size: 16,
                                color: kAlnTextSec,
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(s.titulo, style: alnText(13))),
                              if (!s.feita)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.check_rounded, size: 18, color: kAlnTextSec),
                                  onPressed: () => _concluirTarefa(s.id),
                                ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text('🗓 Grade da semana', style: alnText(16, weight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    _Grade(p: p, onMarcarBloco: (id, feito) => _acao('marcarBlocoSemana', {'id': id, 'feito': feito})),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: kAlnPrimary,
                        minimumSize: const Size.fromHeight(50),
                      ),
                      onPressed: () =>
                          _acao('concluirPlanejamento', {}, ok: '🎯 Semana planejada. Foco na Tarefa Central!'),
                      icon: const Icon(Icons.flag_rounded),
                      label: Text(p.planejado ? 'Atualizar planejamento' : 'Concluir planejamento da semana'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Camada extends StatelessWidget {
  final PlanejamentoSemanal p;
  final String chave;
  final Widget? acao;
  final List<Widget> children;
  const _Camada({required this.p, required this.chave, required this.acao, required this.children});

  @override
  Widget build(BuildContext context) {
    final c = p.camadas.firstWhere((x) => x.chave == chave, orElse: () => CamadaSemana(0, chave, '•', chave, ''));
    final passo = p.passos.where((x) => x.chave == chave).firstOrNull;
    final cor = _cor(chave);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: _card(borda: cor.withValues(alpha: 0.55)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.22),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
            ),
            child: Row(
              children: [
                Icon(
                  passo?.ok == true ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: passo?.ok == true ? _verde : Colors.white70,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${c.n}. ${c.titulo} ${c.emoji}', style: alnText(14.5, weight: FontWeight.w800)),
                      Text(c.regra, style: alnText(11.5, color: Colors.white70)),
                    ],
                  ),
                ),
                ?acao,
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
          ),
        ],
      ),
    );
  }
}

// Alvo: círculos concêntricos (de fora para dentro: secundárias → vitais → central → não negociáveis).
class _Alvo extends StatelessWidget {
  final PlanejamentoSemanal p;
  const _Alvo({required this.p});

  @override
  Widget build(BuildContext context) {
    final nn = p.ind('naoNegociaveis');
    final central = p.ind('central');
    final vitais = p.ind('vitais');
    final camadas = [
      ('secundaria', 1.0, '⏳ Secundárias', '${p.blocosLivres.length} bloco(s) livre(s)', Colors.black87),
      ('vital', 0.79, '✅ Vitais', '${vitais['feitas'] ?? 0}/${vitais['total'] ?? 0}', Colors.white),
      ('central', 0.6, '🏆 Central', '${central['feitos'] ?? 0}/${central['blocos'] ?? 0} blocos', Colors.white),
      ('nao_negociavel', 0.42, '💎 Não negociáveis', '${nn['feitos'] ?? 0}/${nn['esperados'] ?? 0}', Colors.white),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final tam = c.maxWidth.clamp(260.0, 380.0);
        return Center(
          child: SizedBox(
            width: tam,
            height: tam,
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (final (chave, f, _, _, _) in camadas)
                  Container(
                    width: tam * f,
                    height: tam * f,
                    decoration: BoxDecoration(
                      color: chave == 'secundaria' ? const Color(0xFFFEF3C7) : _cor(chave),
                      shape: BoxShape.circle,
                      border: chave == 'secundaria' ? Border.all(color: _cor('secundaria'), width: 2) : null,
                    ),
                  ),
                for (final (chave, f, titulo, sub, corTxt) in camadas)
                  Positioned(
                    top: chave == 'nao_negociavel' ? null : tam * (1 - f) / 2 + 8,
                    child: IgnorePointer(
                      child: Column(
                        children: [
                          Text(
                            titulo,
                            style: alnText(chave == 'nao_negociavel' ? 13 : 12, weight: FontWeight.w800, color: corTxt),
                          ),
                          Text(sub, style: alnText(10.5, color: corTxt.withValues(alpha: 0.8))),
                        ],
                      ),
                    ),
                  ),
                if (p.urgentes.isNotEmpty)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: _cor('urgente'), borderRadius: BorderRadius.circular(12)),
                      child: Text('🚨 ${p.urgentes.length}', style: alnText(12, weight: FontWeight.w800)),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Indicadores extends StatelessWidget {
  final PlanejamentoSemanal p;
  const _Indicadores({required this.p});

  @override
  Widget build(BuildContext context) {
    final nn = p.ind('naoNegociaveis');
    final central = p.ind('central');
    final vitais = p.ind('vitais');
    final sec = p.ind('secundarias');
    final urg = p.ind('urgentes');
    final itens = [
      (
        '💎',
        'Não negociáveis',
        nn['pct'] == null ? '—' : '${nn['pct']}%',
        '${nn['feitos'] ?? 0}/${nn['esperados'] ?? 0} até hoje',
      ),
      (
        '🏆',
        'Tarefa Central',
        central['entregue'] == true ? 'Entregue' : '${central['feitos'] ?? 0}/${central['blocos'] ?? 0}',
        'blocos cumpridos',
      ),
      ('✅', 'Vitais', '${vitais['feitas'] ?? 0}/${vitais['total'] ?? 0}', 'concluídas'),
      (
        '⏳',
        'Secundárias',
        '${sec['minutos'] ?? 0} min',
        sec['dentroDosLivres'] == true ? 'dentro dos blocos livres' : 'passou dos blocos livres',
      ),
      (
        '🚨',
        'Urgências',
        '${urg['abertas'] ?? 0}',
        '${urg['resolvidasNoLimite'] ?? 0} resolvidas no limite (muitas = pouco planejamento)',
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final col = c.maxWidth >= 620 ? 3 : 2;
        final w = (c.maxWidth - (col - 1) * 10) / col;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (emoji, titulo, valor, sub) in itens)
              SizedBox(
                width: w,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: _card(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$emoji $titulo', style: alnText(12, color: kAlnTextSec)),
                      Text(valor, style: alnText(18, weight: FontWeight.w900)),
                      Text(sub, style: alnText(10.5, color: kAlnTextSec)),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Grade extends StatelessWidget {
  final PlanejamentoSemanal p;
  final void Function(String id, bool feito) onMarcarBloco;
  const _Grade({required this.p, required this.onMarcarBloco});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 360,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: p.grade.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final g = p.grade[i];
        return Container(
          width: 150,
          padding: const EdgeInsets.all(8),
          decoration: _card(borda: g.hoje ? kAlnPrimary : null),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_semanaCurta[i]} ${_ddmm(g.dia)}',
                style: alnText(13, weight: FontWeight.w800, color: g.hoje ? kAlnPrimary : Colors.white),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView(
                  children: [
                    for (final it in g.itens)
                      GestureDetector(
                        onTap: it.blocoId == null ? null : () => onMarcarBloco(it.blocoId!, !it.feito),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: _cor(it.camada).withValues(alpha: it.feito ? 0.18 : 0.35),
                            borderRadius: BorderRadius.circular(8),
                            border: Border(left: BorderSide(color: _cor(it.camada), width: 3)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${it.horario ?? ''} ${_rotuloCamada[it.camada] ?? ''}',
                                style: alnText(9.5, color: Colors.white70),
                              ),
                              Text(
                                '${it.feito ? '✓ ' : ''}${it.titulo}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: alnText(11.5, color: it.feito ? Colors.white60 : Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (g.itens.isEmpty) Text('—', style: alnText(12, color: kAlnTextSec)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
