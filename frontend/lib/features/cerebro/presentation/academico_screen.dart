import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/cerebro_repository.dart';
import '../data/pclr.dart';
import 'cer_widgets.dart';
import 'cerebro_theme.dart';
import 'pclr_screen.dart';

// Vida Acadêmica 🧑‍🎓: um dos destinos do fluxograma PCLR. Disciplinas ligam-se a tópicos; com prova em até
// 7 dias, os conceitos desses tópicos entram com prioridade na revisão espaçada.

String _fmtData(String? iso) {
  if (iso == null || iso.length < 10) return 'sem data';
  return '${iso.substring(8, 10)}/${iso.substring(5, 7)}';
}

String _num(double? v) => v == null ? '—' : (v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1));

class VidaAcademicaScreen extends ConsumerWidget {
  const VidaAcademicaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(vidaAcademicaProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('🧑‍🎓 Vida Acadêmica', style: TextStyle(color: Colors.white)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCerPrimary,
        onPressed: () => abrirDisciplina(context, null),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Disciplina'),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) => RefreshIndicator(
          color: kCerPrimary,
          onRefresh: () async => invalidarPclr(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              if (d.proximas.isNotEmpty) ...[
                const SecaoTitulo('Próximas avaliações', icon: Icons.event_rounded),
                for (final a in d.proximas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${_fmtData(a.data)} · ${rotuloDe(kTiposAvaliacao, a.tipo)} ${a.titulo} — ${a.disciplina ?? ''}',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                const SizedBox(height: 16),
              ],
              if (d.disciplinas.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Text(
                    'Cadastre suas disciplinas e ligue cada uma aos tópicos do Segundo Cérebro. Quando uma prova estiver'
                    ' perto, a revisão espaçada puxa esses conceitos primeiro.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kCerTextSec),
                  ),
                ),
              for (final disc in d.disciplinas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _DisciplinaCard(disc: disc),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

void abrirDisciplina(BuildContext context, Disciplina? disc) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: kCerSurface,
  builder: (_) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: _DisciplinaForm(disc: disc),
  ),
);

class _DisciplinaCard extends ConsumerWidget {
  final Disciplina disc;
  const _DisciplinaCard({required this.disc});

  @override
  Widget build(BuildContext context, WidgetRef ref) => CerCard(
    onTap: () => abrirDisciplina(context, disc),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                disc.nome,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
            if (disc.media != null)
              Text(
                'média ${_num(disc.media)}',
                style: TextStyle(
                  color: disc.media! >= 7 ? const Color(0xFF10B981) : const Color(0xFFFBBF24),
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        Text(
          [
            rotuloDe(kStatusDisciplina, disc.status),
            if (disc.tipo != null) rotuloDe(kTiposDisciplina, disc.tipo),
            ?disc.instituicao,
            ?disc.periodo,
          ].join(' · '),
          style: const TextStyle(color: kCerTextSec, fontSize: 12),
        ),
        if (disc.modoProva) ...[
          const SizedBox(height: 6),
          Text(
            '🔥 Modo prova: ${disc.proxima!.titulo} em ${disc.diasProxima} dia(s) — conceitos dos tópicos priorizados na revisão.',
            style: const TextStyle(color: Color(0xFFFBBF24), fontSize: 12.5),
          ),
          TextButton(onPressed: () => context.push('/cerebro/revisar'), child: const Text('Revisar agora')),
        ],
        if (disc.topicos.isNotEmpty) ...[const SizedBox(height: 6), TopicosTocaveis(topicos: disc.topicos)],
        const SizedBox(height: 8),
        for (final a in disc.avaliacoes)
          InkWell(
            onTap: () => abrirAvaliacao(context, ref, disc.id, a),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${rotuloDe(kTiposAvaliacao, a.tipo)} ${a.titulo} · ${_fmtData(a.data)}'
                      '${a.peso != null ? ' · peso ${_num(a.peso)}' : ''}',
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                    ),
                  ),
                  Text(
                    a.nota == null ? 'pendente' : '${_num(a.nota)}/${_num(a.notaMax ?? 10)}',
                    style: const TextStyle(color: kCerTextSec, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => abrirAvaliacao(context, ref, disc.id, null),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Prova / trabalho'),
          ),
        ),
      ],
    ),
  );
}

class _DisciplinaForm extends ConsumerStatefulWidget {
  final Disciplina? disc;
  const _DisciplinaForm({this.disc});

  @override
  ConsumerState<_DisciplinaForm> createState() => _DisciplinaFormState();
}

class _DisciplinaFormState extends ConsumerState<_DisciplinaForm> {
  Disciplina? get d => widget.disc;
  late final _nome = TextEditingController(text: d?.nome);
  late final _inst = TextEditingController(text: d?.instituicao);
  late final _periodo = TextEditingController(text: d?.periodo);
  late final _prof = TextEditingController(text: d?.professor);
  late String? _tipo = d?.tipo ?? 'faculdade';
  late String _status = d?.status ?? 'cursando';
  late final List<String> _topicos = [...?d?.topicos];
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_nome, _inst, _periodo, _prof]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_nome.text.trim().isEmpty) {
      showCerSnack(context, 'Dê um nome à disciplina.', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).salvarDisciplina({
        'id': ?d?.id,
        'nome': _nome.text.trim(),
        'instituicao': _inst.text.trim(),
        'periodo': _periodo.text.trim(),
        'professor': _prof.text.trim(),
        'tipo': _tipo,
        'status': _status,
        'topicos': _topicos,
      });
      invalidarPclr(ref);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  Widget _chips(List<(String, String)> opcoes, String? atual, ValueChanged<String> onSel) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (api, label) in opcoes)
        ChoiceChip(selected: atual == api, showCheckmark: false, label: Text(label), onSelected: (_) => onSel(api)),
    ],
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            d == null ? 'Nova disciplina' : 'Disciplina',
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nome,
            style: cerTxt,
            decoration: cerDec('Nome', hint: 'Ex: Cálculo I'),
          ),
          const SizedBox(height: 10),
          TextField(controller: _inst, style: cerTxt, decoration: cerDec('Instituição')),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _periodo,
                  style: cerTxt,
                  decoration: cerDec('Período', hint: '2026.2'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(controller: _prof, style: cerTxt, decoration: cerDec('Professor(a)')),
              ),
            ],
          ),
          cerSecao('Tipo'),
          _chips(kTiposDisciplina, _tipo, (v) => setState(() => _tipo = v)),
          cerSecao('Status'),
          _chips(kStatusDisciplina, _status, (v) => setState(() => _status = v)),
          cerSecao('💬 Tópicos da disciplina (ligam aos conceitos)'),
          TopicosEditor(topicos: _topicos),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary, minimumSize: const Size.fromHeight(48)),
            onPressed: _salvando ? null : _salvar,
            child: Text(_salvando ? 'Salvando…' : 'Salvar'),
          ),
          if (d != null)
            TextButton(
              onPressed: () async {
                await ref.read(cerebroRepositoryProvider).excluirDisciplina(d!.id);
                invalidarPclr(ref);
                if (context.mounted) Navigator.of(context).pop();
              },
              child: const Text('Excluir disciplina', style: TextStyle(color: Color(0xFFF87171))),
            ),
        ],
      ),
    ),
  );
}

