import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'business_cards.dart' show BizOfferCard;
import 'business_forms.dart' show BizInfraDialog;
import 'business_infra_blueprint.dart' show BizUniqueMechanism;
import 'imob_ai_io_dialogs.dart';
import '../data/imob_screen_export.dart';
import 'imob_export_button.dart';
import 'imob_niche_solution_section.dart';
import 'imob_epic_widgets.dart';
import 'imob_narrative_widgets.dart' show kImobAutoRefresh;
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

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
  /// Importação com os dados do último build: a janela do prompt pode ficar aberta enquanto a tela atualiza.
  VoidCallback _importNow = () {};

  Timer? _timer;
  /// Aba atual: a folha do corretor ou a economia (interna).
  bool _economy = false;
  // Enquanto há diálogo, editor ou importação abertos, a tela não recarrega.
  int _busy = 0;

  @override
  void initState() {
    super.initState();
    // A tela se atualiza sozinha, sem botão.
    _timer = Timer.periodic(kImobAutoRefresh, (_) {
      if (!mounted || _busy > 0) return;
      ref.invalidate(businessProvider);
      ref.invalidate(businessMarketsProvider);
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

  Future<void> _saveNiche(BuildContext context, CompanyRow market, MarketNiche niche) async {
    _busy++;
    try {
      await saveImobNiches(ref, market, [
        for (final n in MarketStructuredData.fromDetails(companyRow(market['details'])).niches)
          n.id == niche.id ? niche : n,
      ]);
      if (context.mounted) _snack(context, 'Nicho salvo.');
    } catch (e) {
      if (context.mounted) _snack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      _busy--;
    }
  }

  void _prompt(BuildContext context, WidgetRef ref, BizInfra infra, CompanyRow? market) {
    final focus = market == null ? null : imobFocusNiche(market);
    final data = ref.read(businessProvider).valueOrNull;
    final persona = data?.personas.where((p) => p.infrastructureId == infra.id && p.status != 'arquivada').firstOrNull;
    final m = BizUniqueMechanism.fromJson(infra.uniqueMechanismData);
    final mechName = [m.chosenName, m.chosenSuffix].where((s) => s.trim().isNotEmpty).join(' ').trim();
    final pain = focus?.painMap.pains.map((p) => p.title).where((t) => t.isNotEmpty).join('; ') ?? '';
    final oldPain = focus?.moneyGap.problemaMaisCaro ?? '';
    showImobPrompt(
      context,
      title: 'Prompt · Mecanismo Único e Oferta',
      onImport: () => _importNow(),
      prompt: buildImobMechanismOfferPrompt(
        sector: InfraWorkspaceScope.of(context).sector,
        infraName: infra.name,
        focusNiche: focus == null ? '' : '${focus.name}${focus.description.isEmpty ? '' : ' (${focus.description})'}',
        personaSummary: persona == null ? '' : '${persona.name}${persona.profile.isEmpty ? '' : ': ${persona.profile}'}',
        painSummary: pain.isNotEmpty
            ? pain
            : (oldPain.isNotEmpty ? oldPain : (focus?.gapAnalysis['problem_attack'] ?? '')),
        currentMechanism: m.chosenName.trim().isEmpty ? '' : mechName,
      ),
    );
  }

  Future<void> _import(
      BuildContext context, WidgetRef ref, BizInfra infra, List<BizOffer> offers, CompanyRow? market) async {
    _busy++;
    try {
      await _importGuarded(context, ref, infra, offers, market);
    } finally {
      _busy--;
    }
  }

  Future<void> _importGuarded(
      BuildContext context, WidgetRef ref, BizInfra infra, List<BizOffer> offers, CompanyRow? market) async {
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
        final current = _offerFields(offer);
        final merged = import.mergeOffer(current, replace: replace);
        if ('${merged['name']}'.trim().isEmpty) merged['name'] = '${infra.name} · Oferta';
        await repo.salvar('offer', {...merged, ..._offerLinks(offer, infra)});
      }
      ref.invalidate(businessProvider);
      var message = 'Mecanismo e oferta importados.';
      if (import.solution.isNotEmpty) {
        final focus = market == null ? null : imobFocusNiche(market);
        if (focus == null) {
          message = '$message Sem nicho em foco: solução e piloto não foram salvos.';
        } else {
          final next = applyNicheJson(focus, {'solution': import.solution}, const ['solution'], replace: replace);
          await saveImobNiches(ref, market!, [
            for (final n in MarketStructuredData.fromDetails(companyRow(market['details'])).niches)
              n.id == focus.id ? next : n,
          ]);
        }
      }
      if (context.mounted) _snack(context, message);
    } catch (e) {
      if (context.mounted) _snack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  /// O servidor regrava a oferta inteira: todo salvamento parcial precisa levar todos os campos.
  Map<String, dynamic> _offerFields(BizOffer? offer) => {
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

  Map<String, dynamic> _offerLinks(BizOffer? offer, BizInfra infra) => {
        'id': offer?.id,
        'category': (offer?.category.isNotEmpty ?? false) ? offer!.category : 'Oferta',
        'status': offer?.status ?? 'ativa',
        'notes': offer?.notes ?? '',
        'strategy_id': offer?.strategyId,
        'market_id': offer?.marketId,
        'infrastructure_id': infra.id,
      };

  Future<void> _editSheet(BuildContext context, WidgetRef ref, BizInfra infra, BizOffer offer) async {
    await _guard(() async {
      final page = await showDialog<Map<String, String>>(context: context, builder: (_) => _SheetDialog(offer: offer));
      if (page == null) return;
      try {
        await ref.read(businessRepositoryProvider).salvar('offer', {
          ..._offerFields(offer),
          ..._offerLinks(offer, infra),
          'one_sentence_offer': {...offer.oneSentenceOffer, 'client_page': page},
        });
        if (context.mounted) _snack(context, 'Folha salva.');
      } catch (e) {
        if (context.mounted) _snack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
      }
    });
    ref.invalidate(businessProvider);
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
    final market = watchImobGrowthMarket(ref);
    final focus = market == null ? null : imobFocusNiche(market);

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
          Flexible(child: Text('${InfraWorkspaceScope.of(context).label} · Oferta', style: alnText(18, weight: FontWeight.w800))),
        ]),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessProvider)),
        data: (data) {
          if (infra == null) return const ImobWorkspaceGate();

          final offers = data.offers.where((o) => o.infrastructureId == infra.id).toList()
            ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
          final offer = offers.firstOrNull;
          final m = BizUniqueMechanism.fromJson(infra.uniqueMechanismData);
          _importNow = () => _import(context, ref, infra, offers, market);

          void editMech() => _editMechanism(context, ref, infra, data);
          void editOffer() => offer == null ? _newOffer(context, ref, infra) : _editOffer(context, ref, offer);

          void editSheet() => offer == null ? _newOffer(context, ref, infra) : _editSheet(context, ref, infra, offer);

          final label = InfraWorkspaceScope.of(context).label;
          final blocks = [
            offer != null && (offer.offerTarget.isNotEmpty || offer.offerProblem.isNotEmpty),
            offer != null && offer.headline.isNotEmpty,
            offer != null && offer.deliverables.isNotEmpty,
            offer != null && imobSheetPrice(offer).isNotEmpty && offer.guarantee.isNotEmpty && offer.usageLimit.isNotEmpty,
            offer != null && offer.oneSaleMath.isNotEmpty,
            offer != null && offer.howToStart.isNotEmpty,
          ];

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Hero(
                    infra: infra,
                    filled: blocks.where((b) => b).length,
                    total: blocks.length,
                    exportButton: _economy
                        ? ImobDocExportButton(
                            key: const ValueKey('economia'),
                            label: 'Exportar economia',
                            doc: imobOfferEconomicsExport(infra, offers, niche: focus, label: label))
                        : ImobDocExportButton(
                            key: const ValueKey('oferta'),
                            label: 'Exportar oferta',
                            doc: imobOfferExport(infra, offers, label: label)),
                    onPrompt: () => _prompt(context, ref, infra, market),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Oferta'), icon: Icon(Icons.description_rounded)),
                        ButtonSegment(value: true, label: Text('Economia'), icon: Icon(Icons.lock_rounded)),
                      ],
                      selected: {_economy},
                      onSelectionChanged: (v) => setState(() => _economy = v.first),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(_economy ? 'Só para você: não vai para o corretor.' : 'O que o corretor vê, em uma página.',
                      style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 16),
                  if (!_economy)
                    ..._sheetChapters(offer: offer, onEditOffer: editOffer, onEditSheet: editSheet)
                  else ...[
                    _CostsChapter(offer: offer, onEdit: editOffer),
                    _PlansChapter(offer: offer, onEdit: editOffer),
                    _AssumptionsChapter(offer: offer, onEdit: editSheet),
                    _MechanismChapter(infra: infra, m: m, onEdit: editMech),
                    if (focus != null)
                      ImobNicheSolutionSection(
                        niche: focus,
                        firstNumber: 5,
                        onSave: (n) => _saveNiche(context, market!, n),
                      ),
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

/// O mecanismo é o próprio ImobGrowth: o nome exibido é sempre o da infraestrutura.
String _mechName(BizInfra infra, BizUniqueMechanism m) => infra.name;

// ───────────────────────────── Hero ─────────────────────────────

class _Hero extends StatelessWidget {
  final BizInfra infra;
  final int filled, total;
  final VoidCallback onPrompt;
  final Widget exportButton;
  const _Hero({
    required this.infra,
    required this.filled,
    required this.total,
    required this.onPrompt,
    required this.exportButton,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 860;

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Icon(Icons.diamond_rounded, size: 14, color: kImobAccent),
        Text('MECANISMO + OFERTA · ${infra.name.toUpperCase()}',
            style: alnText(11, weight: FontWeight.w800, color: kImobAccent, spacing: 1.6)),
      ]),
      const SizedBox(height: 18),
      ImobGradientText(
        infra.name,
        colors: const [Colors.white, Color(0xFFDDD6FE), _kMechColor],
        style: alnText(wide ? 48 : 34, weight: FontWeight.w900, spacing: -0.8).copyWith(height: 1.1),
      ),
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
        exportButton,
      ]),
    ]);

    final ring = ImobProgressRing(
      filled: filled,
      total: total,
      caption: 'blocos da oferta',
      colors: const [_kMechColor, kImobAccent, _kOfferColor],
    );

    return ImobReveal(
      child: Stack(children: [
        const Positioned.fill(
          child: IgnorePointer(child: CustomPaint(painter: ImobGlowPainter(_kMechColor, _kOfferColor))),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(0, wide ? 40 : 30, 0, wide ? 32 : 28),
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

// ───────────────────────────── Oferta (folha do corretor) ─────────────────────────────

Widget _sheetText(String text, {double size = 14, Color color = Colors.white70, FontWeight weight = FontWeight.w500}) =>
    Text(text, style: alnText(size, color: color, weight: weight).copyWith(height: 1.5));

Widget _checks(List<String> items, Color color, IconData icon) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 8),
              Expanded(child: _sheetText(i, size: 13.5)),
            ]),
          ),
      ],
    );

