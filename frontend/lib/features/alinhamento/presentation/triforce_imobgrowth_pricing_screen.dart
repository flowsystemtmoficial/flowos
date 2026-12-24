import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';

import '../../imobgrowth/data/imob_plan_catalog.dart';
import '../../imobgrowth/data/imobgrowth_repository.dart' hide imobBrl;
import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart' show CompanyRow, companyRow;
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'front_office_pricing_dialog.dart' show PricingModelType;
import 'imob_ai_io_dialogs.dart';
import '../data/imob_screen_export.dart';
import 'imob_export_button.dart';
import 'imob_epic_widgets.dart';
import 'imob_site_plans_section.dart';
import 'infra_workspace_config.dart';
import 'market_niche_view.dart' show openAndSaveMarketNiche;
import 'triforce_imobgrowth_niche_common.dart';
import 'triforce_imobgrowth_niche_economics.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kGreen = Color(0xFF34D399);
const _kGold = Color(0xFFFBBF24);
const _kRed = Color(0xFFF87171);
const _kBlue = Color(0xFF38BDF8);

/// Rascunho dos valores em edição (nada é salvo até "Aplicar").
class _Draft {
  final PricingModelType model;
  final double setup, monthly, fee;
  final String metric;
  const _Draft(this.model, this.setup, this.monthly, this.fee, this.metric);

  _Draft copy({PricingModelType? model, double? setup, double? monthly, double? fee, String? metric}) =>
      _Draft(model ?? this.model, setup ?? this.setup, monthly ?? this.monthly, fee ?? this.fee, metric ?? this.metric);

  bool get usesSetup => model == PricingModelType.projeto || model == PricingModelType.setupRecorrencia;
  bool get usesMonthly => model != PricingModelType.projeto;
  bool get usesFee => model == PricingModelType.fixoPerformance;

  /// Valores que realmente valem para o modelo (os outros zeram).
  _Draft normalized() => _Draft(model, usesSetup ? setup : 0, usesMonthly ? monthly : 0, usesFee ? fee : 0, metric);

  bool sameAs(_Draft o) => model == o.model && setup == o.setup && monthly == o.monthly && fee == o.fee && metric == o.metric;

  /// "R$ 3.000 + R$ 497/mês + 5%"
  String get pitch {
    final n = normalized();
    final parts = [
      if (n.setup > 0) imobBrl(n.setup),
      if (n.monthly > 0) '${imobBrl(n.monthly)}/mês',
      if (n.fee > 0) '${n.fee.toStringAsFixed(n.fee % 1 == 0 ? 0 : 1)}% do resultado',
    ];
    return parts.join('  +  ');
  }
}

_Draft _fromInfra(BizInfra infra) {
  final c = infra.commercial;
  var model = c.pricingModel.isNotEmpty ? PricingModelType.fromId(c.pricingModel) : PricingModelType.setupRecorrencia;
  if (c.pricingModel.isEmpty) {
    if (c.setup > 0 && c.monthly <= 0) model = PricingModelType.projeto;
    if (c.setup <= 0 && c.monthly > 0) model = c.feePercent > 0 ? PricingModelType.fixoPerformance : PricingModelType.recorrenciaPura;
  }
  return _withDefaults(_Draft(model, c.setup, c.monthly, c.feePercent, c.growth['metric'] ?? ''));
}

/// Preenche o que o modelo precisa e ainda está zerado (valores pensados para o corretor).
_Draft _withDefaults(_Draft d) {
  double or(double v, double fallback) => v > 0 ? v : fallback;
  switch (d.model) {
    case PricingModelType.projeto:
      return d.copy(setup: or(d.setup, 5000));
    case PricingModelType.setupRecorrencia:
      return d.copy(setup: or(d.setup, 3000), monthly: or(d.monthly, 497));
    case PricingModelType.recorrenciaPura:
      return d.copy(monthly: or(d.monthly, 797));
    case PricingModelType.fixoPerformance:
      return d.copy(monthly: or(d.monthly, 297), fee: or(d.fee, 5));
  }
}

/// Plano que representa o preço: o "Mais popular" ou o primeiro.
ImobSitePlan? _mainPlan(ImobPlanCatalog? c) =>
    c == null || c.plans.isEmpty ? null : c.plans.where((p) => p.popular).firstOrNull ?? c.plans.first;

