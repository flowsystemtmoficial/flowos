import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_ai_io_dialogs.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _kFocus = Color(0xFFF59E0B);
const _kLeak = Color(0xFFF87171);
const _kOpp = Color(0xFFFBBF24);
const _kGap = Color(0xFFA78BFA);
const _kSol = Color(0xFF34D399);

const _kMoneyGapQuestions = <(String, String)>[
  ('onde_dinheiro_perdido', 'Onde o dinheiro está sendo perdido?'),
  ('como_geram_clientes_hoje', 'Como geram clientes hoje?'),
  ('onde_perda_oportunidade', 'Onde perdem oportunidade?'),
  ('o_que_depende_manual', 'O que ainda depende de trabalho manual?'),
  ('onde_leads_receita_escapam', 'Onde leads e receita escapam?'),
  ('problema_aparece_repetidamente', 'Que problema aparece toda hora?'),
  ('problema_mais_caro', 'Qual é o problema mais caro?'),
];

const _kGapLabels = <String, String>{
  'problem_attack': 'Qual problema atacar',
  'problem_moment': 'Quando ele aparece',
  'problem_loss': 'O que se perde',
  'problem_market_today': 'Como o mercado resolve hoje',
  'problem_insufficient': 'Por que isso não basta',
  'old_method': 'O jeito antigo',
  'old_inefficiency': 'A ineficiência',
  'old_financial_impact': 'Impacto financeiro',
  'chain_first': 'Efeito 1',
  'chain_second': 'Efeito 2',
  'chain_third': 'Efeito 3',
  'proof_data': 'Dado',
  'proof_case': 'Caso',
  'proof_evidence': 'Evidência',
};

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Dores
///
/// As dores do nicho em foco: Money Gap, Oportunidade, Gap Analysis e Solução.
class TriforceImobGrowthPainsScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthPainsScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthPainsScreen> createState() => _PainsState();
}

class _PainsState extends ConsumerState<TriforceImobGrowthPainsScreen> {
  bool _saving = false;

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  List<MarketNiche> _all(CompanyRow market) => MarketStructuredData.fromDetails(companyRow(market['details'])).niches;

  Future<void> _saveList(CompanyRow market, List<MarketNiche> list, String ok) async {
    setState(() => _saving = true);
    try {
      await saveImobNiches(ref, market, list);
      _snack(ok);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save(CompanyRow market, MarketNiche niche, {String ok = 'Dores salvas.'}) => _saveList(
        market,
        [for (final n in _all(market)) n.id == niche.id ? niche.copyWith(lastMappedAt: DateTime.now().toIso8601String()) : n],
        ok,
      );

  Future<void> _import(CompanyRow market, MarketNiche niche) async {
    final result = await showImobImport<ImobNicheImport>(
      context,
      title: 'Importar dores do nicho "${niche.name}"',
      parse: (t) => ImobNicheImport.parse(t, kImobPainSections),
      counts: (v) => v.counts,
    );
    if (result == null) return;
    await _save(market, result.$1.applyTo(niche, replace: result.$2), ok: 'Dores importadas.');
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
          const Icon(Icons.healing_rounded, color: kImobAccent),
          const SizedBox(width: 10),
          Flexible(child: Text('ImobGrowth · Dores', style: alnText(18, weight: FontWeight.w800))),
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
        error: (e, _) => Center(child: Text('Erro ao carregar: $e', style: alnText(13, color: Colors.redAccent))),
        data: (_) {
          if (market == null) return const ImobWorkspaceGate();
          final all = _all(market);
          final focus = all.where((n) => n.isEmFoco).firstOrNull;
          if (focus == null) {
            return _ChooseFocus(
              niches: all.where((n) => !n.isArquivado).toList(),
              busy: _saving,
              onPick: (n) => _saveList(market, setImobFocus(all, n.id), '"${n.name}" agora é o nicho em foco.'),
            );
          }
          void save(MarketNiche next) => _save(market, next);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              _FocusStrip(
                niche: focus,
                onPrompt: () => showImobPrompt(
                  context,
                  title: 'Prompt · Dores do nicho em foco',
                  prompt: buildImobPainsPrompt(focus,
                      infraName: infraCtx.name, mechanism: infraCtx.mechanism, offer: infraCtx.offer),
                ),
                onImport: _saving ? null : () => _import(market, focus),
              ),
              const SizedBox(height: 16),
              _MoneyGap(niche: focus, onSave: save),
              const SizedBox(height: 14),
              _Opportunity(niche: focus, onSave: save),
              const SizedBox(height: 14),
              _GapAnalysis(niche: focus, onSave: save),
              const SizedBox(height: 14),
              _Solution(niche: focus, onSave: save),
            ],
          );
        },
      ),
    );
  }
}