/// Os seis blocos da folha, na ordem em que o corretor lê.
List<Widget> _sheetChapters({
  required BizOffer? offer,
  required VoidCallback onEditOffer,
  required VoidCallback onEditSheet,
}) {
  final o = offer;
  Widget chapter(int n, String title, String subtitle, Color color, VoidCallback onEdit, Widget? content) => ImobChapter(
        number: n,
        title: title,
        subtitle: subtitle,
        color: color,
        editLabel: o == null ? 'Criar oferta' : 'Editar',
        onEdit: onEdit,
        child: content ?? const ImobChapterHint('Ainda não definido.'),
      );
  Widget column(List<Widget> children) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);

  final price = o == null ? '' : imobSheetPrice(o);
  return [
    chapter(
      1,
      'Para quem é',
      'E qual problema resolve',
      _kInput,
      onEditOffer,
      o == null || (o.offerTarget.isEmpty && o.offerProblem.isEmpty)
          ? null
          : column([
              if (o.offerTarget.isNotEmpty) _sheetText(o.offerTarget, size: 16, color: Colors.white),
              if (o.offerProblem.isNotEmpty) ...[const SizedBox(height: 10), _sheetText(o.offerProblem)],
            ]),
    ),
    chapter(
      2,
      'A promessa',
      'Uma frase só',
      _kOfferColor,
      onEditSheet,
      o == null || o.headline.isEmpty
          ? null
          : column([
              _sheetText(o.headline, size: 22, color: Colors.white, weight: FontWeight.w900),
              if (o.differentiator.isNotEmpty) ...[
                const SizedBox(height: 12),
                _sheetText(o.differentiator, size: 15, color: _kOfferColor, weight: FontWeight.w700),
              ],
            ]),
    ),
    chapter(
      3,
      'O que está incluído',
      'Até 5 itens',
      _kMechColor,
      onEditOffer,
      o == null || o.deliverables.isEmpty
          ? null
          : column([
              _checks(o.sheetItems, _kOfferColor, Icons.check_circle_rounded),
              if (o.sheetBonus.isNotEmpty) _checks(['Bônus: ${o.sheetBonus}'], _kGold, Icons.card_giftcard_rounded),
              if (o.deliverables.length > 5)
                _sheetText('A oferta tem ${o.deliverables.length} itens; só os 5 primeiros vão para a folha.',
                    size: 12, color: _kOld),
            ]),
    ),
    chapter(
      4,
      'Preço e garantia',
      'Um plano, a garantia e o limite de uso',
      _kGold,
      onEditSheet,
      o == null || price.isEmpty
          ? null
          : column([
              _sheetText(price, size: 24, color: Colors.white, weight: FontWeight.w900),
              if (o.guarantee.isNotEmpty) ...[const SizedBox(height: 10), _sheetText(o.guarantee)],
              if (o.usageLimit.isNotEmpty) ...[
                const SizedBox(height: 10),
                _sheetText('Limite de uso: ${o.usageLimit}'),
              ],
            ]),
    ),
    chapter(5, 'A conta de uma venda por ano', 'Por que vale a pena', _kOfferColor, onEditSheet,
        o == null || o.oneSaleMath.isEmpty ? null : _sheetText(o.oneSaleMath, size: 15)),
    chapter(6, 'Como começar', 'Os próximos passos', _kInput, onEditSheet,
        o == null || o.howToStart.isEmpty ? null : _checks(o.howToStart, _kInput, Icons.arrow_forward_rounded)),
  ];
}