_Draft _fromPlan(ImobSitePlan p) => _Draft(
      p.monthlyPrice <= 0
          ? PricingModelType.projeto
          : (p.setupPrice > 0 ? PricingModelType.setupRecorrencia : PricingModelType.recorrenciaPura),
      p.setupPrice,
      p.monthlyPrice,
      0,
      '',
    );

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Precificação
///
/// Jornada em capítulos: escolher o modelo, ajustar os valores com simulação ao vivo, ver se compensa
/// para o cliente, ver quanto sobra para o fundador e fechar a conta por nicho.
class TriforceImobGrowthPricingScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthPricingScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthPricingScreen> createState() => _PricingState();
}

class _PricingState extends ConsumerState<TriforceImobGrowthPricingScreen> {
  /// Importação com os dados do último build: a janela do prompt pode ficar aberta enquanto a tela atualiza.
  VoidCallback _importNow = () {};

  int _clients = 10;
  bool _saving = false;
  Timer? _autoRefresh;

  @override
  void initState() {
    super.initState();
    // Atualização automática: recarrega os dados (modelo, custos, nicho) sem botão.
    _autoRefresh = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !_saving) ref.invalidate(businessProvider);
    });
  }

  @override
  void dispose() {
    _autoRefresh?.cancel();
    super.dispose();
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  Map<String, dynamic> _commercialJson(BizInfra infra) {
    final c = infra.commercial;
    return {
      'pricing_model': c.pricingModel,
      'setup': c.setup,
      'monthly': c.monthly,
      'fee_percent': c.feePercent,
      ...c.growth,
    };
  }

  Future<void> _saveCommercial(BizInfra infra, Map<String, dynamic> commercial) =>
      ref.read(businessRepositoryProvider).salvar('infrastructure', bizInfraPayload(infra, commercial: commercial), id: infra.id);

  /// Copia o preço publicado para a infraestrutura (Odisseia, Ofertas e prompts leem dali).
  /// Sem [rationale], a justificativa antiga só fica se o preço não mudou.
  Future<void> _syncCommercial(BizInfra infra, ImobPlanCatalog catalog, {String? rationale}) async {
    final plan = _mainPlan(catalog);
    if (plan == null) return;
    final price = _fromPlan(plan);
    final c = infra.commercial;
    final count = catalog.plans.length;
    final changed = c.setup != price.setup || c.monthly != price.monthly;
    await _saveCommercial(infra, {
      ..._commercialJson(infra),
      'pricing_model': price.model.id,
      'setup': price.setup,
      'monthly': price.monthly,
      'fee_percent': 0,
      'growth_goal': rationale != null
          ? '${count == 1 ? 'Preço fixo' : '$count planos'}: ${price.pitch}. $rationale'.trim()
          : (changed ? '' : c.growth['growth_goal'] ?? ''),
    });
    ref.invalidate(businessProvider);
  }

  /// Importa a resposta da IA, publica no site e grava preço, conta e custos.
  Future<void> _importPlans(BizInfra infra, CompanyRow? market, MarketNiche? focus) async {
    final modules = ref.read(businessProvider).valueOrNull?.modules ?? const <BizModule>[];
    final ids = {for (final m in modules) m.id};
    final result = await showImobImport<ImobPlansImport>(
      context,
      title: 'Importar e publicar no site',
      parse: (t) => ImobPlansImport.parse(t, moduleIds: ids),
      counts: (v) => v.counts,
      allowReplace: false, // a resposta sempre substitui o que está no site
    );
    if (result == null) return;
    final imp = result.$1;
    if (imp.rows.isEmpty) {
      _snack('A resposta veio sem "recursos". Peça à IA para seguir o formato do prompt.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final current = (await ref.read(imobPlanCatalogProvider.future)).draft;
      final catalog = imp.applyTo(current, replace: true);
      await ref.read(imobPlanCatalogRepositoryProvider).publish(catalog);
      ref.invalidate(imobPlanCatalogProvider);
      await _syncCommercial(infra, catalog, rationale: imp.rationale);
      final data = imp.nicheData;
      if (market != null && focus != null && data.hasNicheData) {
        final updated = data.applyToNiche(focus, replace: true);
        final all = MarketStructuredData.fromDetails(companyRow(market['details'])).niches;
        await saveImobNiches(ref, market, [for (final n in all) n.id == focus.id ? updated : n]);
        ref.invalidate(businessProvider);
      }
      _snack('Preço criado e publicado no site.');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Abre o editor do nicho em foco direto na aba "A conta" (índice 7).
  VoidCallback? _editAccountCallback(CompanyRow? market, MarketNiche? focus) {
    if (market == null || focus == null) return null;
    final idx = imobNichesOf(market).where((e) => e.$2.id == focus.id).firstOrNull?.$1;
    if (idx == null) return null;
    return () => openAndSaveMarketNiche(
          context,
          ref,
          market: market,
          existingNiche: focus,
          existingIndex: idx,
          initialTabIndex: 7,
        );
  }

  /// Tudo o que já está construído na infra: módulos, planos do site, fundação e clientes/receita.
  Map<String, String> _builtContext(BizInfra infra) {
    final data = ref.read(businessProvider).valueOrNull;
    final cfg = InfraWorkspaceScope.of(context);
    String brl(num v) => 'R\$ ${v.round()}';

    final modules = [
      for (final m in data?.modules.where((m) => m.isActive) ?? const <BizModule>[])
        '${m.name}${m.description.trim().isEmpty ? '' : ' (${m.description.trim()})'}'
            '${m.totalToolCost > 0 ? ' [custo de ferramentas ${brl(m.totalToolCost)}/mês]' : ''}',
    ];

    final catalogState = ref.read(imobPlanCatalogProvider).valueOrNull;
    final catalog = catalogState?.published ?? catalogState?.draft;
    final plans = [
      for (final p in catalog?.plans ?? const <ImobSitePlan>[])
        '${p.name}: ${p.monthlyPrice > 0 ? '${brl(p.monthlyPrice)}/mês' : 'sem mensalidade'}'
            '${p.setupPrice > 0 ? ' + setup ${brl(p.setupPrice)}' : ''}'
            '${p.audience.trim().isEmpty ? '' : ' (${p.audience.trim()})'}',
      for (final a in catalog?.addons ?? const <ImobPlanAddon>[])
        'Adicional ${a.label}: ${brl(a.price)} (${a.billing})',
    ];

    final f = infra.foundation;
    final foundation = [
      if (f.market.trim().isNotEmpty) 'Mercado: ${f.market.trim()}',
      if (f.niche.trim().isNotEmpty) 'Nicho: ${f.niche.trim()}',
      if (f.pains.trim().isNotEmpty) 'Dores: ${f.pains.trim()}',
    ];

    String clients = '';
    if (cfg.hasGrillApp) {
      final g = ref.read(grillOperationProvider).valueOrNull;
      if (g != null) clients = '${g.summary.paying} clientes pagantes, MRR ${brl(g.summary.mrr)}';
    } else if (cfg.hasImobApp) {
      final paying = ref.read(imobAdminTenantsProvider).valueOrNull?.where((t) => t.isPaying).toList();
      if (paying != null) {
        clients = '${paying.length} clientes pagantes, MRR ${brl(paying.fold<double>(0, (s, t) => s + t.monthlyFee))}';
      }
    }
    if (infra.monthlyCost > 0) {
      clients = [if (clients.isNotEmpty) clients, 'custo mensal da infra ${brl(infra.monthlyCost)}'].join('; ');
    }

    return {
      'modulos': modules.join('; '),
      'planosSite': plans.join('; '),
      'fundacao': foundation.join(' | '),
      'clientesReceita': clients,
    };
  }

  void _prompt(BizInfra infra, MarketNiche? focus) {
    final ctx = watchImobInfraContext(ref, fallbackName: InfraWorkspaceScope.of(context).label);
    final c = infra.commercial;
    final md = focus?.toJson()['market_data'];
    final econ = <String>[];
    if (md is Map) {
      final ltv = [md['ltv_min'], md['ltv_max']].where((e) => '${e ?? ''}'.trim().isNotEmpty).join(' a ');
      if (ltv.isNotEmpty) econ.add('LTV por cliente R\$ $ltv');
      final receita = [md['receita_min'], md['receita_max']].where((e) => '${e ?? ''}'.trim().isNotEmpty).join(' a ');
      if (receita.isNotEmpty) econ.add('faturamento anual típico do negócio R\$ $receita');
      final tickets = md['tickets'];
      if (tickets is List && tickets.isNotEmpty) {
        econ.add('tickets que pagariam: ${tickets.whereType<Map>().map((t) => '${t['label']} (${t['type']}) R\$ ${t['min']} a ${t['max']}').join('; ')}');
      }
    }
    final gain = focus?.account.additionalContributionPerMonth ?? 0;
    if (gain > 0) econ.add('ganho que a infra gera ao cliente ≈ R\$ ${gain.round()}/mês');
    final cfg = InfraWorkspaceScope.of(context);
    final built = _builtContext(infra);
    final currentPrice = c.pricingModel.isEmpty
        ? ''
        : '${c.pricingModelLabel}: setup R\$ ${c.setup.round()}, mensal R\$ ${c.monthly.round()}, performance ${c.feePercent}%';
    final catalogState = ref.read(imobPlanCatalogProvider).valueOrNull;
    showImobPrompt(
      context,
      title: 'Prompt da precificação do ${cfg.label}',
      onImport: _saving ? null : () => _importNow(),
      prompt: cfg.hasSitePlans
          ? buildImobPlansPrompt(
              sector: cfg.sector,
              infraName: infra.name,
              mechanism: ctx.mechanism,
              offer: ctx.offer,
              focusNiche: focus == null ? '' : '${focus.name}${focus.description.isEmpty ? '' : ' (${focus.description})'}',
              nicheEconomics: econ.join('; '),
              currentPricing: built['planosSite']!.isNotEmpty && catalogState?.published != null
                  ? built['planosSite']!
                  : currentPrice,
              modules: built['modulos'] ?? '',
              foundation: built['fundacao'] ?? '',
              clientsRevenue: built['clientesReceita'] ?? '',
              moduleIds: [
                for (final m in ref.read(businessProvider).valueOrNull?.modules ?? const <BizModule>[])
                  if (m.isActive) (m.id, m.name),
              ],
            )
          : buildImobPricingPrompt(
        sector: cfg.sector,
        infraName: infra.name,
        mechanism: ctx.mechanism,
        offer: ctx.offer,
        focusNiche: focus == null ? '' : '${focus.name}${focus.description.isEmpty ? '' : ' (${focus.description})'}',
        nicheEconomics: econ.join('; '),
        currentPricing: currentPrice,
        modules: built['modulos'] ?? '',
        sitePlans: built['planosSite'] ?? '',
        foundation: built['fundacao'] ?? '',
        clientsRevenue: built['clientesReceita'] ?? '',
      ),
    );
  }

  Future<void> _import(BizInfra infra, CompanyRow? market, MarketNiche? focus) async {
    final result = await showImobImport<ImobPricingImport>(
      context,
      title: 'Importar precificação da IA',
      parse: ImobPricingImport.parse,
      counts: (v) => v.counts,
      allowReplace: infra.commercial.pricingModel.isNotEmpty || (focus?.costs.hasContent ?? false),
      initialReplace: true, // a IA escolhe o modelo: o resultado dela vence o anterior
    );
    if (result == null) return;
    final imp = result.$1;
    final replace = result.$2;
    final commercial = imp.applyTo(_commercialJson(infra), replace: replace);
    final mk = market, fc = focus;
    final updatedNiche = (mk != null && fc != null && imp.hasNicheData) ? imp.applyToNiche(fc, replace: replace) : null;
    final nicheChanged = updatedNiche != null &&
        (!identical(updatedNiche.account, fc!.account) || !identical(updatedNiche.costs, fc.costs));
    if (commercial == null && !nicheChanged) {
      _snack('Nada novo para importar. Use "Substituir" para trocar pelo da IA.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      if (commercial != null) await _saveCommercial(infra, commercial);
      if (nicheChanged) {
        final all = MarketStructuredData.fromDetails(companyRow(mk!['details'])).niches;
        await saveImobNiches(ref, mk, [for (final n in all) n.id == fc.id ? updatedNiche : n]);
      }
      ref.invalidate(businessProvider);
      _snack('${[
        if (commercial != null) 'modelo ${imobPricingModelLabel('${commercial['pricing_model']}')}',
        if (nicheChanged) 'conta e custos do nicho',
      ].join(' + ')} importados.');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessProvider);
    final data = async.valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);
    final market = watchImobGrowthMarket(ref);
    final focus = market == null ? null : imobFocusNiche(market);
    final cfg = InfraWorkspaceScope.of(context);
    // Mantém vivos os dados que o prompt lê com ref.read (módulos, planos, clientes).
    final published = ref.watch(imobPlanCatalogProvider).valueOrNull?.published;
    if (cfg.hasGrillApp) {
      ref.watch(grillOperationProvider);
    } else if (cfg.hasImobApp) {
      ref.watch(imobAdminTenantsProvider);
    }

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.price_change_rounded, color: _kGreen),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Precificação', style: alnText(18, weight: FontWeight.w800))),
          if (_saving) ...[
            const SizedBox(width: 12),
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ]),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessProvider)),
        data: (_) {
          if (infra == null) return const ImobWorkspaceGate();
          final live = cfg.hasSitePlans ? published : null;
          final plan = _mainPlan(live);
          final draft = plan == null ? _fromInfra(infra) : _fromPlan(plan);
          final hasModel = plan != null || infra.commercial.pricingModel.isNotEmpty;
          final planCount = live?.plans.length ?? 0;
          final accountGain = focus?.account.additionalContributionPerMonth ?? 0;
          // Sem "A conta" preenchida, puxa do nicho em foco: 1 venda a mais por mês pelo LTV médio.
          final estimatedGain = accountGain > 0 ? 0.0 : _ltvEstimate(focus);
          final gain = accountGain > 0 ? accountGain : estimatedGain;
          final monthlyCosts = focus?.costs.totalMonthly ?? 0;
          final c = infra.commercial;

          // A justificativa só aparece se ainda fala do preço que está no ar.
          final sameAsInfra = plan == null || (c.setup == plan.setupPrice && c.monthly == plan.monthlyPrice);
          final reason = sameAsInfra ? c.growth['growth_goal'] ?? '' : '';

          final steps = [
            hasModel,
            draft.setup > 0 || draft.monthly > 0,
            gain > 0,
            focus?.costs.hasContent ?? false,
          ];

          _importNow = () => cfg.hasSitePlans ? _importPlans(infra, market, focus) : _import(infra, market, focus);
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Hero(
                    infra: infra,
                    draft: draft,
                    hasModel: hasModel,
                    filled: steps.where((s) => s).length,
                    doc: live != null
                        ? imobSitePlansExport(live, label: cfg.label, rationale: reason)
                        : imobPricingExport(infra, focus, label: cfg.label),
                    pitch: planCount > 1
                        ? 'A partir de ${imobBrl(live!.plans.map((p) => p.monthlyPrice).reduce(math.min))}/mês'
                        : null,
                    pills: !cfg.hasSitePlans || planCount == 0
                        ? null
                        : [planCount == 1 ? 'Preço fixo' : '$planCount planos', 'No site'],
                    total: steps.length,
                    onPrompt: () => _prompt(infra, focus),
                  ),
                  if (cfg.hasSitePlans)
                    ImobChapter(
                      number: 1,
                      title: 'Preço',
                      subtitle: 'Preço fixo (um plano) ou vários planos. O que você publica aqui é o que aparece em /planos.',
                      color: draft.model.cor,
                      onEdit: null,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (reason.trim().isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: imobPanel(draft.model.cor, fill: 0.06),
                            child: Text(reason.trim(), style: alnText(13).copyWith(height: 1.5)),
                          ),
                          const SizedBox(height: 14),
                        ],
                        ImobSitePlansSection(onPublished: (catalog) => _syncCommercial(infra, catalog)),
                      ]),
                    ),
                  if (hasModel) ...[
                    if (!cfg.hasSitePlans)
                    ImobChapter(
                      number: 1,
                      title: 'Modelo escolhido pela IA',
                      subtitle: 'O modelo que melhor encaixa no que você já construiu. Para trocar, gere o prompt e importe de novo.',
                      color: draft.model.cor,
                      onEdit: null,
                      child: _ChosenModel(draft: draft, reason: c.growth['growth_goal'] ?? ''),
                    ),
                  ImobChapter(
                    number: 2,
                    title: 'Vale a pena para o cliente?',
                    subtitle: 'O preço só é "óbvio" quando o ganho do ${cfg.sector.customer} é bem maior do que ele paga.',
                    color: _kGreen,
                    onEdit: null,
                    child: _ClientRoi(
                      draft: draft.normalized(),
                      gain: gain,
                      nicheName: focus?.name ?? '',
                      estimated: estimatedGain > 0,
                      onEditAccount: _editAccountCallback(market, focus),
                    ),
                  ),
                  ImobChapter(
                    number: 3,
                    title: 'E para você?',
                    subtitle: 'Quantos clientes pagando, quanto entra e quanto sobra depois dos custos.',
                    color: _kGold,
                    onEdit: null,
                    child: _Portfolio(
                      draft: draft.normalized(),
                      gain: gain,
                      clients: _clients,
                      monthlyCosts: monthlyCosts,
                      onClients: (v) => setState(() => _clients = v),
                    ),
                  ),
                  ImobChapter(
                    number: 4,
                    title: 'A conta e os custos por nicho',
                    subtitle: 'Os números que alimentam os capítulos 2 e 3. Edite aqui para refinar o preço.',
                    color: kImobAiColor,
                    onEdit: null,
                    child: const ImobNicheEconomicsSection(),
                  ),
                  ],
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────────── Modelo escolhido ─────────────────────────────