// ───────────────────────────── Foco ─────────────────────────────

class _ChooseFocus extends StatelessWidget {
  final List<MarketNiche> niches;
  final bool busy;
  final ValueChanged<MarketNiche> onPick;
  const _ChooseFocus({required this.niches, required this.busy, required this.onPick});

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
            const Icon(Icons.star_outline_rounded, color: _kFocus, size: 44),
            const SizedBox(height: 10),
            Text('Escolha o nicho em foco', textAlign: TextAlign.center, style: alnText(16, weight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('As dores são mapeadas para o nicho em foco do ImobGrowth.',
                textAlign: TextAlign.center, style: alnText(12.5, color: kAlnTextSec)),
            const SizedBox(height: 16),
            if (niches.isEmpty)
              Center(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: kImobAccent),
                  onPressed: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/nichos'),
                  icon: const Icon(Icons.hub_rounded, size: 18),
                  label: const Text('Mapear nichos'),
                ),
              )
            else
              for (final n in niches)
                Card(
                  color: kAlnSurface,
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: kAlnBorder),
                  ),
                  child: ListTile(
                    leading: ImobScoreRing(total: n.score.totalScore, size: 40, showLabel: false),
                    title: Text(n.name, style: alnText(13.5, weight: FontWeight.w700)),
                    subtitle: n.description.isEmpty
                        ? null
                        : Text(n.description, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: alnText(11.5, color: kAlnTextSec)),
                    trailing: TextButton.icon(
                      onPressed: busy ? null : () => onPick(n),
                      icon: const Icon(Icons.star_rounded, size: 16, color: _kFocus),
                      label: const Text('Definir foco'),
                    ),
                  ),
                ),
          ]),
        ),
      );
}

class _FocusStrip extends StatelessWidget {
  final MarketNiche niche;
  final VoidCallback onPrompt;
  final VoidCallback? onImport;
  const _FocusStrip({required this.niche, required this.onPrompt, required this.onImport});

  @override
  Widget build(BuildContext context) {
    final filled = [
      niche.moneyGap.hasContent,
      niche.opportunity.thesis.isNotEmpty || niche.opportunity.valueLosses.isNotEmpty,
      niche.gapAnalysis.hasContent,
      niche.solution.whatToSell.isNotEmpty || niche.solution.operationSteps.any((s) => s.description.isNotEmpty),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(colors: [_kFocus.withValues(alpha: 0.14), kAlnSurface]),
        border: Border.all(color: _kFocus.withValues(alpha: 0.45)),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            ImobScoreRing(total: niche.score.totalScore, size: 58, showLabel: false),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.star_rounded, size: 14, color: _kFocus),
                  const SizedBox(width: 4),
                  Text('NICHO EM FOCO', style: alnText(10.5, weight: FontWeight.w900, color: _kFocus, spacing: 1)),
                  const SizedBox(width: 10),
                  Text('${filled.where((v) => v).length}/4 seções mapeadas', style: alnText(11, color: kAlnTextSec)),
                ]),
                Text(niche.name, style: alnText(19, weight: FontWeight.w900)),
                if (niche.description.isNotEmpty)
                  Text(niche.description, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: alnText(12, color: kAlnTextSec)),
              ]),
            ),
          ]),
          Wrap(spacing: 8, runSpacing: 8, children: [
            TextButton.icon(
              onPressed: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/nichos'),
              icon: const Icon(Icons.swap_horiz_rounded, size: 16),
              label: const Text('Trocar foco'),
            ),
            ImobAiButtons(onPrompt: onPrompt, onImport: onImport),
          ]),
        ],
      ),
    );
  }
}

// ───────────────────────────── Peças ─────────────────────────────

class _Hint extends StatelessWidget {
  final String text;
  const _Hint(this.text);

