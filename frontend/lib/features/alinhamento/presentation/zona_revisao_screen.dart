import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../data/alinhamento_repository.dart';
import '../data/dias.dart';
import '../data/revisao_estrategia.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'widgets/dias_revisao_cards.dart';
import 'widgets/revisao_epico.dart';
import 'planejamento_semanal_screen.dart' show PlanejamentoSemanalConteudo;
import 'widgets/semanas_revisao_cards.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

// Zona de Revisão de Ciclos 🔁 — micro e macrociclos (Diário · Semanal · Mensal · Trimestral · Anual) com ciclos de
// feedback, planejamento e replanejamento (Ciclo de Resultados). Objetivo: visão sistêmica, domínio do gerenciamento
// do tempo e priorização.

const _corEtapa = {
  'planejamento': Color(0xFFF43F5E),
  'execucao': Color(0xFF10B981),
  'revisao': Color(0xFF38BDF8),
  'refinamento': Color(0xFFA855F7),
};

List<Map<String, dynamic>> _maps(dynamic v) => listaDeMapas(v);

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
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(zonaRevisaoProvider)),
          data: (d) => RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async {
              ref.invalidate(zonaRevisaoProvider);
            },
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                AlnCentro(
                  child: RevisaoConteudo(
                    d: d,
                    abrir: abrir,
                    onTempo: (c) => _registrarTempo(context, ref, c),
                    onRota: (rota) async {
                      await context.push(rota);
                      if (context.mounted) ref.invalidate(zonaRevisaoProvider);
                    },
                    fluxo: _maps(d['etapas']).isEmpty
                        ? null
                        : _Fluxo(etapas: _maps(d['etapas']), atual: d['etapaAtual'] as String?),
                    extra: (nivel, hoje) => switch (nivel) {
                      'dia' => _DiasRevisao(hoje: hoje),
                      'semana' => _SemanasRevisao(hoje: hoje),
                      _ => null,
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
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
