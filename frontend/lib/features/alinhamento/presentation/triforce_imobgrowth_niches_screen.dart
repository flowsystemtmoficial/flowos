import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_market_map.dart';
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_ai_io_dialogs.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _kFocus = Color(0xFFF59E0B);
const _kNichesRoute = '/alinhamento/operacao/infra-ia/imobgrowth/nichos';

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Nichos
///
/// Visão de todos os nichos do mercado do ImobGrowth: o nicho em foco em destaque e o
/// ranking pelo Niche Score. Cada nicho abre numa tela própria (Market Data + Niche Score).
class TriforceImobGrowthNichesScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthNichesScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthNichesScreen> createState() => _NichesState();
}

class _NichesState extends ConsumerState<TriforceImobGrowthNichesScreen> {
  bool _archived = false;
  bool _saving = false;

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  Future<void> _save(CompanyRow market, List<MarketNiche> niches, String ok) async {
    setState(() => _saving = true);
    try {
      await saveImobNiches(ref, market, niches);
      _snack(ok);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<MarketNiche> _all(CompanyRow market) => MarketStructuredData.fromDetails(companyRow(market['details'])).niches;

  Future<void> _setFocus(CompanyRow market, MarketNiche n) =>
      _save(market, setImobFocus(_all(market), n.id), '"${n.name}" agora é o nicho em foco.');

  Future<void> _setStatus(CompanyRow market, MarketNiche n, String status) => _save(
        market,
        [for (final x in _all(market)) x.id == n.id ? x.copyWith(status: status) : x],
        status == 'arquivado' ? '"${n.name}" arquivado.' : '"${n.name}" reativado.',
      );

  Future<void> _create(CompanyRow market) async {
    final result = await showDialog<(String, String)>(context: context, builder: (_) => const _NewNicheDialog());
    if (result == null) return;
    final all = _all(market);
    var created = MarketNiche.createDefault(name: result.$1, description: result.$2);
    // O primeiro nicho já nasce em foco.
    if (!all.any((n) => n.isEmFoco)) created = created.copyWith(status: 'foco');
    await _save(market, [...all, created], 'Nicho "${created.name}" criado.');
    if (mounted) context.push('$_kNichesRoute/${created.id}/editar');
  }

  void _prompt(CompanyRow market, ({String name, String mechanism, String offer, String niche}) ctx) {
    showImobPrompt(
      context,
      title: 'Prompt para mapear nichos',
      prompt: buildImobNichesPrompt(
        infraName: ctx.name,
        mechanism: ctx.mechanism,
        offer: ctx.offer,
        marketSummary: ImobMarketMap.fromDetails(companyRow(market['details'])).resumo,
        existingNiches: [for (final n in _all(market)) if (!n.isArquivado) n.name],
      ),
    );
  }

  Future<void> _import(CompanyRow market) async {
    final all = _all(market);
    final result = await showImobImport<ImobNichesImport>(
      context,
      title: 'Importar nichos da IA',
      parse: ImobNichesImport.parse,
      counts: (v) => v.countsAgainst(all),
    );
    if (result == null) return;
    var next = result.$1.applyTo(all, replace: result.$2);
    if (!next.any((n) => n.isEmFoco) && next.isNotEmpty) {
      final best = [...next.where((n) => !n.isArquivado)]
        ..sort((a, b) => b.score.totalScore.compareTo(a.score.totalScore));
      if (best.isNotEmpty) next = setImobFocus(next, best.first.id);
    }
    await _save(market, next, 'Nichos importados.');
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessMarketsProvider);
    final market = watchImobGrowthMarket(ref);
    final infraCtx = watchImobInfraContext(ref);

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.hub_rounded, color: kImobAccent),
          const SizedBox(width: 10),
          Flexible(child: Text('ImobGrowth · Nichos', style: alnText(18, weight: FontWeight.w800))),
          if (_saving) ...[
            const SizedBox(width: 12),
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () => ref.invalidate(businessMarketsProvider),
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro ao carregar nichos: $e', style: alnText(13, color: Colors.redAccent))),
        data: (_) {
          if (market == null) return const ImobWorkspaceGate();
          final all = _all(market);
          final focus = all.where((n) => n.isEmFoco).firstOrNull;
          final active = all.where((n) => !n.isArquivado).toList()
            ..sort((a, b) => b.score.totalScore.compareTo(a.score.totalScore));
          final archived = all.where((n) => n.isArquivado).toList();
          final visible = _archived ? archived : active;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Text(
                      'Todos os nichos do mercado "${market['name']}". Mapeie quantos quiser, mas só um fica em foco: '
                      'ele guia as Dores, a oferta e o comercial.',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                  ),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton.icon(
                      onPressed: _saving ? null : () => _create(market),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Novo nicho'),
                    ),
                    ImobAiButtons(
                      onPrompt: () => _prompt(market, infraCtx),
                      onImport: _saving ? null : () => _import(market),
                      importLabel: 'Importar nichos',
                    ),
                  ]),
                ],
              ),
              const SizedBox(height: 16),
              if (focus != null)
                _FocusHero(niche: focus, onOpen: () => context.push('$_kNichesRoute/${focus.id}'))
              else
                _NoFocus(hasNiches: active.isNotEmpty),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(
                  child: Text('RANKING DOS NICHOS',
                      style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
                ),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text('Ativos (${active.length})')),
                    ButtonSegment(value: true, label: Text('Arquivados (${archived.length})')),
                  ],
                  selected: {_archived},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _archived = s.first),
                ),
              ]),
              const SizedBox(height: 10),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: ImobEmptyHint(_archived
                      ? 'Nenhum nicho arquivado.'
                      : 'Nenhum nicho ainda. Crie um ou use "Gerar prompt de IA" para mapear vários de uma vez.'),
                )
              else
                for (var i = 0; i < visible.length; i++)
                  _NicheRow(
                    rank: _archived ? null : i + 1,
                    niche: visible[i],
                    busy: _saving,
                    onOpen: () => context.push('$_kNichesRoute/${visible[i].id}'),
                    onFocus: () => _setFocus(market, visible[i]),
                    onArchive: () => _setStatus(market, visible[i], 'arquivado'),
                    onRestore: () => _setStatus(market, visible[i], 'ativo'),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _Metric(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0D13),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kAlnBorder),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: kImobAccent),
          const SizedBox(width: 6),
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: alnText(9.5, color: kAlnTextSec)),
            Text(value, style: alnText(12, weight: FontWeight.w800)),
          ]),
        ]),
      );
}