class _ChosenModel extends StatelessWidget {
  final _Draft draft;
  final String reason;
  const _ChosenModel({required this.draft, required this.reason});

  @override
  Widget build(BuildContext context) {
    final m = draft.model;
    final cor = m.cor;
    Widget point(IconData icon, Color color, String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: alnText(13))),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: imobPanel(cor, fill: 0.06),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: cor.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
            child: Icon(m.icon, size: 22, color: cor),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(m.nome, style: alnText(20, weight: FontWeight.w900))),
          _Pill(m.tag, cor),
        ]),
        const SizedBox(height: 14),
        Text(m.comoFunciona, style: alnText(13, color: kAlnTextSec).copyWith(height: 1.45)),
        if (reason.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(reason.trim(), style: alnText(13).copyWith(height: 1.5)),
        ],
        const SizedBox(height: 8),
        point(Icons.check_circle_rounded, _kGreen, m.oQueVoceGanha),
        point(Icons.warning_amber_rounded, _kRed, m.oQueCusta),
      ]),
    );
  }
}

// ───────────────────────────── Herói ─────────────────────────────

class _Hero extends StatelessWidget {
  final BizInfra infra;
  final _Draft draft;
  final bool hasModel;
  final int filled, total;
  final VoidCallback onPrompt;
  final ImobExportDoc? doc;
  /// Substituem o preço e as etiquetas do modelo (planos do site).
  final String? pitch;
  final List<String>? pills;
  const _Hero({
    required this.infra,
    required this.draft,
    required this.hasModel,
    required this.filled,
    required this.total,
    required this.onPrompt,
    required this.doc,
    this.pitch,
    this.pills,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final cor = draft.model.cor;
    final price = pitch ?? draft.pitch;
    final sitePlans = InfraWorkspaceScope.of(context).hasSitePlans;

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Icon(Icons.price_change_rounded, size: 14, color: _kGreen),
        Text('PRECIFICAÇÃO · ${infra.name.toUpperCase()}',
            style: alnText(11, weight: FontWeight.w800, color: _kGreen, spacing: 1.6)),
      ]),
      const SizedBox(height: 18),
      Text('Quanto o ${InfraWorkspaceScope.of(context).sector.customer} paga', style: alnText(15, color: kAlnTextSec)),
      const SizedBox(height: 6),
      ImobGradientText(
        hasModel && price.isNotEmpty ? price : (sitePlans ? 'Preço fixo ou planos?' : 'A IA escolhe o modelo'),
        colors: [Colors.white, cor.withValues(alpha: 0.9), _kGreen],
        style: alnText(wide ? 44 : 30, weight: FontWeight.w900, spacing: -0.8).copyWith(height: 1.1),
      ),
      const SizedBox(height: 10),
      if (hasModel)
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (pills == null) ...[
            _Pill(draft.model.nome, cor),
            _Pill(draft.model.tag, kAlnTextSec),
          ] else
            for (var i = 0; i < pills!.length; i++) _Pill(pills![i], i == 0 ? cor : kAlnTextSec),
        ])
      else
        Text(
          sitePlans
              ? 'Gere o prompt, cole numa IA e importe a resposta. Ela decide entre preço fixo e planos, cria tudo '
                  'e publica no site.'
              : 'Gere o prompt (ele já leva módulos, planos, clientes e receita), cole numa IA e importe a resposta. '
                  'Ela escolhe o melhor modelo e esta página passa a mostrar só ele.',
          style: alnText(12.5, color: kAlnTextSec).copyWith(height: 1.45),
        ),
      const SizedBox(height: 22),
      Wrap(spacing: 10, runSpacing: 10, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: kImobAiColor,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          onPressed: onPrompt,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: const Text('Gerar prompt de IA'),
        ),
        ImobDocExportButton(doc: doc),
      ]),
    ]);

    final ring = Column(mainAxisSize: MainAxisSize.min, children: [
      ImobProgressRing(filled: filled, total: total, caption: 'etapas prontas', colors: [cor, _kGreen]),
      const SizedBox(height: 8),
      Text('modelo · valores · conta · custos', style: alnText(10.5, color: kAlnTextSec)),
    ]);

    return ImobReveal(
      child: Container(
        margin: const EdgeInsets.only(top: 8, bottom: 28),
        padding: EdgeInsets.all(wide ? 36 : 22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: cor.withValues(alpha: 0.3)),
          color: kAlnSurface,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: CustomPaint(
            painter: ImobGlowPainter(cor, _kGreen),
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    Expanded(child: text),
                    const SizedBox(width: 32),
                    ring,
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [text, const SizedBox(height: 20), Center(child: ring)]),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill(this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(text, style: alnText(11.5, weight: FontWeight.w800, color: color)),
      );
}

// ───────────────────────────── Capítulo 3: vale a pena para o cliente ─────────────────────────────

/// Ganho mensal estimado a partir do Market Data do nicho em foco (LTV médio × 1 venda a mais/mês).
/// Usado só quando "A conta" do nicho ainda não foi preenchida. 0 se não houver LTV.
double _ltvEstimate(MarketNiche? niche) {
  if (niche == null) return 0;
  double num(String s) => double.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  final md = niche.marketData;
  final lo = num(md.ltvMin), hi = num(md.ltvMax), single = num(md.ltvEstimado);
  if (lo > 0 && hi > 0) return (lo + hi) / 2;
  if (lo > 0 || hi > 0) return math.max(lo, hi);
  return single;
}

/// O que o cliente paga por mês, contando a parte de performance sobre o ganho.
double _monthlyPay(_Draft d, double gain) => d.monthly + d.fee / 100 * gain;

class _ClientRoi extends StatelessWidget {
  final _Draft draft;
  final double gain;
  final String nicheName;
  final bool estimated;
  final VoidCallback? onEditAccount;
  const _ClientRoi({
    required this.draft,
    required this.gain,
    required this.nicheName,
    this.estimated = false,
    this.onEditAccount,
  });

  Widget _accountButton() => Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: onEditAccount,
          icon: const Icon(Icons.calculate_outlined, size: 18),
          label: const Text('Preencher A conta do nicho'),
          style: OutlinedButton.styleFrom(foregroundColor: _kGreen, side: const BorderSide(color: _kGreen)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (gain <= 0) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: imobPanel(_kGreen, fill: 0.04, border: 0.25),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const ImobChapterHint('Ainda não há a conta do nicho em foco (quanto a infra gera para o cliente).'),
          if (onEditAccount != null) ...[const SizedBox(height: 12), _accountButton()],
        ]),
      );
    }
    final pay = _monthlyPay(draft, gain);
    final year1Cost = draft.setup + pay * 12;
    final roi = year1Cost <= 0 ? 0.0 : gain * 12 / year1Cost;
    final margin = gain - pay;
    final payback = draft.setup <= 0 ? 0.0 : (margin > 0 ? draft.setup / margin : double.infinity);

    final (verdict, color) = roi >= 5
        ? ('Óbvio: o retorno vende sozinho', _kGreen)
        : roi >= 3
            ? ('Forte: fácil de justificar', _kGreen)
            : roi >= 1.5
                ? ('Aceitável: precisa de prova de resultado', _kGold)
                : ('Difícil: o cliente quase não ganha', _kRed);

    final bars = Container(
      padding: const EdgeInsets.all(18),
      decoration: imobPanel(color, fill: 0.05),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        imobLabel('Por mês${nicheName.isEmpty ? '' : ' · $nicheName'}', kAlnTextSec),
        const SizedBox(height: 14),
        _Bar('Ganho do ${InfraWorkspaceScope.of(context).sector.customer}', gain, math.max(gain, pay), _kGreen),
        const SizedBox(height: 12),
        _Bar('Ele paga', pay, math.max(gain, pay), _kBlue),
        const SizedBox(height: 14),
        Text(verdict, style: alnText(13.5, weight: FontWeight.w800, color: color)),
        if (estimated) ...[
          const SizedBox(height: 8),
          Text(
            'Estimativa do nicho: 1 venda a mais por mês pelo LTV médio. Preencha "A conta" (capítulo 4) para refinar.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          if (onEditAccount != null) ...[const SizedBox(height: 10), _accountButton()],
        ],
      ]),
    );

    final kpis = Wrap(spacing: 12, runSpacing: 12, children: [
      _Stat('Retorno no 1º ano', '${roi.toStringAsFixed(1).replaceAll('.', ',')}x', 'ganho ÷ o que paga', color),
      _Stat(
        'Setup se paga em',
        payback.isInfinite ? '—' : (payback == 0 ? 'já no 1º mês' : '${payback.ceil()} ${payback.ceil() == 1 ? 'mês' : 'meses'}'),
        draft.setup > 0 ? 'ganho − mensalidade' : 'não há setup',
        _kBlue,
      ),
      _Stat('Sobra para ele/mês', imobBrl(margin < 0 ? 0 : margin), 'ganho depois de pagar você', _kGreen),
    ]);

    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 800) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [bars, const SizedBox(height: 12), kpis]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 5, child: bars),
        const SizedBox(width: 16),
        Expanded(flex: 4, child: kpis),
      ]);
    });
  }
}

