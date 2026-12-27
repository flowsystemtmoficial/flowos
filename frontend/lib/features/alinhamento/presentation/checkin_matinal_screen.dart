import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/acao.dart';
import '../data/alinhamento_repository.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'gratidao_screen.dart' show invalidarGratidao, novaGratidaoComTri;
import 'widgets/declaracao_ritual.dart';
import 'widgets/gratidao_epico.dart' show GratidaoDiaCartoes;
import 'package:flow_os/core/widgets/flow_error_view.dart';

// Check-in Matinal ☀️ — página dedicada (antes era um diálogo).
// Fluxo: respirar → intenção → estado → sono → gratidão. Salvar leva ao dia.
// Quando aberta com ?gate=1 (bloqueio diário), só dá para sair salvando ou
// dispensando com justificativa (ver [checkinGateDispensadoProvider]).

const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);
const _laranja = Color(0xFFF97316);

/// Verdadeiro depois que o usuário dispensou o bloqueio nesta sessão do app.
/// O bloqueio volta na próxima abertura do app: pular não vira hábito.
final checkinGateDispensadoProvider = StateProvider<bool>((ref) => false);

String _hojeApi() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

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
const _dias = [
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];

/// Bloqueio diário: envolva o conteúdo do Triforce com este widget. Na primeira vez em
/// que o app abre no dia e o check-in ainda não foi feito, leva para a página do check-in.
class CheckinGate extends ConsumerStatefulWidget {
  final Widget child;
  const CheckinGate({super.key, required this.child});

  @override
  ConsumerState<CheckinGate> createState() => _CheckinGateState();
}

class _CheckinGateState extends ConsumerState<CheckinGate> {
  bool _disparado = false;

  @override
  Widget build(BuildContext context) {
    final dispensado = ref.watch(checkinGateDispensadoProvider);
    final zona = ref.watch(zonaAcaoProvider);
    final pendente = zona.maybeWhen(
      data: (z) => !z.checkinMatinalFeito,
      orElse: () => false,
    );
    if (pendente && !dispensado && !_disparado) {
      _disparado = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final loc = GoRouterState.of(context).uri.path;
        if (loc == '/alinhamento/checkin' || loc == '/alinhamento/fechamento') {
          return;
        }
        // Dia anterior sem fechamento: o Fechamento do Dia vem antes do check-in matinal.
        final pend = await ref.read(fechamentoPendenteProvider.future);
        if (!mounted) return;
        context.go(
          pend != null
              ? '/alinhamento/fechamento?gate=1&dia=$pend'
              : '/alinhamento/checkin?gate=1',
        );
      });
    }
    return widget.child;
  }
}

class CheckinMatinalScreen extends ConsumerStatefulWidget {
  final bool gate;
  const CheckinMatinalScreen({super.key, this.gate = false});

  @override
  ConsumerState<CheckinMatinalScreen> createState() =>
      _CheckinMatinalScreenState();
}

