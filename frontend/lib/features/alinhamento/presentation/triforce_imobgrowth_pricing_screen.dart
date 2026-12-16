import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart' show CompanyRow, companyRow;
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'front_office_pricing_dialog.dart' show PricingModelType;
import 'imob_ai_io_dialogs.dart';
import 'imob_epic_widgets.dart';
import 'imob_site_plans_section.dart';
import 'infra_workspace_config.dart';
import 'market_niche_view.dart' show openAndSaveMarketNiche;
import 'triforce_imobgrowth_niche_common.dart';
import 'triforce_imobgrowth_niche_economics.dart';

const _kGreen = Color(0xFF34D399);
const _kGold = Color(0xFFFBBF24);
const _kRed = Color(0xFFF87171);
const _kBlue = Color(0xFF38BDF8);

/// Caixa agora / previsibilidade / risco para o fundador, de 1 a 5, de cada modelo.
const _kGauges = <String, (int, int, int)>{
  'projeto': (5, 1, 1),
  'setup_recorrencia': (4, 4, 2),
  'recorrencia_pura': (2, 5, 3),
  'fixo_performance': (2, 3, 5),
};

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
  _Draft? _draft;
  int _clients = 10;
  bool _saving = false;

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

  Future<void> _apply(BizInfra infra, _Draft d) async {
    final n = d.normalized();
    setState(() => _saving = true);
    try {
      await _saveCommercial(infra, {
        ..._commercialJson(infra),
        'pricing_model': n.model.id,
        'setup': n.setup,
        'monthly': n.monthly,
        'fee_percent': n.fee,
        'growth_goal': 'Modelo ${n.model.nome.toUpperCase()} (${n.model.tag}): ${n.pitch}. ${n.model.comoFunciona}',
        if (n.usesFee && n.metric.trim().isNotEmpty) 'metric': n.metric.trim(),
      });
      ref.invalidate(businessProvider);
      if (mounted) setState(() => _draft = null);
      _snack('Modelo ${n.model.nome} aplicado: ${n.pitch}.');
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
    showImobPrompt(
      context,
      title: 'Prompt da precificação do ${cfg.label}',
      prompt: buildImobPricingPrompt(
        sector: cfg.sector,
        infraName: infra.name,
        mechanism: ctx.mechanism,
        offer: ctx.offer,
        focusNiche: focus == null ? '' : '${focus.name}${focus.description.isEmpty ? '' : ' (${focus.description})'}',
        nicheEconomics: econ.join('; '),
        currentPricing: c.pricingModel.isEmpty
            ? ''
            : '${c.pricingModelLabel}: setup R\$ ${c.setup.round()}, mensal R\$ ${c.monthly.round()}, performance ${c.feePercent}%',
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
      if (mounted) setState(() => _draft = null);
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
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () => ref.invalidate(businessProvider),
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro ao carregar: $e', style: alnText(13, color: Colors.redAccent))),
        data: (_) {
          if (infra == null) return const ImobWorkspaceGate();
          final saved = _fromInfra(infra);
          final draft = _draft ?? saved;
          final dirty = _draft != null && !_draft!.sameAs(saved);
          final accountGain = focus?.account.additionalContributionPerMonth ?? 0;
          // Sem "A conta" preenchida, puxa do nicho em foco: 1 venda a mais por mês pelo LTV médio.
          final estimatedGain = accountGain > 0 ? 0.0 : _ltvEstimate(focus);
          final gain = accountGain > 0 ? accountGain : estimatedGain;
          final monthlyCosts = focus?.costs.totalMonthly ?? 0;
          final c = infra.commercial;

          final steps = [
            c.pricingModel.isNotEmpty,
            c.setup > 0 || c.monthly > 0,
            gain > 0,
            focus?.costs.hasContent ?? false,
          ];

          void set(_Draft d) => setState(() => _draft = d);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Hero(
                    infra: infra,
                    draft: draft,
                    dirty: dirty,
                    filled: steps.where((s) => s).length,
                    total: steps.length,
                    onPrompt: () => _prompt(infra, focus),
                    onImport: _saving ? null : () => _import(infra, market, focus),
                  ),
                  ImobChapter(
                    number: 1,
                    title: 'Escolha o jogo',
                    subtitle: 'Cada modelo troca caixa agora por previsibilidade depois. Toque para comparar.',
                    color: _kBlue,
                    onEdit: null,
                    child: imobGrid([
                      for (final m in PricingModelType.values)
                        _ModelCard(
                          model: m,
                          selected: draft.model == m,
                          applied: c.pricingModel == m.id,
                          onTap: () => set(_withDefaults(draft.copy(model: m))),
                        ),
                    ], min: 250),
                  ),
                  ImobChapter(
                    number: 2,
                    title: 'Ajuste os valores',
                    subtitle: 'Mexa nos controles e veja o preço mudar. Nada é salvo até você aplicar.',
                    color: draft.model.cor,
                    onEdit: null,
                    child: _Workbench(
                      draft: draft,
                      dirty: dirty,
                      saving: _saving,
                      onChanged: set,
                      onReset: () => setState(() => _draft = null),
                      onApply: () => _apply(infra, draft),
                    ),
                  ),
                  ImobChapter(
                    number: 3,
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
                    number: 4,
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
                    number: 5,
                    title: 'A conta e os custos por nicho',
                    subtitle: 'Os números que alimentam os capítulos 3 e 4. Edite aqui para refinar o preço.',
                    color: kImobAiColor,
                    onEdit: null,
                    child: const ImobNicheEconomicsSection(),
                  ),
                  if (cfg.hasSitePlans)
                    const ImobChapter(
                      number: 6,
                      title: 'Planos do site',
                      subtitle: 'Monte os planos com os módulos do Banco de Módulos e publique em /planos.',
                      color: kImobAccent,
                      onEdit: null,
                      child: ImobSitePlansSection(),
                    ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────────── Herói ─────────────────────────────

class _Hero extends StatelessWidget {
  final BizInfra infra;
  final _Draft draft;
  final bool dirty;
  final int filled, total;
  final VoidCallback onPrompt;
  final VoidCallback? onImport;
  const _Hero({
    required this.infra,
    required this.draft,
    required this.dirty,
    required this.filled,
    required this.total,
    required this.onPrompt,
    required this.onImport,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final cor = draft.model.cor;
    final pitch = draft.pitch;

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Icon(Icons.price_change_rounded, size: 14, color: _kGreen),
        Text('PRECIFICAÇÃO · ${infra.name.toUpperCase()}',
            style: alnText(11, weight: FontWeight.w800, color: _kGreen, spacing: 1.6)),
        if (dirty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: _kGold.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
            child: Text('Alterações não aplicadas', style: alnText(10.5, weight: FontWeight.w800, color: _kGold)),
          ),
      ]),
      const SizedBox(height: 18),
      Text('Quanto o ${InfraWorkspaceScope.of(context).sector.customer} paga', style: alnText(15, color: kAlnTextSec)),
      const SizedBox(height: 6),
      ImobGradientText(
        pitch.isEmpty ? 'Defina o preço' : pitch,
        colors: [Colors.white, cor.withValues(alpha: 0.9), _kGreen],
        style: alnText(wide ? 44 : 30, weight: FontWeight.w900, spacing: -0.8).copyWith(height: 1.1),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _Pill(draft.model.nome, cor),
        _Pill(draft.model.tag, kAlnTextSec),
      ]),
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
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: kImobAccent,
            side: BorderSide(color: kImobAccent.withValues(alpha: 0.6)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          onPressed: onImport,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Importar precificação'),
        ),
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

// ───────────────────────────── Capítulo 1: modelos ─────────────────────────────

class _ModelCard extends StatelessWidget {
  final PricingModelType model;
  final bool selected, applied;
  final VoidCallback onTap;
  const _ModelCard({required this.model, required this.selected, required this.applied, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = _kGauges[model.id]!;
    final cor = model.cor;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cor.withValues(alpha: selected ? 0.14 : 0.04),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? cor : kAlnBorder, width: selected ? 2 : 1),
          boxShadow: selected ? [BoxShadow(color: cor.withValues(alpha: 0.25), blurRadius: 22)] : null,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: cor.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(10)),
              child: Icon(model.icon, size: 18, color: cor),
            ),
            const Spacer(),
            if (applied) const _Pill('Aplicado', _kGreen) else Text(model.tag, style: alnText(9, weight: FontWeight.w800, color: cor)),
          ]),
          const SizedBox(height: 12),
          Text(model.nome, style: alnText(16, weight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(model.comoFunciona, style: alnText(12, color: kAlnTextSec).copyWith(height: 1.4)),
          const SizedBox(height: 14),
          _Gauge('Caixa agora', g.$1, _kGreen),
          _Gauge('Previsibilidade', g.$2, _kBlue),
          _Gauge('Risco para você', g.$3, _kRed),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.check_circle_rounded, size: 13, color: _kGreen),
            const SizedBox(width: 6),
            Expanded(child: Text(model.oQueVoceGanha, style: alnText(11.5))),
          ]),
          const SizedBox(height: 4),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.warning_amber_rounded, size: 13, color: _kRed),
            const SizedBox(width: 6),
            Expanded(child: Text(model.oQueCusta, style: alnText(11.5, color: kAlnTextSec))),
          ]),
        ]),
      ),
    );
  }
}