class _Bar extends StatelessWidget {
  final String label;
  final double value, maxValue;
  final Color color;
  const _Bar(this.label, this.value, this.maxValue, this.color);

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: alnText(12, color: kAlnTextSec))),
          Text(imobBrl(value), style: alnText(13, weight: FontWeight.w900, color: color)),
        ]),
        const SizedBox(height: 5),
        LayoutBuilder(builder: (context, c) {
          final f = maxValue <= 0 ? 0.0 : (value / maxValue).clamp(0.0, 1.0);
          return Stack(children: [
            Container(height: 10, decoration: BoxDecoration(color: kAlnBorder, borderRadius: BorderRadius.circular(5))),
            AnimatedContainer(
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              height: 10,
              width: c.maxWidth * f,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [color.withValues(alpha: 0.5), color]),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ]);
        }),
      ]);
}

class _Stat extends StatelessWidget {
  final String label, value, hint;
  final Color color;
  const _Stat(this.label, this.value, this.hint, this.color);

  @override
  Widget build(BuildContext context) => Container(
        width: 200,
        padding: const EdgeInsets.all(14),
        decoration: imobPanel(color, fill: 0.06, border: 0.3),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: alnText(11, color: kAlnTextSec)),
          const SizedBox(height: 4),
          Text(value, style: alnText(22, weight: FontWeight.w900, color: color)),
          Text(hint, style: alnText(10.5, color: kAlnTextSec)),
        ]),
      );
}

