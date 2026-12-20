import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'business_cards.dart' show BizOfferCard;
import 'business_forms.dart' show BizInfraDialog;
import 'business_infra_blueprint.dart' show BizUniqueMechanism;
import 'imob_ai_io_dialogs.dart';
import 'imob_epic_widgets.dart';
import 'imob_narrative_widgets.dart' show kImobAutoRefresh;
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _kMechColor = Color(0xFFA78BFA);
const _kOfferColor = Color(0xFF34D399);

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Mecanismo / Oferta
///
/// Mecanismo Único da infraestrutura "Imob…" e as ofertas vinculadas a ela
/// (editadas no mesmo editor de oferta de Negócio).
class TriforceImobGrowthOfferScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthOfferScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthOfferScreen> createState() => _OfferScreenState();
}

class _OfferScreenState extends ConsumerState<TriforceImobGrowthOfferScreen> {
  Timer? _timer;
  // Enquanto há diálogo, editor ou importação abertos, a tela não recarrega.
  int _busy = 0;

  @override
  void initState() {
    super.initState();
    // A tela se atualiza sozinha, sem botão.
    _timer = Timer.periodic(kImobAutoRefresh, (_) {
      if (!mounted || _busy > 0) return;
      ref.invalidate(businessProvider);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<T> _guard<T>(Future<T> Function() job) async {
    _busy++;
    try {
      return await job();
    } finally {
      _busy--;
    }
  }

  Future<void> _newOffer(BuildContext context, WidgetRef ref, BizInfra infra) async {
    await _guard(() => context.push(
          '/alinhamento/business/oferta/editar',
          extra: BizOffer.fromJson({'id': '', 'infrastructure_id': infra.id}),
        ));
    ref.invalidate(businessProvider);
  }

  Future<void> _editMechanism(BuildContext context, WidgetRef ref, BizInfra infra, BusinessData data) async {
    await _guard(() => showDialog<void>(context: context, builder: (_) => BizInfraDialog(infra: infra, modules: data.modules)));
    ref.invalidate(businessProvider);
  }

  void _snack(BuildContext context, String msg, {bool error = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  void _prompt(BuildContext context, WidgetRef ref, BizInfra infra, List<BizOffer> offers) {
    final market = watchImobGrowthMarket(ref);
    final focus = market == null ? null : imobFocusNiche(market);
    final data = ref.read(businessProvider).valueOrNull;
    final persona = data?.personas.where((p) => p.infrastructureId == infra.id && p.status != 'arquivada').firstOrNull;
    final m = BizUniqueMechanism.fromJson(infra.uniqueMechanismData);
    final mechName = [m.chosenName, m.chosenSuffix].where((s) => s.trim().isNotEmpty).join(' ').trim();
    final pain = focus?.moneyGap.toJson()['problema_mais_caro'];
    showImobPrompt(
      context,
      title: 'Prompt · Mecanismo Único e Oferta',
      prompt: buildImobMechanismOfferPrompt(
        sector: InfraWorkspaceScope.of(context).sector,
        infraName: infra.name,
        focusNiche: focus == null ? '' : '${focus.name}${focus.description.isEmpty ? '' : ' (${focus.description})'}',
        personaSummary: persona == null ? '' : '${persona.name}${persona.profile.isEmpty ? '' : ': ${persona.profile}'}',
        painSummary: '${pain ?? ''}'.isNotEmpty ? '$pain' : (focus?.gapAnalysis['problem_attack'] ?? ''),
        currentMechanism: m.chosenName.trim().isEmpty ? '' : mechName,
      ),
    );
  }

  Future<void> _import(BuildContext context, WidgetRef ref, BizInfra infra, List<BizOffer> offers) async {
    _busy++;
    try {
      await _importGuarded(context, ref, infra, offers);
    } finally {
      _busy--;
    }
  }

  Future<void> _importGuarded(BuildContext context, WidgetRef ref, BizInfra infra, List<BizOffer> offers) async {
    final offer = offers.firstOrNull;
    final result = await showImobImport<ImobMechanismOfferImport>(
      context,
      title: 'Importar mecanismo e oferta da IA',
      parse: ImobMechanismOfferImport.parse,
      counts: (v) => v.counts,
    );
    if (result == null) return;
    final import = result.$1;
    final replace = result.$2;
    final repo = ref.read(businessRepositoryProvider);
    try {
      if (import.mechanism.isNotEmpty) {
        final mech = import.mergeMechanism(infra.uniqueMechanismData, replace: replace);
        // O mecanismo é o próprio ImobGrowth: o nome não vem da IA.
        final formatted = infra.name;
        mech['chosen_name'] = infra.name;
        mech['chosen_suffix'] = '';
        mech['one_liner_mechanism'] = infra.name;
        await repo.salvar(
          'infrastructure',
          bizInfraPayload(
            infra,
            mechanism: formatted,
            primaryKpi: {...infra.primaryKpi, 'unique_mechanism': mech},
          ),
          id: infra.id,
        );
      }
      if (import.offer.isNotEmpty) {
        final current = <String, dynamic>{
          'name': offer?.name ?? '',
          'description': offer?.description ?? '',
          'positioning': offer?.positioning ?? '',
          'personality': offer?.personality ?? '',
          'headline': offer?.headline ?? '',
          'expanded_promise': offer?.expandedPromise ?? '',
          'guarantee': offer?.guarantee ?? '',
          'pricing_model': offer?.pricingModel ?? 'setup_mais_mensal',
          'price': offer?.price ?? 0,
          'deliverables': offer?.deliverables ?? const <String>[],
          'bonuses': offer?.bonuses ?? const <String>[],
          'plans': offer?.plans ?? const <Map<String, dynamic>>[],
          'one_sentence_offer': offer?.oneSentenceOffer ?? const <String, dynamic>{},
        };
        final merged = import.mergeOffer(current, replace: replace);
        if ('${merged['name']}'.trim().isEmpty) merged['name'] = '${infra.name} · Oferta';
        await repo.salvar('offer', {
          ...merged,
          'id': offer?.id,
          'category': (offer?.category.isNotEmpty ?? false) ? offer!.category : 'Oferta',
          'status': offer?.status ?? 'ativa',
          'notes': offer?.notes ?? '',
          'strategy_id': offer?.strategyId,
          'market_id': offer?.marketId,
          'infrastructure_id': infra.id,
        });
      }
      ref.invalidate(businessProvider);
      if (context.mounted) _snack(context, 'Mecanismo e oferta importados.');
    } catch (e) {
      if (context.mounted) _snack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _editOffer(BuildContext context, WidgetRef ref, BizOffer offer) async {
    await _guard(() => context.push('/alinhamento/business/oferta/editar', extra: offer));
    ref.invalidate(businessProvider);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessProvider);
    final data = async.valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.diamond_rounded, color: InfraWorkspaceScope.of(context).accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${InfraWorkspaceScope.of(context).label} · Mecanismo / Oferta', style: alnText(18, weight: FontWeight.w800))),
        ]),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro ao carregar: $e', style: alnText(13, color: Colors.redAccent))),
        data: (data) {
          if (infra == null) return const ImobWorkspaceGate();

          final offers = data.offers.where((o) => o.infrastructureId == infra.id).toList()
            ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
          final offer = offers.firstOrNull;
          final m = BizUniqueMechanism.fromJson(infra.uniqueMechanismData);

          void editMech() => _editMechanism(context, ref, infra, data);
          void editOffer() => offer == null ? _newOffer(context, ref, infra) : _editOffer(context, ref, offer);

          final blocks = [
            m.chosenName.trim().isNotEmpty || m.oneLinerMechanism.trim().isNotEmpty,
            m.oneLinerWhat.isNotEmpty || m.oneLinerInput.isNotEmpty || m.oneLinerOutput.isNotEmpty,
            m.whyDifferentNewApproach.isNotEmpty ||
                m.whyDifferentHardToCompare.isNotEmpty ||
                m.whyDifferentNotJustAutomation.isNotEmpty,
            offer != null && (offer.headline.isNotEmpty || offer.expandedPromise.isNotEmpty),
            offer != null &&
                (offer.problemEliminated.isNotEmpty || offer.resultCreated.isNotEmpty || offer.financialImpact.isNotEmpty),
            offer != null && (offer.setupFee.isNotEmpty || offer.managementRetainer.isNotEmpty || offer.grossMargin.isNotEmpty),
            offer != null &&
                (offer.resultsToBreakeven.isNotEmpty || offer.newClientValue.isNotEmpty || offer.problemValue.isNotEmpty),
            offer != null && offer.plans.isNotEmpty,
          ];

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Hero(
                    infra: infra,
                    mechanism: m,
                    offer: offer,
                    filled: blocks.where((b) => b).length,
                    total: blocks.length,
                    onPrompt: () => _prompt(context, ref, infra, offers),
                    onImport: () => _import(context, ref, infra, offers),
                  ),
                  _MechanismChapter(infra: infra, m: m, onEdit: editMech),
                  _PromiseChapter(infra: infra, offer: offer, onEdit: editOffer),
                  _ValueChapter(offer: offer, onEdit: editOffer),
                  _MoneyChapter(offer: offer, onEdit: editOffer),
                  _PlansChapter(offer: offer, onEdit: editOffer),
                  if (offers.length > 1) ...[
                    const SizedBox(height: 8),
                    imobLabel('Outras ofertas (${offers.length - 1})', kAlnTextSec),
                    const SizedBox(height: 12),
                    LayoutBuilder(builder: (context, c) {
                      final columns = c.maxWidth >= 900 ? 2 : 1;
                      final width = (c.maxWidth - (columns - 1) * 12) / columns;
                      return Wrap(spacing: 12, runSpacing: 12, children: [
                        for (final o in offers.skip(1)) SizedBox(width: width, child: BizOfferCard(offer: o)),
                      ]);
                    }),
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

const _kInput = Color(0xFF0EA5E9);
const _kOld = Color(0xFFF87171);
const _kGold = Color(0xFFFBBF24);

String _brl(Object? v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
  final s = n.toStringAsFixed(n % 1 == 0 ? 0 : 2);
  final parts = s.split('.');
  final intPart = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return 'R\$ $intPart${parts.length > 1 ? ',${parts[1]}' : ''}';
}

/// O mecanismo é o próprio ImobGrowth: o nome exibido é sempre o da infraestrutura.
String _mechName(BizInfra infra, BizUniqueMechanism m) => infra.name;

// ───────────────────────────── Hero ─────────────────────────────

class _Hero extends StatelessWidget {
  final BizInfra infra;
  final BizUniqueMechanism mechanism;
  final BizOffer? offer;
  final int filled, total;
  final VoidCallback onPrompt, onImport;
  const _Hero({
    required this.infra,
    required this.mechanism,
    required this.offer,
    required this.filled,
    required this.total,
    required this.onPrompt,
    required this.onImport,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final m = mechanism;
    final o = offer;
    String part(String v, String placeholder) => v.trim().isEmpty ? placeholder : v.trim();
    final hasLine = m.oneLinerWhat.isNotEmpty || m.oneLinerInput.isNotEmpty || m.oneLinerOutput.isNotEmpty;
    final sentence = 'Utiliza ${part(m.oneLinerWhat, '[o quê]')} para transformar ${part(m.oneLinerInput, '[input]')} '
        'em ${part(m.oneLinerOutput, '[resultado]')}, sem depender de ${part(m.oneLinerOldWay, '[método antigo]')}.';

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Icon(Icons.diamond_rounded, size: 14, color: kImobAccent),
        Text('MECANISMO + OFERTA · ${infra.name.toUpperCase()}',
            style: alnText(11, weight: FontWeight.w800, color: kImobAccent, spacing: 1.6)),
      ]),
      const SizedBox(height: 18),
      ImobGradientText(
        _mechName(infra, m),
        colors: const [Colors.white, Color(0xFFDDD6FE), _kMechColor],
        style: alnText(wide ? 48 : 34, weight: FontWeight.w900, spacing: -0.8).copyWith(height: 1.1),
      ),
      if (hasLine) ...[
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Text(sentence, style: alnText(15, color: Colors.white70).copyWith(height: 1.55)),
        ),
      ],
      if (o != null && o.headline.isNotEmpty) ...[
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Text(o.headline, style: alnText(16, weight: FontWeight.w800, color: _kOfferColor).copyWith(height: 1.4)),
        ),
      ],
      const SizedBox(height: 24),
      Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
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
          label: const Text('Importar'),
        ),
      ]),
    ]);

    final ring = ImobProgressRing(
      filled: filled,
      total: total,
      caption: 'blocos',
      colors: const [_kMechColor, kImobAccent, _kOfferColor],
    );

    return ImobReveal(
      child: Stack(children: [
        const Positioned.fill(
          child: IgnorePointer(child: CustomPaint(painter: ImobGlowPainter(_kMechColor, _kOfferColor))),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(0, wide ? 48 : 30, 0, wide ? 40 : 28),
          child: wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Expanded(child: text),
                  const SizedBox(width: 40),
                  ring,
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [text, const SizedBox(height: 26), ring]),
        ),
      ]),
    );
  }
}

