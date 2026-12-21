import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_ai_io_dialogs.dart';
import '../data/imob_screen_export.dart';
import 'imob_export_button.dart';
import 'imob_epic_widgets.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _kFocus = Color(0xFFF59E0B);
const _kLeak = Color(0xFFF87171);
const _kCost = Color(0xFFFBBF24);
const _kTalk = Color(0xFF34D399);
const _kAi = Color(0xFFA78BFA);

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Dores
///
/// As dores do atendimento ao lead no nicho em foco, quanto custam e a primeira conversa.
/// Solução e piloto ficam em Mecanismo / Oferta.
class TriforceImobGrowthPainsScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthPainsScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthPainsScreen> createState() => _PainsState();
}

class _PainsState extends ConsumerState<TriforceImobGrowthPainsScreen> {
  /// Importação com os dados do último build: a janela do prompt pode ficar aberta enquanto a tela atualiza.
  VoidCallback _importNow = () {};

  bool _saving = false;
  Timer? _autoRefresh;

  @override
  void initState() {
    super.initState();
    final isTest = WidgetsBinding.instance.runtimeType.toString().contains(
      'Test',
    );
    if (!isTest) {
      _autoRefresh = Timer.periodic(const Duration(seconds: 15), (_) {
        if (mounted &&
            !_saving &&
            !ref.read(businessMarketsProvider).isLoading) {
          ref.invalidate(businessMarketsProvider);
        }
      });
    }
  }

  @override
  void dispose() {
    _autoRefresh?.cancel();
    super.dispose();
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error
            ? const Color(0xFFB91C1C)
            : const Color(0xFF065F46),
      ),
    );
  }

  List<MarketNiche> _all(CompanyRow market) =>
      MarketStructuredData.fromDetails(companyRow(market['details'])).niches;

  Future<void> _saveList(
    CompanyRow market,
    List<MarketNiche> list,
    String ok,
  ) async {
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

  Future<void> _save(
    CompanyRow market,
    MarketNiche niche, {
    String ok = 'Dores salvas.',
  }) => _saveList(market, [
    for (final n in _all(market))
      n.id == niche.id
          ? niche.copyWith(lastMappedAt: DateTime.now().toIso8601String())
          : n,
  ], ok);

  Future<void> _import(CompanyRow market, MarketNiche niche) async {
    final result = await showImobImport<ImobNicheImport>(
      context,
      title: 'Importar dores do nicho "${niche.name}"',
      parse: (t) => ImobNicheImport.parse(t, kImobPainSections),
      counts: (v) => v.counts,
    );
    if (result == null) return;
    await _save(
      market,
      result.$1.applyTo(niche, replace: result.$2),
      ok: 'Dores importadas.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessMarketsProvider);
    final market = watchImobGrowthMarket(ref);
    final infraCtx = watchImobInfraContext(
      ref,
      fallbackName: InfraWorkspaceScope.of(context).label,
    );

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            const Icon(Icons.healing_rounded, color: kImobAccent),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                '${InfraWorkspaceScope.of(context).label} · Dores',
                style: alnText(18, weight: FontWeight.w800),
              ),
            ),
            if (_saving) ...[
              const SizedBox(width: 12),
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ],
          ],
        ),
      ),
      body: async.when(
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(
            'Erro ao carregar: $e',
            style: alnText(13, color: Colors.redAccent),
          ),
        ),
        data: (_) {
          if (market == null) return const ImobWorkspaceGate();
          final all = _all(market);
          final focus = all.where((n) => n.isEmFoco).firstOrNull;
          if (focus == null) {
            return _ChooseFocus(
              niches: all.where((n) => !n.isArquivado).toList(),
              busy: _saving,
              onPick: (n) => _saveList(
                market,
                setImobFocus(all, n.id),
                '"${n.name}" agora é o nicho em foco.',
              ),
            );
          }
          void save(MarketNiche next) => _save(market, next);

          final filled = [
            focus.painMap.hasContent,
            focus.account.additionalContributionPerMonth > 0,
            focus.solution.firstConversationQuestions.isNotEmpty,
          ].where((v) => v).length;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Builder(builder: (_) {
                      _importNow = () => _import(market, focus);
                      return const SizedBox.shrink();
                    }),
                    _Hero(
                      niche: focus,
                      filled: filled,
                      busy: _saving,
                    doc: imobPainsExport(market, focus, label: InfraWorkspaceScope.of(context).label),
                      onPrompt: () => showImobPrompt(
                        context,
                        title: 'Prompt · Dores do nicho em foco',
                        prompt: buildImobPainsPrompt(
                          focus,
                          infraName: infraCtx.name,
                          mechanism: infraCtx.mechanism,
                          offer: infraCtx.offer,
                          sector: InfraWorkspaceScope.of(context).sector,
                        ),
                        onImport: _saving ? null : () => _importNow(),
                      ),
                    ),
                    _Pains(niche: focus, onSave: save),
                    _Cost(niche: focus, onSave: save),
                    _FirstTalk(niche: focus, onSave: save),
                  ],
                ),
              ),
            ),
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
  const _ChooseFocus({
    required this.niches,
    required this.busy,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(24),
        children: [
          const Icon(Icons.star_outline_rounded, color: _kFocus, size: 44),
          const SizedBox(height: 10),
          Text(
            'Escolha o nicho em foco',
            textAlign: TextAlign.center,
            style: alnText(16, weight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'As dores são mapeadas para o nicho em foco do ${InfraWorkspaceScope.of(context).label}.',
            textAlign: TextAlign.center,
            style: alnText(12.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 16),
          if (niches.isEmpty)
            Center(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kImobAccent),
                onPressed: () => context.go(infraPath(context, 'nichos')),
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
                  leading: ImobScoreRing(
                    total: n.score.totalScore,
                    size: 40,
                    showLabel: false,
                  ),
                  title: Text(
                    n.name,
                    style: alnText(13.5, weight: FontWeight.w700),
                  ),
                  subtitle: n.description.isEmpty
                      ? null
                      : Text(
                          n.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                  trailing: TextButton.icon(
                    onPressed: busy ? null : () => onPick(n),
                    icon: const Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: _kFocus,
                    ),
                    label: const Text('Definir foco'),
                  ),
                ),
              ),
        ],
      ),
    ),
  );
}

