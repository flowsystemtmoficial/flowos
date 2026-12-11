import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/corridas.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

const kCorCorrida = Color(0xFFF97316);

String _ddmm(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
String _api(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _n(double? v) => v == null ? '—' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2));

/// "45:30" a partir de minutos decimais.
String fmtTempo(double? min) {
  if (min == null) return '—';
  final s = (min * 60).round();
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final ss = s % 60;
  return h > 0
      ? '$h:${m.toString().padLeft(2, '0')}:${ss.toString().padLeft(2, '0')}'
      : '$m:${ss.toString().padLeft(2, '0')}';
}

void invalidarCorridas(WidgetRef ref) {
  ref.invalidate(corridasProvider);
  ref.invalidate(diaProvider);
}

Widget _kpi(String label, String valor) => Container(
  width: 104,
  padding: const EdgeInsets.all(10),
  decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(12)),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(valor, style: alnText(16, weight: FontWeight.w900)),
      Text(label, style: alnText(10.5, color: kAlnTextSec)),
    ],
  ),
);

/// Corridas: resumo, recordes pessoais e a lista de treinos.
class CorridasScreen extends ConsumerWidget {
  const CorridasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🏃 Corridas', style: alnText(18, weight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCorCorrida,
        icon: const Icon(Icons.directions_run_rounded),
        label: const Text('Nova corrida'),
        onPressed: () async {
          await context.push('/alinhamento/corridas/nova');
          invalidarCorridas(ref);
        },
      ),
      body: ref
          .watch(corridasProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (d) => RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => invalidarCorridas(ref),
              child: AlnCentro(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _kpi('km na semana', '${_n(d.kmSemana)} km'),
                        _kpi('corridas na semana', '${d.corridasSemana}'),
                        _kpi('km no mês', '${_n(d.kmMes)} km'),
                        _kpi('pace médio 30d', d.paceMedio30 == null ? '—' : '${d.paceMedio30}/km'),
                        _kpi('km no total', '${_n(d.kmTotal)} km'),
                        _kpi('corridas', '${d.total}'),
                      ],
                    ),
                    if (d.recordes.isNotEmpty || d.maisLonga != null) ...[
                      const SizedBox(height: 16),
                      Text('🏆 Recordes pessoais', style: alnText(15, weight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      for (final r in d.recordes)
                        Text(
                          '${r.faixa} · ${r.pace}/km · ${fmtTempo(r.tempoMin)} (${_n(r.distanciaKm)} km)'
                          '${r.dia != null ? ' · ${_ddmm(r.dia!)}' : ''}',
                          style: alnText(13),
                        ),
                      if (d.maisLonga != null)
                        Text(
                          'Mais longa · ${_n(d.maisLonga!.distanciaKm)} km'
                          '${d.maisLonga!.dia != null ? ' · ${_ddmm(d.maisLonga!.dia!)}' : ''}',
                          style: alnText(13),
                        ),
                    ],
                    const SizedBox(height: 16),
                    if (d.corridas.isEmpty)
                      Text('Nenhuma corrida ainda. Registre a primeira!', style: alnText(13.5, color: kAlnTextSec)),
                    for (final c in d.corridas)
                      Card(
                        color: kAlnSurface,
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: c.rp ? const Color(0xFFFBBF24) : kAlnBorder),
                        ),
                        child: ListTile(
                          leading: Text(
                            rotuloCorrida(kTiposCorrida, c.tipo).split(' ').first,
                            style: const TextStyle(fontSize: 24),
                          ),
                          title: Text(
                            '${_ddmm(c.dia)} · ${_n(c.distanciaKm)} km · ${fmtTempo(c.tempoMin)}'
                            '${c.paceFmt != null ? ' · ${c.paceFmt}/km' : ''}',
                            style: alnText(14, weight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${rotuloCorrida(kTiposCorrida, c.tipo)}${c.periodo != null ? ' · ${rotuloCorrida(kPeriodos, c.periodo)}' : ''}'
                            '${c.rp ? ' · 🏆 ${c.recordes.join(', ')}' : ''}\n${c.runStatus}',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                          isThreeLine: true,
                          onTap: () async {
                            await context.push('/alinhamento/corridas/${c.id}');
                            invalidarCorridas(ref);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

/// Nova corrida / edição.
class CorridaFormScreen extends ConsumerWidget {
  final String? id;
  final String? dia;
  const CorridaFormScreen({super.key, this.id, this.dia});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == null) return _CorridaForm(c: null, diaInicial: dia);
    return ref
        .watch(corridasProvider)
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
          data: (d) => _CorridaForm(c: d.corridas.where((x) => x.id == id).firstOrNull),
        );
  }
}

class _CorridaForm extends ConsumerStatefulWidget {
  final Corrida? c;
  final String? diaInicial;
  const _CorridaForm({required this.c, this.diaInicial});

  @override
  ConsumerState<_CorridaForm> createState() => _CorridaFormState();
}

class _CorridaFormState extends ConsumerState<_CorridaForm> {
  Corrida? get c => widget.c;
  late DateTime _dia = c?.dia ?? DateTime.tryParse(widget.diaInicial ?? '') ?? DateTime.now();
  late String _tipo = c?.tipo ?? 'rodagem';
  late String? _periodo = c?.periodo ?? _periodoAgora();
  late int? _velocidade = c?.velocidade;
  late int? _fisico = c?.esforcoFisico;
  late int? _mental = c?.esforcoMental;
  late final _tempo = TextEditingController(text: c?.tempoMin == null ? '' : fmtTempo(c!.tempoMin));
  late final _dist = TextEditingController(text: c?.distanciaKm == null ? '' : _n(c!.distanciaKm));
  late final _notas = TextEditingController(text: c?.notas);
  late final _descanso = TextEditingController(text: c?.descanso);
  late final _tiroM = TextEditingController(text: c?.distanciaTiroM?.toString() ?? '');
  late final _tiros = TextEditingController(text: c?.numeroTiros?.toString() ?? '');
  bool _salvando = false;

  static String _periodoAgora() {
    final h = DateTime.now().hour;
    return h < 5 ? 'madrugada' : (h < 12 ? 'manha' : (h < 18 ? 'tarde' : 'noite'));
  }

  @override
  void initState() {
    super.initState();
    for (final x in [_tempo, _dist, _tiroM, _tiros]) {
      x.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final x in [_tempo, _dist, _notas, _descanso, _tiroM, _tiros]) {
      x.dispose();
    }
    super.dispose();
  }

  /// "45:30", "1:05:00" ou "45" (minutos) → minutos decimais.
  double? get _tempoMin {
    final s = _tempo.text.trim();
    if (s.isEmpty) return null;
    final p = s.split(':').map((x) => int.tryParse(x.trim())).toList();
    if (p.any((x) => x == null)) return double.tryParse(s.replaceAll(',', '.'));
    if (p.length == 1) return p[0]!.toDouble();
    if (p.length == 2) return p[0]! + p[1]! / 60;
    return p[0]! * 60 + p[1]! + p[2]! / 60;
  }

  double? get _distKm => double.tryParse(_dist.text.trim().replaceAll(',', '.'));

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarCorrida({
        'id': ?c?.id,
        'dia': _api(_dia),
        'tipo': _tipo,
        'periodo': _periodo,
        'tempoMin': _tempoMin,
        'distanciaKm': _distKm,
        'velocidade': _velocidade,
        'notas': _notas.text.trim(),
        'esforcoFisico': _fisico,
        'esforcoMental': _mental,
        'descanso': _descanso.text.trim(),
        'distanciaTiroM': int.tryParse(_tiroM.text.trim()),
        'numeroTiros': int.tryParse(_tiros.text.trim()),
      });
      invalidarCorridas(ref);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Widget _titulo(String t) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      t,
      style: alnText(13.5, weight: FontWeight.w800, color: kCorCorrida),
    ),
  );

  Widget _escala(String label, int? atual, int de, int ate, ValueChanged<int?> set) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: alnText(13, weight: FontWeight.w600)),
      const SizedBox(height: 6),
      Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (var n = de; n <= ate; n++)
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              selected: atual == n,
              onSelected: (s) => set(s ? n : null),
              label: Text('$n'),
              showCheckmark: false,
            ),
        ],
      ),
      const SizedBox(height: 10),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final t = _tempoMin;
    final d = _distKm;
    final pace = t != null && d != null && d > 0 ? t / d : null;
    final kmh = t != null && d != null && t > 0 ? d / (t / 60) : null;
    final tiros = int.tryParse(_tiros.text.trim());
    final tiroM = int.tryParse(_tiroM.text.trim());
    final totalTiros = tiros != null && tiroM != null ? tiros * tiroM / 1000 : null;
    final intervalado = _tipo == 'intervalado' || _tipo == 'fartlek' || (tiros ?? 0) > 0;
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(c == null ? 'Nova corrida' : 'Corrida', style: alnText(17, weight: FontWeight.w800)),
        actions: [
          if (c != null)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: () async {
                await ref.read(alinhamentoRepositoryProvider).excluirCorrida(c!.id);
                invalidarCorridas(ref);
                if (context.mounted) context.pop();
              },
            ),
        ],
      ),
      body: AlnCentro(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            if (c != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c!.rp ? const Color(0xFFFBBF24) : kAlnBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (c!.rp)
                      Text(
                        '🏆 ${c!.recordes.join(' · ')}',
                        style: alnText(14, weight: FontWeight.w800, color: const Color(0xFFFBBF24)),
                      ),
                    Text('🏃 Run status: ${c!.runStatus}', style: alnText(12.5)),
                    Text('💪 Status de esforço: ${c!.statusEsforco}', style: alnText(12.5)),
                    if (c!.statusIntervalado != null)
                      Text('⚡ Intervalado: ${c!.statusIntervalado}', style: alnText(12.5)),
                  ],
                ),
              ),
            Row(
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: kAlnBorder),
                  ),
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(_ddmm(_dia)),
                  onPressed: () async {
                    final x = await showDatePicker(
                      context: context,
                      initialDate: _dia,
                      firstDate: DateTime(2015),
                      lastDate: DateTime.now(),
                    );
                    if (x != null) setState(() => _dia = x);
                  },
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    children: [
                      for (final (api, label, emoji) in kPeriodos)
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          selected: _periodo == api,
                          onSelected: (s) => setState(() => _periodo = s ? api : null),
                          label: Text('$emoji $label'),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            _titulo('Tipo'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (api, label, emoji) in kTiposCorrida)
                  ChoiceChip(
                    selected: _tipo == api,
                    onSelected: (_) => setState(() => _tipo = api),
                    label: Text('$emoji $label'),
                    showCheckmark: false,
                  ),
              ],
            ),
            _titulo('Treino'),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tempo,
                    keyboardType: TextInputType.datetime,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: '⏱ Tempo', hint: '45:30 ou 1:05:00'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _dist,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: alnText(14),
                    decoration: alnInputDecoration(label: '📏 Distância (km)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              pace == null
                  ? 'Pace e velocidade são calculados com tempo e distância.'
                  : 'Pace ${fmtTempo(pace)}/km · ${kmh!.toStringAsFixed(1)} km/h',
              style: alnText(13, weight: FontWeight.w700, color: pace == null ? kAlnTextSec : kCorCorrida),
            ),
            const SizedBox(height: 12),
            _escala('🚀 Velocidade (0–5)', _velocidade, 0, 5, (v) => setState(() => _velocidade = v)),
            _escala('💪 Esforço físico (1–10)', _fisico, 1, 10, (v) => setState(() => _fisico = v)),
            _escala('🧠 Esforço mental (1–10)', _mental, 1, 10, (v) => setState(() => _mental = v)),
            if (intervalado) ...[
              _titulo('⚡ Intervalado'),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tiros,
                      keyboardType: TextInputType.number,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: 'Nº de tiros'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _tiroM,
                      keyboardType: TextInputType.number,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: 'Distância (m)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _descanso,
                      keyboardType: TextInputType.datetime,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: 'Descanso (min:s)', hint: '1:30'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                totalTiros == null ? 'Total de tiros: —' : 'Total de tiros: ${_n(totalTiros)} km',
                style: alnText(13, weight: FontWeight.w700),
              ),
            ],
            _titulo('Notas'),
            TextField(
              controller: _notas,
              minLines: 2,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              style: alnText(14),
              decoration: alnInputDecoration(hint: 'Como foi? Clima, percurso, sensações…'),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kCorCorrida, minimumSize: const Size.fromHeight(48)),
              onPressed: _salvando ? null : _salvar,
              child: Text(_salvando ? 'Salvando…' : 'Salvar corrida'),
            ),
          ],
        ),
      ),
    );
  }
}