Future<void> abrirAvaliacao(BuildContext context, WidgetRef ref, String disciplinaId, Avaliacao? a) async {
  final titulo = TextEditingController(text: a?.titulo);
  final data = TextEditingController(text: a?.data);
  final peso = TextEditingController(text: a?.peso == null ? '' : _num(a!.peso));
  final nota = TextEditingController(text: a?.nota == null ? '' : _num(a!.nota));
  final notaMax = TextEditingController(text: _num(a?.notaMax ?? 10));
  var tipo = a?.tipo ?? 'prova';
  final salvar = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        backgroundColor: kCerSurface,
        title: Text(a == null ? 'Nova avaliação' : 'Avaliação', style: const TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titulo,
                style: cerTxt,
                decoration: cerDec('Título', hint: 'Ex: P1'),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (api, label) in kTiposAvaliacao)
                    ChoiceChip(
                      selected: tipo == api,
                      showCheckmark: false,
                      label: Text(label),
                      onSelected: (_) => setD(() => tipo = api),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: data,
                readOnly: true,
                style: cerTxt,
                decoration: cerDec('Data'),
                onTap: () async {
                  final hoje = DateTime.now();
                  final p = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.tryParse(data.text) ?? hoje,
                    firstDate: DateTime(hoje.year - 2),
                    lastDate: DateTime(hoje.year + 3),
                  );
                  if (p != null) {
                    data.text = '${p.year}-${p.month.toString().padLeft(2, '0')}-${p.day.toString().padLeft(2, '0')}';
                  }
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: peso,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: cerTxt,
                      decoration: cerDec('Peso'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: nota,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: cerTxt,
                      decoration: cerDec('Nota'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: notaMax,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: cerTxt,
                      decoration: cerDec('Máx.'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          if (a != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'excluir'),
              child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'salvar'), child: const Text('Salvar')),
        ],
      ),
    ),
  );
  try {
    final repo = ref.read(cerebroRepositoryProvider);
    if (salvar == 'excluir' && a != null) {
      await repo.excluirAvaliacao(a.id);
    } else if (salvar == 'salvar') {
      await repo.salvarAvaliacao({
        'id': ?a?.id,
        'disciplinaId': disciplinaId,
        'titulo': titulo.text.trim(),
        'tipo': tipo,
        'data': data.text.trim().isEmpty ? null : data.text.trim(),
        'peso': peso.text.trim(),
        'nota': nota.text.trim(),
        'notaMax': notaMax.text.trim(),
      });
    } else {
      return;
    }
    invalidarPclr(ref);
  } catch (e) {
    if (context.mounted) showCerSnack(context, erroAmigavel(e), erro: true);
  }
}