// ───────────────────────────── Hero ─────────────────────────────

class _Hero extends StatelessWidget {
  final MarketNiche niche;
  final int filled;
  final bool busy;
  final VoidCallback onPrompt;
  final ImobExportDoc? doc;
  const _Hero({
    required this.niche,
    required this.filled,
    required this.busy,
    required this.onPrompt,
    required this.doc,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final ring = ImobProgressRing(
      filled: filled,
      total: 3,
      caption: 'capítulos',
      colors: const [_kLeak, _kFocus, _kTalk],
    );

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.star_rounded, size: 14, color: _kFocus),
            Text(
              'NICHO EM FOCO · DORES',
              style: alnText(
                11,
                weight: FontWeight.w800,
                color: _kFocus,
                spacing: 1.6,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: kAlnBorder),
              ),
              child: Text(
                'Niche Score ${niche.score.totalScore}',
                style: alnText(
                  10.5,
                  weight: FontWeight.w700,
                  color: kAlnTextSec,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ImobGradientText(
          niche.name,
          colors: const [Colors.white, Color(0xFFFDE68A), _kLeak],
          style: alnText(
            wide ? 44 : 31,
            weight: FontWeight.w900,
            spacing: -0.8,
          ).copyWith(height: 1.1),
        ),
        if (niche.description.isNotEmpty) ...[
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Text(
              niche.description,
              style: alnText(15, color: Colors.white70).copyWith(height: 1.55),
            ),
          ),
        ],
        const SizedBox(height: 24),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _kAi,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
              ),
              onPressed: onPrompt,
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text('Gerar prompt de IA'),
            ),
            ImobDocExportButton(doc: doc),
          ],
        ),
      ],
    );

    return ImobReveal(
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: ImobGlowPainter(_kFocus, _kLeak)),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(0, wide ? 48 : 30, 0, wide ? 40 : 28),
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: text),
                      const SizedBox(width: 40),
                      ring,
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [text, const SizedBox(height: 26), ring],
                  ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── 1 · As dores ─────────────────────────────

