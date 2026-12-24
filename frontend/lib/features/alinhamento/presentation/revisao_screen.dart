import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import '../data/visao.dart' show toApiDate;
import 'meta_processos_widgets.dart' show corRitmo;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'coerencia_widgets.dart';
import 'execucao_widgets.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

final _diaMes = DateFormat('dd/MM', 'pt_BR');

/// "28/09 – 04/10"
String faixaSemana(DateTime inicio, DateTime fim) => '${_diaMes.format(inicio)} – ${_diaMes.format(fim)}';

const kNotasAlinhamento = {
  1: ('😣', 'Perdido'),
  2: ('😕', 'Desviado'),
  3: ('😐', 'Oscilando'),
  4: ('🙂', 'Alinhado'),
  5: ('🔥', 'Inteiro'),
};

/// Revisão semanal guiada de um ID: números da semana → 3 perguntas → nota → foco vira batalha.
class RevisaoScreen extends ConsumerWidget {
  final String identidadeId;
  const RevisaoScreen({super.key, required this.identidadeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(revisaoProvider(identidadeId))
        .when(
          loading: () => const Scaffold(
            backgroundColor: kAlnBackground,
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              iconTheme: const IconThemeData(color: Colors.white),
            ),
            body: FlowErrorView(error: e, onRetry: () => ref.invalidate(revisaoProvider(identidadeId))),
          ),
          data: (c) => _Form(ctx: c),
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  final RevisaoContexto ctx;
  const _Form({required this.ctx});

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _vitoria = TextEditingController(text: widget.ctx.revisao?.vitoria);
  late final _desalinhamento = TextEditingController(text: widget.ctx.revisao?.desalinhamento);
  late final _foco = TextEditingController(text: widget.ctx.revisao?.foco);
  late int? _nota = widget.ctx.revisao?.nota;

  // Os 3 inimigos do Triforce (1 = baixo … 5 = alto).
  late int? _ansiedade = widget.ctx.revisao?.ansiedade;
  late int? _estresse = widget.ctx.revisao?.estresse;
  late int? _procrastinacao = widget.ctx.revisao?.procrastinacao;
  late final _ajuste = TextEditingController(text: widget.ctx.revisao?.ajuste);
  late String? _pilarFoco = widget.ctx.revisao?.pillarFocoId;

  /// Plano da semana: alvo (ou entrega) da próxima semana por meta → cria o ciclo semanal.
  final Map<String, TextEditingController> _planoSemana = {};
  late bool _criarBatalha = !(widget.ctx.revisao?.focoVirouBatalha ?? false);
  bool _diaria = false;
  bool _salvando = false;

  bool get _focoJaVirouBatalha => widget.ctx.revisao?.focoVirouBatalha ?? false;

  @override
  void dispose() {
    _vitoria.dispose();
    _desalinhamento.dispose();
    _foco.dispose();
    _ajuste.dispose();
    for (final c in _planoSemana.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Cria uma meta semanal (ciclo menor) para cada meta com alvo/entrega preenchido.
  Future<int> _criarMetasDaSemana() async {
    final metas = ref.read(metasProvider).valueOrNull?.metas ?? const <Meta>[];
    final ini = widget.ctx.semana.add(const Duration(days: 7));
    final fim = ini.add(const Duration(days: 6));
    final rotulo = faixaSemana(ini, fim);
    final repo = ref.read(alinhamentoRepositoryProvider);
    var n = 0;
    for (final e in _planoSemana.entries) {
      final texto = e.value.text.trim();
      if (texto.isEmpty) continue;
      Meta? m;
      for (final x in metas) {
        if (x.id == e.key) m = x;
      }
      if (m == null) continue;
      final alvo = m.alvo != null ? double.tryParse(texto.replaceAll(',', '.')) : null;
      if (m.alvo != null && (alvo == null || alvo <= 0)) continue;
      await repo.addRegistro('meta', {
        'titulo': m.alvo != null ? 'Semana $rotulo — ${m.titulo}' : 'Semana $rotulo — $texto',
        'ciclo': 'semanal',
        'parentId': m.id,
        'alvo': alvo,
        'unidade': m.unidade,
        'prioridade': m.prioridade?.api,
        'dataAlvo': toApiDate(fim),
      });
      n++;
    }
    return n;
  }

  Future<void> _salvar() async {
    final vazio =
        _vitoria.text.trim().isEmpty &&
        _desalinhamento.text.trim().isEmpty &&
        _foco.text.trim().isEmpty &&
        _ajuste.text.trim().isEmpty &&
        _planoSemana.values.every((c) => c.text.trim().isEmpty) &&
        _nota == null &&
        _ansiedade == null &&
        _estresse == null &&
        _procrastinacao == null;
    if (vazio) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Responda ao menos uma pergunta.')));
      return;
    }
    setState(() => _salvando = true);
    try {
      final c = widget.ctx;
      // A revisão só é gravada se alguma pergunta foi respondida; o plano da semana vale sozinho.
      final temRespostas =
          [_vitoria, _desalinhamento, _foco, _ajuste].any((c) => c.text.trim().isNotEmpty) ||
          _nota != null ||
          _ansiedade != null ||
          _estresse != null ||
          _procrastinacao != null;
      if (temRespostas) {
        await ref
            .read(alinhamentoRepositoryProvider)
            .salvarRevisao(
              c.identidade.id,
              vitoria: _vitoria.text,
              desalinhamento: _desalinhamento.text,
              foco: _foco.text,
              nota: _nota,
              criarBatalha: _criarBatalha && !_focoJaVirouBatalha && _foco.text.trim().isNotEmpty,
              batalhaDiaria: _diaria,
              ajuste: _ajuste.text,
              pillarFocoId: _pilarFoco,
              ansiedade: _ansiedade,
              estresse: _estresse,
              procrastinacao: _procrastinacao,
            );
        ref.invalidate(triforceProvider);
      }
      final criadas = await _criarMetasDaSemana();
      ref.invalidate(identidadeProvider(c.identidade.id));
      ref.invalidate(hojeProvider);
      ref.invalidate(metasProvider);
      if (criadas > 0 && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$criadas meta(s) da próxima semana criada(s) como ciclo semanal.')));
      }
      ref.invalidate(identidadesProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Revisão salva. Semana que vem, mais alinhado. 🧭')));
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ctx;
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Revisão da semana', style: alnText(17, weight: FontWeight.w800)),
            Text(
              '${c.identidade.icone ?? '🧬'} ${c.identidade.titulo} · ${faixaSemana(c.inicio, c.fim)}',
              style: alnText(11.5, color: kAlnTextSec),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          AlnCentro(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  _Passo(numero: 1, titulo: 'Sua semana em números'),
                  _Numeros(resumo: c.resumo),
                  const SizedBox(height: 12),
                  _CoerenciaResumo(coerencia: c.coerencia),
                  const SizedBox(height: 28),
                  _Passo(numero: 2, titulo: 'Olhe para trás'),
                  _Pergunta(
                    pergunta: 'Onde agi como a pessoa que quero ser esta semana?',
                    dica: 'Vitórias, escolhas difíceis, momentos de orgulho.',
                    controller: _vitoria,
                  ),
                  const SizedBox(height: 14),
                  _Pergunta(
                    pergunta: 'Onde me desalinhei — e por quê?',
                    dica: 'Sem julgamento: o que te tirou do caminho? O que vai fazer diferente?',
                    controller: _desalinhamento,
                  ),
                  const SizedBox(height: 18),
                  Text('Quão alinhado você se sentiu?', style: alnText(14.5, weight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final e in kNotasAlinhamento.entries)
                        ChoiceChip(
                          selected: _nota == e.key,
                          onSelected: (sel) => setState(() => _nota = sel ? e.key : null),
                          label: Text('${e.value.$1}  ${e.value.$2}'),
                          labelStyle: alnText(
                            13,
                            weight: FontWeight.w600,
                            color: _nota == e.key ? Colors.white : kAlnTextSec,
                          ),
                          selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                          backgroundColor: kAlnSurface,
                          side: BorderSide(color: _nota == e.key ? kAlnPrimary : kAlnBorder),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text('Os 3 inimigos do Triforce nesta semana', style: alnText(14.5, weight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    '1 = quase nada · 5 = muito. É assim que você descobre se o sistema está funcionando.',
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 10),
                  _EscalaInimigo(
                    label: '😰 Ansiedade',
                    valor: _ansiedade,
                    onChanged: (v) => setState(() => _ansiedade = v),
                  ),
                  _EscalaInimigo(
                    label: '🔥 Estresse',
                    valor: _estresse,
                    onChanged: (v) => setState(() => _estresse = v),
                  ),
                  _EscalaInimigo(
                    label: '🐢 Procrastinação',
                    valor: _procrastinacao,
                    onChanged: (v) => setState(() => _procrastinacao = v),
                  ),
                  const SizedBox(height: 28),
                  _Passo(numero: 3, titulo: 'Equilíbrio da vida'),
                  _EquilibrioPasso(
                    pilarFoco: _pilarFoco,
                    ajuste: _ajuste,
                    onPilar: (id) => setState(() => _pilarFoco = id),
                  ),
                  const SizedBox(height: 28),
                  _Passo(numero: 4, titulo: 'Olhe para frente'),
                  if (c.focoAnterior != null && c.focoAnterior!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        'Foco da semana passada: “${c.focoAnterior}”',
                        style: alnText(12.5, color: kAlnTextSec).copyWith(fontStyle: FontStyle.italic),
                      ),
                    ),
                  _Pergunta(
                    pergunta: 'Qual é a batalha vital mais importante da próxima semana?',
                    dica: 'Uma só. A que, se vencida, faz todo o resto ficar mais fácil.',
                    controller: _foco,
                    linhas: 2,
                  ),
                  if (c.focoSugerido.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final f in c.focoSugerido)
                          ActionChip(
                            label: Text(f, overflow: TextOverflow.ellipsis),
                            labelStyle: alnText(12, color: kAlnTextSec),
                            backgroundColor: kAlnSurface,
                            side: const BorderSide(color: kAlnBorder),
                            avatar: const Text('⚔️'),
                            onPressed: () => setState(() {
                              _foco.text = f;
                              _criarBatalha = false; // já é uma batalha existente
                            }),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 6),
                  if (_focoJaVirouBatalha)
                    Text('✅ Este foco já virou uma batalha vital.', style: alnText(12.5, color: kAlnTextSec))
                  else ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: kAlnPrimary,
                      value: _criarBatalha,
                      title: Text('⚔️ Criar como batalha vital', style: alnText(14, weight: FontWeight.w600)),
                      subtitle: Text(
                        'Aparece na tela Hoje e conta para o ritmo da coerência.',
                        style: alnText(12, color: kAlnTextSec),
                      ),
                      onChanged: (v) => setState(() => _criarBatalha = v),
                    ),
                    if (_criarBatalha)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: kAlnPrimary,
                        value: _diaria,
                        title: Text('🔁 Diária', style: alnText(14, weight: FontWeight.w600)),
                        subtitle: Text('Volta todo dia, com sequência 🔥.', style: alnText(12, color: kAlnTextSec)),
                        onChanged: (v) => setState(() => _diaria = v),
                      ),
                  ],
                  const SizedBox(height: 28),
                  _Passo(numero: 5, titulo: 'Plano da semana'),
                  _PlanoSemana(identidadeId: c.identidade.id, semana: c.semana, controllers: _planoSemana),
                  const SizedBox(height: 28),
                  const _Passo(numero: 6, titulo: 'Plano de batalha'),
                  PlanoBatalhaRevisao(prazoSemana: prazoProximaSemana(c.semana)),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: kAlnPrimary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: _salvando ? null : _salvar,
                      child: _salvando
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(
                              c.revisao == null ? 'Concluir revisão' : 'Atualizar revisão',
                              style: alnText(15, weight: FontWeight.w700),
                            ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Passo extends StatelessWidget {
  final int numero;
  final String titulo;
  const _Passo({required this.numero, required this.titulo});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: kAlnPrimary, shape: BoxShape.circle),
          child: Text('$numero', style: alnText(13, weight: FontWeight.w800)),
        ),
        const SizedBox(width: 10),
        Text(titulo, style: alnText(17, weight: FontWeight.w800)),
      ],
    ),
  );
}

class _Numeros extends StatelessWidget {
  final ResumoSemana resumo;
  const _Numeros({required this.resumo});

  @override
  Widget build(BuildContext context) {
    final r = resumo;
    final h = r.minutos ~/ 60;
    final m = r.minutos % 60;
    final tempo = r.minutos == 0 ? '0' : (h > 0 ? '${h}h${m > 0 ? m.toString().padLeft(2, '0') : ''}' : '${m}min');
    final itens = [
      ('⚔️', '${r.vitaisVencidas}', 'batalhas vitais vencidas'),
      ('📅', '${r.diasComBatalha}/7', 'dias com batalha vital'),
      ('✅', '${r.tarefasVencidas}', 'outras tarefas'),
      ('🎯', '${r.metasAtingidas}', 'metas atingidas'),
      ('🏆', '${r.conquistas + r.marcos}', r.marcos > 0 ? 'conquistas (${r.marcos} marco)' : 'conquistas'),
      ('⏱️', tempo, 'investidos'),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 560 ? 3 : 2;
        const gap = 10.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (emoji, valor, label) in itens)
              Container(
                width: w,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kAlnBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$emoji  $valor', style: alnText(18, weight: FontWeight.w900)),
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

class _CoerenciaResumo extends StatelessWidget {
  final Coerencia coerencia;
  const _CoerenciaResumo({required this.coerencia});

  @override
  Widget build(BuildContext context) {
    final c = coerencia;
    final cor = coerenciaColor(c.indice);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${c.indice}%',
                style: alnText(20, weight: FontWeight.w900, color: cor),
              ),
              const SizedBox(width: 10),
              Text('Coerência agora · ${c.nivel}', style: alnText(13, weight: FontWeight.w700)),
            ],
          ),
          if (c.alertas.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final a in c.alertas.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• ${a.mensagem}', style: alnText(12.5, color: const Color(0xFFD1D5DB))),
              ),
          ],
        ],
      ),
    );
  }
}

