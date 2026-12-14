import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../data/alinhamento_repository.dart';
import '../data/dias.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'widgets/dias_revisao_cards.dart';
import 'planejamento_semanal_screen.dart' show PlanejamentoSemanalConteudo;
import 'widgets/semanas_revisao_cards.dart';

// Zona de Revisão de Ciclos 🔁 — micro e macrociclos (Diário · Semanal · Mensal · Trimestral · Anual) com ciclos de
// feedback, planejamento e replanejamento (Ciclo de Resultados). Objetivo: visão sistêmica, domínio do gerenciamento
// do tempo e priorização.

const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);
const _corNivel = {
  'dia': Color(0xFFA855F7),
  'semana': Color(0xFF14B8A6),
  'mes': Color(0xFF3B82F6),
  'trimestre': Color(0xFFE11D48),
  'ano': Color(0xFFEAB308),
};
const _corEtapa = {
  'planejamento': Color(0xFFF43F5E),
  'execucao': Color(0xFF10B981),
  'revisao': Color(0xFF38BDF8),
  'refinamento': Color(0xFFA855F7),
};

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

BoxDecoration _card({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

Color _cor(num? v) => v == null ? kAlnTextSec : (v >= 80 ? _verde : (v >= 50 ? kAlnGold : _vermelho));

String _min(num? m) {
  if (m == null) return '—';
  final x = m.round();
  return x < 60 ? '$x min' : '${x ~/ 60}h${(x % 60).toString().padLeft(2, '0')}';
}

class ZonaRevisaoScreen extends ConsumerWidget {
  /// Nível do ciclo a abrir expandido (ex.: `semana`), vindo da query `?abrir=`.
  final String? abrir;
  const ZonaRevisaoScreen({super.key, this.abrir});

  Future<void> _registrarTempo(BuildContext context, WidgetRef ref, Map<String, dynamic> c) async {
    final ctrl = TextEditingController(text: '${c['minutos']}');
    final nota = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('⏱ ${c['titulo']}: tempo de revisão', style: alnText(16, weight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Recomendado: ${c['duracao']}. Registre quanto você investiu.',
              style: alnText(12.5, color: kAlnTextSec),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              style: alnText(15),
              decoration: alnInputDecoration(label: 'Minutos'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nota,
              style: alnText(14),
              decoration: alnInputDecoration(label: 'Observação (opcional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Registrar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia('registrarTempoRevisao', {
        'nivel': c['nivel'],
        'minutos': ctrl.text.trim(),
        'nota': nota.text.trim(),
      });
      ref.invalidate(zonaRevisaoProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('⏱ Tempo de revisão registrado')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => AlnScaffold(
    backgroundColor: kAlnBackground,
    bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.revisao),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('🔁 Revisão de Ciclos', style: alnText(19, weight: FontWeight.w800, spacing: -0.4)),
      actions: [
        const AlnInfo(
          titulo: 'Revisão de Ciclos',
          texto:
              'Ciclos de feedback, planejamento e replanejamento (Ciclo de Resultados).\n\n'
              '🔬 Microciclos (diário, semanal, mensal): mensuráveis, foco em execução.\n'
              '🔭 Macrociclos (trimestral, anual): complexos, foco em planejamento.\n\n'
              'O ciclo pendente fica aberto; os demais ficam recolhidos.',
        ),
        IconButton(
          tooltip: 'Refinamentos',
          icon: const Icon(Icons.auto_fix_high_rounded, color: Colors.white),
          onPressed: () => context.push('/alinhamento/resultados/refinamentos'),
        ),
      ],
    ),
    body: ref
        .watch(zonaRevisaoProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => Center(
            child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
          ),
          data: (d) {
            final ciclos = _maps(d['ciclos']);
            final tempo = Map<String, dynamic>.from((d['tempoRevisao'] as Map?) ?? const {});
            return RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async {
                ref.invalidate(zonaRevisaoProvider);
                ref.invalidate(lembretesProvider);
              },
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AlnLembretesCard(),
                        _Indicadores(itens: _maps(d['indicadores']).take(3).toList()),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Text('🔬 Microciclos', style: alnText(16, weight: FontWeight.w900)),
                            const AlnInfo(texto: 'Diário, semanal e mensal: mensuráveis, foco em execução.'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        for (final c in ciclos.where((c) => c['grupo'] == 'micro'))
                          _Ciclo(
                            c: c,
                            hoje: DateTime.tryParse('${d['hoje']}') ?? DateTime.now(),
                            onTempo: () => _registrarTempo(context, ref, c),
                            abrir: abrir == c['nivel'],
                          ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text('🔭 Macrociclos', style: alnText(16, weight: FontWeight.w900)),
                            const AlnInfo(texto: 'Trimestral (12 semanas) e anual: complexos, foco em planejamento.'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        for (final c in ciclos.where((c) => c['grupo'] == 'macro'))
                          _Ciclo(
                            c: c,
                            hoje: DateTime.tryParse('${d['hoje']}') ?? DateTime.now(),
                            onTempo: () => _registrarTempo(context, ref, c),
                            abrir: abrir == c['nivel'],
                          ),
                        const SizedBox(height: 6),
                        AlnRecolhivel(
                          emoji: '🧠',
                          titulo: 'Visão sistêmica e tempo de revisão',
                          resumo:
                              '⏱ ${_min(tempo['minutos'] as num?)} de ${_min(tempo['esperadoAteHoje'] as num?)} no mês'
                              '${tempo['pct'] == null ? '' : ' · ${tempo['pct']}%'}',
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _Fluxo(etapas: _maps(d['etapas']), atual: d['etapaAtual'] as String?),
                                  if (_maps(d['cascata']).isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    _Cascata(
                                      cascata: _maps(d['cascata']),
                                      alertas: ((d['alertas'] as List?) ?? const []).map((e) => '$e').toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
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

class _Indicadores extends StatelessWidget {
  final List<Map<String, dynamic>> itens;
  const _Indicadores({required this.itens});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final i in itens)
        Expanded(
          child: Container(
            margin: const EdgeInsets.only(right: 6),
            padding: const EdgeInsets.all(10),
            decoration: _card(borda: _cor(i['valor'] as num?).withValues(alpha: 0.5)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${i['emoji']} ${i['titulo']}', style: alnText(12, weight: FontWeight.w800)),
                Text(
                  i['valor'] == null ? '—' : '${i['valor']}%',
                  style: alnText(20, weight: FontWeight.w900, color: _cor(i['valor'] as num?)),
                ),
                Text('${i['detalhe']}', style: alnText(10, color: kAlnTextSec)),
              ],
            ),
          ),
        ),
    ],
  );
}

class _Fluxo extends StatelessWidget {
  final List<Map<String, dynamic>> etapas;
  final String? atual;
  const _Fluxo({required this.etapas, this.atual});

  @override
  Widget build(BuildContext context) {
    if (etapas.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, e) in etapas.indexed) ...[
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => context.push('${e['rota']}'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: (_corEtapa[e['chave']] ?? kAlnPrimary).withValues(alpha: e['chave'] == atual ? 0.45 : 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _corEtapa[e['chave']] ?? kAlnPrimary, width: e['chave'] == atual ? 2 : 1),
                ),
                child: Text(
                  '${e['ok'] == true ? '✓ ' : ''}${e['emoji']} ${e['titulo']}${e['chave'] == atual ? ' ◀' : ''}',
                  style: alnText(11.5, weight: FontWeight.w700),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                i < etapas.length - 1 ? Icons.arrow_forward_rounded : Icons.replay_rounded,
                size: 16,
                color: kAlnTextSec,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Ciclo extends StatelessWidget {
  final Map<String, dynamic> c;
  final VoidCallback onTempo;
  final DateTime hoje;
  final bool abrir;
  const _Ciclo({required this.c, required this.hoje, required this.onTempo, this.abrir = false});

  @override
  Widget build(BuildContext context) {
    final cor = _corNivel[c['nivel']] ?? kAlnPrimary;
    final tempo = Map<String, dynamic>.from((c['tempoMes'] as Map?) ?? const {});
    final hist = _maps(c['historico']);
    final acoes = _maps(c['acoes']);
    final acoesValidas = acoes.where((a) {
      final tit = a['titulo'].toString().toLowerCase();
      return !tit.contains('revisar o dia') && !tit.contains('revisar dia') && !tit.contains('fechamento do dia');
    }).toList();
    final resumo = ((c['resumo'] as List?) ?? const []).map((e) => '$e').toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: _card(borda: c['pendente'] == true ? kAlnGold : cor.withValues(alpha: 0.55)),
      child: Material(
        type: MaterialType.transparency,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: c['pendente'] == true || abrir,
            collapsedIconColor: kAlnTextSec,
            iconColor: Colors.white,
            tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            leading: CircleAvatar(
              backgroundColor: cor,
              child: Text('${c['emoji']}', style: const TextStyle(fontSize: 18)),
            ),
            title: Row(
              children: [
                Flexible(
                  child: Text('${c['n']}. ${c['titulo']}', style: alnText(15, weight: FontWeight.w800)),
                ),
                AlnInfo(titulo: '${c['titulo']}', texto: '${c['descricao']}\n\nLEMBRE-SE · ${c['lembrete']}'),
              ],
            ),
            subtitle: Text(
              '⏳ ${c['duracao']} · ${c['status']}${c['periodo'] != null ? ' · ${c['periodo']}' : ''}',
              style: alnText(11.5, color: c['pendente'] == true ? kAlnGold : kAlnTextSec),
            ),
            children: [
              if (resumo.isNotEmpty) Text(resumo.join(' · '), style: alnText(12)),
              if (c['execucao'] != null)
                Text('Execução do ciclo: ${c['execucao']}%', style: alnText(12, color: _cor(c['execucao'] as num?))),
              const SizedBox(height: 8),
              if (acoesValidas.isNotEmpty && c['nivel'] != 'dia') ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (i, a) in acoesValidas.indexed)
                      i == 0
                          ? FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: cor),
                              onPressed: () => context.push('${a['rota']}'),
                              child: Text('${a['titulo']}'),
                            )
                          : OutlinedButton(
                              onPressed: () => context.push('${a['rota']}'),
                              child: Text('${a['titulo']}'),
                            ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
              const SizedBox(height: 6),
              Text(
                '⏱ No mês: ${_min(tempo['minutos'] as num?)} em ${tempo['vezes'] ?? 0} revisão(ões) · recomendado ~${_min(tempo['recomendado'] as num?)}',
                style: alnText(11.5, color: kAlnTextSec),
              ),
              if (c['nivel'] == 'dia') ...[
                const SizedBox(height: 14),
                _DiasRevisao(hoje: hoje),
              ] else if (c['nivel'] == 'semana') ...[
                const SizedBox(height: 14),
                _SemanasRevisao(hoje: hoje),
              ] else if (hist.isNotEmpty) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '🗄 Histórico',
                    style: alnText(13, weight: FontWeight.w800, color: cor),
                  ),
                ),
                for (final h in hist)
                  InkWell(
                    onTap: () => context.push('${h['rota']}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            h['feito'] == true ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                            size: 16,
                            color: h['feito'] == true ? _verde : kAlnTextSec,
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 92,
                            child: Text('${h['titulo']}', style: alnText(12.5, weight: FontWeight.w600)),
                          ),
                          Expanded(
                            child: Text(
                              '${h['detalhe'] ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: alnText(11.5, color: kAlnTextSec),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Cascata extends StatelessWidget {
  final List<Map<String, dynamic>> cascata;
  final List<String> alertas;
  const _Cascata({required this.cascata, required this.alertas});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: _card(borda: kAlnPrimary.withValues(alpha: 0.45)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('🧠 Visão sistêmica: do ano ao dia', style: alnText(15, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final (i, c) in cascata.indexed)
          Padding(
            padding: EdgeInsets.only(left: i * 10.0, bottom: 4),
            child: Text(
              '${i > 0 ? '↳ ' : ''}${c['emoji']} ${c['titulo']}: ${((c['itens'] as List?) ?? const []).isEmpty ? '— vazio' : (c['itens'] as List).take(2).join(' · ')}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: alnText(12.5, color: ((c['itens'] as List?) ?? const []).isEmpty ? kAlnGold : Colors.white),
            ),
          ),
        if (alertas.isNotEmpty) ...[
          const SizedBox(height: 6),
          for (final a in alertas) Text(a, style: alnText(12, color: kAlnGold)),
        ],
      ],
    ),
  );
}

class _DiasRevisao extends StatelessWidget {
  final DateTime hoje;
  const _DiasRevisao({required this.hoje});

  @override
  Widget build(BuildContext context) {
    final data = DateTime(hoje.year, hoje.month, hoje.day);
    final dias = [
      for (var i = 0; i < 7; i++)
        DiaCiclo.fromJson({
          'dia': DateFormat('yyyy-MM-dd').format(DateTime(data.year, data.month, data.day - i)),
          'diaSemana': DateFormat('EEEE', 'pt_BR').format(DateTime(data.year, data.month, data.day - i)),
        }),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('📅 Dias', style: alnText(15, weight: FontWeight.w800)),
            ),
            TextButton(onPressed: () => context.push('/alinhamento/dias'), child: const Text('Ver todos')),
          ],
        ),
        const SizedBox(height: 8),
        DiasRevisaoCards(dias: dias),
      ],
    );
  }
}

class _SemanasRevisao extends StatelessWidget {
  final DateTime hoje;
  const _SemanasRevisao({required this.hoje});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text('🗓 Semanas', style: alnText(15, weight: FontWeight.w800)),
          ),
          TextButton(onPressed: () => context.push('/alinhamento/semanas'), child: const Text('Ver todas')),
        ],
      ),
      const SizedBox(height: 8),
      const PlanejamentoSemanalConteudo(),
      const SizedBox(height: 20),
      Text('🗄 Histórico de semanas', style: alnText(14, weight: FontWeight.w800)),
      const SizedBox(height: 8),
      SemanasRevisaoCards(hoje: hoje),
    ],
  );
}