class _CheckinMatinalScreenState extends ConsumerState<CheckinMatinalScreen>
    with SingleTickerProviderStateMixin {
  final _intencao = TextEditingController();
  final _sentir = TextEditingController();
  final _mindset = TextEditingController();
  final _obsSono = TextEditingController();
  final _gratidaoTexto = TextEditingController();
  late final AnimationController _resp = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );

  int _estresse = 3, _ansiedade = 3, _energia = 3, _motivacao = 3;
  bool _tocouEscala = false;
  int? _comoMeSinto;
  String? _dormi, _acordei;
  bool _respirando = false;
  int _ciclos = 0;
  bool _salvando = false;
  bool _iniciado = false;
  final Set<String> _vitais = {};
  final Map<String, String> _horarios = {};
  final Map<String, String> _horariosOrig = {};
  Set<String> _vitaisOrig = {};

  @override
  void initState() {
    super.initState();
    // Entradas diretas (drawer, Dias…) também não furam a regra: fechar o dia anterior primeiro.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final pend = await ref.read(fechamentoPendenteProvider.future);
      if (!mounted || pend == null) return;
      context.go('/alinhamento/fechamento?gate=1&dia=$pend');
    });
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
  }

  @override
  void dispose() {
    for (final c in [_intencao, _sentir, _mindset, _obsSono, _gratidaoTexto]) {
      c.dispose();
    }
    _resp.dispose();
    super.dispose();
  }

  void _preencher(ZonaAcao z) {
    if (_iniciado) return;
    _iniciado = true;
    _intencao.text = (z.dia['intencao'] as String?) ?? '';
    _sentir.text = (z.dia['sentir'] as String?) ?? '';
    _gratidaoTexto.text = (z.dia['gratidao'] as String?) ?? '';
    _estresse = (z.dia['estresseManha'] as num?)?.toInt() ?? 3;
    _ansiedade = (z.dia['ansiedadeManha'] as num?)?.toInt() ?? 3;
    _energia = (z.dia['energia'] as num?)?.toInt() ?? 3;
    _motivacao = (z.dia['motivacao'] as num?)?.toInt() ?? 3;
    _tocouEscala = z.checkinMatinalFeito;
    _vitaisOrig = z.vital3.isNotEmpty
        ? z.vital3.map((b) => b.id).toSet()
        : <String>{};
    _vitais
      ..clear()
      ..addAll(
        z.vital3.isNotEmpty
            ? z.vital3.map((b) => b.id)
            : z.sugestao.take(3),
      );
    for (final r in [...z.ranking, ...z.vital3]) {
      if (r.horario != null) {
        _horarios[r.id] = r.horario!;
        _horariosOrig[r.id] = r.horario!;
      }
    }
  }

  static const _totalEtapas = 7;
  int _etapa = 0;

  /// Declarações ativas (Lei da Atração) ainda não recitadas hoje.
  /// Sem declarações ativas, nada bloqueia (o usuário é convidado a criar).
  int get _declPendentes {
    final dados = ref.read(leiAtracaoProvider).value;
    if (dados == null) return 0;
    return dados.declaracoes.where((d) => d.ativo && !d.recitadoHoje).length;
  }

  /// Passos mínimos: declaração recitada + intenção + estado mexido.
  bool get _minimoOk =>
      _declPendentes == 0 && _intencao.text.trim().length >= 3 && _tocouEscala;

  String get _falta {
    if (_declPendentes > 0) return 'declaração';
    if (_intencao.text.trim().length < 3) return 'intenção';
    return 'estado';
  }

  double get _progresso => (_etapa + 1) / _totalEtapas;

  Widget _etapaDeclare() {
    final async = ref.watch(leiAtracaoProvider);
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
      ),
      error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(leiAtracaoProvider), compact: true),
      data: (dados) => DeclaracaoRitual(
        declaracoes: dados.declaracoes.where((d) => d.ativo).toList(),
        onRecitar: (d) async {
          await ref.read(alinhamentoRepositoryProvider).recitarDeclaracao(d.id);
          ref.invalidate(leiAtracaoProvider);
          if (mounted) setState(() {});
        },
        onCriar: () => context.push('/alinhamento/lei-atracao'),
      ),
    );
  }

  Future<void> _salvar() async {
    if (!_minimoOk) return;
    setState(() => _salvando = true);
    final repo = ref.read(alinhamentoRepositoryProvider);
    final hoje = _hojeApi();
    try {
      await repo.acaoDia('salvarExecucaoDia', {
        'intencao': _intencao.text.trim(),
        'sentir': _sentir.text.trim(),
        'estresseManha': _estresse,
        'ansiedadeManha': _ansiedade,
        'energia': _energia,
        'motivacao': _motivacao,
        if (_gratidaoTexto.text.trim().isNotEmpty)
          'gratidao': _gratidaoTexto.text.trim(),
      });
      // Vital 3 do dia + blocos de tempo (só o que mudou).
      if (!(_vitais.length == _vitaisOrig.length &&
          _vitais.containsAll(_vitaisOrig))) {
        await repo.acaoDia('definirVital3', {'ids': _vitais.toList()});
      }
      for (final id in _vitais) {
        final h = _horarios[id];
        if (h != null && h != _horariosOrig[id]) {
          await repo.acaoDia('blocarHorario', {'id': id, 'horario': h});
        }
      }
      final temDia =
          _dormi != null ||
          _acordei != null ||
          _comoMeSinto != null ||
          _mindset.text.trim().isNotEmpty ||
          _obsSono.text.trim().isNotEmpty;
      if (temDia) {
        try {
          await repo.salvarDia({
            'dia': hoje,
            'horaDormi': ?_dormi,
            'horaAcordei': ?_acordei,
            'comoMeSinto': ?_comoMeSinto,
            if (_mindset.text.trim().isNotEmpty)
              'mindset': _mindset.text.trim(),
            if (_obsSono.text.trim().isNotEmpty)
              'observacoesSono': _obsSono.text.trim(),
          });
        } catch (_) {}
      }
      final antes = ref.read(checkinStreakProvider).value;
      final nova = (antes == null || antes.feitoHoje)
          ? antes?.atual
          : antes.atual + 1;
      ref.invalidate(zonaAcaoProvider);
      ref.invalidate(leiAtracaoProvider);
      ref.invalidate(checkinStreakProvider);
      ref.invalidate(diaProvider(hoje));
      if (!mounted) return;
      final msg = nova == null || nova <= 1
          ? '☀️ Check-in feito. Primeiro dia da sua sequência!'
          : (antes != null && nova > antes.melhor && nova > 3
                ? '🏆 $nova dias seguidos: novo recorde!'
                : '🔥 $nova dias seguidos. Não quebre a corrente!');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      context.go('/alinhamento/acao');
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _dispensar() async {
    final motivo = await showDialog<String>(
      context: context,
      builder: (_) => const _DispensaDialog(),
    );
    if (motivo == null || !mounted) return;
    // Registra o pulo e o motivo. Se a rede falhar, não prende o usuário fora do app.
    try {
      await ref
          .read(alinhamentoRepositoryProvider)
          .registrarPuloCheckin(motivo);
      ref.invalidate(checkinStreakProvider);
    } catch (_) {}
    if (!mounted) return;
    ref.read(checkinGateDispensadoProvider.notifier).state = true;
    context.go('/alinhamento/acao');
  }

  Future<void> _horaBloco(String id, String titulo) async {
    final atual = _horarios[id];
    final t = await showTimePicker(
      context: context,
      initialTime: atual != null
          ? TimeOfDay(
              hour: int.parse(atual.substring(0, 2)),
              minute: int.parse(atual.substring(3, 5)),
            )
          : const TimeOfDay(hour: 9, minute: 0),
      helpText: '📌 Bloco: $titulo',
    );
    if (t == null) return;
    setState(
      () => _horarios[id] =
          '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
    );
  }

  /// Vital 3 (as 3 batalhas do dia) + horário de cada uma (blocos de tempo).
  Widget _etapaVitais(ZonaAcao z) {
    final lista = <BatalhaPriorizada>[
      ...z.ranking,
      ...z.vital3.where((v) => !z.ranking.any((r) => r.id == v.id)),
    ];
    final sugeridas = z.sugestao.toSet();
    lista.sort((a, b) {
      final sa = _vitais.contains(a.id) ? 0 : 1;
      final sb = _vitais.contains(b.id) ? 0 : 1;
      return sa != sb ? sa - sb : 0;
    });
    final semHorario = _vitais.where((id) => _horarios[id] == null).length;
    return _secao(
      n: 4,
      titulo: 'Vital 3 e blocos de tempo',
      sub:
          'Escolha até 3 batalhas e dê um horário a cada uma. O que não tem horário vira desejo.',
      ok: _vitais.isNotEmpty && semHorario == 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(
                    i < _vitais.length
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: i < _vitais.length ? kAlnGold : kAlnTextSec,
                  ),
                ),
              Text(
                '${_vitais.length}/3',
                style: alnText(12.5, color: kAlnTextSec),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (lista.isEmpty)
            Text(
              'Nenhuma tarefa candidata. Marque tarefas como vitais ou dê datas a elas na Zona de Ação.',
              style: alnText(12.5, color: kAlnTextSec),
            ),
          for (final b in lista.take(15))
            Builder(
              builder: (_) {
                final sel = _vitais.contains(b.id);
                final cheio = _vitais.length >= 3 && !sel;
                final h = _horarios[b.id];
                return Opacity(
                  opacity: cheio ? 0.45 : 1,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: sel
                          ? _laranja.withValues(alpha: 0.12)
                          : kAlnSurfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: sel ? _laranja : kAlnBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: cheio
                                ? null
                                : () => setState(
                                    () => sel
                                        ? _vitais.remove(b.id)
                                        : _vitais.add(b.id),
                                  ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Icon(
                                    sel
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded,
                                    color: sel ? kAlnGold : kAlnTextSec,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${b.sapo ? '🐸 ' : ''}${b.titulo}',
                                          style: alnText(
                                            13.5,
                                            weight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          [
                                            if (sugeridas.contains(b.id))
                                              '✨ sugerida',
                                            if (b.minutos != null)
                                              '${b.minutos} min',
                                            if (b.camadaTitulo.isNotEmpty)
                                              '${b.camadaEmoji} ${b.camadaTitulo}',
                                          ].join(' · '),
                                          style: alnText(
                                            11.5,
                                            color: kAlnTextSec,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (sel)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: BorderSide(
                                  color: h != null ? _laranja : kAlnBorder,
                                ),
                              ),
                              icon: const Icon(
                                Icons.schedule_rounded,
                                size: 16,
                              ),
                              label: Text(h ?? 'Horário'),
                              onPressed: () => _horaBloco(b.id, b.titulo),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          if (_vitais.isNotEmpty && semHorario > 0)
            Text(
              '⏰ $semHorario sem horário. Sem bloco de tempo, vira desejo.',
              style: alnText(12, color: kAlnGold),
            ),
        ],
      ),
    );
  }

  Future<void> _hora(bool dormi) async {
    final t = await showTimePicker(
      context: context,
      initialTime: dormi
          ? const TimeOfDay(hour: 23, minute: 0)
          : const TimeOfDay(hour: 7, minute: 0),
    );
    if (t == null) return;
    final s =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() => dormi ? _dormi = s : _acordei = s);
  }

  @override
  Widget build(BuildContext context) {
    final zona = ref.watch(zonaAcaoProvider);
    final hoje = _hojeApi();
    final diaAsync = ref.watch(diaProvider(hoje));
    final now = DateTime.now();

    return AlnScaffold(
      mostrarAssistente: false,
      body: zona.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(zonaAcaoProvider)),
        data: (z) {
          _preencher(z);
          return Column(
            children: [
              LinearProgressIndicator(
                value: _progresso,
                minHeight: 3,
                color: _laranja,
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
                        children: [
                          if (_etapa == 0) ...[
                            _hero(now, z),
                            const SizedBox(height: 12),
                            _sequencia(ref.watch(checkinStreakProvider).value),
                            const SizedBox(height: 16),
                            _respiracao(),
                          ],
                          if (_etapa == 1) _etapaDeclare(),
                          if (_etapa == 2)
                            _secao(
                              n: 3,
                              titulo: 'Intenção do dia',
                              sub:
                                  'Qual ação de hoje prova a declaração que você acabou de fazer?',
                              ok: _intencao.text.trim().isNotEmpty,
                              obrigatorio: true,
                              child: Column(
                                children: [
                                  _campo(_intencao, 'Hoje eu vou…', linhas: 2),
                                  const SizedBox(height: 10),
                                  _campo(
                                    _sentir,
                                    'Quero me sentir… (calmo, focado, leve)',
                                  ),
                                ],
                              ),
                            ),
                          if (_etapa == 3) _etapaVitais(z),
                          if (_etapa == 4)
                            _secao(
                              n: 5,
                              titulo: 'Como estou agora',
                              sub:
                                  'Seja honesto. Isso alimenta seus gráficos de bem-estar.',
                              ok: _tocouEscala,
                              obrigatorio: true,
                              child: Column(
                                children: [
                                  _Escala(
                                    emoji: '🌡',
                                    titulo: 'Estresse',
                                    valor: _estresse,
                                    inverter: true,
                                    on: (v) => setState(() {
                                      _estresse = v;
                                      _tocouEscala = true;
                                    }),
                                  ),
                                  _Escala(
                                    emoji: '🫁',
                                    titulo: 'Ansiedade',
                                    valor: _ansiedade,
                                    inverter: true,
                                    on: (v) => setState(() {
                                      _ansiedade = v;
                                      _tocouEscala = true;
                                    }),
                                  ),
                                  _Escala(
                                    emoji: '🔋',
                                    titulo: 'Energia',
                                    valor: _energia,
                                    on: (v) => setState(() {
                                      _energia = v;
                                      _tocouEscala = true;
                                    }),
                                  ),
                                  _Escala(
                                    emoji: '🔥',
                                    titulo: 'Motivação',
                                    valor: _motivacao,
                                    on: (v) => setState(() {
                                      _motivacao = v;
                                      _tocouEscala = true;
                                    }),
                                  ),
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'Em geral, me sinto',
                                      style: alnText(12.5, color: kAlnTextSec),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final (nota, emoji, label) in const [
                                        (1, '😞', 'Péssimo'),
                                        (2, '😕', 'Mal'),
                                        (3, '😐', 'Ok'),
                                        (4, '🙂', 'Bem'),
                                        (5, '🤩', 'Excelente'),
                                      ])
                                        ChoiceChip(
                                          selected: _comoMeSinto == nota,
                                          showCheckmark: false,
                                          selectedColor: _laranja.withValues(
                                            alpha: 0.25,
                                          ),
                                          backgroundColor: kAlnSurfaceAlt,
                                          side: BorderSide(
                                            color: _comoMeSinto == nota
                                                ? _laranja
                                                : kAlnBorder,
                                          ),
                                          label: Text(
                                            '$emoji $label',
                                            style: alnText(12.5),
                                          ),
                                          onSelected: (_) => setState(
                                            () => _comoMeSinto = nota,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  _campo(
                                    _mindset,
                                    'Mindset de performance (opcional)',
                                  ),
                                ],
                              ),
                            ),
                          if (_etapa == 5)
                            _secao(
                              n: 6,
                              titulo: 'Sono da noite',
                              sub:
                                  'Opcional, mas é o que explica metade dos seus dias.',
                              ok: _dormi != null || _acordei != null,
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _horaBtn(
                                          Icons.bedtime_outlined,
                                          'Dormi às…',
                                          _dormi,
                                          () => _hora(true),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _horaBtn(
                                          Icons.wb_sunny_outlined,
                                          'Acordei às…',
                                          _acordei,
                                          () => _hora(false),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  _campo(
                                    _obsSono,
                                    'Observações do sono (opcional)',
                                  ),
                                ],
                              ),
                            ),
                          if (_etapa == 6)
                            _secao(
                              n: 7,
                              titulo: 'Gratidão',
                              sub:
                                  'Marque ou crie. Gratidão antes do celular muda o tom do dia.',
                              ok: _gratidaoTexto.text.trim().isNotEmpty,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  diaAsync.when(
                                    loading: () =>
                                        const LinearProgressIndicator(
                                          color: kAlnPrimary,
                                        ),
                                    error: (_, _) => GratidaoDiaCartoes(dia: hoje, gratidoes: const [], onMudou: () => invalidarGratidao(ref), onNova: () => novaGratidaoComTri(context, ref, dia: hoje)),
                                    data: (d) => GratidaoDiaCartoes(dia: hoje, gratidoes: d.gratidoes, onMudou: () => invalidarGratidao(ref), onNova: () => novaGratidaoComTri(context, ref, dia: hoje)),
                                  ),
                                  const SizedBox(height: 12),
                                  _campo(
                                    _gratidaoTexto,
                                    'Por quê? (opcional)',
                                    linhas: 2,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _barraInferior(),
            ],
          );
        },
      ),
    );
  }

  Widget _hero(DateTime now, ZonaAcao z) {
    final data =
        '${_dias[now.weekday - 1]}, ${now.day} de ${_meses[now.month - 1]}';
    final feito = z.checkinMatinalFeito;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _laranja.withValues(alpha: 0.28),
            kAlnPrimary.withValues(alpha: 0.22),
            kAlnSurface,
          ],
        ),
        border: Border.all(color: _laranja.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Text('☀️', style: TextStyle(fontSize: 44)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Check-in matinal',
                  style: alnText(22, weight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(data, style: alnText(13, color: kAlnTextSec)),
                const SizedBox(height: 8),
                Text(
                  feito
                      ? 'Hoje já está registrado. Você pode ajustar e salvar de novo.'
                      : 'Leva 3 minutos. Respire, declare, defina a intenção, escolha o Vital 3 com horários e diga como está.',
                  style: alnText(12.5, color: Colors.white70),
                ),
              ],
            ),
          ),
          if (feito)
            const Icon(Icons.check_circle_rounded, color: _verde, size: 28),
        ],
      ),
    );
  }

  /// Cartão da sequência: dias seguidos, recorde e os últimos 7 dias.
  Widget _sequencia(CheckinStreak? s) {
    if (s == null) return const SizedBox.shrink();
    const sem = ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'];
    final emRisco = !s.feitoHoje && s.atual > 0;
    final cor = emRisco ? _vermelho : _laranja;
    final titulo = s.atual == 0
        ? 'Comece sua sequência hoje'
        : '${s.atual} ${s.atual == 1 ? 'dia seguido' : 'dias seguidos'}';
    final base = emRisco
        ? 'Sua sequência de ${s.atual} dias acaba hoje se você não fizer o check-in.'
        : 'Recorde: ${s.melhor} · ${s.total} check-ins no último ano';
    final sub = s.pulos30 > 0
        ? '$base\nPulou ${s.pulos30} ${s.pulos30 == 1 ? 'dia' : 'dias'} nos últimos 30.'
        : base;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: emRisco ? 0.7 : 0.35)),
      ),
      child: Row(
        children: [
          Text(emRisco ? '⚠️' : '🔥', style: const TextStyle(fontSize: 30)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: alnText(16, weight: FontWeight.w800, color: cor),
                ),
                const SizedBox(height: 2),
                Text(sub, style: alnText(12, color: kAlnTextSec)),
              ],
            ),
          ),
          const SizedBox(width: 8),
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
                          color: d.feito ? _verde : kAlnSurfaceAlt,
                          border: Border.all(
                            color: d.feito
                                ? _verde
                                : (d.pulou ? kAlnGold : kAlnBorder),
                          ),
                        ),
                        child: d.feito
                            ? const Icon(
                                Icons.check_rounded,
                                size: 12,
                                color: Colors.black,
                              )
                            : (d.pulou
                                  ? const Icon(
                                      Icons.remove_rounded,
                                      size: 12,
                                      color: kAlnGold,
                                    )
                                  : null),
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

  Widget _respiracao() {
    return _CardSecao(
      n: 1,
      titulo: 'Respire',
      sub: 'Inspire 4s · segure 4s · solte 6s · 5 ciclos',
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
                            _laranja.withValues(alpha: 0.9),
                            kAlnPrimary.withValues(alpha: 0.5),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _laranja.withValues(alpha: 0.35),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                      child: Text(
                        _respirando ? fase : '🫁',
                        style: alnText(
                          _respirando ? 13 : 24,
                          weight: FontWeight.w700,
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
                      ? 'Concluído ✔'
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

  Widget _secao({
    required int n,
    required String titulo,
    required String sub,
    required bool ok,
    required Widget child,
    bool obrigatorio = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: _CardSecao(
      n: n,
      titulo: titulo,
      sub: sub,
      ok: ok,
      obrigatorio: obrigatorio,
      child: child,
    ),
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
            borderSide: const BorderSide(color: _laranja),
          ),
        ),
      );

  Widget _horaBtn(
    IconData icon,
    String vazio,
    String? valor,
    VoidCallback on,
  ) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(48),
      side: BorderSide(color: valor != null ? _laranja : kAlnBorder),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    icon: Icon(icon, size: 18),
    label: Text(valor ?? vazio),
    onPressed: on,
  );

  Widget _barraInferior() {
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
                if (widget.gate)
                  TextButton(
                    onPressed: _dispensar,
                    child: Text(
                      'Hoje não consigo',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                  )
                else
                  TextButton(
                    onPressed: () => context.pop(),
                    child: const Text('Cancelar'),
                  ),
                const Spacer(),
                if (_etapa > 0)
                  TextButton(
                    onPressed: () => setState(() => _etapa--),
                    child: const Text('Voltar'),
                  ),
                if (_etapa < _totalEtapas - 1)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _etapa == 1
                          ? const Color(0xFFF5C542)
                          : _laranja,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: const Text('Avançar'),
                    onPressed: () => setState(() => _etapa++),
                  )
                else ...[
                  if (!_minimoOk)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Text(
                        'Falta: $_falta',
                        style: alnText(12, color: kAlnTextSec),
                      ),
                    ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _laranja,
                      foregroundColor: Colors.black,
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
                              color: Colors.black,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Concluir check-in'),
                    onPressed: _minimoOk && !_salvando ? _salvar : null,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Cartão da revisão semanal: quais dias teve check-in e os motivos dos pulos.
class CheckinSemanaCard extends ConsumerWidget {
  final String inicio;
  const CheckinSemanaCard({super.key, required this.inicio});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(checkinSemanaProvider(inicio)).value;
    if (d == null) return const SizedBox.shrink();
    final dias = [
      for (final e in (d['dias'] as List? ?? const []))
        Map<String, dynamic>.from(e as Map),
    ];
    final feitos = (d['feitos'] as num?)?.toInt() ?? 0;
    final passados = (d['passados'] as num?)?.toInt() ?? 0;
    final pulados = dias
        .where((e) => e['pulou'] == true && e['feito'] != true)
        .toList();
    const sem = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '☀️ Check-in matinal',
                  style: alnText(15, weight: FontWeight.w800),
                ),
              ),
              Text(
                '$feitos/$passados dias',
                style: alnText(
                  13,
                  weight: FontWeight.w700,
                  color: feitos == passados && passados > 0 ? _verde : _laranja,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < dias.length; i++)
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: dias[i]['feito'] == true
                              ? _verde
                              : kAlnSurfaceAlt,
                          border: Border.all(
                            color: dias[i]['feito'] == true
                                ? _verde
                                : (dias[i]['pulou'] == true
                                      ? kAlnGold
                                      : (dias[i]['futuro'] == true
                                            ? kAlnBorder
                                            : _vermelho.withValues(
                                                alpha: 0.6,
                                              ))),
                          ),
                        ),
                        child: dias[i]['feito'] == true
                            ? const Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: Colors.black,
                              )
                            : (dias[i]['pulou'] == true
                                  ? const Icon(
                                      Icons.remove_rounded,
                                      size: 16,
                                      color: kAlnGold,
                                    )
                                  : (dias[i]['futuro'] == true
                                        ? null
                                        : Icon(
                                            Icons.close_rounded,
                                            size: 14,
                                            color: _vermelho.withValues(
                                              alpha: 0.8,
                                            ),
                                          ))),
                      ),
                      const SizedBox(height: 4),
                      Text(sem[i], style: alnText(10.5, color: kAlnTextSec)),
                    ],
                  ),
                ),
            ],
          ),
          if (pulados.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Dias pulados e motivos',
              style: alnText(12.5, weight: FontWeight.w700, color: kAlnGold),
            ),
            const SizedBox(height: 6),
            for (final p in pulados)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${(p['dia'] as String).substring(8, 10)}/${(p['dia'] as String).substring(5, 7)}'
                  '${(p['vezes'] as num? ?? 1) > 1 ? ' (${p['vezes']}×)' : ''}: ${p['motivo']}',
                  style: alnText(12.5, color: Colors.white70),
                ),
              ),
            const SizedBox(height: 4),
            Text(
              'Há um padrão? O que posso mudar na noite anterior para fazer o check-in?',
              style: alnText(12, color: kAlnTextSec),
            ),
          ] else if (feitos < passados) ...[
            const SizedBox(height: 10),
            Text(
              'Dias sem check-in e sem justificativa aparecem com ✕.',
              style: alnText(12, color: kAlnTextSec),
            ),
          ],
        ],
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
                    ? const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: Colors.black,
                      )
                    : Text('$n', style: alnText(12.5, weight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  titulo,
                  style: alnText(16, weight: FontWeight.w700),
                ),
              ),
              if (obrigatorio)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _laranja.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'obrigatório',
                    style: alnText(
                      10.5,
                      weight: FontWeight.w700,
                      color: _laranja,
                    ),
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
  final bool inverter;
  final ValueChanged<int> on;
  const _Escala({
    required this.emoji,
    required this.titulo,
    required this.valor,
    required this.on,
    this.inverter = false,
  });

  Color _cor(int i) {
    final bom = inverter ? 6 - i : i;
    return bom >= 4 ? _verde : (bom <= 2 ? _vermelho : kAlnGold);
  }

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

class _DispensaDialog extends StatefulWidget {
  const _DispensaDialog();

  @override
  State<_DispensaDialog> createState() => _DispensaDialogState();
}

class _DispensaDialogState extends State<_DispensaDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = _c.text.trim().length >= 10;
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text(
        'Pular o check-in de hoje?',
        style: alnText(17, weight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quem não mede, não melhora. Se for emergência, diga o motivo (mín. 10 caracteres). '
            'O bloqueio volta na próxima vez que você abrir o app.',
            style: alnText(12.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _c,
            maxLines: 2,
            autofocus: true,
            style: alnText(14),
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Motivo…'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Voltar e fazer'),
        ),
        TextButton(
          onPressed: ok ? () => Navigator.pop(context, _c.text.trim()) : null,
          child: const Text('Pular'),
        ),
      ],
    );
  }
}