class _Gauge extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _Gauge(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(children: [
          Expanded(child: Text(label, style: alnText(11, color: kAlnTextSec))),
          for (var i = 1; i <= 5; i++)
            Container(
              width: 14,
              height: 6,
              margin: const EdgeInsets.only(left: 3),
              decoration: BoxDecoration(
                color: i <= value ? color : kAlnBorder,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ]),
      );
}

// ───────────────────────────── Capítulo 2: valores ─────────────────────────────

class _Workbench extends StatelessWidget {
  final _Draft draft;
  final bool dirty, saving;
  final ValueChanged<_Draft> onChanged;
  final VoidCallback onReset, onApply;
  const _Workbench({
    required this.draft,
    required this.dirty,
    required this.saving,
    required this.onChanged,
    required this.onReset,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final cor = draft.model.cor;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: imobPanel(cor, fill: 0.05),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (draft.usesSetup)
          _Dial(
            label: draft.model == PricingModelType.projeto ? 'Implantação (paga uma vez)' : 'Setup de implantação',
            value: draft.setup,
            min: 0,
            max: 30000,
            step: 500,
            display: imobBrl(draft.setup),
            color: _kGreen,
            chips: const [1500, 3000, 5000, 9000, 15000, 25000],
            onChanged: (v) => onChanged(draft.copy(setup: v)),
          ),
        if (draft.usesMonthly)
          _Dial(
            label: draft.usesFee ? 'Base fixa mensal' : 'Mensalidade',
            value: draft.monthly,
            min: 0,
            max: 10000,
            step: 50,
            display: '${imobBrl(draft.monthly)}/mês',
            color: _kBlue,
            chips: const [197, 297, 497, 797, 1500, 3000],
            onChanged: (v) => onChanged(draft.copy(monthly: v)),
          ),
        if (draft.usesFee) ...[
          _Dial(
            label: 'Percentual sobre o resultado',
            value: draft.fee,
            min: 0,
            max: 30,
            step: 1,
            display: '${draft.fee.toStringAsFixed(0)}%',
            color: kImobAiColor,
            chips: const [3, 5, 10, 15, 20],
            onChanged: (v) => onChanged(draft.copy(fee: v)),
          ),
          TextFormField(
            key: const ValueKey('metric'),
            initialValue: draft.metric,
            style: alnText(12.5),
            onChanged: (v) => onChanged(draft.copy(metric: v)),
            decoration: InputDecoration(
              labelText: 'Variável que a infra controla',
              hintText: 'Ex.: ${InfraWorkspaceScope.of(context).sector.performanceExample}',
            ),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        Row(children: [
          if (dirty)
            TextButton.icon(
              onPressed: saving ? null : onReset,
              icon: const Icon(Icons.undo_rounded, size: 16),
              label: const Text('Descartar'),
            ),
          const Spacer(),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: cor,
              foregroundColor: const Color(0xFF0F172A),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            ),
            onPressed: saving ? null : onApply,
            icon: const Icon(Icons.check_circle_rounded, size: 18),
            label: Text(dirty ? 'Aplicar ${draft.model.nome} na infra' : 'Aplicar na infra'),
          ),
        ]),
      ]),
    );
  }
}

