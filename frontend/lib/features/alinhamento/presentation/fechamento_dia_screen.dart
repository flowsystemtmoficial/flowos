import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/acao.dart';
import '../data/alinhamento_repository.dart';
import '../data/zona.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

// Fechamento do Dia 🌙 — página dedicada (par noturno do Check-in Matinal).
// Fluxo: a noite chegou → intenção da manhã → placar → vitórias → reflexão →
// soltar o dia → batalhas de amanhã → selar o dia.
//
// Regras:
//  • O dia de HOJE só pode ser fechado a partir das 20h (ver [fechamentoLiberado]).
//  • Se o dia anterior ficou sem fechamento, este fechamento é obrigatório antes do
//    check-in matinal (aberta com ?gate=1): não há como pular.

const _indigo = Color(0xFF6366F1);
const _lua = Color(0xFFC7D2FE);
const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);

const _meses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];
const _diasSemana = [
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final _fechamentoCtxProvider = FutureProvider.autoDispose
    .family<FechamentoCtx, String>(
      (ref, dia) =>
          ref.watch(alinhamentoRepositoryProvider).getFechamento(dia: dia),
    );

enum _Etapa { noite, intencao, placar, vitorias, habitos, reflexao, soltar, amanha, selo }

class FechamentoDiaScreen extends ConsumerStatefulWidget {
  /// Veio do bloqueio diário (dia anterior pendente): sem saída até concluir.
  final bool gate;

  /// Dia a fechar (YYYY-MM-DD). Padrão: o dia anterior pendente, senão hoje.
  final String? dia;
  const FechamentoDiaScreen({super.key, this.gate = false, this.dia});

  @override
  ConsumerState<FechamentoDiaScreen> createState() =>
      _FechamentoDiaScreenState();
}

class _FechamentoDiaScreenState extends ConsumerState<FechamentoDiaScreen>
    with SingleTickerProviderStateMixin {
  final _funcionou = TextEditingController();
  final _melhorar = TextEditingController();
  final _insight = TextEditingController();
  final _nova = TextEditingController();
  late final AnimationController _resp = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );
  Timer? _relogio;

  int _disciplina = 3, _produtividade = 3;
  bool _tocouPlacar = false;
  int? _nota;
  String? _intencaoCumprida; // sim | parcial | nao
  bool? _autonomia, _aprendi, _contribui;
  final Set<String> _vitorias = {};
  final Set<String> _ids = {};
  final Set<String> _habitosMarcados = {};
  bool _respirando = false;
  int _ciclos = 0;
  int _etapa = 0;
  String? _preenchidoPara;
  bool _salvando = false;
  bool _celebrando = false;
  int _noites = 0;

  @override
  void initState() {
    super.initState();
    _resp.addStatusListener((s) {
      if (s == AnimationStatus.completed && _respirando) {
        setState(() => _ciclos++);
        if (_ciclos >= 5) {
          setState(() => _respirando = false);
        } else {
          _resp.forward(from: 0);
        }
      }
    });
    // Reavalia a liberação das 20h enquanto a tela estiver aberta.
    _relogio = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    for (final c in [_funcionou, _melhorar, _insight, _nova]) {
      c.dispose();
    }
    _resp.dispose();
    super.dispose();
  }

  // ── Dia alvo ──────────────────────────────────────────────────────────────

  String get _hoje => _iso(DateTime.now());

  /// Dia a fechar: o informado na rota, o anterior pendente ou hoje.
  String _diaAlvo(String? pendente) => widget.dia ?? pendente ?? _hoje;

  bool _liberado(String dia) => dia.compareTo(_hoje) < 0 || fechamentoLiberado();

  // ── Etapas ────────────────────────────────────────────────────────────────

  String? _intencaoDaManha(String dia, ZonaAcao? z, Map<String, dynamic>? campos) {
    final v = dia == _hoje ? z?.dia['intencao'] : campos?['intencao'];
    final t = (v as String?)?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  List<_Etapa> _etapas(String? intencao, FechamentoCtx ctx) => [
    _Etapa.noite,
    if (intencao != null) _Etapa.intencao,
    _Etapa.placar,
    _Etapa.vitorias,
    if (ctx.habitosLista.isNotEmpty) _Etapa.habitos,
    _Etapa.reflexao,
    _Etapa.soltar,
    _Etapa.amanha,
    _Etapa.selo,
  ];

  void _preencher(String dia, FechamentoCtx ctx, Map<String, dynamic>? campos) {
    if (_preenchidoPara == dia) return;
    _preenchidoPara = dia;
    final f = ctx.fechamento;
    if (f != null) {
      _funcionou.text = '${f['funcionou'] ?? ''}';
      _melhorar.text = '${f['melhorar'] ?? ''}';
      _insight.text = '${f['insight'] ?? ''}';
      _nota = (f['nota'] as num?)?.toInt();
      _autonomia = f['autonomia'] as bool?;
      _aprendi = f['aprendi'] as bool?;
      _contribui = f['contribui'] as bool?;
    }
    final d = (campos?['disciplina'] as num?)?.toInt();
    final p = (campos?['produtividade'] as num?)?.toInt();
    if (d != null) _disciplina = d;
    if (p != null) _produtividade = p;
    _tocouPlacar = d != null || p != null || f != null;
    // O Vital 3 atual já vem marcado (até 3).
    _ids
      ..clear()
      ..addAll(ctx.candidatas.where((c) => c.top3).take(3).map((c) => c.id));
    _habitosMarcados
      ..clear()
      ..addAll(ctx.habitosLista.where((h) => h.feito).map((h) => h.id));
  }

  String get _textoVitorias {
    final partes = [
      ..._vitorias,
      if (_funcionou.text.trim().isNotEmpty) _funcionou.text.trim(),
    ];
    return partes.join('\n');
  }

  int get _novasCount => _nova.text.trim().isEmpty ? 0 : 1;

  bool get _minimoOk =>
      _tocouPlacar && _nota != null && _textoVitorias.trim().length >= 3;

  String get _falta {
    if (!_tocouPlacar) return 'placar';
    if (_nota == null) return 'nota do dia';
    return 'vitórias';
  }

  // ── Salvar ────────────────────────────────────────────────────────────────

  Future<void> _salvar(String dia, String? intencao, FechamentoCtx ctx) async {
    if (!_minimoOk) return;
    setState(() => _salvando = true);
    final repo = ref.read(alinhamentoRepositoryProvider);
    try {
      var funcionou = _textoVitorias;
      var melhorar = _melhorar.text.trim();
      if (intencao != null && _intencaoCumprida != null) {
        if (_intencaoCumprida == 'sim') {
          funcionou = 'Cumpri minha intenção: $intencao\n$funcionou';
        } else {
          final rotulo = _intencaoCumprida == 'parcial'
              ? 'Cumpri em parte'
              : 'Não cumpri';
          melhorar = '$rotulo a intenção "$intencao".'
              '${melhorar.isEmpty ? '' : '\n$melhorar'}';
        }
      }
      // Só os hábitos alterados (desmarcar apaga o check-in, inclusive quantidades).
      for (final h in ctx.habitosLista) {
        final agora = _habitosMarcados.contains(h.id);
        if (agora != h.feito) {
          await repo.acaoDia('toggleCheckinHabitoDia', {
            'habitoId': h.id,
            'dia': dia,
            'feito': agora,
          });
        }
      }
      await repo.salvarDia({
        'dia': dia,
        'disciplina': _disciplina,
        'produtividade': _produtividade,
      });
      await repo.salvarFechamento({
        'dia': dia,
        'funcionou': funcionou,
        if (melhorar.isNotEmpty) 'melhorar': melhorar,
        if (_insight.text.trim().isNotEmpty) 'insight': _insight.text.trim(),
        'nota': _nota,
        'autonomia': ?_autonomia,
        'aprendi': ?_aprendi,
        'contribui': ?_contribui,
        'vital3Ids': _ids.toList(),
        if (_novasCount > 0) 'novas': [_nova.text.trim()],
      });
      ref.invalidate(zonaAcaoProvider);
      ref.invalidate(habitosProvider);
      ref.invalidate(diaProvider(dia));
      ref.invalidate(_fechamentoCtxProvider(dia));
      ref.invalidate(fechamentoPendenteProvider);
      ref.invalidate(fechamentoStatusProvider);
      var noites = 0;
      try {
        noites = (await ref.refresh(fechamentoStatusProvider(null).future))
            .sequencia;
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _noites = noites;
        _celebrando = true;
      });
      await Future<void>.delayed(const Duration(milliseconds: 1900));
      if (!mounted) return;
      // Veio do bloqueio: agora o check-in matinal está liberado.
      context.go(widget.gate ? '/alinhamento/checkin?gate=1' : '/alinhamento/acao');
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  void _sair() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/alinhamento/acao');
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final pendente = ref.watch(fechamentoPendenteProvider);
    // Sem rota explícita, espera descobrir se há um dia anterior pendente.
    if (widget.dia == null && pendente.isLoading) {
      return const AlnScaffold(
        mostrarAssistente: false,
        body: Center(child: CircularProgressIndicator(color: _indigo)),
      );
    }
    final dia = _diaAlvo(pendente.value);
    if (!_liberado(dia)) return _trancado();

    final ctxAsync = ref.watch(_fechamentoCtxProvider(dia));
    final zona = ref.watch(zonaAcaoProvider).value;
    final campos = ref.watch(diaProvider(dia)).value?.campos;
    final status = ref.watch(fechamentoStatusProvider(null)).value;

    return AlnScaffold(
      mostrarAssistente: false,
      body: ctxAsync.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(color: _indigo)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('$e', style: alnText(13, color: kAlnTextSec)),
          ),
        ),
        data: (ctx) {
          _preencher(dia, ctx, campos);
          final intencao = _intencaoDaManha(dia, zona, campos);
          final etapas = _etapas(intencao, ctx);
          if (_etapa >= etapas.length) _etapa = etapas.length - 1;
          final atual = etapas[_etapa];
          return Stack(
            children: [
              Column(
                children: [
                  LinearProgressIndicator(
                    value: (_etapa + 1) / etapas.length,
                    minHeight: 3,
                    color: _indigo,
                    backgroundColor: kAlnSurfaceAlt,
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: _conteudo(atual, dia, ctx, intencao, status),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _barraInferior(dia, etapas, intencao, ctx),
                ],
              ),
              if (_celebrando) _celebracao(),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _conteudo(
    _Etapa e,
    String dia,
    FechamentoCtx ctx,
    String? intencao,
    FechamentoStatus? status,
  ) {
    switch (e) {
      case _Etapa.noite:
        return [
          _hero(dia, ctx),
          const SizedBox(height: 12),
          _sequencia(status),
          const SizedBox(height: 12),
          _resumoDoDia(ctx),
        ];
      case _Etapa.intencao:
        return [
          _secao(
            n: 2,
            titulo: 'Cumpri minha intenção?',
            sub: 'De manhã você escreveu:',
            ok: _intencaoCumprida != null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _indigo.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _indigo.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    '“${intencao!}”',
                    style: alnText(15, weight: FontWeight.w600, color: _lua),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (v, rotulo) in const [
                      ('sim', '✅ Cumpri'),
                      ('parcial', '🟡 Em parte'),
                      ('nao', '❌ Não cumpri'),
                    ])
                      ChoiceChip(
                        selected: _intencaoCumprida == v,
                        showCheckmark: false,
                        selectedColor: _indigo.withValues(alpha: 0.35),
                        backgroundColor: kAlnSurfaceAlt,
                        side: BorderSide(
                          color: _intencaoCumprida == v ? _indigo : kAlnBorder,
                        ),
                        label: Text(rotulo, style: alnText(13)),
                        onSelected: (_) =>
                            setState(() => _intencaoCumprida = v),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ];
      case _Etapa.placar:
        return [
          _secao(
            n: 3,
            titulo: 'Placar do dia',
            sub: 'Seja honesto. A nota de hoje é o espelho de amanhã.',
            ok: _tocouPlacar && _nota != null,
            obrigatorio: true,
            child: Column(
              children: [
                _Escala(
                  emoji: '💪',
                  titulo: 'Disciplina',
                  valor: _disciplina,
                  on: (v) => setState(() {
                    _disciplina = v;
                    _tocouPlacar = true;
                  }),
                ),
                _Escala(
                  emoji: '⚡',
                  titulo: 'Produtividade',
                  valor: _produtividade,
                  on: (v) => setState(() {
                    _produtividade = v;
                    _tocouPlacar = true;
                  }),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Que nota você dá ao dia?',
                    style: alnText(13.5, weight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                        iconSize: 38,
                        onPressed: () => setState(() => _nota = i),
                        icon: Icon(
                          (_nota ?? 0) >= i
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: (_nota ?? 0) >= i ? kAlnGold : kAlnTextSec,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ];
      case _Etapa.vitorias:
        return [
          _secao(
            n: 4,
            titulo: 'Vitórias do dia',
            sub: 'Toque no que deu certo hoje e acrescente o que quiser.',
            ok: _textoVitorias.trim().length >= 3,
            obrigatorio: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (ctx.feitasHoje.isNotEmpty) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in ctx.feitasHoje)
                        FilterChip(
                          selected: _vitorias.contains(t),
                          showCheckmark: false,
                          selectedColor: _verde.withValues(alpha: 0.25),
                          backgroundColor: kAlnSurfaceAlt,
                          side: BorderSide(
                            color: _vitorias.contains(t) ? _verde : kAlnBorder,
                          ),
                          label: Text(t, style: alnText(12.5)),
                          onSelected: (v) => setState(
                            () => v ? _vitorias.add(t) : _vitorias.remove(t),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                _campo(_funcionou, 'O que funcionou hoje?', linhas: 3),
              ],
            ),
          ),
        ];
      case _Etapa.habitos:
        return [_habitos(ctx)];
      case _Etapa.reflexao:
        return [
          _secao(
            n: 6,
            titulo: 'Reflexão',
            sub: 'Opcional, mas é aqui que o dia vira aprendizado.',
            ok: _melhorar.text.trim().isNotEmpty || _insight.text.trim().isNotEmpty,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _campo(_melhorar, 'O que eu quero melhorar?', linhas: 2),
                const SizedBox(height: 10),
                _campo(_insight, 'Aprendizado ou insight para guardar', linhas: 2),
                const SizedBox(height: 14),
                _simNao(
                  'Agi com autonomia hoje?',
                  _autonomia,
                  (v) => setState(() => _autonomia = v),
                ),
                _simNao(
                  'Aprendi algo ou desenvolvi uma habilidade?',
                  _aprendi,
                  (v) => setState(() => _aprendi = v),
                ),
                _simNao(
                  'Contribuí para alguém ou algo maior?',
                  _contribui,
                  (v) => setState(() => _contribui = v),
                ),
              ],
            ),
          ),
        ];
      case _Etapa.soltar:
        return [_soltar()];
      case _Etapa.amanha:
        return [_amanha(ctx)];
      case _Etapa.selo:
        return [_selo(dia, ctx, intencao)];
    }
  }

  // ── Blocos de UI ──────────────────────────────────────────────────────────

  Widget _hero(String dia, FechamentoCtx ctx) {
    final d = DateTime.tryParse(dia) ?? DateTime.now();
    final data = '${_diasSemana[d.weekday - 1]}, ${d.day} de ${_meses[d.month - 1]}';
    final ontem = dia != _hoje;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1E1B4B),
            _indigo.withValues(alpha: 0.35),
            kAlnSurface,
          ],
        ),
        border: Border.all(color: _indigo.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Text('🌙', style: TextStyle(fontSize: 46)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fechamento do dia',
                  style: alnText(22, weight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(data, style: alnText(13, color: _lua)),
                const SizedBox(height: 8),
                Text(
                  ontem
                      ? 'Este dia ficou aberto. Feche-o para liberar o check-in de hoje.'
                      : 'Leva uns 4 minutos. Avalie o dia, solte o que passou e escolha as batalhas de amanhã.',
                  style: alnText(12.5, color: Colors.white70),
                ),
              ],
            ),
          ),
          if (ctx.fechamento != null)
            const Icon(Icons.check_circle_rounded, color: _verde, size: 28),
        ],
      ),
    );
  }

  Widget _sequencia(FechamentoStatus? s) {
    if (s == null) return const SizedBox.shrink();
    const sem = ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'];
    final titulo = s.sequencia == 0
        ? 'Comece sua sequência de noites'
        : '${s.sequencia} ${s.sequencia == 1 ? 'noite fechada' : 'noites seguidas'}';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _indigo.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Text('✨', style: TextStyle(fontSize: 28)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: alnText(16, weight: FontWeight.w800, color: _lua),
                ),
                const SizedBox(height: 2),
                Text(
                  'Recorde: ${s.melhorSequencia}',
                  style: alnText(12, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final d in s.ultimos7)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Column(
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: d.fechado ? _indigo : kAlnSurfaceAlt,
                          border: Border.all(
                            color: d.fechado ? _indigo : kAlnBorder,
                          ),
                        ),
                        child: d.fechado
                            ? const Icon(
                                Icons.nightlight_round,
                                size: 11,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        sem[((DateTime.tryParse(d.dia)?.weekday ?? 1) - 1) % 7],
                        style: alnText(9.5, color: kAlnTextSec),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _resumoDoDia(FechamentoCtx ctx) {
    final feitas = ctx.feitasHoje.length;
    return _CardSecao(
      n: 1,
      titulo: 'O dia em números',
      sub: 'Montado automaticamente com o que você registrou.',
      ok: false,
      child: Row(
        children: [
          Expanded(child: _numero('✅', '$feitas', 'feitas')),
          Expanded(
            child: _numero(
              '🔁',
              '${ctx.habitosFeitos}/${ctx.habitosProgramados}',
              'hábitos',
            ),
          ),
          Expanded(
            child: _numero('⭐', '${ctx.candidatas.where((c) => c.top3).length}', 'Vital 3 aberto'),
          ),
        ],
      ),
    );
  }

  Widget _numero(String emoji, String valor, String rotulo) => Column(
    children: [
      Text(emoji, style: const TextStyle(fontSize: 22)),
      const SizedBox(height: 4),
      Text(valor, style: alnText(20, weight: FontWeight.w800)),
      Text(rotulo, style: alnText(11.5, color: kAlnTextSec)),
    ],
  );

  Widget _habitos(FechamentoCtx ctx) {
    final lista = ctx.habitosLista;
    final feitos = lista.where((h) => _habitosMarcados.contains(h.id)).length;
    final todos = feitos == lista.length;
    return _secao(
      n: 5,
      titulo: 'Hábitos seguidos',
      sub: 'Marque o que você cumpriu hoje. Ajuste o que esqueceu de registrar.',
      ok: todos,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: lista.isEmpty ? 0 : feitos / lista.length,
                    minHeight: 6,
                    color: _verde,
                    backgroundColor: kAlnSurfaceAlt,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$feitos/${lista.length}',
                style: alnText(13, weight: FontWeight.w800, color: _verde),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final h in lista)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(
                () => _habitosMarcados.contains(h.id)
                    ? _habitosMarcados.remove(h.id)
                    : _habitosMarcados.add(h.id),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Checkbox(
                      value: _habitosMarcados.contains(h.id),
                      activeColor: _verde,
                      checkColor: Colors.black,
                      side: const BorderSide(color: Colors.white70, width: 1.5),
                      onChanged: (v) => setState(
                        () => v == true
                            ? _habitosMarcados.add(h.id)
                            : _habitosMarcados.remove(h.id),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        h.titulo,
                        style: alnText(13.5, weight: FontWeight.w600),
                      ),
                    ),
                    if (h.horario != null)
                      Text(h.horario!, style: alnText(12, color: kAlnTextSec)),
                  ],
                ),
              ),
            ),
          if (!todos)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(
                  () => _habitosMarcados.addAll(lista.map((h) => h.id)),
                ),
                child: const Text('Marcar todos'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _soltar() {
    return _CardSecao(
      n: 7,
      titulo: 'Solte o dia',
      sub: 'Opcional. Inspire 4s · segure 4s · solte 6s · 5 ciclos. Deite o dia para dormir leve.',
      ok: _ciclos >= 5,
      child: Row(
        children: [
          SizedBox(
            width: 110,
            height: 110,
            child: AnimatedBuilder(
              animation: _resp,
              builder: (_, _) {
                final t = _resp.value * 14;
                final (fase, escala) = t < 4
                    ? ('Inspire', 0.55 + 0.45 * (t / 4))
                    : t < 8
                    ? ('Segure', 1.0)
                    : ('Solte', 1.0 - 0.45 * ((t - 8) / 6));
                return Center(
                  child: Transform.scale(
                    scale: _respirando ? escala : 0.7,
                    child: Container(
                      width: 100,
                      height: 100,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            _lua.withValues(alpha: 0.85),
                            _indigo.withValues(alpha: 0.5),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _indigo.withValues(alpha: 0.4),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                      child: Text(
                        _respirando ? fase : '🌙',
                        style: alnText(
                          _respirando ? 13 : 26,
                          weight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _ciclos >= 5
                      ? 'Dia solto ✔'
                      : 'Ciclo ${_respirando ? _ciclos + 1 : _ciclos}/5',
                  style: alnText(14, weight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: kAlnBorder),
                  ),
                  icon: Icon(
                    _respirando ? Icons.stop_rounded : Icons.play_arrow_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _respirando
                        ? 'Parar'
                        : (_ciclos >= 5 ? 'Repetir' : 'Começar'),
                  ),
                  onPressed: () {
                    if (_respirando) {
                      _resp.stop();
                      setState(() => _respirando = false);
                    } else {
                      setState(() {
                        _ciclos = 0;
                        _respirando = true;
                      });
                      _resp.forward(from: 0);
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _amanha(FechamentoCtx ctx) {
    final total = _ids.length + _novasCount;
    return _secao(
      n: 8,
      titulo: 'Batalhas de amanhã',
      sub: 'Escolha até 3 para o Vital 3. Quem decide hoje, executa amanhã.',
      ok: total > 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(
                    i < total ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: i < total ? kAlnGold : kAlnTextSec,
                  ),
                ),
              Text('$total/3', style: alnText(12.5, color: kAlnTextSec)),
            ],
          ),
          const SizedBox(height: 10),
          if (ctx.candidatas.isEmpty)
            Text(
              'Sem tarefas abertas. Crie a primeira batalha abaixo.',
              style: alnText(12.5, color: kAlnTextSec),
            ),
          for (final c in ctx.candidatas)
            Builder(
              builder: (_) {
                final sel = _ids.contains(c.id);
                final cheio = total >= 3 && !sel;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: cheio
                        ? null
                        : () => setState(
                            () => sel ? _ids.remove(c.id) : _ids.add(c.id),
                          ),
                    child: Opacity(
                      opacity: cheio ? 0.45 : 1,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: sel
                              ? _indigo.withValues(alpha: 0.2)
                              : kAlnSurfaceAlt,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: sel ? _indigo : kAlnBorder),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              sel ? Icons.star_rounded : Icons.star_outline_rounded,
                              color: sel ? kAlnGold : kAlnTextSec,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${c.vital ? '⚔️ ' : ''}${c.titulo}',
                                style: alnText(13.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 6),
          if (total < 3 || _novasCount > 0)
            _campo(_nova, 'Nova batalha para amanhã (opcional)'),
        ],
      ),
    );
  }

  Widget _selo(String dia, FechamentoCtx ctx, String? intencao) {
    final tit = ctx.candidatas.where((c) => _ids.contains(c.id)).map((c) => c.titulo).toList();
    return _secao(
      n: 9,
      titulo: 'Selar o dia',
      sub: 'Confira e feche. Depois disso, o dia vira história.',
      ok: _minimoOk,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _linhaResumo('💪', 'Disciplina $_disciplina/5 · ⚡ Produtividade $_produtividade/5'),
          _linhaResumo('⭐', _nota == null ? 'Nota do dia: falta escolher' : 'Nota do dia: $_nota/5'),
          if (_textoVitorias.trim().isNotEmpty)
            _linhaResumo('🏆', _textoVitorias.replaceAll('\n', ' · ')),
          if (ctx.habitosLista.isNotEmpty)
            _linhaResumo(
              '🔁',
              '${ctx.habitosLista.where((h) => _habitosMarcados.contains(h.id)).length}/${ctx.habitosLista.length} hábitos seguidos',
            ),
          if (_ciclos >= 5) _linhaResumo('🌙', 'Dia solto com respiração'),
          for (final t in tit) _linhaResumo('⚔️', 'Amanhã: $t'),
          if (_novasCount > 0) _linhaResumo('⚔️', 'Amanhã: ${_nova.text.trim()}'),
          if (!_minimoOk)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Falta: $_falta',
                style: alnText(12.5, color: _vermelho),
              ),
            ),
        ],
      ),
    );
  }

  Widget _linhaResumo(String emoji, String texto) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji),
        const SizedBox(width: 10),
        Expanded(child: Text(texto, style: alnText(13.5, color: Colors.white70))),
      ],
    ),
  );

  Widget _simNao(String pergunta, bool? valor, ValueChanged<bool> on) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(child: Text(pergunta, style: alnText(13))),
        for (final (v, rotulo) in const [(true, 'Sim'), (false, 'Não')])
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: ChoiceChip(
              selected: valor == v,
              showCheckmark: false,
              selectedColor: _indigo.withValues(alpha: 0.35),
              backgroundColor: kAlnSurfaceAlt,
              side: BorderSide(color: valor == v ? _indigo : kAlnBorder),
              label: Text(rotulo, style: alnText(12.5)),
              onSelected: (_) => on(v),
            ),
          ),
      ],
    ),
  );

  Widget _celebracao() => Positioned.fill(
    child: Container(
      color: const Color(0xFF0B0A1F).withValues(alpha: 0.96),
      alignment: Alignment.center,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.4, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.elasticOut,
        builder: (_, v, _) => Opacity(
          opacity: v.clamp(0, 1),
          child: Transform.scale(
            scale: v,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🌙', style: TextStyle(fontSize: 84)),
                const SizedBox(height: 12),
                Text('Dia fechado', style: alnText(26, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                  _noites <= 1
                      ? 'Primeira noite da sua sequência ✨'
                      : '$_noites noites seguidas ✨',
                  style: alnText(15, color: _lua),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.gate
                      ? 'Agora, o check-in de hoje.'
                      : 'Descanse. Amanhã você já sabe o que fazer.',
                  style: alnText(13, color: kAlnTextSec),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _trancado() {
    final agora = DateTime.now();
    final abre = DateTime(agora.year, agora.month, agora.day, kFechamentoHoraLiberacao);
    final falta = abre.difference(agora);
    final h = falta.inHours;
    final m = falta.inMinutes % 60;
    return AlnScaffold(
      mostrarAssistente: false,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [const Color(0xFF1E1B4B), kAlnSurface],
                ),
                border: Border.all(color: _indigo.withValues(alpha: 0.4)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🔒', style: TextStyle(fontSize: 44)),
                  const SizedBox(height: 10),
                  Text(
                    'O dia ainda não acabou',
                    style: alnText(20, weight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'O fechamento libera às ${kFechamentoHoraLiberacao}h.\n'
                    'Faltam ${h > 0 ? '${h}h ' : ''}${m}min.',
                    style: alnText(14, color: _lua),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Viva o resto do dia. À noite, a gente fecha.',
                    style: alnText(12.5, color: kAlnTextSec),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  OutlinedButton(
                    onPressed: _sair,
                    child: const Text('Voltar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _secao({
    required int n,
    required String titulo,
    required String sub,
    required bool ok,
    required Widget child,
    bool obrigatorio = false,
  }) => _CardSecao(
    n: n,
    titulo: titulo,
    sub: sub,
    ok: ok,
    obrigatorio: obrigatorio,
    child: child,
  );

  Widget _campo(TextEditingController c, String label, {int linhas = 1}) =>
      TextField(
        controller: c,
        maxLines: linhas,
        minLines: linhas,
        style: alnText(14),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: label,
          hintStyle: alnText(13.5, color: kAlnTextSec),
          filled: true,
          fillColor: kAlnSurfaceAlt,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: kAlnBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: kAlnBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _indigo),
          ),
        ),
      );

  Widget _barraInferior(
    String dia,
    List<_Etapa> etapas,
    String? intencao,
    FechamentoCtx ctx,
  ) {
    final ultima = _etapa == etapas.length - 1;
    // Etapa obrigatória ainda incompleta não deixa avançar para o selo sem querer,
    // mas o usuário pode navegar livremente: o mínimo é validado ao concluir.
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: kAlnSurface,
        border: Border(top: BorderSide(color: kAlnBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Row(
              children: [
                // Sem saída no bloqueio: o fechamento é obrigatório antes do check-in.
                if (!widget.gate)
                  TextButton(onPressed: _sair, child: const Text('Cancelar')),
                const Spacer(),
                if (_etapa > 0)
                  TextButton(
                    onPressed: _salvando
                        ? null
                        : () => setState(() => _etapa--),
                    child: const Text('Voltar'),
                  ),
                if (!ultima)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _indigo,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: const Text('Avançar'),
                    onPressed: () => setState(() => _etapa++),
                  )
                else
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _indigo,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                    ),
                    icon: _salvando
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.nightlight_round, size: 18),
                    label: const Text('Fechar o dia'),
                    onPressed: _minimoOk && !_salvando
                        ? () => _salvar(dia, intencao, ctx)
                        : null,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardSecao extends StatelessWidget {
  final int n;
  final String titulo, sub;
  final bool ok, obrigatorio;
  final Widget child;
  const _CardSecao({
    required this.n,
    required this.titulo,
    required this.sub,
    required this.ok,
    required this.child,
    this.obrigatorio = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ok ? _verde.withValues(alpha: 0.5) : kAlnBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ok ? _verde : kAlnSurfaceAlt,
                ),
                child: ok
                    ? const Icon(Icons.check_rounded, size: 16, color: Colors.black)
                    : Text('$n', style: alnText(12.5, weight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(titulo, style: alnText(16, weight: FontWeight.w700)),
              ),
              if (obrigatorio)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _indigo.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'obrigatório',
                    style: alnText(10.5, weight: FontWeight.w700, color: _lua),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 40, top: 2, bottom: 14),
            child: Text(sub, style: alnText(12.5, color: kAlnTextSec)),
          ),
          child,
        ],
      ),
    );
  }
}

class _Escala extends StatelessWidget {
  final String emoji, titulo;
  final int valor;
  final ValueChanged<int> on;
  const _Escala({
    required this.emoji,
    required this.titulo,
    required this.valor,
    required this.on,
  });

  Color _cor(int i) => i >= 4 ? _verde : (i <= 2 ? _vermelho : kAlnGold);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Expanded(child: Text('$emoji  $titulo', style: alnText(14))),
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            onTap: () => on(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 40,
              height: 36,
              margin: const EdgeInsets.only(left: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i == valor ? _cor(i) : kAlnSurfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: i == valor ? _cor(i) : kAlnBorder),
              ),
              child: Text(
                '$i',
                style: alnText(
                  13.5,
                  weight: FontWeight.w800,
                  color: i == valor ? Colors.black : Colors.white70,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