// ───────────────────────────── 1 · Mecanismo ─────────────────────────────

class _MechanismChapter extends StatelessWidget {
  final BizInfra infra;
  final BizUniqueMechanism m;
  final VoidCallback onEdit;
  const _MechanismChapter({required this.infra, required this.m, required this.onEdit});

  Widget _node(String label, String value, Color color, IconData icon) => Container(
        padding: const EdgeInsets.all(16),
        decoration: imobPanel(color, fill: 0.07, border: 0.4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(icon, size: 14, color: color), const SizedBox(width: 6), Flexible(child: imobLabel(label, color))]),
          const SizedBox(height: 8),
          Text(value.isEmpty ? '—' : value, style: alnText(13.5, weight: FontWeight.w700).copyWith(height: 1.4)),
        ]),
      );

  static const _arrowH = Padding(
    padding: EdgeInsets.symmetric(horizontal: 8),
    child: Center(child: Icon(Icons.double_arrow_rounded, color: _kMechColor)),
  );
  static const _arrowV = Padding(
    padding: EdgeInsets.symmetric(vertical: 6),
    child: Icon(Icons.keyboard_double_arrow_down_rounded, color: _kMechColor),
  );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final hasLine = m.oneLinerWhat.isNotEmpty || m.oneLinerInput.isNotEmpty || m.oneLinerOutput.isNotEmpty;
    final why = [
      ('O que existe de novo', m.whyDifferentNewApproach, Icons.new_releases_rounded),
      ('Difícil de comparar', m.whyDifferentHardToCompare, Icons.compare_arrows_rounded),
      ('Não é só automação', m.whyDifferentNotJustAutomation, Icons.psychology_rounded),
    ].where((e) => e.$2.trim().isNotEmpty).toList();
    final options = m.nameOptions.where((o) => o.trim().isNotEmpty).toList();

    final center = ImobPulse(
      builder: (context, t) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_kMechColor.withValues(alpha: 0.28), const Color(0xFF120E22)],
          ),
          border: Border.all(color: _kMechColor.withValues(alpha: 0.5 + 0.3 * t)),
          boxShadow: [BoxShadow(color: _kMechColor.withValues(alpha: 0.10 + 0.22 * t), blurRadius: 26 + 14 * t)],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Transform.scale(scale: 1 + 0.1 * t, child: const Icon(Icons.auto_awesome_rounded, color: _kMechColor, size: 34)),
          const SizedBox(height: 8),
          Text(_mechName(infra, m), textAlign: TextAlign.center, style: alnText(18, weight: FontWeight.w900)),
          if (m.oneLinerWhat.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('usa ${m.oneLinerWhat}', textAlign: TextAlign.center, style: alnText(12, color: Colors.white70)),
          ],
        ]),
      ),
    );

    return ImobChapter(
      number: 1,
      title: 'O mecanismo',
      subtitle: 'O "como" proprietário: o que entra, o que ele faz e o que sai',
      color: _kMechColor,
      collapsible: true,
      onEdit: onEdit,
      child: !hasLine && why.isEmpty && options.isEmpty && m.chosenName.trim().isEmpty
          ? const ImobChapterHint('Mecanismo ainda não definido.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (hasLine)
                ImobReveal(
                  child: wide
                      ? IntrinsicHeight(
                          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Expanded(child: _node('O que entra', m.oneLinerInput, _kInput, Icons.login_rounded)),
                            _arrowH,
                            Expanded(flex: 2, child: center),
                            _arrowH,
                            Expanded(child: _node('O que sai', m.oneLinerOutput, _kOfferColor, Icons.logout_rounded)),
                          ]),
                        )
                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          _node('O que entra', m.oneLinerInput, _kInput, Icons.login_rounded),
                          _arrowV,
                          center,
                          _arrowV,
                          _node('O que sai', m.oneLinerOutput, _kOfferColor, Icons.logout_rounded),
                        ]),
                ),
              if (m.oneLinerOldWay.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                ImobReveal(child: _node('Sem depender de', m.oneLinerOldWay, _kOld, Icons.history_rounded)),
              ],
              if (why.isNotEmpty) ...[
                const SizedBox(height: 28),
                imobLabel('Por que é diferente', kAlnTextSec),
                const SizedBox(height: 12),
                imobGrid(min: 300, [for (final w in why) _node(w.$1, w.$2, _kMechColor, w.$3)]),
              ],
              if (options.length > 1) ...[
                const SizedBox(height: 24),
                imobLabel('Outros nomes considerados', kAlnTextSec),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final o in options) Chip(label: Text(o), backgroundColor: kAlnSurface),
                ]),
              ],
            ]),
    );
  }
}