  @override
  Widget build(BuildContext context) => Row(children: [
        const Icon(Icons.auto_awesome_rounded, size: 15, color: kImobAiColor),
        const SizedBox(width: 8),
        Expanded(child: ImobEmptyHint('$text Gere com a IA ou use "Editar".')),
      ]);
}

class _Block extends StatelessWidget {
  final String tag;
  final String title;
  final Color color;
  final List<Widget> children;
  const _Block({required this.tag, required this.title, required this.color, required this.children});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
              child: Text(tag, style: alnText(11, weight: FontWeight.w900, color: color)),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: alnText(13.5, weight: FontWeight.w800))),
          ]),
          const SizedBox(height: 8),
          ...children,
        ]),
      );
}

class _Kv extends StatelessWidget {
  final String label;
  final String value;
  const _Kv(this.label, this.value);

  @override
  Widget build(BuildContext context) => value.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label.toUpperCase(), style: alnText(9.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 0.8)),
            Text(value, style: alnText(12.5, color: Colors.white70)),
          ]),
        );
}

Widget _grid(List<Widget> items, {double min = 300}) => LayoutBuilder(builder: (context, c) {
      final cols = (c.maxWidth / min).floor().clamp(1, 4);
      final w = (c.maxWidth - (cols - 1) * 10) / cols;
      return Wrap(spacing: 10, runSpacing: 10, children: [for (final i in items) SizedBox(width: w, child: i)]);
    });

// ───────────────────────────── Money Gap ─────────────────────────────

class _MoneyGap extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onSave;
  const _MoneyGap({required this.niche, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final json = niche.moneyGap.toJson();
    final costly = '${json['problema_mais_caro'] ?? ''}';
    final leaks = _kMoneyGapQuestions.where((q) => q.$1 != 'problema_mais_caro').toList();
    return ImobSection(
      title: 'Money Gap',
      subtitle: 'Onde o dinheiro escapa hoje',
      icon: Icons.trending_down_rounded,
      color: _kLeak,
      onEdit: () async {
        final v = await showImobFieldsDialog(context, title: 'Money Gap', fields: [
          for (final (k, label) in _kMoneyGapQuestions) (label, '${json[k] ?? ''}', true),
        ]);
        if (v == null) return;
        onSave(niche.copyWith(
          moneyGap: MarketNicheMoneyGap.fromJson({for (var i = 0; i < v.length; i++) _kMoneyGapQuestions[i].$1: v[i]}),
        ));
      },
      child: !niche.moneyGap.hasContent
          ? const _Hint('Money Gap ainda não mapeado.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (costly.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _kLeak.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _kLeak.withValues(alpha: 0.6)),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.local_fire_department_rounded, color: _kLeak),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('O PROBLEMA MAIS CARO',
                            style: alnText(10.5, weight: FontWeight.w900, color: _kLeak, spacing: 1)),
                        const SizedBox(height: 4),
                        Text(costly, style: alnText(14, weight: FontWeight.w700)),
                      ]),
                    ),
                  ]),
                ),
              _grid([
                for (var i = 0; i < leaks.length; i++)
                  if ('${json[leaks[i].$1] ?? ''}'.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0D13),
                        borderRadius: BorderRadius.circular(12),
                        border: Border(left: BorderSide(color: _kLeak.withValues(alpha: 0.4 + i * 0.08), width: 3)),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${i + 1}. ${leaks[i].$2}', style: alnText(11.5, weight: FontWeight.w800, color: _kLeak)),
                        const SizedBox(height: 4),
                        Text('${json[leaks[i].$1]}', style: alnText(12.5, color: Colors.white70)),
                      ]),
                    ),
              ]),
            ]),
    );
  }
}

// ───────────────────────────── Oportunidade ─────────────────────────────

