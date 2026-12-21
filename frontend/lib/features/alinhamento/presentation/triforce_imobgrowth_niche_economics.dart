import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business_market.dart';
import 'alinhamento_theme.dart';
import 'market_niche_view.dart' show openAndSaveMarketNiche;
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _tabConta = 7, _tabCustos = 8;

/// O nicho cujos números valem: o em foco, ou o primeiro se nenhum estiver marcado.
(int, MarketNiche)? _currentNiche(List<(int, MarketNiche)> niches) =>
    niches.where((e) => e.$2.isEmFoco).firstOrNull ?? niches.firstOrNull;

String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1).replaceAll('.', ',');

/// "A conta" e "Custos" de cada nicho do ImobGrowth (usado na Precificação).
class ImobNicheEconomicsSection extends ConsumerStatefulWidget {
  const ImobNicheEconomicsSection({super.key});

  @override
  ConsumerState<ImobNicheEconomicsSection> createState() => _EconomicsState();
}

class _EconomicsState extends ConsumerState<ImobNicheEconomicsSection> {
  @override
  Widget build(BuildContext context) {
    final market = watchImobGrowthMarket(ref);
    final header = Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('A CONTA E CUSTOS POR NICHO',
            style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
        const SizedBox(height: 2),
        Text('Quanto a infraestrutura gera para o cliente e quanto custa operar cada nicho.',
            style: alnText(12, color: kAlnTextSec)),
      ]),
    );

    if (market == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      ]);
    }
    final niches = imobNichesOf(market);
    if (niches.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        _Link(
          text: 'Nenhum nicho ainda. Crie em Nichos para calcular a conta e os custos.',
          action: 'Ir para Nichos',
          onTap: () => context.go(infraPath(context, 'nichos')),
        ),
      ]);
    }

    final current = _currentNiche(niches)!;
    final n = current.$2;
    Future<void> edit(int tab) => openAndSaveMarketNiche(
          context,
          ref,
          market: market,
          existingNiche: n,
          existingIndex: current.$1,
          initialTabIndex: tab,
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      header,
      Text(n.isEmFoco ? 'Nicho em foco · ${n.name}' : n.name, style: alnText(13, weight: FontWeight.w800)),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (context, c) {
        final conta = _Account(niche: n, onEdit: () => edit(_tabConta));
        final custos = NicheCostsCard(
          niche: n,
          onEdit: () => edit(_tabCustos),
          onOpenFinance: () => context.go(infraPath(context, 'financeiro')),
        );
        if (c.maxWidth < 900) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            conta,
            const SizedBox(height: 12),
            custos,
          ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: conta),
          const SizedBox(width: 12),
          Expanded(child: custos),
        ]);
      }),
    ]);
  }
}

class _Account extends StatelessWidget {
  final MarketNiche niche;
  final VoidCallback onEdit;
  const _Account({required this.niche, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final a = niche.account;
    final empty = a.monthlyOpportunities <= 0 &&
        a.conversionImprovementPercent <= 0 &&
        a.contributionMarginPerSale <= 0 &&
        a.implementationDescription.isEmpty &&
        a.recurrenceDescription.isEmpty;
    return ImobSection(
      title: 'A conta',
      subtitle: 'Ganho mensal que a infraestrutura gera',
      icon: Icons.calculate_outlined,
      color: const Color(0xFF38BDF8),
      onEdit: onEdit,
      child: empty
          ? const ImobEmptyHint('A conta ainda não foi feita.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Wrap(spacing: 16, runSpacing: 8, children: [
                _Val('Oportunidades/mês', _num(a.monthlyOpportunities)),
                _Val('Melhora na conversão', '${_num(a.conversionImprovementPercent)}%'),
                _Val('Margem por venda', imobBrl(a.contributionMarginPerSale)),
              ]),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Wrap(spacing: 20, runSpacing: 8, children: [
                  _Val('Vendas a mais/mês', _num(a.additionalSalesPerMonth)),
                  _Val('Contribuição a mais/mês', imobBrl(a.additionalContributionPerMonth),
                      color: const Color(0xFF34D399)),
                ]),
              ),
              const SizedBox(height: 10),
              if (a.implementationDescription.isNotEmpty) ImobQa('Implantação', a.implementationDescription),
              if (a.recurrenceDescription.isNotEmpty) ImobQa('Recorrência', a.recurrenceDescription),
            ]),
    );
  }
}