/// Campos que só a folha do corretor usa (mais as premissas internas).
class _SheetDialog extends StatefulWidget {
  final BizOffer offer;
  const _SheetDialog({required this.offer});

  @override
  State<_SheetDialog> createState() => _SheetDialogState();
}

class _SheetDialogState extends State<_SheetDialog> {
  static const _fields = [
    ('plan_name', 'Plano oferecido', 1),
    ('differentiator', 'Diferencial em uma frase', 2),
    ('usage_limit', 'Limite de uso', 2),
    ('one_sale_math', 'A conta de uma venda por ano', 4),
    ('how_to_start', 'Como começar (um passo por linha)', 4),
    ('assumptions', 'Premissas a validar (uma por linha, só para você)', 5),
  ];
  late final Map<String, TextEditingController> _c = {
    for (final (key, _, _) in _fields)
      key: TextEditingController(
          text: key == 'plan_name' ? widget.offer.sheetPlanName : '${widget.offer.clientPage[key] ?? ''}'),
  };

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plans = [for (final p in widget.offer.plans) '${p['name']}'];
    return AlertDialog(
      title: const Text('Folha do corretor'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final (key, label, lines) in _fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: _c[key],
                  minLines: lines,
                  maxLines: lines + 3,
                  decoration: InputDecoration(
                    labelText: label,
                    helperText: key == 'plan_name' && plans.isNotEmpty ? 'Planos: ${plans.join(', ')}' : null,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(context, {for (final e in _c.entries) e.key: e.value.text.trim()}),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

// ───────────────────────────── Economia (interna) ─────────────────────────────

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
      number: 4,
      title: 'O mecanismo',
      subtitle: 'O "como" proprietário: o que entra, o que ele faz e o que sai',
      color: _kMechColor,
      collapsible: true,
      onEdit: onEdit,
      child: !hasLine && m.chosenName.trim().isEmpty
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
            ]),
    );
  }
}

