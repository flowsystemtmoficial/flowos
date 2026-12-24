import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/dias.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'gratidao_screen.dart' show GratidaoDiaChips;
import 'piramide_screen.dart' show corScore;
import 'widgets/dias_epico.dart';
import 'widgets/dias_graficos_painel.dart';
import 'zona_acao_screen.dart' show abrirCheckinMatinalGlobal;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _azul = Color(0xFF60A5FA);
const _laranja = Color(0xFFE8913A);
const _camposTextoEditaveis = [
  'treinos',
  'conquistaDia',
  'gratidao',
  'notasMausHabitos',
];

String _api(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _ddmm(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
String _hm(int min) => '${min ~/ 60}h${(min % 60).toString().padLeft(2, '0')}';
String _num(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Vida do avatar em 5 corações (média do score dos últimos 7 dias).
String coracoes(int? vida) {
  if (vida == null) return '🤍🤍🤍🤍🤍';
  final cheios = (vida / 20).round().clamp(0, 5);
  return '${'❤️' * cheios}${'🤍' * (5 - cheios)}';
}

void invalidarDias(WidgetRef ref) {
  ref.invalidate(diaProvider);
  ref.invalidate(diasProvider);
  ref.invalidate(diasMesProvider);
}

/// Card de um dia (lista do ciclo) — mesmo padrão visual da lista de Meses.
class _DiaLinha extends StatelessWidget {
  final DiaCiclo d;
  final VoidCallback onTap;
  const _DiaLinha({required this.d, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hoje = _api(d.dia) == _api(DateTime.now());
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: hoje ? _azul : kAlnBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_ddmm(d.dia)} · ${d.diaSemana}',
                    style: alnText(15, weight: FontWeight.w800),
                  ),
                ),
                if (d.scoreDia != null)
                  Text(
                    '${d.scoreDia}',
                    style: alnText(
                      16,
                      weight: FontWeight.w900,
                      color: corScore(d.scoreDia),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (d.registrado)
              Wrap(
                spacing: 10,
                runSpacing: 4,
                children: [
                  if (d.intDe('comoMeSinto') != null)
                    Text(
                      kComoMeSinto[d.intDe('comoMeSinto')! - 1].$2,
                      style: alnText(12),
                    ),
                  Text(
                    '🌙 ${d.horasSono != null ? '${_num(d.horasSono!)}h' : '—'}',
                    style: alnText(12),
                  ),
                  Text(
                    '💧 ${d.litros != null ? '${_num(d.litros!)}L' : '—'}',
                    style: alnText(12),
                  ),
                  Text('⚡ ${d.scoreAcao}%', style: alnText(12)),
                  Text('⏱ ${_hm(d.tempoProdutivo)}', style: alnText(12)),
                  if (d.habitosProgramados > 0)
                    Text(
                      '🔁 ${d.habitosFeitos}/${d.habitosProgramados}',
                      style: alnText(12),
                    ),
                ],
              )
            else
              Text(
                'Sem registro — toque para registrar',
                style: alnText(12, color: kAlnTextSec),
              ),
          ],
        ),
      ),
    );
  }
}