class _Opportunity extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onSave;
  const _Opportunity({required this.niche, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final o = niche.opportunity;
    final empty = o.thesis.isEmpty && o.valueLosses.isEmpty && o.stakeholders.isEmpty;
    return ImobSection(
      title: 'Oportunidade',
      subtitle: 'Onde o negócio perde valor e quem precisa enxergar',
      icon: Icons.lightbulb_outline_rounded,
      color: _kOpp,
      onEdit: () async {
        final v = await showImobFieldsDialog(context, title: 'Oportunidade', fields: [
          ('Tese da oportunidade', o.thesis, true),
          (
            'Onde perde valor · uma por linha: título | efeito no negócio | onde a IA investiga',
            o.valueLosses.map((e) => [e.title, e.businessEffect, e.aiInvestigation].join(' | ')).join('\n'),
            true,
          ),
          (
            'Quem precisa enxergar · um por linha: papel | o que percebe',
            o.stakeholders.map((e) => [e.role, e.perception].join(' | ')).join('\n'),
            true,
          ),
        ]);
        if (v == null) return;
        onSave(niche.copyWith(
          opportunity: o.copyWith(
            thesis: v[0],
            valueLosses: [
              for (final r in imobRows(v[1]))
                MarketValueLossItem(title: imobCell(r, 0), businessEffect: imobCell(r, 1), aiInvestigation: imobCell(r, 2)),
            ],
            stakeholders: [
              for (final r in imobRows(v[2])) MarketStakeholderItem(role: imobCell(r, 0), perception: imobCell(r, 1)),
            ],
          ),
        ));
      },
      child: empty
          ? const _Hint('Oportunidade ainda não mapeada.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (o.thesis.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _kOpp.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.format_quote_rounded, color: _kOpp),
                    const SizedBox(width: 8),
                    Expanded(child: Text(o.thesis, style: alnText(14.5, weight: FontWeight.w700))),
                  ]),
                ),
              if (o.valueLosses.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final l in o.valueLosses)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0D13),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.title, style: alnText(13.5, weight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 6, children: [
                        if (l.businessEffect.isNotEmpty)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Text(l.businessEffect, style: alnText(12, color: _kLeak)),
                          ),
                        if (l.businessEffect.isNotEmpty && l.aiInvestigation.isNotEmpty)
                          const Icon(Icons.arrow_forward_rounded, size: 16, color: kAlnTextSec),
                        if (l.aiInvestigation.isNotEmpty)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.auto_awesome_rounded, size: 13, color: kImobAiColor),
                              const SizedBox(width: 4),
                              Flexible(child: Text(l.aiInvestigation, style: alnText(12, color: kImobAiColor))),
                            ]),
                          ),
                      ]),
                    ]),
                  ),
              ],
              if (o.stakeholders.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('QUEM PRECISA ENXERGAR', style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final s in o.stakeholders)
                    Tooltip(
                      message: s.perception,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: _kOpp.withValues(alpha: 0.5)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.person_outline_rounded, size: 14, color: _kOpp),
                          const SizedBox(width: 6),
                          Text(s.role, style: alnText(12, weight: FontWeight.w700)),
                        ]),
                      ),
                    ),
                ]),
              ],
            ]),
    );
  }
}

// ───────────────────────────── Gap Analysis ─────────────────────────────

class _GapAnalysis extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onSave;
  const _GapAnalysis({required this.niche, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final g = niche.gapAnalysis;
    final keys = [...kGapProblemKeys, ...kGapOldWayKeys, ...kGapChainKeys, ...kGapProofKeys];
    final chain = [for (final k in kGapChainKeys) g[k]].where((e) => e.isNotEmpty).toList();
    return ImobSection(
      title: 'Gap Analysis',
      subtitle: 'Problema, jeito antigo, efeito em cadeia e prova',
      icon: Icons.compare_arrows_rounded,
      color: _kGap,
      onEdit: () async {
        final v = await showImobFieldsDialog(context, title: 'Gap Analysis', fields: [
          for (final k in keys) (_kGapLabels[k] ?? k, g[k], true),
        ]);
        if (v == null) return;
        onSave(niche.copyWith(gapAnalysis: MarketNicheGapAnalysis({for (var i = 0; i < keys.length; i++) keys[i]: v[i]})));
      },
      child: !g.hasContent
          ? const _Hint('Gap Analysis ainda não preenchido.')
          : _grid(min: 260, [
              _Block(tag: 'A', title: 'Problema nº 1', color: _kLeak, children: [
                for (final k in kGapProblemKeys) _Kv(_kGapLabels[k]!, g[k]),
              ]),
              _Block(tag: 'B', title: 'Jeito antigo', color: _kOpp, children: [
                for (final k in kGapOldWayKeys) _Kv(_kGapLabels[k]!, g[k]),
              ]),
              _Block(tag: 'C', title: 'Efeito em cadeia', color: _kGap, children: [
                if (chain.isEmpty) Text('—', style: alnText(12, color: kAlnTextSec)),
                for (var i = 0; i < chain.length; i++) ...[
                  if (i > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 2),
                      child: Icon(Icons.arrow_downward_rounded, size: 16, color: _kGap),
                    ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _kGap.withValues(alpha: 0.08 + i * 0.06),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(chain[i], style: alnText(12, color: Colors.white70)),
                  ),
                ],
              ]),
              _Block(tag: 'D', title: 'Prova', color: _kSol, children: [
                for (final k in kGapProofKeys) _Kv(_kGapLabels[k]!, g[k]),
              ]),
            ]),
    );
  }
}