class _Dial extends StatelessWidget {
  final String label, display;
  final double value, min, max, step;
  final Color color;
  final List<int> chips;
  final ValueChanged<double> onChanged;
  const _Dial({
    required this.label,
    required this.display,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.color,
    required this.chips,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(label, style: alnText(13, weight: FontWeight.w700))),
            Text(display, style: alnText(22, weight: FontWeight.w900, color: color)),
          ]),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: ((max - min) / step).round(),
            activeColor: color,
            inactiveColor: Colors.white12,
            onChanged: onChanged,
          ),
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final v in chips)
              ActionChip(
                label: Text(v >= 100 ? imobBrl(v.toDouble()) : '$v%', style: alnText(11.5, weight: FontWeight.w700)),
                backgroundColor: value == v ? color.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.05),
                side: BorderSide(color: value == v ? color : Colors.transparent),
                onPressed: () => onChanged(v.toDouble()),
              ),
          ]),
        ]),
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
            'Estimativa do nicho: 1 venda a mais por mês pelo LTV médio. Preencha "A conta" (capítulo 5) para refinar.',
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
    final profit = mrr - monthlyCosts;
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
            _Stat('Sobra por mês', imobBrl(profit), 'MRR − custos de ${imobBrl(monthlyCosts)}', profit >= 0 ? _kGreen : _kRed),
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
