import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/planos.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const kCorPlanos = Color(0xFF22C55E);
const _laranja = Color(0xFFE8913A);

String _dia(DateTime? d) =>
    d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
String _api(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

void invalidarDiario(WidgetRef ref) {
  ref.invalidate(diarioProvider);
  ref.invalidate(diarioSemanaProvider);
  ref.invalidate(checklistPlanoProvider);
}

/// Projetos: "Qual(is) pilar(es) da sua vida você vai focar AGORA?"
class FocoAgoraPainel extends ConsumerWidget {
  const FocoAgoraPainel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(focoAgoraProvider).valueOrNull;
    if (f == null || (f.pilares.isEmpty && f.semPilar.isEmpty)) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCorPlanos.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kCorPlanos.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '🎯 Foco AGORA',
            style: alnText(15, weight: FontWeight.w800, color: kCorPlanos),
          ),
          Text('Qual(is) pilar(es) da sua vida você vai focar agora?', style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 8),
          for (final p in f.pilares)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${p.icone ?? '🏛️'} ${p.titulo}', style: alnText(13.5, weight: FontWeight.w700)),
                  for (final pl in p.planos)
                    InkWell(
                      onTap: () => context.push('/alinhamento/projetos/${pl.id}'),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 18, top: 2),
                        child: Text(
                          '${pl.foco ? '🎯 ' : ''}${pl.icone ?? '✅'} ${pl.titulo}'
                          '${(pl.porQueAgora ?? '').isNotEmpty ? ' — ${pl.porQueAgora}' : ''}',
                          style: alnText(12.5, color: const Color(0xFFD1D5DB)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (f.semPilar.isNotEmpty)
            Text('Sem pilar: ${f.semPilar.map((s) => s.titulo).join(', ')}', style: alnText(12, color: kAlnTextSec)),
          for (final a in f.alertas)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(a, style: alnText(12, color: _laranja)),
            ),
        ],
      ),
    );
  }
}