class _Pergunta extends StatelessWidget {
  final String pergunta;
  final String dica;
  final TextEditingController controller;
  final int linhas;
  const _Pergunta({required this.pergunta, required this.dica, required this.controller, this.linhas = 4});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(pergunta, style: alnText(14.5, weight: FontWeight.w700)),
      const SizedBox(height: 8),
      TextField(
        controller: controller,
        minLines: linhas,
        maxLines: linhas + 4,
        textCapitalization: TextCapitalization.sentences,
        style: alnText(14),
        decoration: alnInputDecoration(hint: dica),
      ),
    ],
  );
}

/// Passo 3: olhar a vida inteira (não só este ID) e escolher onde reequilibrar.
class _EquilibrioPasso extends ConsumerStatefulWidget {
  final String? pilarFoco;
  final TextEditingController ajuste;
  final ValueChanged<String?> onPilar;
  const _EquilibrioPasso({required this.pilarFoco, required this.ajuste, required this.onPilar});

  @override
  ConsumerState<_EquilibrioPasso> createState() => _EquilibrioPassoState();
}

class _EquilibrioPassoState extends ConsumerState<_EquilibrioPasso> {
  bool _sugerido = false;

  @override
  Widget build(BuildContext context) {
    final dados = ref.watch(pilaresProvider);
    return dados.when(
      loading: () => const LinearProgressIndicator(color: kAlnPrimary, backgroundColor: kAlnBorder),
      error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(pilaresProvider), compact: true),
      data: (d) {
        final v = d.vida;
        // Sugere o pilar mais fraco como foco (uma vez, sem sobrescrever a escolha).
        if (!_sugerido && widget.pilarFoco == null && v?.pilarMaisFraco != null) {
          _sugerido = true;
          WidgetsBinding.instance.addPostFrameCallback((_) => widget.onPilar(v!.pilarMaisFraco!.id));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (v != null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: coerenciaColor(v.indice).withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${v.indice}%',
                          style: alnText(20, weight: FontWeight.w900, color: coerenciaColor(v.indice)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(v.status, style: alnText(13.5, weight: FontWeight.w700)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final r in d.pilares)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 140,
                              child: Text(
                                '${r.pilar.icone ?? '🏛️'} ${r.pilar.titulo}',
                                overflow: TextOverflow.ellipsis,
                                style: alnText(12),
                              ),
                            ),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: r.stats.equilibrioIndice / 100,
                                  minHeight: 6,
                                  backgroundColor: kAlnBorder,
                                  valueColor: AlwaysStoppedAnimation(coerenciaColor(r.stats.equilibrioIndice)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              r.stats.metaSemanalMin == null
                                  ? duracaoMin(r.stats.minutosSemana)
                                  : '${duracaoMin(r.stats.minutosSemana)}/${duracaoMin(r.stats.metaSemanalMin!)}',
                              style: alnText(10.5, color: kAlnTextSec),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            Text('Qual pilar precisa de atenção na próxima semana?', style: alnText(14.5, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final r in d.pilares)
                  ChoiceChip(
                    selected: widget.pilarFoco == r.pilar.id,
                    onSelected: (sel) => widget.onPilar(sel ? r.pilar.id : null),
                    avatar: Text(r.pilar.icone ?? '🏛️'),
                    label: Text(r.pilar.titulo),
                    labelStyle: alnText(
                      12.5,
                      weight: FontWeight.w600,
                      color: widget.pilarFoco == r.pilar.id ? Colors.white : kAlnTextSec,
                    ),
                    selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                    backgroundColor: kAlnSurface,
                    side: BorderSide(color: widget.pilarFoco == r.pilar.id ? kAlnPrimary : kAlnBorder),
                    showCheckmark: false,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Qual ajuste você vai fazer?', style: alnText(14.5, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: widget.ajuste,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              style: alnText(14),
              decoration: alnInputDecoration(
                hint: v?.acaoSugerida ?? 'Ex: trocar 30min de tela por uma caminhada às terças e quintas.',
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Passo 5: para cada meta ativa deste ID (e as em foco), o alvo da próxima semana.
/// Vira uma meta de ciclo semanal dentro da meta — o resultado vital quebrado em processo semanal.
class _PlanoSemana extends ConsumerWidget {
  final String identidadeId;
  final DateTime semana;
  final Map<String, TextEditingController> controllers;
  const _PlanoSemana({required this.identidadeId, required this.semana, required this.controllers});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todas = ref.watch(metasProvider).valueOrNull?.metas ?? const <Meta>[];
    final metas =
        todas
            .where((m) => !m.atingida && m.ciclo != CicloMeta.semanal && (m.identityId == identidadeId || m.foco))
            .toList()
          ..sort((a, b) => (b.foco ? 1 : 0) - (a.foco ? 1 : 0));
    final ini = semana.add(const Duration(days: 7));
    if (metas.isEmpty) {
      return Text(
        'Nenhuma meta ativa deste ID. Crie metas na aba Metas para planejar a semana por elas.',
        style: alnText(12.5, color: kAlnTextSec),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Semana ${faixaSemana(ini, ini.add(const Duration(days: 6)))}: quanto cada meta precisa avançar? '
          'Cada alvo vira uma meta semanal dentro dela.',
          style: alnText(12.5, color: kAlnTextSec),
        ),
        const SizedBox(height: 12),
        for (final m in metas.take(6))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: kAlnSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: m.foco ? kAlnGold.withValues(alpha: 0.4) : kAlnBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (m.foco) const Text('⭐ '),
                      Expanded(
                        child: Text(m.titulo, style: alnText(14, weight: FontWeight.w700)),
                      ),
                      Text('${m.progressoAtual}%', style: alnText(12.5, weight: FontWeight.w900)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (m.calc?.statusRitmo != null)
                        AlnPill(label: m.calc!.statusRitmo!, color: corRitmo(m.calc!.statusRitmo)),
                      for (final p in m.calc?.processos ?? const <ProcessoMeta>[])
                        AlnPill(
                          label: '${p.habito ? '🔁' : '🧠'} ${p.titulo}${p.pct != null ? ' · ${p.pct}%' : ''}',
                          color: kAlnTextSec,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controllers.putIfAbsent(m.id, () => TextEditingController()),
                    keyboardType: m.alvo != null ? const TextInputType.numberWithOptions(decimal: true) : null,
                    style: alnText(14),
                    decoration: alnInputDecoration(
                      label: m.alvo != null ? 'Alvo da semana (${m.unidade ?? 'unidades'})' : 'Entrega da semana',
                      hint: m.alvo != null && m.calc?.metaDiaria != null
                          ? 'Sugestão: ${numeroCurto((m.calc!.metaDiaria! * 7 * 10).ceilToDouble() / 10)} (ritmo necessário × 7)'
                          : (m.alvo != null ? 'Ex: 35' : 'Ex: Terminar o capítulo 3'),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Fim (domingo) da semana seguinte à revisada — nunca no passado.
DateTime prazoProximaSemana(DateTime semana) {
  final hoje = DateTime.now();
  final d = DateTime(semana.year, semana.month, semana.day + 13);
  return d.isBefore(hoje) ? DateTime(hoje.year, hoje.month, hoje.day + 7) : d;
}

/// Escala 1–5 de um inimigo (ansiedade, estresse, procrastinação).
class _EscalaInimigo extends StatelessWidget {
  final String label;
  final int? valor;
  final ValueChanged<int?> onChanged;
  const _EscalaInimigo({required this.label, required this.valor, required this.onChanged});

  static const _cores = [Color(0xFF10B981), Color(0xFF84CC16), Color(0xFFF5C542), Color(0xFFE8913A), Color(0xFFF87171)];

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        SizedBox(
          width: 140,
          child: Text(label, style: alnText(13.5, weight: FontWeight.w600)),
        ),
        for (var n = 1; n <= 5; n++)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: () => onChanged(valor == n ? null : n),
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: valor == n ? _cores[n - 1].withValues(alpha: 0.35) : kAlnSurface,
                  border: Border.all(color: valor == n ? _cores[n - 1] : kAlnBorder),
                ),
                child: Text('$n', style: alnText(13, weight: FontWeight.w800)),
              ),
            ),
          ),
      ],
    ),
  );
}