/// Custo por cliente do nicho. O mesmo card aparece na Precificação e em Financeiro & Custos.
class NicheCostsCard extends StatelessWidget {
  final MarketNiche niche;
  final VoidCallback onEdit;

  /// Atalho para Financeiro & Custos (só na Precificação).
  final VoidCallback? onOpenFinance;
  const NicheCostsCard({super.key, required this.niche, required this.onEdit, this.onOpenFinance});

  @override
  Widget build(BuildContext context) {
    final costs = niche.costs;
    return ImobSection(
      title: 'Custos',
      subtitle: 'Quanto custa atender cada cliente deste nicho',
      icon: Icons.payments_outlined,
      color: const Color(0xFFF59E0B),
      onEdit: onEdit,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!costs.hasContent)
          const ImobEmptyHint('Nenhum custo cadastrado.')
        else ...[
          Wrap(spacing: 16, runSpacing: 8, children: [
            _Val('Mensal por cliente', imobBrl(costs.totalMonthly), color: const Color(0xFFF59E0B)),
            _Val('Único por cliente', imobBrl(costs.totalOneTime)),
          ]),
          const SizedBox(height: 10),
          for (final item in costs.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Expanded(
                  child: Text(
                    '${item.name.isEmpty ? item.category : item.name} · ${item.category}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(12.5),
                  ),
                ),
                Text(
                  '${imobBrl(item.amount)}${item.isMonthly ? '/mês' : ' único'}',
                  style: alnText(12.5, weight: FontWeight.w700),
                ),
              ]),
            ),
        ],
        if (onOpenFinance != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(onPressed: onOpenFinance, child: const Text('Ver no Financeiro')),
          ),
      ]),
    );
  }
}

/// Espelho do custo por cliente em Financeiro & Custos: lê e edita os itens do próprio nicho,
/// sem entrar no custo mensal (OPEX) da BU. Precisa estar sob um `InfraWorkspaceHost`.
class NicheCostsMirror extends ConsumerWidget {
  const NicheCostsMirror({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = watchImobGrowthMarket(ref);
    if (market == null) {
      final loading = ref.watch(imobGrowthWorkspaceProvider).isLoading || ref.watch(businessMarketsProvider).isLoading;
      return loading
          ? const Center(child: CircularProgressIndicator())
          : Text('Não foi possível carregar o custo por cliente do nicho.', style: alnText(12.5, color: kAlnTextSec));
    }
    final current = _currentNiche(imobNichesOf(market));
    if (current == null) {
      return _Link(
        text: 'Nenhum nicho ainda. Crie em Nichos para calcular o custo por cliente.',
        action: 'Ir para Nichos',
        onTap: () => context.go(infraPath(context, 'nichos')),
      );
    }
    final (index, niche) = current;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Custo por cliente · ${niche.name}', style: alnText(14, weight: FontWeight.w800)),
      const SizedBox(height: 2),
      Text('Os mesmos itens da Precificação. Não entram no custo mensal (OPEX) nem na margem.',
          style: alnText(11.5, color: kAlnTextSec)),
      const SizedBox(height: 10),
      NicheCostsCard(
        niche: niche,
        onEdit: () => openAndSaveMarketNiche(
          context,
          ref,
          market: market,
          existingNiche: niche,
          existingIndex: index,
          initialTabIndex: _tabCustos,
        ),
      ),
    ]);
  }
}

class _Val extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _Val(this.label, this.value, {this.color});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: alnText(11, color: kAlnTextSec)),
        Text(value, style: alnText(14, weight: FontWeight.w800, color: color ?? Colors.white)),
      ]);
}

class _Link extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback onTap;
  const _Link({required this.text, required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kAlnBorder),
        ),
        child: Row(children: [
          Expanded(child: Text(text, style: alnText(12.5, color: kAlnTextSec))),
          TextButton(onPressed: onTap, child: Text(action)),
        ]),
      );
}
