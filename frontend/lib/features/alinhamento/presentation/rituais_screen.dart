import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/alinhamento_repository.dart';
import '../data/rotina.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'rotina_widgets.dart';

String _dia(DateTime? d) =>
    d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// Rotinas de pré-performance (rituais mentais): preparam a mente para executar no máximo potencial.
class RituaisScreen extends ConsumerWidget {
  const RituaisScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(rituaisProvider);
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Rituais de pré-performance', style: alnText(17, weight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCorRotina,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo ritual'),
        onPressed: () async {
          await context.push('/alinhamento/rituais/novo');
          ref.invalidate(rituaisProvider);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Text(e.toString(), style: alnText(14, color: kAlnTextSec)),
        ),
        data: (rituais) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            Text(
              'O objetivo de uma rotina é mover-se suavemente para a execução — menos contagem regressiva, mais '
              'dança de aquecimento. Uma boa rotina reduz a avaliação e te leva a agir imediatamente.',
              style: alnText(13, color: kAlnTextSec).copyWith(height: 1.45),
            ),
            const SizedBox(height: 16),
            if (rituais.isEmpty)
              Text(
                'Nenhum ritual ainda. Crie o seu respondendo às 6 perguntas — não importa o quão bobo pareça, '
                'se coloca sua cabeça onde precisa estar.',
                style: alnText(13.5),
              ),
            for (final r in rituais)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: r.ativo ? kCorRotina.withValues(alpha: 0.35) : kAlnBorder),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    await context.push('/alinhamento/rituais/${r.id}');
                    ref.invalidate(rituaisProvider);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(r.icone ?? '🎬', style: const TextStyle(fontSize: 22)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                r.titulo,
                                style: alnText(
                                  15,
                                  weight: FontWeight.w800,
                                  color: r.ativo ? Colors.white : kAlnTextSec,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Executar ritual',
                              icon: const Icon(Icons.play_circle_fill_rounded, color: kCorRotina, size: 30),
                              onPressed: () => context.push('/alinhamento/rituais/${r.id}/executar'),
                            ),
                          ],
                        ),
                        if ((r.destino ?? '').isNotEmpty)
                          Text('🧭 ${r.destino}', style: alnText(12.5, color: kAlnTextSec)),
                        const SizedBox(height: 6),
                        Text(
                          '${r.passos.length} passo(s) · ${r.execucoes} execução(ões) · '
                          '${r.prontaPct == null ? 'sem avaliações' : 'mente pronta ${r.prontaPct}%'} · '
                          '${r.ligadas} tarefa(s)/hábito(s)',
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                        if (r.alerta != null) ...[
                          const SizedBox(height: 4),
                          Text('⚠️ ${r.alerta}', style: alnText(12, color: const Color(0xFFE8913A))),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Criação/edição pelas 6 perguntas + passos curtos do ritual. Ao editar, mostra o histórico.
class RitualFormScreen extends ConsumerWidget {
  final String? ritualId;
  const RitualFormScreen({super.key, this.ritualId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ritualId == null) return const _RitualForm(detalhe: null);
    return ref
        .watch(ritualProvider(ritualId!))
        .when(
          loading: () => const Scaffold(
            backgroundColor: kAlnBackground,
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: Center(
              child: Text(e.toString(), style: alnText(14, color: kAlnTextSec)),
            ),
          ),
          data: (d) => _RitualForm(detalhe: d),
        );
  }
}

class _RitualForm extends ConsumerStatefulWidget {
  final RitualDetalhe? detalhe;
  const _RitualForm({required this.detalhe});

  @override
  ConsumerState<_RitualForm> createState() => _RitualFormState();
}

class _RitualFormState extends ConsumerState<_RitualForm> {
  Ritual? get _r => widget.detalhe?.ritual;
  late final _titulo = TextEditingController(text: _r?.titulo);
  late final _icone = TextEditingController(text: _r?.icone ?? '🎬');
  late final _link = TextEditingController(text: _r?.inspiracaoLink);
  late final Map<String, TextEditingController> _respostas = {
    'destino': TextEditingController(text: _r?.destino),
    'mente': TextEditingController(text: _r?.mente),
    'sentimento': TextEditingController(text: _r?.sentimento),
    'gatilhos': TextEditingController(text: _r?.gatilhos),
    'inspiracao': TextEditingController(text: _r?.inspiracao),
    'pistas': TextEditingController(text: _r?.pistas),
  };
  late final List<(TextEditingController, TextEditingController)> _passos = [
    for (final p in _r?.passos ?? const <PassoRitual>[])
      (TextEditingController(text: p.texto), TextEditingController(text: p.segundos?.toString() ?? '')),
  ];
  late bool _ativo = _r?.ativo ?? true;
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_titulo, _icone, _link, ..._respostas.values]) {
      c.dispose();
    }
    for (final p in _passos) {
      p.$1.dispose();
      p.$2.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_titulo.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dê um nome ao ritual.')));
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarRitual({
        'id': ?_r?.id,
        'titulo': _titulo.text.trim(),
        'icone': _icone.text.trim(),
        'inspiracaoLink': _link.text.trim(),
        for (final e in _respostas.entries) e.key: e.value.text.trim(),
        'passos': [
          for (final p in _passos)
            if (p.$1.text.trim().isNotEmpty) {'texto': p.$1.text.trim(), 'segundos': int.tryParse(p.$2.text.trim())},
        ],
        'ativo': _ativo,
      });
      ref.invalidate(rituaisProvider);
      if (_r != null) ref.invalidate(ritualProvider(_r!.id));
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _excluir() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Excluir ritual?', style: alnText(17, weight: FontWeight.w800)),
        content: Text('O histórico de execuções também será apagado.', style: alnText(14, color: kAlnTextSec)),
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
    await ref.read(alinhamentoRepositoryProvider).excluirRitual(_r!.id);
    ref.invalidate(rituaisProvider);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.detalhe;
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(_r == null ? 'Novo ritual' : 'Editar ritual', style: alnText(17, weight: FontWeight.w800)),
        actions: [
          if (_r != null) ...[
            IconButton(
              tooltip: 'Executar',
              icon: const Icon(Icons.play_circle_fill_rounded, color: kCorRotina),
              onPressed: () => context.push('/alinhamento/rituais/${_r!.id}/executar'),
            ),
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: _excluir,
            ),
          ],
        ],
      ),
      body: AlnCentro(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            Row(
              children: [
                SizedBox(
                  width: 70,
                  child: TextField(
                    controller: _icone,
                    textAlign: TextAlign.center,
                    style: alnText(20),
                    decoration: alnInputDecoration(label: 'Ícone'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _titulo,
                    textCapitalization: TextCapitalization.sentences,
                    style: alnText(15),
                    decoration: alnInputDecoration(label: 'Nome do ritual', hint: 'Ex: Entrar no modo escrita'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'As 6 perguntas',
              style: alnText(15, weight: FontWeight.w800, color: kCorRotina),
            ),
            const SizedBox(height: 4),
            Text(
              'O que quer que te deixe mentalmente pronto para performar em alto nível pode ser uma rotina.',
              style: alnText(12, color: kAlnTextSec),
            ),
            const SizedBox(height: 10),
            for (final (chave, pergunta) in kPerguntasRitual) ...[
              Text(pergunta, style: alnText(13, weight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: _respostas[chave],
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                style: alnText(14),
                decoration: alnInputDecoration(),
              ),
              if (chave == 'inspiracao') ...[
                const SizedBox(height: 6),
                TextField(
                  controller: _link,
                  keyboardType: TextInputType.url,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Link da inspiração (opcional)', hint: 'https://…'),
                ),
              ],
              const SizedBox(height: 14),
            ],
            Text(
              'Passos do ritual',
              style: alnText(15, weight: FontWeight.w800, color: kCorRotina),
            ),
            const SizedBox(height: 4),
            Text(
              'Curtos e em fluxo — sentimento e ritmo, não checklist. Com segundos, o passo avança sozinho.',
              style: alnText(12, color: kAlnTextSec),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < _passos.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Text(
                      '${i + 1}.',
                      style: alnText(13, weight: FontWeight.w700, color: kAlnTextSec),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _passos[i].$1,
                        textCapitalization: TextCapitalization.sentences,
                        style: alnText(14),
                        decoration: alnInputDecoration(hint: 'Ex: 3 respirações profundas'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 70,
                      child: TextField(
                        controller: _passos[i].$2,
                        keyboardType: TextInputType.number,
                        style: alnText(14),
                        decoration: alnInputDecoration(label: 'seg'),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: kAlnTextSec, size: 18),
                      onPressed: () => setState(() {
                        final p = _passos.removeAt(i);
                        p.$1.dispose();
                        p.$2.dispose();
                      }),
                    ),
                  ],
                ),
              ),
            if (_passos.length < 12)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Adicionar passo'),
                  onPressed: () => setState(() => _passos.add((TextEditingController(), TextEditingController()))),
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: kCorRotina,
              value: _ativo,
              title: Text('Ativo', style: alnText(14, weight: FontWeight.w600)),
              onChanged: (v) => setState(() => _ativo = v),
            ),
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kCorRotina, minimumSize: const Size.fromHeight(48)),
              onPressed: _salvando ? null : _salvar,
              child: Text(_salvando ? 'Salvando…' : 'Salvar ritual'),
            ),
            if (d != null) ...[
              const SizedBox(height: 28),
              Text(
                'Mente pronta?',
                style: alnText(15, weight: FontWeight.w800, color: kCorRotina),
              ),
              const SizedBox(height: 4),
              Text(
                d.ritual.prontaPct == null
                    ? 'Execute o ritual para começar o histórico.'
                    : 'Mente pronta em ${d.ritual.prontaPct}% das ${d.ritual.execucoes30} execuções dos últimos 30 dias.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              if (d.ritual.alerta != null)
                Text('⚠️ ${d.ritual.alerta}', style: alnText(12.5, color: const Color(0xFFE8913A))),
              const SizedBox(height: 8),
              for (final h in d.historico)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${h.pronta ? '✅' : '🔁'} ${_dia(h.dia)}${h.tarefa != null ? ' · ${h.tarefa}' : ''}'
                    '${(h.nota ?? '').isNotEmpty ? ' — ${h.nota}' : ''}',
                    style: alnText(12.5),
                  ),
                ),
              if (d.ligadas.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Ligado a', style: alnText(14, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                for (final t in d.ligadas) Text('${t.diaria ? '🔁' : '⚔️'} ${t.titulo}', style: alnText(12.5)),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

enum _Fase { aquecimento, passos, pronta, execucao }

/// Ritual → Execução: aquecimento (intenção + inspiração), passos em fluxo, "mente pronta?" e o foco na tarefa.
class RitualExecucaoScreen extends ConsumerWidget {
  final String ritualId;
  final String? taskId;
  final String? tarefaTitulo;
  const RitualExecucaoScreen({super.key, required this.ritualId, this.taskId, this.tarefaTitulo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(ritualProvider(ritualId))
        .when(
          loading: () => const Scaffold(
            backgroundColor: Colors.black,
            body: Center(child: CircularProgressIndicator(color: kCorRotina)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: Center(
              child: Text(e.toString(), style: alnText(14, color: kAlnTextSec)),
            ),
          ),
          data: (d) => _Execucao(ritual: d.ritual, taskId: taskId, tarefaTitulo: tarefaTitulo),
        );
  }
}

class _Execucao extends ConsumerStatefulWidget {
  final Ritual ritual;
  final String? taskId;
  final String? tarefaTitulo;
  const _Execucao({required this.ritual, this.taskId, this.tarefaTitulo});

  @override
  ConsumerState<_Execucao> createState() => _ExecucaoState();
}

class _ExecucaoState extends ConsumerState<_Execucao> {
  _Fase _fase = _Fase.aquecimento;
  int _passo = 0;
  int _restante = 0;
  int _segundosExecucao = 0;
  Timer? _timer;
  final _nota = TextEditingController();

  Ritual get r => widget.ritual;

  @override
  void dispose() {
    _timer?.cancel();
    _nota.dispose();
    super.dispose();
  }

  void _irPara(int i) {
    _timer?.cancel();
    if (i >= r.passos.length) {
      setState(() => _fase = _Fase.pronta);
      return;
    }
    final seg = r.passos[i].segundos;
    setState(() {
      _fase = _Fase.passos;
      _passo = i;
      _restante = seg ?? 0;
    });
    if (seg != null && seg > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        if (_restante <= 1) {
          _irPara(_passo + 1);
        } else {
          setState(() => _restante -= 1);
        }
      });
    }
  }

  Future<void> _avaliar(bool pronta) async {
    try {
      await ref
          .read(alinhamentoRepositoryProvider)
          .registrarRitual(ritualId: r.id, taskId: widget.taskId, pronta: pronta, nota: _nota.text.trim());
      ref.invalidate(rituaisProvider);
      ref.invalidate(ritualProvider(r.id));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    if (!mounted) return;
    if (!pronta) return;
    if (widget.taskId == null) {
      context.pop();
      return;
    }
    setState(() => _fase = _Fase.execucao);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _segundosExecucao += 1);
    });
  }

  Future<void> _concluirTarefa() async {
    _timer?.cancel();
    try {
      await ref.read(alinhamentoRepositoryProvider).marcarHoje(widget.taskId!, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    ref.invalidate(hojeProvider);
    if (mounted) context.pop();
  }

  Widget _grande(String texto, {double size = 26, Color color = Colors.white}) => Text(
    texto,
    textAlign: TextAlign.center,
    style: alnText(size, weight: FontWeight.w800, color: color).copyWith(height: 1.3),
  );

  Widget _conteudo() {
    switch (_fase) {
      case _Fase.aquecimento:
        return Column(
          key: const ValueKey('aquecimento'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(r.icone ?? '🎬', style: const TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            _grande(r.titulo),
            if (widget.tarefaTitulo != null) ...[
              const SizedBox(height: 6),
              Text('para: ${widget.tarefaTitulo}', style: alnText(14, color: kAlnTextSec)),
            ],
            const SizedBox(height: 24),
            if ((r.destino ?? '').isNotEmpty) Text('🧭 ${r.destino}', textAlign: TextAlign.center, style: alnText(15)),
            if ((r.sentimento ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('🔥 ${r.sentimento}', textAlign: TextAlign.center, style: alnText(15)),
            ],
            if ((r.inspiracao ?? '').isNotEmpty || (r.inspiracaoLink ?? '').isNotEmpty) ...[
              const SizedBox(height: 14),
              if ((r.inspiracao ?? '').isNotEmpty)
                Text(
                  '🎵 ${r.inspiracao}',
                  textAlign: TextAlign.center,
                  style: alnText(14, color: kAlnTextSec),
                ),
              if ((r.inspiracaoLink ?? '').isNotEmpty)
                TextButton.icon(
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Abrir inspiração'),
                  onPressed: () => launchUrl(Uri.parse(r.inspiracaoLink!), mode: LaunchMode.externalApplication),
                ),
            ],
            const SizedBox(height: 28),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kCorRotina, minimumSize: const Size(220, 52)),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(r.passos.isEmpty ? 'Estou no ritmo' : 'Começar'),
              onPressed: () => _irPara(0),
            ),
          ],
        );
      case _Fase.passos:
        final p = r.passos[_passo];
        return Column(
          key: ValueKey('passo$_passo'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${_passo + 1} / ${r.passos.length}', style: alnText(13, color: kAlnTextSec)),
            const SizedBox(height: 18),
            _grande(p.texto, size: 30),
            if ((p.segundos ?? 0) > 0) ...[
              const SizedBox(height: 22),
              _grande('$_restante', size: 44, color: kCorRotina),
            ],
            const SizedBox(height: 32),
            TextButton(
              onPressed: () => _irPara(_passo + 1),
              child: Text(_passo + 1 < r.passos.length ? 'Próximo' : 'Concluir ritual', style: alnText(15)),
            ),
          ],
        );
      case _Fase.pronta:
        return Column(
          key: const ValueKey('pronta'),
          mainAxisSize: MainAxisSize.min,
          children: [
            _grande('Sua mente está pronta?'),
            const SizedBox(height: 8),
            Text(
              'Sem avaliar o ritual — só o sentimento. Se não estiver, não prossiga: refaça ou altere a rotina.',
              textAlign: TextAlign.center,
              style: alnText(13, color: kAlnTextSec),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _nota,
              style: alnText(14),
              decoration: alnInputDecoration(hint: 'Nota rápida (opcional)'),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kCorRotina, minimumSize: const Size(150, 50)),
                  onPressed: () => _avaliar(true),
                  child: Text(widget.taskId != null ? '✅ Pronta — executar' : '✅ Pronta'),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: kAlnBorder),
                    minimumSize: const Size(150, 50),
                  ),
                  onPressed: () async {
                    await _avaliar(false);
                    if (!mounted) return;
                    setState(() {
                      _fase = _Fase.aquecimento;
                      _nota.clear();
                    });
                  },
                  child: const Text('🔁 Ainda não — refazer'),
                ),
                TextButton(
                  onPressed: () async {
                    await _avaliar(false);
                    if (mounted) context.pushReplacement('/alinhamento/rituais/${r.id}');
                  },
                  child: const Text('✏️ Ajustar a rotina'),
                ),
              ],
            ),
          ],
        );
      case _Fase.execucao:
        final m = _segundosExecucao ~/ 60;
        final s = _segundosExecucao % 60;
        return Column(
          key: const ValueKey('execucao'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '⚔️ Execução',
              style: alnText(14, weight: FontWeight.w700, color: kCorRotina),
            ),
            const SizedBox(height: 10),
            _grande(widget.tarefaTitulo ?? 'Tarefa vital'),
            const SizedBox(height: 22),
            _grande('${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}', size: 48, color: kCorRotina),
            const SizedBox(height: 28),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary, minimumSize: const Size(220, 52)),
              icon: const Icon(Icons.check_rounded),
              label: const Text('Concluir tarefa'),
              onPressed: _concluirTarefa,
            ),
            TextButton(onPressed: () => context.pop(), child: const Text('Sair')),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                switchInCurve: Curves.easeOut,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(anim),
                    child: child,
                  ),
                ),
                child: _conteudo(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