/// Ciclo: os dias registrados, com resumo por semana.
class DiasDoCicloSecao extends ConsumerWidget {
  final String cicloId;
  const DiasDoCicloSecao({super.key, required this.cicloId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(diasProvider(cicloId)).valueOrNull;
    final registrados = d?.dias.where((x) => x.registrado).length ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AlnSecaoTitulo(
          titulo: 'Dias do ciclo',
          emoji: '📅',
          cor: _azul,
          fontSize: 18,
        ),
        const SizedBox(height: 8),
        if (d != null) ...[
          Text(
            '$registrados de ${d.dias.length} dia(s) registrados até hoje.',
            style: alnText(12.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 8),
          for (final s in d.semanas.take(3))
            Text(
              '${s.semana != null ? 'Semana ${s.semana}' : 'Fora do ciclo'} · score ${s.scoreDia?.round() ?? '—'} · '
              'ação ${s.scoreAcao?.round() ?? '—'}% · sono ${s.horasSono ?? '—'}h · água ${s.litros ?? '—'}L'
              '${s.foco != null ? ' · 🎯 ${s.foco}' : ''}',
              style: alnText(12),
            ),
          const SizedBox(height: 8),
          for (final x in d.dias.take(7))
            _DiaLinha(
              d: x,
              onTap: () async {
                await context.push('/alinhamento/dias/${_api(x.dia)}');
                invalidarDias(ref);
              },
            ),
        ],
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _azul),
              icon: const Icon(Icons.today_rounded, size: 18),
              label: const Text('Registrar hoje'),
              onPressed: () async {
                await context.push('/alinhamento/dias/${_api(DateTime.now())}');
                invalidarDias(ref);
              },
            ),
            TextButton(
              onPressed: () => context.push('/alinhamento/dias?ciclo=$cicloId'),
              child: const Text('Ver todos os dias'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Todos os dias de um ciclo (ou do ciclo atual), agrupados por semana.
class DiasScreen extends ConsumerStatefulWidget {
  final String? cicloId;
  const DiasScreen({super.key, this.cicloId});

  @override
  ConsumerState<DiasScreen> createState() => _DiasScreenState();
}

class _DiasScreenState extends ConsumerState<DiasScreen> {
  String? get cicloId => widget.cicloId;
  String _mes = AlnSeletorMes.atual();

  Future<void> _metas(BuildContext context, WidgetRef ref, MetasDia m) async {
    final habitosLista =
        ref.read(habitosProvider).asData?.value.habitos ?? const [];
    final habitoAgua = habitosLista
        .where(
          (h) =>
              h.ativo &&
              (h.unidadeHabito == 'L' ||
                  h.unidadeHabito == 'ml' ||
                  RegExp(
                    r'\b([aá]gua|hidrat)\b',
                    caseSensitive: false,
                  ).hasMatch(h.titulo)),
        )
        .firstOrNull;
    final habitoTreino = habitosLista
        .where(
          (h) =>
              h.ativo &&
              (h.unidadeHabito.toLowerCase() == 'kcal' ||
                  RegExp(
                    r'\b(treino|treinar|caloria|kcal|corrida|academia|exerc[ií]cio)\b',
                    caseSensitive: false,
                  ).hasMatch(h.titulo)),
        )
        .firstOrNull;

    final aguaHabitL = habitoAgua != null && habitoAgua.valorIdealHabito > 0
        ? (habitoAgua.unidadeHabito == 'L'
              ? habitoAgua.valorIdealHabito
              : habitoAgua.valorIdealHabito / 1000.0)
        : null;
    final kcalHabit =
        habitoTreino != null &&
            habitoTreino.unidadeHabito.toLowerCase() == 'kcal' &&
            habitoTreino.valorIdealHabito > 0
        ? habitoTreino.valorIdealHabito.round()
        : null;

    final c = {
      'metaAguaL': TextEditingController(text: _num(aguaHabitL ?? m.metaAguaL)),
      'garrafaMl': TextEditingController(text: '${m.garrafaMl}'),
      'metaKcal': TextEditingController(text: '${kcalHabit ?? m.metaKcal}'),
      'metaSonoH': TextEditingController(text: _num(m.metaSonoH)),
      'metaProdutivoMin': TextEditingController(text: '${m.metaProdutivoMin}'),
    };
    const rotulos = {
      'metaAguaL': '💧 Meta de água (litros)',
      'garrafaMl': '🍶 Tamanho da garrafa (ml)',
      'metaKcal': '🔥 Meta de calorias (kcal)',
      'metaSonoH': '🌙 Meta de sono (horas)',
      'metaProdutivoMin': '⏱ Meta de tempo produtivo (min)',
    };
    final hints = {
      if (habitoAgua != null) 'metaAguaL': 'Do hábito: ${habitoAgua.titulo}',
      if (habitoTreino != null)
        'metaKcal': 'Do hábito de treino: ${habitoTreino.titulo}',
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text(
          'Metas do dia',
          style: alnText(17, weight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final e in c.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: e.value,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: alnText(14),
                    decoration: alnInputDecoration(
                      label: rotulos[e.key],
                      hint: hints[e.key],
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(alinhamentoRepositoryProvider).salvarMetasDia({
        for (final e in c.entries)
          e.key: double.tryParse(e.value.text.trim().replaceAll(',', '.')),
      });
      invalidarDias(ref);
    }
    for (final x in c.values) {
      x.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Com ?ciclo=... mostra o ciclo inteiro; sem ele, navega mês a mês.
    final async = cicloId != null
        ? ref.watch(diasProvider(cicloId))
        : ref.watch(diasMesProvider(_mes));
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.revisao),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('📅 Dias', style: alnText(19, weight: FontWeight.w800)),
        actions: [
          TextButton.icon(
            onPressed: () => context.go('/alinhamento/dia'),
            icon: const Icon(
              Icons.wb_sunny_rounded,
              color: Colors.amberAccent,
              size: 17,
            ),
            label: Text(
              'Hoje',
              style: alnText(
                13,
                color: Colors.amberAccent,
                weight: FontWeight.w800,
              ),
            ),
          ),
          if (async.valueOrNull != null)
            IconButton(
              tooltip: 'Metas do dia',
              icon: const Icon(Icons.tune_rounded, color: Colors.white),
              onPressed: () => _metas(context, ref, async.valueOrNull!.metas),
            ),
        ],
      ),
      body: async.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(cicloId != null ? diasProvider(cicloId) : diasMesProvider(_mes))),
        data: (d) {
          final desc = [...d.dias]..sort((a, b) => b.dia.compareTo(a.dia));
          final porSemana = <int?, List<DiaCiclo>>{};
          for (final x in desc) {
            porSemana.putIfAbsent(x.semana, () => []).add(x);
          }
          final agora = DateTime.now();
          final hoje = desc
              .where((x) => DateUtils.isSameDay(x.dia, agora))
              .firstOrNull;
          Future<void> abrir(DiaCiclo x) async {
            await context.push('/alinhamento/dias/${_api(x.dia)}');
            invalidarDias(ref);
          }

          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => invalidarDias(ref),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 48),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (cicloId == null)
                        AlnSeletorMes(
                          mes: _mes,
                          onChanged: (m) => setState(() => _mes = m),
                        ),
                      if (d.ciclo != null)
                        Text(
                          '🗓️ ${d.ciclo!.titulo}',
                          style: alnText(13, color: kAlnTextSec),
                        ),
                      const SizedBox(height: 10),
                      DiasHeroHoje(
                        hoje: hoje,
                        metas: d.metas,
                        sequencia: sequenciaDeDias(desc, agora),
                        registradosCiclo: desc
                            .where((x) => x.registrado)
                            .length,
                        totalCiclo: desc.length,
                        onAbrir: () async {
                          await context.push(
                            '/alinhamento/dias/${_api(agora)}',
                          );
                          invalidarDias(ref);
                        },
                        onCheckin: () =>
                            abrirCheckinMatinalGlobal(context, ref),
                      ),
                      DiasFaixaSemana(diasDesc: desc, onTap: abrir),
                      DiasGraficosPainel(
                        dias: d.dias,
                        metas: d.metas,
                        onSelectDia: abrir,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Últimos dias',
                        style: alnText(13, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 10),
                      for (final e in porSemana.entries) ...[
                        Builder(
                          builder: (context) {
                            final s = d.semanas
                                .where((x) => x.semana == e.key)
                                .firstOrNull;
                            return DiasCabecalhoSemana(
                              texto:
                                  '${e.key != null ? 'SEMANA ${e.key}' : 'FORA DO CICLO'}'
                                  '${s?.scoreDia != null ? ' · SCORE MÉDIO ${s!.scoreDia!.round()}' : ''}'
                                  '${s?.foco != null ? ' · 🎯 ${s!.foco}' : ''}',
                            );
                          },
                        ),
                        for (final x in e.value)
                          DiaCardEpico(d: x, onTap: () => abrir(x)),
                      ],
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
}

/// Registro de um dia.
class DiaFormScreen extends ConsumerWidget {
  final String dia;
  final bool autoAbrirCheckin;
  const DiaFormScreen({
    super.key,
    required this.dia,
    this.autoAbrirCheckin = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(diaProvider(dia))
        .when(
          loading: () => const AlnScaffold(
            backgroundColor: kAlnBackground,
            bottomNavigationBar: AlnBottomNav(index: AlnBottomNav.revisao),
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => AlnScaffold(
            backgroundColor: kAlnBackground,
            bottomNavigationBar: const AlnBottomNav(
              index: AlnBottomNav.revisao,
            ),
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: FlowErrorView(error: e, onRetry: () => ref.invalidate(diaProvider(dia))),
          ),
          data: (d) => _DiaForm(
            key: ValueKey('$dia-$autoAbrirCheckin'),
            d: d,
            autoAbrirCheckin: autoAbrirCheckin,
          ),
        );
  }
}

class _DiaForm extends ConsumerStatefulWidget {
  final DiaCiclo d;
  final bool autoAbrirCheckin;
  const _DiaForm({super.key, required this.d, this.autoAbrirCheckin = false});

  @override
  ConsumerState<_DiaForm> createState() => _DiaFormState();
}

class _DiaFormState extends ConsumerState<_DiaForm> {
  DiaCiclo get d => widget.d;
  bool _checkinAutoDisparado = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoAbrirCheckin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_checkinAutoDisparado) {
          _checkinAutoDisparado = true;
          abrirCheckinMatinalGlobal(context, ref);
        }
      });
    }
  }

  late final Map<String, dynamic> _v = {
    for (final k in const [
      'garrafas',
      'refeicoes',
      'refeicoesSaudaveis',
      'dieta',
      'treinar',
      'meditacaoManha',
      'meditacaoNoite',
      'leitura',
      'pesquisar',
      'visualizacao',
      'conquistaId',
    ])
      k: d.campos[k],
  };
  late final Map<String, TextEditingController> _t = {
    for (final k in _camposTextoEditaveis)
      k: TextEditingController(text: d.textoDe(k)),
    for (final k in const [
      'totalKcal',
      'treinoMin',
      'meditacaoMin',
      'leituraMin',
      'tempoProdutivoManual',
    ])
      k: TextEditingController(text: d.intDe(k)?.toString() ?? ''),
  };
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in _t.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    final data = <String, dynamic>{
      'dia': _api(d.dia),
      ..._v,
      for (final k in _camposTextoEditaveis) k: _t[k]!.text.trim(),
      for (final k in const [
        'totalKcal',
        'treinoMin',
        'meditacaoMin',
        'leituraMin',
        'tempoProdutivoManual',
      ])
        k: int.tryParse(_t[k]!.text.trim()),
    };
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarDia(data);
      invalidarDias(ref);
      ref.invalidate(zonaAlinhamentoProvider);
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('📅 Dia salvo.')));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Widget _cardSecao(
    String emoji,
    String titulo,
    Color cor,
    List<Widget> filhos,
  ) => Container(
    margin: const EdgeInsets.only(top: 16),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [cor.withValues(alpha: 0.10), kAlnSurface],
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: cor.withValues(alpha: 0.35)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: cor.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: cor.withValues(alpha: 0.45)),
          ),
          child: Text(
            '${titulo.toUpperCase()} $emoji',
            style: alnText(
              11.5,
              weight: FontWeight.w900,
              color: cor,
              spacing: 0.9,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...filhos,
      ],
    ),
  );

