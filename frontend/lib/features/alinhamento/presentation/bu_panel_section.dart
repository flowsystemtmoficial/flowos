import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/alinhamento/data/bu_metrics_io.dart';
import 'alinhamento_theme.dart';
import 'infra_overview_screen.dart' show buBrl;
import 'infra_workspace_config.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

final buOverviewProvider = FutureProvider.autoDispose<BuOverview>((ref) => ref.watch(buMetricsApiProvider).overview());

/// Empresa › Infraestruturas › Painel das BUs: cada infraestrutura de IA lado a lado, com os totais.
class BuPanelSection extends ConsumerWidget {
  const BuPanelSection({super.key});

  Widget _line(String label, String value, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: alnText(12, color: kAlnTextSec))),
          Text(value, style: alnText(13, weight: FontWeight.w700, color: color ?? Colors.white)),
        ]),
      );

  Widget _card(BuildContext context, BuMetrics m) {
    final cfg = InfraWorkspaceConfig.byKey(m.key);
    final accent = cfg?.accent ?? kAlnPrimary;
    final estagio = kBuStages.firstWhere((s) => s.$1 == m.estagio, orElse: () => kBuStages.first).$2;
    final atrasadas = m.metas.where((t) => t.atrasada).length;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: cfg == null ? null : () => context.go('${cfg.basePath}/visao-geral'),
      child: Container(
        width: 300,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(cfg?.icon ?? Icons.hub_rounded, color: accent, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(m.nome, style: alnText(15, weight: FontWeight.w800))),
            Text(estagio, style: alnText(11, color: kAlnTextSec)),
          ]),
          const SizedBox(height: 8),
          _line('MRR', buBrl(m.mrr), color: accent),
          _line('Margem mensal', buBrl(m.margemMensal), color: m.margemMensal < 0 ? Colors.redAccent : null),
          _line('Clientes ativos', '${m.clientesAtivos}'),
          _line('Inadimplentes', '${m.inadimplentes}', color: m.inadimplentes > 0 ? Colors.redAccent : null),
          _line('Tarefas atrasadas', '${m.tarefasAtrasadas}', color: m.tarefasAtrasadas > 0 ? Colors.redAccent : null),
          _line('Metas atrasadas', '$atrasadas', color: atrasadas > 0 ? Colors.redAccent : null),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(buOverviewProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('Painel das BUs', style: alnText(16, weight: FontWeight.w800))),
        IconButton(
          onPressed: () => ref.invalidate(buOverviewProvider),
          tooltip: 'Atualizar',
          icon: const Icon(Icons.refresh_rounded, size: 18),
        ),
      ]),
      ...overview.when(
        loading: () => const [Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator())],
        error: (e, _) => [FlowErrorView(error: e, onRetry: () => ref.invalidate(buOverviewProvider), compact: true)],
        data: (d) => [
          Text(
            'Total: MRR ${buBrl(d.total.mrr)} · custo ${buBrl(d.total.custoMensal)} · margem ${buBrl(d.total.margemMensal)} · '
            '${d.total.clientesAtivos} clientes ativos',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 12, runSpacing: 12, children: [for (final m in d.bus) _card(context, m)]),
        ],
      ),
      const SizedBox(height: 8),
    ]);
  }
}