// ───────────────────────────── 2 · Promessa ─────────────────────────────

class _PromiseChapter extends StatelessWidget {
  final BizInfra infra;
  final BizOffer? offer;
  final VoidCallback onEdit;
  const _PromiseChapter({required this.infra, required this.offer, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final o = offer;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final steps = o == null
        ? const <(String, String, Color, IconData)>[]
        : [
            ('Para quem', o.offerTarget, _kInput, Icons.person_rounded),
            ('Problema', o.offerProblem, _kOld, Icons.warning_amber_rounded),
            ('Mecanismo', infra.name, _kMechColor, Icons.auto_awesome_rounded),
            ('Resultado', o.offerResult, _kOfferColor, Icons.flag_rounded),
            ('Sem depender de', o.offerOldMethod, _kGold, Icons.history_rounded),
          ].where((s) => s.$2.trim().isNotEmpty).toList();

    return ImobChapter(
      number: 2,
      title: 'A promessa',
      subtitle: 'A frase que vende: para quem, qual problema, qual resultado',
      color: _kOfferColor,
      collapsible: true,
      editLabel: o == null ? 'Criar oferta' : 'Editar',
      onEdit: onEdit,
      child: o == null || (o.headline.isEmpty && o.expandedPromise.isEmpty && steps.isEmpty)
          ? const ImobChapterHint('Promessa ainda não definida.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (o.headline.isNotEmpty)
                ImobReveal(
                  child: Stack(children: [
                    Positioned(
                      top: -14,
                      left: -4,
                      child: Icon(Icons.format_quote_rounded, size: 96, color: _kOfferColor.withValues(alpha: 0.16)),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 24, 8, 8),
                      child: ImobGradientText(
                        o.headline,
                        colors: const [Colors.white, Color(0xFFA7F3D0), _kOfferColor],
                        style: alnText(wide ? 30 : 22, weight: FontWeight.w900, spacing: -0.4).copyWith(height: 1.25),
                      ),
                    ),
                  ]),
                ),
              if (o.expandedPromise.isNotEmpty && o.expandedPromise != o.headline) ...[
                const SizedBox(height: 10),
                ImobReveal(
                  child: Text(o.expandedPromise, style: alnText(14.5, color: Colors.white70).copyWith(height: 1.6)),
                ),
              ],
              if (steps.isNotEmpty) ...[
                const SizedBox(height: 26),
                imobLabel('A oferta em uma frase', kAlnTextSec),
                const SizedBox(height: 12),
                imobGrid(min: 200, [
                  for (final s in steps)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: imobPanel(s.$3, fill: 0.07, border: 0.4),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(s.$4, size: 14, color: s.$3),
                          const SizedBox(width: 6),
                          Flexible(child: imobLabel(s.$1, s.$3)),
                        ]),
                        const SizedBox(height: 6),
                        Text(s.$2, style: alnText(12.5, color: Colors.white70).copyWith(height: 1.4)),
                      ]),
                    ),
                ]),
              ],
            ]),
    );
  }
}