class _Pains extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onSave;
  const _Pains({required this.niche, required this.onSave});

  Future<void> _edit(BuildContext context) async {
    final map = niche.painMap;
    final v = await showImobFieldsDialog(
      context,
      title: 'As dores do lead',
      fields: [
        (
          'Uma por linha: dor | quando acontece | como resolve hoje | o que se perde',
          map.pains.map((p) => [p.title, p.moment, p.today, p.loss].join(' | ')).join('\n'),
          true,
        ),
      ],
    );
    if (v == null) return;
    onSave(
      niche.copyWith(
        painMap: MarketNichePainMap(
          premises: map.premises,
          pains: [
            for (final r in imobRows(v[0]))
              MarketPainItem(
                title: imobCell(r, 0),
                moment: imobCell(r, 1),
                today: imobCell(r, 2),
                loss: imobCell(r, 3),
              ),
          ],
        ),
      ),
    );
  }

  Widget _line(String label, String value, Color color) => value.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              imobLabel(label, color),
              const SizedBox(height: 4),
              Text(
                value,
                style: alnText(13, color: Colors.white70).copyWith(height: 1.45),
              ),
            ],
          ),
        );

  @override
  Widget build(BuildContext context) {
    final pains = niche.painMap.pains;
    return ImobChapter(
      number: 1,
      title: 'As dores do lead',
      subtitle: 'Quando cada uma acontece e como é resolvida hoje',
      color: _kLeak,
      collapsible: true,
      initiallyExpanded: true,
      onEdit: () => _edit(context),
      child: pains.isEmpty
          ? const ImobChapterHint('Dores ainda não mapeadas.')
          : imobGrid(min: 320, [
              for (var i = 0; i < pains.length; i++)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: imobPanel(_kLeak),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pains[i].title,
                        style: alnText(17, weight: FontWeight.w900).copyWith(height: 1.3),
                      ),
                      _line('Quando acontece', pains[i].moment, _kFocus),
                      _line('Como resolve hoje', pains[i].today, _kAi),
                      _line('O que se perde', pains[i].loss, _kLeak),
                    ],
                  ),
                ),
            ]),
    );
  }
}

// ───────────────────────────── 2 · Quanto custa ─────────────────────────────

/// Sem casas decimais quando o número é inteiro.
String _num(double v) => v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1).replaceAll('.', ',');

String _brl(double v) =>
    'R\$ ${v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';

