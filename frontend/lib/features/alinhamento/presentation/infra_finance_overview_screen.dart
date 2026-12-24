import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/alinhamento/data/bu_metrics_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'infra_overview_screen.dart' show buBrl;
import 'infra_workspace_config.dart';

/// Margem de lucro mínima de cada infraestrutura, em % do MRR.
const kMargemMinimaPct = 40.0;

const _verde = Color(0xFF22C55E);
const _ambar = Color(0xFFF59E0B);

/// Triforce › Infraestruturas de IA › `<infra>` › Financeiro › Visão geral: margem atual × mínimo.
class InfraFinanceOverviewScreen extends ConsumerStatefulWidget {
  const InfraFinanceOverviewScreen({super.key});

  @override
  ConsumerState<InfraFinanceOverviewScreen> createState() => _InfraFinanceOverviewScreenState();
}

class _InfraFinanceOverviewScreenState extends ConsumerState<InfraFinanceOverviewScreen> {
  BuMetrics? _data;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final m = await ref.read(buMetricsApiProvider).load(InfraWorkspaceScope.read(context).key);
      if (mounted) {
        setState(() {
          _data = m;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  String _pct(double v) => '${v.toStringAsFixed(1).replaceAll('.', ',')}%';

  BoxDecoration _box([Color? borda]) => BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borda ?? kAlnBorder),
      );

  Widget _margem(BuMetrics m) {
    final pct = m.margemPct;
    final (situacao, cor) = switch (pct) {
      null => ('Sem receita ainda', kAlnTextSec),
      < 0 => ('Prejuízo', Colors.redAccent),
      < kMargemMinimaPct => ('Abaixo do mínimo', _ambar),
      _ => ('Acima do mínimo', _verde),
    };
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _box(cor.withValues(alpha: 0.45)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Margem de lucro atual', style: alnText(12, color: kAlnTextSec)),
        const SizedBox(height: 6),
        Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(pct == null ? '—' : _pct(pct), style: alnText(40, weight: FontWeight.w800, color: cor)),
          Text(situacao, style: alnText(13, weight: FontWeight.w700, color: cor)),
        ]),
        const SizedBox(height: 12),
        // Barra de 0 a 100%, com o marcador no mínimo.
        LayoutBuilder(
          builder: (context, c) => SizedBox(
            height: 16,
            child: Stack(children: [
              Positioned.fill(
                top: 4,
                bottom: 4,
                child: LinearProgressIndicator(
                  value: ((pct ?? 0) / 100).clamp(0.0, 1.0),
                  backgroundColor: kAlnBorder,
                  color: cor,
                ),
              ),
              Positioned(
                left: c.maxWidth * kMargemMinimaPct / 100,
                top: 0,
                bottom: 0,
                child: Container(width: 2, color: Colors.white),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Text('Mínimo: ${kMargemMinimaPct.toStringAsFixed(0)}% do MRR', style: alnText(11, color: kAlnTextSec)),
      ]),
    );
  }

  /// Quanto de receita ou de custo falta (ou sobra) em relação ao mínimo.
  Widget _meta(BuMetrics m) {
    const fatorCusto = 1 - kMargemMinimaPct / 100;
    final mrrNecessario = m.custoMensal / fatorCusto;
    final custoMaximo = m.mrr * fatorCusto;
    final faltaReceita = mrrNecessario - m.mrr;
    final sobraCusto = custoMaximo - m.custoMensal;
    // Tolerância de meio centavo: exatamente no mínimo não pode virar "falta R$ 0,00".
    final noAlvo = faltaReceita < 0.005;

    Widget linha(String label, String value, String detalhe, Color cor) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: alnText(13)),
                const SizedBox(height: 2),
                Text(detalhe, style: alnText(11, color: cor)),
              ]),
            ),
            const SizedBox(width: 12),
            Text(value, style: alnText(15, weight: FontWeight.w800)),
          ]),
        );

    final titulo = 'Para ${m.mrr > 0 && noAlvo ? 'se manter' : 'chegar'} nos ${kMargemMinimaPct.toStringAsFixed(0)}%';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo, style: alnText(15, weight: FontWeight.w800)),
        const SizedBox(height: 6),
        linha(
          'MRR necessário',
          buBrl(mrrNecessario),
          noAlvo ? 'Receita suficiente para o custo atual' : 'Faltam ${buBrl(faltaReceita)} por mês',
          noAlvo ? _verde : _ambar,
        ),
        linha(
          'Custo mensal máximo',
          buBrl(custoMaximo),
          sobraCusto > -0.005 ? 'Folga de ${buBrl(sobraCusto.abs())} por mês' : 'Cortar ${buBrl(-sobraCusto)} por mês',
          sobraCusto > -0.005 ? _verde : _ambar,
        ),
      ]),
    );
  }

  Widget _kpi(String label, String value, {Color? color}) => Container(
        width: 190,
        padding: const EdgeInsets.all(14),
        decoration: _box(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 6),
          Text(value, style: alnText(22, weight: FontWeight.w800, color: color ?? Colors.white)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final cfg = InfraWorkspaceScope.of(context);
    final m = _data;
    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.account_balance_wallet_outlined, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Financeiro', style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded), tooltip: 'Atualizar')],
      ),
      body: _error != null
          ? Center(child: Text('Não foi possível carregar o financeiro.\n$_error', textAlign: TextAlign.center, style: alnText(13, color: Colors.redAccent)))
          : m == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
                  _margem(m),
                  const SizedBox(height: 12),
                  _meta(m),
                  const SizedBox(height: 20),
                  Wrap(spacing: 12, runSpacing: 12, children: [
                    _kpi('MRR', buBrl(m.mrr), color: cfg.accent),
                    _kpi('Custo mensal', buBrl(m.custoMensal)),
                    _kpi('Lucro mensal', buBrl(m.margemMensal), color: m.margemMensal < 0 ? Colors.redAccent : _verde),
                    _kpi('Clientes pagantes', '${m.clientesAtivos}'),
                  ]),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => context.go('${cfg.basePath}/financeiro'),
                      icon: const Icon(Icons.repeat_rounded, size: 18),
                      label: const Text('Ver custos'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Margem = (MRR − custo mensal) ÷ MRR. Custo anual entra dividido por 12; custo único, investimentos e custo por cliente do nicho ficam fora.',
                    style: alnText(11, color: kAlnTextSec),
                  ),
                ]),
    );
  }
}