// ───────────────────────────── 3 · Valor ─────────────────────────────

class _ValueChapter extends StatelessWidget {
  final BizOffer? offer;
  final VoidCallback onEdit;
  const _ValueChapter({required this.offer, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final o = offer;
    final cells = o == null
        ? const <(String, String, Color, IconData)>[]
        : [
            ('Problema que deixa de existir', o.problemEliminated, _kOld, Icons.block_rounded),
            ('Resultado criado', o.resultCreated, _kOfferColor, Icons.trending_up_rounded),
            ('Por que agora', o.whyNow, _kInput, Icons.schedule_rounded),
          ].where((c) => c.$2.trim().isNotEmpty).toList();
    final impact = o?.financialImpact ?? '';
    final wide = MediaQuery.sizeOf(context).width >= 700;

    return ImobChapter(
      number: 3,
      title: 'A equação de valor',
      subtitle: 'O que desaparece, o que nasce e quanto isso vale em dinheiro',
      color: _kGold,
      collapsible: true,
      onEdit: onEdit,
      child: cells.isEmpty && impact.isEmpty
          ? const ImobChapterHint('Equação de valor ainda não definida.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (impact.isNotEmpty)
                ImobReveal(
                  child: ImobPulse(
                    builder: (context, t) => Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_kGold.withValues(alpha: 0.22), const Color(0xFF17120A)],
                        ),
                        border: Border.all(color: _kGold.withValues(alpha: 0.45 + 0.3 * t)),
                        boxShadow: [BoxShadow(color: _kGold.withValues(alpha: 0.08 + 0.18 * t), blurRadius: 24 + 12 * t)],
                      ),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                        Transform.scale(scale: 1 + 0.1 * t, child: const Icon(Icons.payments_rounded, color: _kGold, size: 50)),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            imobLabel('Impacto financeiro', _kGold),
                            const SizedBox(height: 8),
                            ImobGradientText(
                              impact,
                              colors: const [Colors.white, Color(0xFFFDE68A)],
                              style: alnText(wide ? 24 : 18, weight: FontWeight.w800).copyWith(height: 1.3),
                            ),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
              if (cells.isNotEmpty) ...[
                const SizedBox(height: 16),
                imobGrid(min: 300, [
                  for (final c in cells)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: imobPanel(c.$3, fill: 0.07, border: 0.4),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(c.$4, size: 15, color: c.$3),
                          const SizedBox(width: 6),
                          Flexible(child: imobLabel(c.$1, c.$3)),
                        ]),
                        const SizedBox(height: 8),
                        Text(c.$2, style: alnText(13.5, color: Colors.white70).copyWith(height: 1.45)),
                      ]),
                    ),
                ]),
              ],
            ]),
    );
  }
}

