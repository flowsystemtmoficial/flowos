import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'carga_rotina_widget.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _verde = Color(0xFF10B981);

/// Rotina Vital: hábitos por bloco de tempo, ativação, frequência/dias fixos e carga da rotina.
class RotinaVitalScreen extends ConsumerWidget {
  const RotinaVitalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(habitosProvider);
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🗓 Rotina Vital', style: alnText(19, weight: FontWeight.w800, spacing: -0.4)),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(habitosProvider)),
        data: (d) => RefreshIndicator(
          color: kAlnPrimary,
          onRefresh: () async => ref.invalidate(habitosProvider),
          child: AlnCentro(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                Text(
                  '${d.resumo.ativos} ativos · qualidade ${d.resumo.qualidadePct ?? '—'}%',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ative os hábitos essenciais, defina a frequência semanal e dias fixos, priorize os blocos de tempo e proteja-os.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 8),
                _RotinaVital(d: d),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RotinaVital extends ConsumerWidget {
  final HabitosDados d;
  const _RotinaVital({required this.d});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final porBloco = <BlocoTempo?, List<Tarefa>>{};
    for (final h in d.habitos) {
      porBloco.putIfAbsent(h.bloco, () => []).add(h);
    }
    final ordem = [BlocoTempo.manha, BlocoTempo.tarde, BlocoTempo.noite, BlocoTempo.qualquer, null];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (d.habitos.isEmpty) Text('Nenhum hábito ainda.', style: alnText(13, color: kAlnTextSec)),
        for (final bloco in ordem)
          if (porBloco[bloco]?.isNotEmpty == true) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 6),
              child: Text(
                bloco == null ? '🕐 Sem bloco definido' : '${bloco.emoji} ${bloco.label}',
                style: alnText(13.5, weight: FontWeight.w800, color: _verde),
              ),
            ),
            for (final h in porBloco[bloco]!)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: h.ativo ? kAlnBorder : kAlnBorder.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          await context.push('/alinhamento/habitos/${h.id}');
                          ref.invalidate(habitosProvider);
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${h.vital ? '⚔️ ' : ''}${h.titulo}',
                              style: alnText(
                                13.5,
                                weight: FontWeight.w700,
                                color: h.ativo ? Colors.white : kAlnTextSec,
                              ),
                            ),
                            Text(
                              '${h.agendaLabel}${h.horario != null ? ' · ${h.horario}' : ''}'
                              '${h.minutos > 0 ? ' · ${duracaoMin(h.minutos)}' : ''}'
                              '${(h.versaoMini ?? 0) > 0 ? ' · mini ${duracaoMin(h.versaoMini!)}' : ''}',
                              style: alnText(11.5, color: kAlnTextSec),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Switch(
                      value: h.ativo,
                      activeThumbColor: _verde,
                      onChanged: (v) async {
                        try {
                          await ref.read(alinhamentoRepositoryProvider).updateRegistro('tarefa', h.id, {'ativo': v});
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        }
                        ref.invalidate(habitosProvider);
                      },
                    ),
                  ],
                ),
              ),
          ],
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo hábito'),
              onPressed: () => abrirAssistente(context, fluxo: 'habito'),
            ),
            TextButton.icon(
              icon: const Icon(Icons.calendar_view_week_rounded, size: 18),
              label: const Text('Semana ideal'),
              onPressed: () => context.push('/alinhamento/semana-ideal'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text('🛡️ Proteja os blocos: carga da rotina', style: alnText(13.5, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        CargaRotinaPainel(carga: d.carga),
      ],
    );
  }
}