List<Widget> _metricsOf(MarketNicheMarketData d) {
  final ticket = d.tickets.where((t) => t.min.isNotEmpty || t.max.isNotEmpty).firstOrNull;
  return [
    _Metric(Icons.storefront_rounded, 'Negócios', imobRange(d.numEmpresasMin, d.numEmpresasMax)),
    _Metric(Icons.trending_up_rounded, 'Crescimento', imobRange(d.crescimentoMin, d.crescimentoMax, suffix: '% a.a.')),
    _Metric(Icons.sell_outlined, 'Ticket',
        ticket == null ? '—' : '${imobRange(ticket.min, ticket.max, prefix: 'R\$ ')} ${ticket.type.toLowerCase()}'),
    _Metric(Icons.all_inclusive_rounded, 'LTV', imobRange(d.ltvMin, d.ltvMax, prefix: 'R\$ ')),
  ];
}

class _FocusHero extends StatelessWidget {
  final MarketNiche niche;
  final VoidCallback onOpen;
  const _FocusHero({required this.niche, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final total = niche.score.totalScore;
    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.star_rounded, color: _kFocus, size: 18),
        const SizedBox(width: 6),
        Text('NICHO EM FOCO', style: alnText(11, weight: FontWeight.w900, color: _kFocus, spacing: 1.2)),
      ]),
      const SizedBox(height: 6),
      Text(niche.name, style: alnText(22, weight: FontWeight.w900)),
      if (niche.description.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(niche.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: alnText(12.5, color: kAlnTextSec)),
      ],
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: _metricsOf(niche.marketData)),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: _kFocus, foregroundColor: Colors.black),
          onPressed: onOpen,
          icon: const Icon(Icons.open_in_full_rounded, size: 16),
          label: const Text('Abrir nicho'),
        ),
        OutlinedButton.icon(
          onPressed: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/dores'),
          icon: const Icon(Icons.healing_rounded, size: 16),
          label: const Text('Ver dores'),
        ),
      ]),
    ]);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_kFocus.withValues(alpha: 0.16), kImobAccent.withValues(alpha: 0.06), kAlnSurface],
        ),
        border: Border.all(color: _kFocus.withValues(alpha: 0.45)),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final ring = Column(children: [
          ImobScoreRing(total: total, size: 110),
          const SizedBox(height: 6),
          Text('${niche.score.evaluatedCount}/10 critérios', style: alnText(11, color: kAlnTextSec)),
        ]);
        if (c.maxWidth < 600) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [info, const SizedBox(height: 14), ring]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: info),
          const SizedBox(width: 20),
          ring,
        ]);
      }),
    );
  }
}