// ───────────────────────────── 4 · Dinheiro ─────────────────────────────

class _MoneyChapter extends StatelessWidget {
  final BizOffer? offer;
  final VoidCallback onEdit;
  const _MoneyChapter({required this.offer, required this.onEdit});

  Widget _tile(String label, String value, Color color, IconData icon) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0D13),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 8),
          imobLabel(label, color),
          const SizedBox(height: 4),
          ImobGradientText(value, colors: [Colors.white, color], style: alnText(20, weight: FontWeight.w900)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final o = offer;
    final tiles = o == null
        ? const <(String, String, Color, IconData)>[]
        : [
            ('Setup', o.setupFee, _kOfferColor, Icons.rocket_launch_rounded),
            ('Mensalidade', o.managementRetainer, _kInput, Icons.autorenew_rounded),
            ('Custo de entrega', o.fulfillmentCost, _kOld, Icons.build_circle_outlined),
            ('CAC alvo', o.targetCac, _kMechColor, Icons.ads_click_rounded),
            ('Margem bruta', o.grossMargin, _kGold, Icons.pie_chart_rounded),
          ].where((t) => t.$2.trim().isNotEmpty).toList();
    final roi = o == null
        ? const <(String, String)>[]
        : [
            ('Resultados para se pagar', o.resultsToBreakeven),
            ('Quanto vale um novo cliente', o.newClientValue),
            ('Quanto o problema custa hoje', o.problemValue),
            ('Por que o retorno é óbvio', o.whyObvious),
          ].where((r) => r.$2.trim().isNotEmpty).toList();

    return ImobChapter(
      number: 4,
      title: 'O dinheiro',
      subtitle: 'Como a oferta cobra, quanto sobra e por que o retorno compensa',
      color: _kInput,
      collapsible: true,
      onEdit: onEdit,
      child: tiles.isEmpty && roi.isEmpty
          ? const ImobChapterHint('Monetização e ROI ainda não definidos.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (tiles.isNotEmpty) imobGrid(min: 190, [for (final t in tiles) _tile(t.$1, t.$2, t.$3, t.$4)]),
              if (roi.isNotEmpty) ...[
                const SizedBox(height: 26),
                Row(children: [
                  const Icon(Icons.calculate_rounded, size: 16, color: _kInput),
                  const SizedBox(width: 6),
                  imobLabel('A lógica do ROI', _kInput),
                ]),
                const SizedBox(height: 12),
                imobGrid(min: 300, [
                  for (final r in roi)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: imobPanel(_kInput),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        imobLabel(r.$1, _kInput),
                        const SizedBox(height: 6),
                        Text(r.$2, style: alnText(13, color: Colors.white70).copyWith(height: 1.45)),
                      ]),
                    ),
                ]),
              ],
            ]),
    );
  }
}