// ───────────────────────────── Solução ─────────────────────────────

class _Solution extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onSave;
  const _Solution({required this.niche, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final s = niche.solution;
    final hasSteps = s.operationSteps.any((e) => e.description.isNotEmpty);
    final empty = s.whatToSell.isEmpty && s.startWithCut.isEmpty && s.trackResult.isEmpty && !hasSteps &&
        s.firstConversationQuestions.isEmpty;
    return ImobSection(
      title: 'Solução',
      subtitle: 'O que vender, por onde começar e como medir',
      icon: Icons.account_tree_outlined,
      color: _kSol,
      onEdit: () async {
        final v = await showImobFieldsDialog(context, title: 'Solução', fields: [
          ('O que vender', s.whatToSell, true),
          ('Começar com o recorte', s.startWithCut, true),
          ('Como acompanhar o resultado', s.trackResult, true),
          for (final step in s.operationSteps) ('${step.code} · ${step.title}', step.description, true),
          ('Perguntas da primeira conversa (uma por linha)', s.firstConversationQuestions.join('\n'), true),
        ]);
        if (v == null) return;
        final steps = s.operationSteps;
        onSave(niche.copyWith(
          solution: s.copyWith(
            whatToSell: v[0],
            startWithCut: v[1],
            trackResult: v[2],
            operationSteps: [for (var i = 0; i < steps.length; i++) steps[i].copyWith(description: v[3 + i])],
            firstConversationQuestions: imobLines(v[3 + steps.length]),
          ),
        ));
      },
      child: empty
          ? const _Hint('Solução ainda não definida.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _grid([
                for (final (label, value, icon) in [
                  ('O que vender', s.whatToSell, Icons.sell_rounded),
                  ('Começar com', s.startWithCut, Icons.flag_rounded),
                  ('Como medir', s.trackResult, Icons.speed_rounded),
                ])
                  if (value.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _kSol.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _kSol.withValues(alpha: 0.35)),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(icon, size: 15, color: _kSol),
                          const SizedBox(width: 6),
                          Text(label.toUpperCase(),
                              style: alnText(10, weight: FontWeight.w900, color: _kSol, spacing: 0.8)),
                        ]),
                        const SizedBox(height: 6),
                        Text(value, style: alnText(13, weight: FontWeight.w600)),
                      ]),
                    ),
              ]),
              if (hasSteps) ...[
                const SizedBox(height: 14),
                Text('A OPERAÇÃO, DO INÍCIO AO FIM',
                    style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1)),
                const SizedBox(height: 8),
                for (final step in s.operationSteps)
                  if (step.description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: _kSol.withValues(alpha: 0.15), shape: BoxShape.circle),
                          child: Text(step.code, style: alnText(11.5, weight: FontWeight.w900, color: _kSol)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(step.title, style: alnText(12.5, weight: FontWeight.w800)),
                            Text(step.description, style: alnText(12, color: Colors.white70)),
                          ]),
                        ),
                      ]),
                    ),
              ],
              if (s.firstConversationQuestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('PERGUNTAS DA PRIMEIRA CONVERSA',
                    style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1)),
                const SizedBox(height: 6),
                for (final q in s.firstConversationQuestions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.help_outline_rounded, size: 14, color: _kSol),
                      const SizedBox(width: 6),
                      Expanded(child: Text(q, style: alnText(12.5, color: Colors.white70))),
                    ]),
                  ),
              ],
            ]),
    );
  }
}