class _Cost extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onSave;
  const _Cost({required this.niche, required this.onSave});

  Future<void> _edit(BuildContext context) async {
    final a = niche.account;
    String show(double v) => v > 0 ? _num(v) : '';
    final v = await showImobFieldsDialog(
      context,
      title: 'Quanto custa',
      fields: [
        ('Leads por mês', show(a.monthlyOpportunities), false),
        ('% que vira venda perdida', show(a.conversionImprovementPercent), false),
        ('Margem por venda (R\$)', show(a.contributionMarginPerSale), false),
        ('De onde vem cada número', niche.painMap.premises, true),
      ],
    );
    if (v == null) return;
    // "5.000" é cinco mil; "2,5" é dois e meio.
    double number(String t) {
      var n = t.replaceAll(RegExp(r'[^0-9,.]'), '');
      if (n.contains(',') || RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(n)) {
        n = n.replaceAll('.', '').replaceAll(',', '.');
      }
      return double.tryParse(n) ?? 0;
    }

    onSave(
      niche.copyWith(
        account: a.copyWith(
          monthlyOpportunities: number(v[0]),
          conversionImprovementPercent: math.min(number(v[1]), 100),
          contributionMarginPerSale: number(v[2]),
        ),
        painMap: MarketNichePainMap(pains: niche.painMap.pains, premises: v[3]),
      ),
    );
  }

  Widget _factor(String label, String value) => Container(
    padding: const EdgeInsets.all(16),
    decoration: imobPanel(_kCost),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        imobLabel(label, _kCost),
        const SizedBox(height: 6),
        Text(value, style: alnText(22, weight: FontWeight.w900)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final a = niche.account;
    final loss = a.additionalContributionPerMonth;
    final premises = niche.painMap.premises;
    return ImobChapter(
      number: 2,
      title: 'Quanto custa',
      subtitle: 'Perda estimada por mês, com a conta à vista',
      color: _kCost,
      collapsible: true,
      initiallyExpanded: true,
      onEdit: () => _edit(context),
      child: loss <= 0 && premises.isEmpty
          ? const ImobChapterHint('Perda ainda não estimada.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (loss > 0) ...[
                  Text(
                    '${_brl(loss)} por mês',
                    style: alnText(34, weight: FontWeight.w900, color: _kCost),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Estimativa: leads × % perdido × margem por venda',
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 16),
                  imobGrid(min: 220, [
                    _factor('Leads por mês', _num(a.monthlyOpportunities)),
                    _factor('Viram venda perdida', '${_num(a.conversionImprovementPercent)}%'),
                    _factor('Margem por venda', _brl(a.contributionMarginPerSale)),
                  ]),
                ],
                if (premises.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  imobLabel('Premissas', kAlnTextSec),
                  const SizedBox(height: 8),
                  Text(
                    premises,
                    style: alnText(13, color: Colors.white70).copyWith(height: 1.5),
                  ),
                ],
              ],
            ),
    );
  }
}

// ───────────────────────────── 3 · Primeira conversa ─────────────────────────────

class _FirstTalk extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onSave;
  const _FirstTalk({required this.niche, required this.onSave});

  Future<void> _edit(BuildContext context) async {
    final s = niche.solution;
    final o = niche.opportunity;
    final v = await showImobFieldsDialog(
      context,
      title: 'Primeira conversa',
      fields: [
        ('Perguntas (uma por linha)', s.firstConversationQuestions.join('\n'), true),
        (
          'Quem decide · um por linha: papel | o que percebe',
          o.stakeholders.map((e) => [e.role, e.perception].join(' | ')).join('\n'),
          true,
        ),
      ],
    );
    if (v == null) return;
    onSave(
      niche.copyWith(
        solution: s.copyWith(firstConversationQuestions: imobLines(v[0])),
        opportunity: o.copyWith(
          stakeholders: [
            for (final r in imobRows(v[1]))
              MarketStakeholderItem(role: imobCell(r, 0), perception: imobCell(r, 1)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final questions = niche.solution.firstConversationQuestions;
    final deciders = niche.opportunity.stakeholders;
    return ImobChapter(
      number: 3,
      title: 'Primeira conversa',
      subtitle: 'O que perguntar e quem decide',
      color: _kTalk,
      collapsible: true,
      initiallyExpanded: true,
      onEdit: () => _edit(context),
      child: questions.isEmpty && deciders.isEmpty
          ? const ImobChapterHint('Primeira conversa ainda não preparada.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (questions.isNotEmpty)
                  imobGrid(min: 340, [
                    for (final q in questions)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: imobPanel(_kTalk),
                        child: Text(
                          '“$q”',
                          style: alnText(13, color: Colors.white70).copyWith(height: 1.4),
                        ),
                      ),
                  ]),
                if (deciders.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  imobLabel('Quem decide', kAlnTextSec),
                  const SizedBox(height: 10),
                  imobGrid(min: 260, [
                    for (final d in deciders)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: imobPanel(_kTalk),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.role, style: alnText(13, weight: FontWeight.w800)),
                            if (d.perception.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                d.perception,
                                style: alnText(12, color: Colors.white70).copyWith(height: 1.4),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ]),
                ],
              ],
            ),
    );
  }
}