// ───────────────────────────── Custos ─────────────────────────────

class _CostsChapter extends StatelessWidget {
  final BizOffer? offer;
  final VoidCallback onEdit;
  const _CostsChapter({required this.offer, required this.onEdit});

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
            ('Por que o retorno é óbvio', o.whyObvious),
          ].where((r) => r.$2.trim().isNotEmpty).toList();

    return ImobChapter(
      number: 1,
      title: 'Custo, margem e aquisição',
      subtitle: 'Quanto custa atender, quanto sobra e quanto pagar por um cliente',
      color: _kInput,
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

// ───────────────────────────── Planos ─────────────────────────────

class _PlansChapter extends StatelessWidget {
  final BizOffer? offer;
  final VoidCallback onEdit;
  const _PlansChapter({required this.offer, required this.onEdit});

  static const _models = {
    'DIY': ('Faz sozinho', Color(0xFF0EA5E9)),
    'DWY': ('Feito junto', Color(0xFFA78BFA)),
    'DFY': ('Feito para você', Color(0xFF34D399)),
  };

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
          if (identical(p, offer?.sheetPlan)) ...[
            const SizedBox(width: 8),
            Text('NA OFERTA', style: alnText(10.5, weight: FontWeight.w900, color: _kOfferColor)),
          ],
        ]),
        const SizedBox(height: 10),
        Text('${p['name'] ?? ''}', style: alnText(18, weight: FontWeight.w900)),
        if ('${p['headline'] ?? ''}'.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text('${p['headline']}', style: alnText(12, color: kAlnTextSec)),
        ],
        const SizedBox(height: 14),
        if (monthly > 0)
          ImobGradientText('${imobSheetBrl(monthly)}/mês', colors: [Colors.white, color], style: alnText(24, weight: FontWeight.w900)),
        if (setup > 0) Text('+ ${imobSheetBrl(setup)} de setup', style: alnText(12, weight: FontWeight.w700, color: color)),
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
    final plans = offer?.plans ?? const <Map<String, dynamic>>[];
    return ImobChapter(
      number: 2,
      title: 'Lógica dos planos',
      subtitle: 'Os planos ficam guardados aqui; a oferta mostra um só',
      color: _kMechColor,
      onEdit: onEdit,
      child: plans.isEmpty
          ? const ImobChapterHint('Planos ainda não definidos.')
          : imobGrid(min: 280, [for (final p in plans) _plan(p)]),
    );
  }
}

// ───────────────────────────── Premissas ─────────────────────────────

class _AssumptionsChapter extends StatelessWidget {
  final BizOffer? offer;
  final VoidCallback onEdit;
  const _AssumptionsChapter({required this.offer, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final items = offer?.assumptions ?? const <String>[];
    return ImobChapter(
      number: 3,
      title: 'Premissas a validar',
      subtitle: 'O que ainda é estimativa',
      color: _kGold,
      onEdit: onEdit,
      child: items.isEmpty
          ? const ImobChapterHint('Nenhuma premissa registrada.')
          : _checks(items, _kGold, Icons.help_outline_rounded),
    );
  }
}