// ───────────────────────────── Capítulo 4: carteira ─────────────────────────────

class _Portfolio extends StatelessWidget {
  final _Draft draft;
  final double gain, monthlyCosts;
  final int clients;
  final ValueChanged<int> onClients;
  const _Portfolio({
    required this.draft,
    required this.gain,
    required this.clients,
    required this.monthlyCosts,
    required this.onClients,
  });

  @override
  Widget build(BuildContext context) {
    final pay = _monthlyPay(draft, gain);
    final entry = draft.setup * clients;
    final mrr = pay * clients;
    final year1 = entry + mrr * 12;
    // O custo do nicho é por cliente.
    final profit = mrr - monthlyCosts * clients;
    final toTen = pay <= 0 ? null : (10000 / pay).ceil();
    final months = [1, 3, 6, 12];
    final totals = [for (final m in months) entry + mrr * m];
    final top = totals.fold<double>(0, math.max);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: imobPanel(_kGold, fill: 0.04, border: 0.3),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.groups_rounded, color: _kGold, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text('Se você tiver', style: alnText(13, weight: FontWeight.w700))),
          Text('$clients ${clients == 1 ? 'cliente' : 'clientes'}', style: alnText(22, weight: FontWeight.w900, color: _kGold)),
        ]),
        Slider(
          value: clients.toDouble(),
          min: 1,
          max: 50,
          divisions: 49,
          activeColor: _kGold,
          inactiveColor: Colors.white12,
          onChanged: (v) => onClients(v.round()),
        ),
        Wrap(spacing: 8, children: [
          for (final n in [3, 5, 10, 15, 25, 50])
            ActionChip(
              label: Text('$n', style: alnText(11.5, weight: FontWeight.w700)),
              backgroundColor: clients == n ? _kGold.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.05),
              side: BorderSide(color: clients == n ? _kGold : Colors.transparent),
              onPressed: () => onClients(n),
            ),
        ]),
        const SizedBox(height: 18),
        Wrap(spacing: 12, runSpacing: 12, children: [
          _Stat('Entra de setup', imobBrl(entry), 'uma vez', _kGreen),
          _Stat('Recorrência', '${imobBrl(mrr)}/mês', 'MRR da carteira', _kBlue),
          _Stat('1º ano', imobBrl(year1), 'setup + 12 meses', _kGold),
          if (monthlyCosts > 0)
            _Stat('Sobra por mês', imobBrl(profit), 'MRR − ${imobBrl(monthlyCosts)} por cliente × $clients', profit >= 0 ? _kGreen : _kRed),
        ]),
        const SizedBox(height: 20),
        imobLabel('Quanto já entrou no caixa', kAlnTextSec),
        const SizedBox(height: 10),
        for (var i = 0; i < months.length; i++) ...[
          _Bar(months[i] == 1 ? 'Mês 1' : 'Mês ${months[i]}', totals[i], top, _kGold),
          const SizedBox(height: 10),
        ],
        if (toTen != null)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _kBlue.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              const Icon(Icons.flag_rounded, size: 16, color: _kBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Para chegar a R\$ 10 mil/mês de recorrência, são $toTen ${toTen == 1 ? 'cliente' : 'clientes'} neste preço.',
                  style: alnText(12.5),
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}