class _NoFocus extends StatelessWidget {
  final bool hasNiches;
  const _NoFocus({required this.hasNiches});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _kFocus.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _kFocus.withValues(alpha: 0.4)),
        ),
        child: Row(children: [
          const Icon(Icons.star_outline_rounded, color: _kFocus, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Nenhum nicho em foco', style: alnText(15, weight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(
                hasNiches
                    ? 'Escolha no ranking abaixo (estrela) o nicho que guia o ImobGrowth agora.'
                    : 'Crie o primeiro nicho ou gere vários com a IA. O primeiro já entra em foco.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
            ]),
          ),
        ]),
      );
}

class _NicheRow extends StatelessWidget {
  final int? rank;
  final MarketNiche niche;
  final bool busy;
  final VoidCallback onOpen, onFocus, onArchive, onRestore;
  const _NicheRow({
    required this.rank,
    required this.niche,
    required this.busy,
    required this.onOpen,
    required this.onFocus,
    required this.onArchive,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final total = niche.score.totalScore;
    final color = imobScoreColor(total);
    Widget check(String label, bool ok) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              size: 13, color: ok ? const Color(0xFF34D399) : kAlnTextSec),
          const SizedBox(width: 4),
          Text(label, style: alnText(11, color: kAlnTextSec)),
        ]);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: niche.isEmFoco ? _kFocus.withValues(alpha: 0.6) : kAlnBorder),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              if (rank != null) ...[
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                  child: Text('#$rank', style: alnText(12, weight: FontWeight.w900, color: color)),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(niche.name, style: alnText(15, weight: FontWeight.w800))),
                    if (niche.isEmFoco) ...[
                      const SizedBox(width: 8),
                      const Icon(Icons.star_rounded, size: 16, color: _kFocus),
                    ],
                  ]),
                  if (niche.description.isNotEmpty)
                    Text(niche.description, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: alnText(12, color: kAlnTextSec)),
                ]),
              ),
              if (!niche.isArquivado && !niche.isEmFoco)
                IconButton(
                  tooltip: 'Definir como foco',
                  onPressed: busy ? null : onFocus,
                  icon: const Icon(Icons.star_outline_rounded, color: _kFocus),
                ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, color: kAlnTextSec),
                onSelected: (v) => switch (v) {
                  'open' => onOpen(),
                  'archive' => onArchive(),
                  _ => onRestore(),
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'open', child: Text('Abrir')),
                  if (niche.isArquivado)
                    const PopupMenuItem(value: 'restore', child: Text('Reativar'))
                  else
                    const PopupMenuItem(value: 'archive', child: Text('Arquivar')),
                ],
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: total / 50,
                    minHeight: 8,
                    backgroundColor: kAlnBorder,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('$total/50 · ${imobScoreLabel(total)}', style: alnText(12, weight: FontWeight.w800, color: color)),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              ..._metricsOf(niche.marketData),
              check('Market Data', niche.marketData.hasContent),
              check('Score ${niche.score.evaluatedCount}/10', niche.score.evaluatedCount == 10),
              Text('Mapeado: ${niche.lastMappedLabel}', style: alnText(11, color: kAlnTextSec)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _NewNicheDialog extends StatefulWidget {
  const _NewNicheDialog();

  @override
  State<_NewNicheDialog> createState() => _NewNicheDialogState();
}

class _NewNicheDialogState extends State<_NewNicheDialog> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Novo nicho', style: alnText(16, weight: FontWeight.w800)),
        content: SizedBox(
          width: 520,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: 'Nome do nicho', errorText: _error, hintText: 'Ex.: Corretor de lançamentos'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _description,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Problema central (opcional)', alignLabelWithHint: true),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kImobAccent),
            onPressed: () {
              if (_name.text.trim().isEmpty) return setState(() => _error = 'Informe o nome.');
              Navigator.pop(context, (_name.text.trim(), _description.text.trim()));
            },
            child: const Text('Criar'),
          ),
        ],
      );
}