// ───────────────────────────── 5 · Planos ─────────────────────────────

class _PlansChapter extends StatelessWidget {
  final BizOffer? offer;
  final VoidCallback onEdit;
  const _PlansChapter({required this.offer, required this.onEdit});

  static const _models = {
    'DIY': ('Faz sozinho', Color(0xFF0EA5E9)),
    'DWY': ('Feito junto', Color(0xFFA78BFA)),
    'DFY': ('Feito para você', Color(0xFF34D399)),
  };

  Widget _bullets(String title, List<String> items, Color color, IconData icon) => Container(
        padding: const EdgeInsets.all(16),
        decoration: imobPanel(color),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          imobLabel(title, color),
          const SizedBox(height: 10),
          for (final i in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, size: 15, color: color),
                const SizedBox(width: 8),
                Expanded(child: Text(i, style: alnText(12.5, color: Colors.white70).copyWith(height: 1.4))),
              ]),
            ),
        ]),
      );

  Widget _plan(Map<String, dynamic> p) {
    final model = '${p['model'] ?? 'DIY'}'.toUpperCase();
    final info = _models[model] ?? _models['DIY']!;
    final color = info.$2;
    final setup = num.tryParse('${p['setup_price'] ?? 0}') ?? 0;
    final monthly = num.tryParse('${p['monthly_price'] ?? 0}') ?? 0;
    final items = [for (final b in (p['bullets'] as List? ?? const [])) '$b'];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.16), kAlnSurface],
        ),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(999)),
            child: Text(model, style: alnText(10.5, weight: FontWeight.w900, color: color)),
          ),
          const SizedBox(width: 8),
          Flexible(child: Text(info.$1, style: alnText(11.5, color: kAlnTextSec))),
        ]),
        const SizedBox(height: 10),
        Text('${p['name'] ?? ''}', style: alnText(18, weight: FontWeight.w900)),
        if ('${p['headline'] ?? ''}'.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text('${p['headline']}', style: alnText(12, color: kAlnTextSec)),
        ],
        const SizedBox(height: 14),
        if (monthly > 0)
          ImobGradientText('${_brl(monthly)}/mês', colors: [Colors.white, color], style: alnText(24, weight: FontWeight.w900)),
        if (setup > 0) Text('+ ${_brl(setup)} de setup', style: alnText(12, weight: FontWeight.w700, color: color)),
        if (items.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final b in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.check_rounded, size: 15, color: color),
                const SizedBox(width: 6),
                Expanded(child: Text(b, style: alnText(12.5, color: Colors.white70).copyWith(height: 1.35))),
              ]),
            ),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = offer;
    final plans = o?.plans ?? const <Map<String, dynamic>>[];
    final deliverables = o?.deliverables ?? const <String>[];
    final bonuses = o?.bonuses ?? const <String>[];
    final guarantee = o?.guarantee ?? '';
    final empty = plans.isEmpty && deliverables.isEmpty && bonuses.isEmpty && guarantee.isEmpty;

    return ImobChapter(
      number: 5,
      title: 'Os planos',
      subtitle: 'O que o cliente recebe e em que formato pode contratar',
      color: _kMechColor,
      collapsible: true,
      onEdit: onEdit,
      child: empty
          ? const ImobChapterHint('Planos e entregáveis ainda não definidos.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (plans.isNotEmpty) imobGrid(min: 280, [for (final p in plans) _plan(p)]),
              if (deliverables.isNotEmpty || bonuses.isNotEmpty) ...[
                const SizedBox(height: 20),
                imobGrid(min: 340, [
                  if (deliverables.isNotEmpty)
                    _bullets('O que o cliente recebe', deliverables, _kOfferColor, Icons.check_circle_rounded),
                  if (bonuses.isNotEmpty) _bullets('Bônus', bonuses, _kGold, Icons.card_giftcard_rounded),
                ]),
              ],
              if (guarantee.isNotEmpty) ...[
                const SizedBox(height: 20),
                ImobReveal(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: imobPanel(_kOfferColor, fill: 0.08, border: 0.45),
                    child: Row(children: [
                      const Icon(Icons.verified_user_rounded, color: _kOfferColor, size: 30),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          imobLabel('Garantia', _kOfferColor),
                          const SizedBox(height: 4),
                          Text(guarantee, style: alnText(14, weight: FontWeight.w700).copyWith(height: 1.4)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ],
            ]),
    );
  }
}