  Widget _texto(String k, String label, {String? hint, int max = 4}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: _t[k],
      minLines: 1,
      maxLines: max,
      textCapitalization: TextCapitalization.sentences,
      style: alnText(14),
      decoration: alnInputDecoration(label: label, hint: hint),
    ),
  );

  Widget _numero(String k, String label) => TextField(
    controller: _t[k],
    keyboardType: TextInputType.number,
    style: alnText(14),
    decoration: alnInputDecoration(label: label),
  );

  Widget _check(String k, String label) => FilterChip(
    selected: _v[k] == true,
    onSelected: (s) => setState(() => _v[k] = s),
    label: Text(label),
  );

  Widget _contador(String k, String label, {String? sufixo}) {
    final n = (_v[k] as num?)?.toInt() ?? 0;
    return Row(
      children: [
        Expanded(child: Text(label, style: alnText(13.5))),
        IconButton(
          icon: const Icon(
            Icons.remove_circle_outline_rounded,
            color: kAlnTextSec,
          ),
          onPressed: n > 0 ? () => setState(() => _v[k] = n - 1) : null,
        ),
        Text('$n${sufixo ?? ''}', style: alnText(15, weight: FontWeight.w800)),
        IconButton(
          icon: const Icon(Icons.add_circle_outline_rounded, color: _azul),
          onPressed: () => setState(() => _v[k] = n + 1),
        ),
      ],
    );
  }

  Widget _status(String texto) => Padding(
    padding: const EdgeInsets.only(top: 2, bottom: 6),
    child: Text(
      texto,
      style: alnText(12.5, weight: FontWeight.w700, color: kAlnTextSec),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final m = d.metas;
    final garrafas = (_v['garrafas'] as num?)?.toInt();
    final litrosAgora = garrafas == null || m == null
        ? null
        : garrafas * m.garrafaMl / 1000;
    final isHoje = _api(d.dia) == _api(DateTime.now());
    final habitosLista =
        ref.watch(habitosProvider).asData?.value.habitos ?? const [];
    final habitoAgua = habitosLista
        .where(
          (h) =>
              h.ativo &&
              (h.unidadeHabito == 'L' ||
                  h.unidadeHabito == 'ml' ||
                  RegExp(
                    r'\b([aá]gua|hidrat)\b',
                    caseSensitive: false,
                  ).hasMatch(h.titulo)),
        )
        .firstOrNull;
    final zonaAcao = ref.watch(zonaAcaoProvider).asData?.value;
    final checkinFeito = zonaAcao?.checkinMatinalFeito ?? false;
    final execDia = zonaAcao?.dia ?? const <String, dynamic>{};
    final intencaoDia = (execDia['intencao'] as String?)?.trim();
    final sentirDia = (execDia['sentir'] as String?)?.trim();

    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.revisao),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '☀️ Dia · ${d.diaSemana}, ${_ddmm(d.dia)}',
          style: alnText(17, weight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Check-in matinal',
            icon: Icon(
              checkinFeito ? Icons.wb_sunny_rounded : Icons.wb_sunny_outlined,
              color: checkinFeito
                  ? const Color(0xFF10B981)
                  : Colors.amberAccent,
            ),
            onPressed: () => abrirCheckinMatinalGlobal(context, ref),
          ),
          IconButton(
            tooltip: 'Histórico de dias do ciclo',
            icon: const Icon(Icons.calendar_month_rounded, color: Colors.white),
            onPressed: () => context.push('/alinhamento/dias'),
          ),
          IconButton(
            tooltip: 'Dia anterior',
            icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
            onPressed: () => context.pushReplacement(
              '/alinhamento/dias/${_api(d.dia.subtract(const Duration(days: 1)))}',
            ),
          ),
          if (d.hoje == null || d.dia.isBefore(d.hoje!))
            IconButton(
              tooltip: 'Próximo dia',
              icon: const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white,
              ),
              onPressed: () => context.pushReplacement(
                '/alinhamento/dias/${_api(d.dia.add(const Duration(days: 1)))}',
              ),
            ),
        ],
      ),
      body: AlnCentro(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          children: [
            // ── Card de Check-in Matinal do Dia ──
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    checkinFeito
                        ? const Color(0xFF10B981).withValues(alpha: 0.14)
                        : Colors.amber.withValues(alpha: 0.16),
                    kAlnSurface,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: checkinFeito
                      ? const Color(0xFF10B981).withValues(alpha: 0.45)
                      : Colors.amberAccent.withValues(alpha: 0.55),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.wb_sunny_rounded,
                        color: checkinFeito
                            ? const Color(0xFF10B981)
                            : Colors.amberAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          checkinFeito
                              ? '☀️ Check-in Matinal Concluído'
                              : '☀️ Check-in Matinal Pendente',
                          style: alnText(15, weight: FontWeight.w800),
                        ),
                      ),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: checkinFeito
                              ? const Color(0xFF10B981).withValues(alpha: 0.18)
                              : Colors.amberAccent.withValues(alpha: 0.2),
                          foregroundColor: checkinFeito
                              ? const Color(0xFF10B981)
                              : Colors.amberAccent,
                        ),
                        onPressed: () =>
                            abrirCheckinMatinalGlobal(context, ref),
                        icon: Icon(
                          checkinFeito
                              ? Icons.edit_rounded
                              : Icons.play_arrow_rounded,
                          size: 16,
                        ),
                        label: Text(
                          checkinFeito ? 'Editar' : 'Fazer Check-in',
                          style: alnText(
                            12,
                            color: checkinFeito
                                ? const Color(0xFF10B981)
                                : Colors.amberAccent,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (checkinFeito) ...[
                    if (intencaoDia != null && intencaoDia.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '🎯 Intenção: “$intencaoDia”',
                          style: alnText(13.5, weight: FontWeight.w700),
                        ),
                      ),
                    if (sentirDia != null && sentirDia.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '✨ Como quero me sentir: $sentirDia',
                          style: alnText(12.5, color: kAlnTextSec),
                        ),
                      ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final (emoji, rotulo, val) in [
                          ('🌡', 'Estresse', execDia['estresseManha']),
                          ('🫁', 'Ansiedade', execDia['ansiedadeManha']),
                          ('🔋', 'Energia', execDia['energia']),
                          ('🔥', 'Motivação', execDia['motivacao']),
                        ])
                          if (val != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: kAlnBackground.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: kAlnBorder),
                              ),
                              child: Text(
                                '$emoji $rotulo: $val/5',
                                style: alnText(11.5, weight: FontWeight.w700),
                              ),
                            ),
                      ],
                    ),
                  ] else
                    Text(
                      'Defina a intenção do seu dia, como quer se sentir e calibre seu estado inicial (Estresse, Ansiedade, Energia e Motivação).',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                ],
              ),
            ),

            // ── Herói do dia ──
            DiasHeroHoje(
              hoje: d,
              metas: m ?? const MetasDia(3, 500, 2200, 8, 240),
              onCheckin: () => abrirCheckinMatinalGlobal(context, ref),
            ),
            Center(
              child: Text(
                'Score do dia = ação 35% · saúde 25% · produtividade 20% · mente 20%.',
                style: alnText(11, color: kAlnTextSec),
              ),
            ),

            const SizedBox(height: 16),
            Text(
              'Check-in matinal e fechamento',
              style: alnText(15, weight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Registre mente, sono, intenção e gratidão no check-in matinal, ou feche o dia com o TRI.',
              style: alnText(12.5, color: kAlnTextSec),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => abrirCheckinMatinalGlobal(context, ref),
                  icon: const Icon(Icons.wb_sunny_rounded, size: 18),
                  label: const Text('Check-in matinal'),
                ),
                if (DateUtils.isSameDay(d.dia, DateTime.now()))
                  OutlinedButton.icon(
                    onPressed: () => context.push('/alinhamento/fechamento'),
                    icon: Icon(
                      fechamentoLiberado()
                          ? Icons.nightlight_round
                          : Icons.lock_clock_rounded,
                      size: 18,
                    ),
                    label: Text(
                      fechamentoLiberado()
                          ? 'Fechar o dia'
                          : 'Fecha às ${kFechamentoHoraLiberacao}h',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ref
                .watch(
                  semanaRegistroProvider(
                    _api(
                      DateTime(
                        d.dia.year,
                        d.dia.month,
                        d.dia.day - d.dia.weekday + 1,
                      ),
                    ),
                  ),
                )
                .when(
                  loading: () =>
                      const LinearProgressIndicator(color: kAlnPrimary),
                  error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(semanaRegistroProvider( _api( DateTime( d.dia.year, d.dia.month, d.dia.day - d.dia.weekday + 1, ), ), )), compact: true),
                  data: (semana) => Text(
                    '🎯 Foco da semana: ${semana.s('focoSemana') ?? 'defina no planejamento semanal'}',
                    style: alnText(13, color: kAlnTextSec),
                  ),
                ),

            // ── Saúde ──
            _cardSecao('💧', 'Saúde', const Color(0xFF38BDF8), [
              if (isHoje && habitoAgua != null)
                Builder(
                  builder: (context) {
                    final un = habitoAgua.unidadeHabito;
                    final ideal = habitoAgua.valorIdealHabito > 0
                        ? habitoAgua.valorIdealHabito
                        : 2.0;
                    final mlHoje = un == 'L'
                        ? (habitoAgua.qtdHoje * 1000).round()
                        : habitoAgua.qtdHoje.round();
                    final mlAlvo = un == 'L'
                        ? (ideal * 1000).round()
                        : ideal.round();
                    final pct = mlAlvo > 0
                        ? ((mlHoje / mlAlvo) * 100).clamp(0, 100).round()
                        : 0;
                    final faltamMl = (mlAlvo - mlHoje).clamp(0, mlAlvo);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: const Color(
                            0xFF38BDF8,
                          ).withValues(alpha: 0.38),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.water_drop_rounded,
                                color: Color(0xFF38BDF8),
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '💧 Hidratação (${habitoAgua.titulo}): $mlHoje ml / $mlAlvo ml ($pct%)',
                                  style: alnText(
                                    12.5,
                                    color: Colors.white,
                                    weight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => context.push(
                                  '/alinhamento/habitos/${habitoAgua.id}/estatisticas',
                                ),
                                child: const Text('Ver hábito'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (pct.clamp(0, 100)) / 100,
                              minHeight: 7,
                              backgroundColor: kAlnBorder,
                              valueColor: AlwaysStoppedAnimation(
                                pct >= 100
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFF38BDF8),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              for (final (ml, rotulo) in const [
                                (200, '🥤 +200 ml'),
                                (300, '🥛 +300 ml'),
                                (500, '🍼 +500 ml'),
                              ])
                                ActionChip(
                                  backgroundColor: const Color(
                                    0xFF0284C7,
                                  ).withValues(alpha: 0.22),
                                  side: BorderSide(
                                    color: const Color(
                                      0xFF38BDF8,
                                    ).withValues(alpha: 0.45),
                                  ),
                                  label: Text(
                                    rotulo,
                                    style: alnText(
                                      11.5,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                  onPressed: () async {
                                    try {
                                      await ref
                                          .read(alinhamentoRepositoryProvider)
                                          .marcarHoje(
                                            habitoAgua.id,
                                            true,
                                            addMl: ml,
                                          );
                                      ref.invalidate(habitosProvider);
                                      invalidarDias(ref);
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(content: Text(e.toString())),
                                        );
                                      }
                                    }
                                  },
                                ),
                              Text(
                                faltamMl > 0
                                    ? 'Faltam $faltamMl ml'
                                    : '🏆 Meta de ${(mlAlvo / 1000).toStringAsFixed(1)}L batida!',
                                style: alnText(
                                  11,
                                  color: faltamMl > 0
                                      ? const Color(0xFF7DD3FC)
                                      : const Color(0xFF10B981),
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                )
              else ...[
                _contador('garrafas', '🍶 Garrafas de água bebidas'),
                _status(
                  litrosAgora == null
                      ? d.statusAgua
                      : '${_num(litrosAgora)} L de ${_num(m!.metaAguaL)} L (garrafa de ${m.garrafaMl} ml) · ${d.statusAgua}',
                ),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.restaurant_menu_rounded, size: 16),
                  label: const Text('Itens & Cardápio'),
                  onPressed: () => context.push('/alinhamento/cardapio'),
                ),
              ),
              if (d.refeicoesDia.isNotEmpty) ...[
                Text(
                  '🍽️ O que comi (Refeições & Receitas)',
                  style: alnText(13, weight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final r in d.refeicoesDia)
                      FilterChip(
                        selected: r.marcado,
                        label: Text(
                          '${r.icone ?? '🍽️'} ${r.nome}${r.kcal != null ? ' · ${r.kcal!.round()} kcal' : ''}${r.saudavel ? ' ✅' : ''}',
                        ),
                        onSelected: (s) async {
                          try {
                            await ref
                                .read(alinhamentoRepositoryProvider)
                                .marcarRefeicaoDia(
                                  r.id,
                                  dia: _api(d.dia),
                                  marcado: s,
                                );
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.toString())),
                              );
                            }
                          }
                          ref.invalidate(diaProvider(_api(d.dia)));
                          ref.invalidate(refeicoesProvider);
                        },
                      ),
                  ],
                ),
                if (d.refeicoesAuto != null)
                  _status(
                    'Das refeições marcadas: ${d.refeicoesAuto!.n} refeição(ões), ${d.refeicoesAuto!.saudaveis} saudável(is), '
                    '${d.refeicoesAuto!.kcal} kcal — usados quando os campos abaixo ficam vazios.',
                  ),
                const SizedBox(height: 8),
              ],
              _contador('refeicoes', '🍽️ Refeições'),
              _contador('refeicoesSaudaveis', '🥗 Refeições saudáveis'),
              _numero('totalKcal', '🔥 Total de kcal'),
              _status(d.statusKcal),
              Wrap(
                spacing: 8,
                children: [
                  _check('dieta', '🥦 Segui a dieta'),
                  _check('treinar', '🏋️ Treinei'),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      d.corridasDia == null
                          ? '🏃 Nenhuma corrida neste dia'
                          : '🏃 ${d.corridasDia!.n} corrida(s) · ${d.corridasDia!.km} km · ${d.corridasDia!.minutos} min',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await context.push(
                        '/alinhamento/corridas/nova?dia=${_api(d.dia)}',
                      );
                      ref.invalidate(diaProvider(_api(d.dia)));
                    },
                    child: const Text('+ Corrida'),
                  ),
                ],
              ),
              _texto(
                'treinos',
                '🏋️ Treinos',
                hint: 'Ex: Peito e tríceps, corrida 5 km',
              ),
              _numero('treinoMin', '⏱ Minutos de treino'),
              _status('❤️ Saúde: ${d.statusSaude}'),
            ]),

            // ── Rituais ──
            _cardSecao('🧘', 'Rituais do dia', const Color(0xFFA78BFA), [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _check('meditacaoManha', '🌅 Meditação manhã'),
                  _check('meditacaoNoite', '🌙 Meditação noite'),
                  _check('leitura', '📚 Leitura'),
                  _check('pesquisar', '🔎 Pesquisar'),
                  _check('visualizacao', '👁️ Visualização'),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _numero('meditacaoMin', '🧘 Meditação (min)'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _numero('leituraMin', '📚 Leitura (min)')),
                ],
              ),
              _status(
                '${d.meditar ? '✅ Meditou' : '⬜ Meditar'} · ${d.statusDisciplinaHabitos}',
              ),
            ]),

            // ── Maus Hábitos & Anti-Hábitos (Dia Limpo) ──
            _cardSecao(
              '🛡️',
              'Maus Hábitos / Anti-Hábitos (Dia Limpo)',
              const Color(0xFFEF4444),
              [
                if (d.mausHabitosDia.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: kAlnSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: Row(
                      children: [
                        const Text('🛡️', style: TextStyle(fontSize: 20)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Nenhum anti-hábito cadastrado. Crie um para registrar seus dias limpos e alimentar a corrente semanal.',
                            style: alnText(12, color: kAlnTextSec),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              context.push('/alinhamento/habitos/novo'),
                          child: const Text('+ Criar'),
                        ),
                      ],
                    ),
                  )
                else ...[
                  for (final mh in d.mausHabitosDia)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: kAlnSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: mh.resistido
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
                                      mh.titulo,
                                      style: alnText(
                                        14.5,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      mh.resistido
                                          ? '🛡️ Dia limpo · Streak: ${mh.streakLimpo} dia(s) consecutivo(s)'
                                          : '⚠️ Toque para registrar vitória (dia limpo)',
                                      style: alnText(
                                        11.5,
                                        color: mh.resistido
                                            ? const Color(0xFF34D399)
                                            : kAlnTextSec,
                                        weight: mh.resistido
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: mh.resistido
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF374151),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  minimumSize: Size.zero,
                                ),
                                icon: Icon(
                                  mh.resistido
                                      ? Icons.verified_user_rounded
                                      : Icons.shield_outlined,
                                  size: 16,
                                ),
                                label: Text(
                                  mh.resistido
                                      ? 'Resisti 🛡️'
                                      : 'Marcar vitória',
                                  style: alnText(12, weight: FontWeight.w700),
                                ),
                                onPressed: () async {
                                  try {
                                    await ref
                                        .read(alinhamentoRepositoryProvider)
                                        .toggleMauHabitoDia(
                                          mh.id,
                                          dia: _api(d.dia),
                                          resistido: !mh.resistido,
                                        );
                                    invalidarDias(ref);
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(content: Text(e.toString())),
                                      );
                                    }
                                  }
                                },
                              ),
                            ],
                          ),
                          if (mh.gatilhoRecaida != null &&
                              mh.gatilhoRecaida!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black26,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '⚠️ Gatilho: ${mh.gatilhoRecaida}',
                                style: alnText(
                                  11.5,
                                  color: const Color(0xFFFCA5A5),
                                ),
                              ),
                            ),
                          ],
                          if (mh.comoEvitar != null &&
                              mh.comoEvitar!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black26,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '🛡️ Defesa: ${mh.comoEvitar}',
                                style: alnText(
                                  11.5,
                                  color: const Color(0xFF93C5FD),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  _texto(
                    'notasMausHabitos',
                    'Observações sobre impulsos & vitórias',
                    hint: 'Como lidou com os gatilhos hoje? O que funcionou?',
                  ),
                  const SizedBox(height: 6),
                ],
              ],
            ),

            // ── Produtividade ──
            _cardSecao('⏱', 'Produtividade', const Color(0xFFF59E0B), [
              _status(
                'Tempo produtivo: ${d.statusTempoProdutivo} · executado nas tarefas e hábitos: ${_hm(d.tempoProdutivoAuto)} · '
                '${d.tarefasFeitas} tarefa(s), ${d.vitaisFeitas} vital(is)',
              ),
              _numero(
                'tempoProdutivoManual',
                'Tempo produtivo (min) — opcional, sobrescreve o automático',
              ),
              _status(
                'Tempo total: ${_hm(d.tempoTotal)} (produtivo + treino + leitura + meditação)',
              ),
            ]),

            // ── Conquistas & gratidão ──
            _cardSecao('🏆', 'Conquistas & gratidão', kAlnGold, [
              _texto('conquistaDia', '🏅 Conquista do dia'),
              Text(
                '🏆 Conquista da jornada (conexão)',
                style: alnText(13, weight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in d.conquistas)
                    ChoiceChip(
                      selected: _v['conquistaId'] == c.id,
                      onSelected: (s) =>
                          setState(() => _v['conquistaId'] = s ? c.id : null),
                      label: Text(
                        '${c.tipo == 'marco' ? '🏁' : '🏆'} ${c.titulo}',
                      ),
                      showCheckmark: false,
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.add_rounded, size: 14),
                    label: const Text('Nova conquista'),
                    onPressed: () async {
                      await context.push('/alinhamento/conquistas/nova');
                      ref.invalidate(diaProvider(_api(d.dia)));
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '🙏 Diário de gratidão',
                      style: alnText(13, weight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.push('/alinhamento/gratidao'),
                    child: const Text('Ver diário'),
                  ),
                ],
              ),
              GratidaoDiaChips(dia: _api(d.dia), gratidoes: d.gratidoes),
              const SizedBox(height: 10),
              _texto(
                'gratidao',
                'Por quê? (opcional)',
                hint: 'Escreva sobre as gratidões de hoje',
                max: 6,
              ),
            ]),

            if (!d.registrado)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'Este dia ainda não foi registrado.',
                  style: alnText(12, color: _laranja),
                ),
              ),
            const SizedBox(height: 6),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _azul,
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: _salvando ? null : _salvar,
              child: Text(_salvando ? 'Salvando…' : 'Salvar o dia'),
            ),
          ],
        ),
      ),
    );
  }
}