/// Projeto: checklist dos 4 requisitos do plano de ação + noção de esforço do deadline.
class ChecklistPlanoCard extends ConsumerWidget {
  final String projectId;
  const ChecklistPlanoCard({super.key, required this.projectId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(checklistPlanoProvider(projectId)).valueOrNull;
    if (c == null) return const SizedBox.shrink();
    final cor = c.completude >= 100 ? kCorPlanos : (c.completude >= 60 ? kAlnGold : _laranja);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cor.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('✅ Plano de ação', style: alnText(15, weight: FontWeight.w800)),
              ),
              Text(
                '${c.completude}%',
                style: alnText(15, weight: FontWeight.w900, color: cor),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final i in c.itens)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${i.ok ? '✔️' : '⬜'} ${i.label}',
                    style: alnText(12.5, color: i.ok ? Colors.white : kAlnTextSec),
                  ),
                  if (!i.ok)
                    Padding(
                      padding: const EdgeInsets.only(left: 22),
                      child: Text(i.dica, style: alnText(11.5, color: _laranja)),
                    ),
                ],
              ),
            ),
          const Divider(color: kAlnBorder, height: 20),
          Text('🚨 Noção de esforço', style: alnText(13, weight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(
            'O deadline não é cobrança: é uma noção aproximada de tempo, esforço e dinheiro.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 6),
          Text(c.mensagem, style: alnText(12.5)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text('🗓 ${c.tarefasAbertas} tarefa(s) abertas', style: alnText(12, color: kAlnTextSec)),
              Text(
                '⏱ ${_num(c.horasFeitas)}h feitas${c.horasEstimadas != null ? ' de ~${_num(c.horasEstimadas!)}h' : ''}',
                style: alnText(12, color: kAlnTextSec),
              ),
              if (c.orcamento != null)
                Text(
                  '💰 R\$ ${_num(c.investido ?? 0)} de ~R\$ ${_num(c.orcamento!)}',
                  style: alnText(12, color: kAlnTextSec),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RegistroTile extends StatelessWidget {
  final RegistroDiario r;
  final Map<String, FatorPerformance> fatores;
  final VoidCallback onTap;
  const _RegistroTile({required this.r, required this.fatores, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final linhas = <String>[
      if ((r.olhos ?? '').isNotEmpty) '👀 ${r.olhos}',
      if ((r.visaoEntusiasmo ?? '').isNotEmpty) '🔥 ${r.visaoEntusiasmo}',
      if ((r.realMotivo ?? '').isNotEmpty) '🎯 ${r.realMotivo}',
      if ((r.obstaculos ?? '').isNotEmpty) '🧱 ${r.obstaculos}',
      for (final e in r.palavras.entries) '${fatores[e.key]?.nome ?? 'Fator'}: ${e.value}',
    ];
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '📓 ${_dia(r.dia)}${(r.titulo ?? '').isNotEmpty ? ' · ${r.titulo}' : ''}'
              '${r.horas != null ? ' · ${_num(r.horas!)}h' : ''}',
              style: alnText(13.5, weight: FontWeight.w700),
            ),
            if (r.projeto != null || r.tarefa != null)
              Text(
                [
                  if (r.projeto != null) '${r.projetoIcone ?? '✅'} ${r.projeto}',
                  if (r.tarefa != null) '⚔️ ${r.tarefa}',
                ].join(' · '),
                style: alnText(11.5, color: kAlnTextSec),
              ),
            for (final l in linhas.take(4))
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  l,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(12.5, color: const Color(0xFFD1D5DB)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Projeto: últimos registros do Diário de Performance.
class DiarioProjetoSecao extends ConsumerWidget {
  final String projectId;
  const DiarioProjetoSecao({super.key, required this.projectId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final regs = ref.watch(diarioProvider(projectId)).valueOrNull ?? const <RegistroDiario>[];
    final fatores = {for (final f in ref.watch(fatoresProvider).valueOrNull ?? const <FatorPerformance>[]) f.id: f};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AlnSecaoTitulo(titulo: 'Diário de Performance', emoji: '📈', cor: kCorPlanos, fontSize: 18),
        const SizedBox(height: 6),
        Text(
          'Avalie o processo, não o resultado — em palavras, depois da performance.',
          style: alnText(12.5, color: kAlnTextSec),
        ),
        const SizedBox(height: 10),
        for (final r in regs.take(5))
          _RegistroTile(r: r, fatores: fatores, onTap: () => context.push('/alinhamento/diario/${r.id}')),
        TextButton.icon(
          icon: const Icon(Icons.edit_note_rounded),
          label: const Text('Registrar performance'),
          onPressed: () async {
            await context.push('/alinhamento/diario/novo?projeto=$projectId');
            invalidarDiario(ref);
          },
        ),
      ],
    );
  }
}

/// Revisão semanal: os diários da semana e o que soltar (não controlo).
class DiarioSemanaSecao extends ConsumerWidget {
  const DiarioSemanaSecao({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(diarioSemanaProvider).valueOrNull;
    if (d == null) return const SizedBox.shrink();
    final fatores = {for (final f in ref.watch(fatoresProvider).valueOrNull ?? const <FatorPerformance>[]) f.id: f};
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '📓 Diário de Performance da semana · ${_num(d.horas)}h registradas',
            style: alnText(13, weight: FontWeight.w800),
          ),
          if (d.alerta != null) Text(d.alerta!, style: alnText(12, color: _laranja)),
          const SizedBox(height: 6),
          for (final r in d.registros.take(5))
            _RegistroTile(r: r, fatores: fatores, onTap: () => context.push('/alinhamento/diario/${r.id}')),
          if (d.naoControlo.isNotEmpty)
            Text('🍃 Solte (não controlo): ${d.naoControlo.join(' · ')}', style: alnText(12, color: kAlnTextSec)),
          TextButton(
            onPressed: () async {
              await context.push('/alinhamento/diario/novo');
              invalidarDiario(ref);
            },
            child: const Text('+ Registrar performance'),
          ),
        ],
      ),
    );
  }
}

/// Avisa, enquanto você escreve, quando a avaliação fala só de resultados.
class ProcessoNaoResultadoAviso extends StatelessWidget {
  final List<TextEditingController> controllers;
  const ProcessoNaoResultadoAviso({super.key, required this.controllers});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge(controllers),
    builder: (context, _) {
      final texto = controllers.map((c) => c.text).join(' ');
      if (!falaSoDeResultados(texto)) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          '📈 Sua avaliação fala só de resultados. Grandes performadores avaliam o processo: '
          'compromisso, energia, qualidade da execução, foco no presente…',
          style: alnText(12, color: _laranja),
        ),
      );
    },
  );
}

/// Todos os registros do Diário de Performance.
class DiarioScreen extends ConsumerWidget {
  const DiarioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(diarioProvider(null));
    final fatores = {for (final f in ref.watch(fatoresProvider).valueOrNull ?? const <FatorPerformance>[]) f.id: f};
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Diário de Performance', style: alnText(17, weight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Gráfico de Mensuração de Performance',
            icon: const Icon(Icons.grid_view_rounded, color: kCorPlanos),
            onPressed: () => context.push('/alinhamento/fatores'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCorPlanos,
        icon: const Icon(Icons.edit_note_rounded),
        label: const Text('Registrar'),
        onPressed: () async {
          await context.push('/alinhamento/diario/novo');
          invalidarDiario(ref);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(diarioProvider(null))),
        data: (regs) => AlnCentro(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Text(
                'Os dados operacionais da mente não são números, mas imagens e palavras. Registre quantitativo '
                '(horas) e qualitativo (como você pensou e performou) ao mesmo tempo — sempre depois, nunca durante.',
                style: alnText(13, color: kAlnTextSec).copyWith(height: 1.45),
              ),
              const SizedBox(height: 14),
              if (regs.isEmpty) Text('Nenhum registro ainda.', style: alnText(13.5)),
              for (final r in regs)
                _RegistroTile(
                  r: r,
                  fatores: fatores,
                  onTap: () async {
                    await context.push('/alinhamento/diario/${r.id}');
                    invalidarDiario(ref);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Novo registro / edição do Diário de Performance.
class DiarioFormScreen extends ConsumerWidget {
  final String? registroId;
  final String? projectId;
  final String? taskId;
  final String? titulo;
  const DiarioFormScreen({super.key, this.registroId, this.projectId, this.taskId, this.titulo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fatores = ref.watch(fatoresProvider);
    final regs = registroId == null ? const AsyncValue<List<RegistroDiario>>.data([]) : ref.watch(diarioProvider(null));
    if (fatores.isLoading || regs.isLoading) {
      return const Scaffold(
        backgroundColor: kAlnBackground,
        body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
      );
    }
    RegistroDiario? r;
    for (final x in regs.valueOrNull ?? const <RegistroDiario>[]) {
      if (x.id == registroId) r = x;
    }
    return _DiarioForm(
      registro: r,
      fatores: fatores.valueOrNull ?? const [],
      projectId: projectId,
      taskId: taskId,
      titulo: titulo,
    );
  }
}

class _DiarioForm extends ConsumerStatefulWidget {
  final RegistroDiario? registro;
  final List<FatorPerformance> fatores;
  final String? projectId;
  final String? taskId;
  final String? titulo;
  const _DiarioForm({required this.registro, required this.fatores, this.projectId, this.taskId, this.titulo});

  @override
  ConsumerState<_DiarioForm> createState() => _DiarioFormState();
}

class _DiarioFormState extends ConsumerState<_DiarioForm> {
  RegistroDiario? get _r => widget.registro;
  late DateTime _diaSel = _r?.dia ?? DateTime.now();
  late final _titulo = TextEditingController(text: _r?.titulo ?? widget.titulo);
  late final _horas = TextEditingController(text: _r?.horas == null ? '' : _num(_r!.horas!));
  late final _nota = TextEditingController(text: _r?.nota);
  late final Map<String, TextEditingController> _perguntas = {
    'olhos': TextEditingController(text: _r?.olhos),
    'visaoEntusiasmo': TextEditingController(text: _r?.visaoEntusiasmo),
    'realMotivo': TextEditingController(text: _r?.realMotivo),
    'obstaculos': TextEditingController(text: _r?.obstaculos),
  };
  late final Map<String, TextEditingController> _palavras = {
    for (final f in widget.fatores.where((f) => f.quadrante.controlavel))
      f.id: TextEditingController(text: _r?.palavras[f.id]),
  };
  late final String? _projectId = _r?.projectId ?? widget.projectId;
  late final String? _taskId = _r?.taskId ?? widget.taskId;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    if (_r == null) _sugerirHoras();
  }

  Future<void> _sugerirHoras() async {
    try {
      final h = await ref
          .read(alinhamentoRepositoryProvider)
          .horasSugeridas(dia: _api(_diaSel), projectId: _projectId, taskId: _taskId);
      if (mounted && h > 0 && _horas.text.isEmpty) setState(() => _horas.text = _num(h));
    } catch (_) {}
  }

  @override
  void dispose() {
    for (final c in [_titulo, _horas, _nota, ..._perguntas.values, ..._palavras.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarDiario({
        'id': ?_r?.id,
        'dia': _api(_diaSel),
        'projectId': _projectId,
        'taskId': _taskId,
        'titulo': _titulo.text.trim(),
        'horas': double.tryParse(_horas.text.trim().replaceAll(',', '.')),
        for (final e in _perguntas.entries) e.key: e.value.text.trim(),
        'palavras': {for (final e in _palavras.entries) e.key: e.value.text.trim()},
        'nota': _nota.text.trim(),
      });
      invalidarDiario(ref);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _excluir() async {
    await ref.read(alinhamentoRepositoryProvider).excluirDiario(_r!.id);
    invalidarDiario(ref);
    if (mounted) context.pop();
  }

  Widget _campo(TextEditingController c, String label, {String? hint}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: c,
      minLines: 1,
      maxLines: 5,
      textCapitalization: TextCapitalization.sentences,
      style: alnText(14),
      decoration: alnInputDecoration(label: label, hint: hint),
    ),
  );

  Widget _fatores(String titulo, Iterable<FatorPerformance> lista) {
    if (lista.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: alnText(13, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final f in lista)
          _campo(_palavras[f.id]!, '${f.quadrante.emoji} ${f.nome}', hint: 'Uma palavra, uma imagem, uma frase'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final controlaveis = widget.fatores.where((f) => f.quadrante.controlavel);
    final soltar = widget.fatores.where((f) => !f.quadrante.controlavel).map((f) => f.nome).toList();
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          _r == null ? 'Registrar performance' : 'Registro do diário',
          style: alnText(17, weight: FontWeight.w800),
        ),
        actions: [
          if (_r != null)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: _excluir,
            ),
        ],
      ),
      body: AlnCentro(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            Text(
              '✍️ Escreva depois da performance, nunca durante. Avalie só o que você controla.',
              style: alnText(12.5, color: kAlnTextSec),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: kAlnBorder),
                  ),
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(_dia(_diaSel)),
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _diaSel,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (d != null) setState(() => _diaSel = d);
                  },
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _horas,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: alnText(14),
                    decoration: alnInputDecoration(label: '⏱ Horas dedicadas'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _campo(_titulo, 'Performance específica (opcional)', hint: 'Ex: Gravação do vídeo, reunião com investidor'),
            const SizedBox(height: 4),
            Text(
              'Qualitativo — em palavras',
              style: alnText(15, weight: FontWeight.w800, color: kCorPlanos),
            ),
            const SizedBox(height: 10),
            for (final (chave, pergunta) in kPerguntasDiario) _campo(_perguntas[chave]!, pergunta),
            ProcessoNaoResultadoAviso(controllers: [..._perguntas.values]),
            const SizedBox(height: 12),
            _fatores('🔧 Fatores que preciso trabalhar', controlaveis.where((f) => !f.domino)),
            _fatores(
              '⭐ Fatores que já domino (manter é tão importante quanto melhorar)',
              controlaveis.where((f) => f.domino),
            ),
            TextButton.icon(
              icon: const Icon(Icons.grid_view_rounded, size: 16),
              label: const Text('Editar fatores (Gráfico de Mensuração)'),
              onPressed: () => context.push('/alinhamento/fatores'),
            ),
            if (soltar.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('🍃 Não avalie — solte: ${soltar.join(' · ')}', style: alnText(12, color: kAlnTextSec)),
            ],
            const SizedBox(height: 12),
            _campo(_nota, '📝 Nota livre'),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kCorPlanos, minimumSize: const Size.fromHeight(48)),
              onPressed: _salvando ? null : _salvar,
              child: Text(_salvando ? 'Salvando…' : 'Salvar registro'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gráfico de Mensuração de Performance: avalie apenas o que você controla.
class FatoresScreen extends ConsumerWidget {
  const FatoresScreen({super.key});

  Future<void> _editar(BuildContext context, WidgetRef ref, Quadrante q, [FatorPerformance? f]) async {
    final nome = await alnEditarTexto(context, titulo: '${q.emoji} ${q.label}', texto: f?.nome ?? '');
    if (nome == null) return;
    final repo = ref.read(alinhamentoRepositoryProvider);
    try {
      if (nome.isEmpty && f != null) {
        await repo.excluirFator(f.id);
      } else if (nome.isNotEmpty) {
        await repo.salvarFator({'id': ?f?.id, 'nome': nome, 'quadrante': q.api, 'estado': f?.estado});
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    ref.invalidate(fatoresProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(fatoresProvider);
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Mensuração de Performance', style: alnText(17, weight: FontWeight.w800)),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(fatoresProvider)),
        data: (fatores) => AlnCentro(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              Text(
                'Avalie apenas as coisas que você pode controlar. Faça um brainstorm dos fatores que afetam o seu '
                'sucesso — dentro de você, interpessoais e fora do seu controle.',
                style: alnText(13, color: kAlnTextSec).copyWith(height: 1.45),
              ),
              const SizedBox(height: 16),
              for (final q in Quadrante.values) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text('${q.emoji} ${q.label}', style: alnText(15, weight: FontWeight.w800)),
                    ),
                    IconButton(
                      tooltip: 'Adicionar fator',
                      icon: const Icon(Icons.add_rounded, color: kCorPlanos),
                      onPressed: () => _editar(context, ref, q),
                    ),
                  ],
                ),
                Text(q.descricao, style: alnText(12, color: kAlnTextSec)),
                const SizedBox(height: 6),
                for (final f in fatores.where((f) => f.quadrante == q))
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                    decoration: BoxDecoration(
                      color: kAlnSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _editar(context, ref, q, f),
                            child: Text(f.nome, style: alnText(13.5)),
                          ),
                        ),
                        if (q.controlavel)
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            selected: f.domino,
                            showCheckmark: false,
                            label: Text(f.domino ? '⭐ Domino' : '🔧 Trabalhar'),
                            onSelected: (_) async {
                              await ref.read(alinhamentoRepositoryProvider).salvarFator({
                                'id': f.id,
                                'nome': f.nome,
                                'quadrante': q.api,
                                'estado': f.domino ? 'trabalhar' : 'domino',
                              });
                              ref.invalidate(fatoresProvider);
                            },
                          ),
                        IconButton(
                          tooltip: 'Excluir',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close_rounded, size: 16, color: kAlnTextSec),
                          onPressed: () async {
                            await ref.read(alinhamentoRepositoryProvider).excluirFator(f.id);
                            ref.invalidate(fatoresProvider);
                          },
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
