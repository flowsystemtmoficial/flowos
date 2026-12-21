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
import 'infra_workspace_config.dart';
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
            focus.moneyGap.hasContent,
            focus.opportunity.thesis.isNotEmpty ||
                focus.opportunity.valueLosses.isNotEmpty,
            focus.gapAnalysis.hasContent,
            focus.solution.whatToSell.isNotEmpty ||
                focus.solution.operationSteps.any(
                  (s) => s.description.isNotEmpty,
                ),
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
                    _MoneyGap(niche: focus, onSave: save),
                    _Opportunity(niche: focus, onSave: save),
                    _GapAnalysis(niche: focus, onSave: save),
                    _Solution(niche: focus, onSave: save),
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

// ───────────────────────────── Animações e utilitários ─────────────────────────────

/// Entra suavemente (fade + subida) quando aparece.
class _Reveal extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const _Reveal({required this.child, this.delayMs = 0});

  @override
  Widget build(BuildContext context) {
    final total = 700 + delayMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delayMs / total, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Texto preenchido com degradê.
class _GradientText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final List<Color> colors;
  const _GradientText(this.text, {required this.style, required this.colors});

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (r) => LinearGradient(
      colors: colors,
    ).createShader(Rect.fromLTWH(0, 0, r.width, r.height)),
    child: Text(text, style: style.copyWith(color: Colors.white)),
  );
}

/// Valor que oscila suavemente entre 0 e 1 (chama, brilho).
class _Pulse extends StatefulWidget {
  final Widget Function(BuildContext context, double t) builder;
  const _Pulse({required this.builder});

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) =>
        widget.builder(context, Curves.easeInOut.transform(_c.value)),
  );
}

class _GlowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset c, double r, Color color) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: 0.20), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    glow(
      Offset(size.width * 0.10, size.height * 0.1),
      size.shortestSide * 0.9,
      _kFocus,
    );
    glow(
      Offset(size.width * 0.92, size.height * 0.65),
      size.shortestSide * 0.8,
      _kLeak,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _RingPainter extends CustomPainter {
  final double value;
  _RingPainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(8);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = kAlnBorder,
    );
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [_kLeak, _kFocus, _kSol],
        transform: GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, p);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value;
}

Widget _grid(List<Widget> items, {double min = 300, double gap = 12}) =>
    LayoutBuilder(
      builder: (context, c) {
        final cols = (c.maxWidth / min).floor().clamp(1, 4);
        final w = (c.maxWidth - (cols - 1) * gap) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < items.length; i++)
              SizedBox(
                width: w,
                child: _Reveal(delayMs: 70 * (i % 6), child: items[i]),
              ),
          ],
        );
      },
    );

BoxDecoration _panel(Color color, {double fill = 0.06, double border = 0.35}) =>
    BoxDecoration(
      color: color.withValues(alpha: fill),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: color.withValues(alpha: border)),
    );

Widget _label(String text, Color color) => Text(
  text.toUpperCase(),
  style: alnText(10.5, weight: FontWeight.w900, color: color, spacing: 1.2),
);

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
    final pct = filled / 4;

    final ring = SizedBox(
      width: 132,
      height: 132,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: pct),
        duration: const Duration(milliseconds: 1400),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(child: CustomPaint(painter: _RingPainter(v))),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$filled/4', style: alnText(28, weight: FontWeight.w900)),
                Text('capítulos', style: alnText(10.5, color: kAlnTextSec)),
              ],
            ),
          ],
        ),
      ),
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
        _GradientText(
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
                backgroundColor: _kGap,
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

    return _Reveal(
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _GlowPainter())),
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

// ───────────────────────────── Capítulos ─────────────────────────────

class _Chapter extends StatefulWidget {
  final int number;
  final String title, subtitle;
  final Color color;
  final VoidCallback onEdit;
  final Widget child;
  const _Chapter({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onEdit,
    required this.child,
  });

  @override
  State<_Chapter> createState() => _ChapterState();
}

class _ChapterState extends State<_Chapter> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final number = widget.number;
    final title = widget.title;
    final subtitle = widget.subtitle;
    final color = widget.color;
    final onEdit = widget.onEdit;
    final child = widget.child;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 1,
            margin: const EdgeInsets.only(bottom: 32),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: 0),
                  color.withValues(alpha: 0.7),
                  color.withValues(alpha: 0),
                ],
              ),
            ),
          ),
          _Reveal(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _open = !_open),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10, right: 6),
                          child: AnimatedRotation(
                            turns: _open ? 0.25 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              color: color,
                              size: 28,
                            ),
                          ),
                        ),
                        _GradientText(
                          '$number'.padLeft(2, '0'),
                          colors: [color, color.withValues(alpha: 0.15)],
                          style: alnText(
                            wide ? 64 : 48,
                            weight: FontWeight.w900,
                            spacing: -2,
                          ).copyWith(height: 0.95),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: alnText(
                                    wide ? 28 : 22,
                                    weight: FontWeight.w900,
                                    spacing: -0.4,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  subtitle,
                                  style: alnText(13, color: kAlnTextSec),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onEdit,
                  icon: Icon(Icons.edit_outlined, size: 15, color: color),
                  label: Text(
                    'Editar',
                    style: alnText(12, weight: FontWeight.w700, color: color),
                  ),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 26),
                      child,
                      const SizedBox(height: 24),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  final String text;
  const _Hint(this.text);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.auto_awesome_rounded, size: 15, color: kImobAiColor),
      const SizedBox(width: 8),
      Expanded(child: ImobEmptyHint('$text Gere com a IA ou use "Editar".')),
    ],
  );
}

// ───────────────────────────── 1 · Money Gap ─────────────────────────────

class _MoneyGap extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onSave;
  const _MoneyGap({required this.niche, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final json = niche.moneyGap.toJson();
    final costly = '${json['problema_mais_caro'] ?? ''}';
    final leaks = [
      for (final q in _kMoneyGapQuestions)
        if (q.$1 != 'problema_mais_caro' && '${json[q.$1] ?? ''}'.isNotEmpty)
          (q.$2, '${json[q.$1]}'),
    ];
    return _Chapter(
      number: 1,
      title: 'Onde o dinheiro escapa',
      subtitle: 'Money Gap: cada vazamento do dia a dia, do menor ao mais caro',
      color: _kLeak,
      onEdit: () async {
        final v = await showImobFieldsDialog(
          context,
          title: 'Money Gap',
          fields: [
            for (final (k, label) in _kMoneyGapQuestions)
              (label, '${json[k] ?? ''}', true),
          ],
        );
        if (v == null) return;
        onSave(
          niche.copyWith(
            moneyGap: MarketNicheMoneyGap.fromJson({
              for (var i = 0; i < v.length; i++)
                _kMoneyGapQuestions[i].$1: v[i],
            }),
          ),
        );
      },
      child: !niche.moneyGap.hasContent
          ? const _Hint('Money Gap ainda não mapeado.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (costly.isNotEmpty)
                  _Reveal(
                    child: _Pulse(
                      builder: (context, t) => Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              _kLeak.withValues(alpha: 0.22),
                              const Color(0xFF1A0B0B),
                            ],
                          ),
                          border: Border.all(
                            color: _kLeak.withValues(alpha: 0.5 + 0.3 * t),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _kLeak.withValues(alpha: 0.10 + 0.22 * t),
                              blurRadius: 26 + 14 * t,
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Transform.scale(
                              scale: 1 + 0.12 * t,
                              child: const Icon(
                                Icons.local_fire_department_rounded,
                                color: _kLeak,
                                size: 54,
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _label('O problema mais caro', _kLeak),
                                  const SizedBox(height: 8),
                                  _GradientText(
                                    costly,
                                    colors: const [
                                      Colors.white,
                                      Color(0xFFFECACA),
                                    ],
                                    style: alnText(
                                      MediaQuery.sizeOf(context).width >= 700
                                          ? 24
                                          : 18,
                                      weight: FontWeight.w800,
                                    ).copyWith(height: 1.3),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (leaks.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _grid(min: 320, [
                    for (var i = 0; i < leaks.length; i++)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B0D13),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: kAlnBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _GradientText(
                                  '${i + 1}'.padLeft(2, '0'),
                                  colors: [
                                    _kLeak,
                                    _kLeak.withValues(alpha: 0.2),
                                  ],
                                  style: alnText(
                                    30,
                                    weight: FontWeight.w900,
                                    spacing: -1,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Icon(
                                  Icons.water_drop_rounded,
                                  size: 15,
                                  color: _kLeak,
                                ),
                                const Spacer(),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              leaks[i].$1,
                              style: alnText(
                                12,
                                weight: FontWeight.w800,
                                color: _kLeak,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              leaks[i].$2,
                              style: alnText(
                                13,
                                color: Colors.white70,
                              ).copyWith(height: 1.45),
                            ),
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

// ───────────────────────────── 2 · Oportunidade ─────────────────────────────

class _Opportunity extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onSave;
  const _Opportunity({required this.niche, required this.onSave});

  Widget _cell(String label, String text, Color color, {IconData? icon}) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: _panel(color, fill: 0.07),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 13, color: color),
                  const SizedBox(width: 5),
                ],
                Flexible(child: _label(label, color)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              text,
              style: alnText(12.5, color: Colors.white70).copyWith(height: 1.4),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final o = niche.opportunity;
    final empty =
        o.thesis.isEmpty && o.valueLosses.isEmpty && o.stakeholders.isEmpty;
    final wide = MediaQuery.sizeOf(context).width >= 860;
    return _Chapter(
      number: 2,
      title: 'A oportunidade',
      subtitle: 'Onde o negócio perde valor e quem precisa enxergar isso',
      color: _kOpp,
      onEdit: () async {
        final v = await showImobFieldsDialog(
          context,
          title: 'Oportunidade',
          fields: [
            ('Tese da oportunidade', o.thesis, true),
            (
              'Onde perde valor · uma por linha: título | efeito no negócio | onde a IA investiga',
              o.valueLosses
                  .map(
                    (e) => [
                      e.title,
                      e.businessEffect,
                      e.aiInvestigation,
                    ].join(' | '),
                  )
                  .join('\n'),
              true,
            ),
            (
              'Quem precisa enxergar · um por linha: papel | o que percebe',
              o.stakeholders
                  .map((e) => [e.role, e.perception].join(' | '))
                  .join('\n'),
              true,
            ),
          ],
        );
        if (v == null) return;
        onSave(
          niche.copyWith(
            opportunity: o.copyWith(
              thesis: v[0],
              valueLosses: [
                for (final r in imobRows(v[1]))
                  MarketValueLossItem(
                    title: imobCell(r, 0),
                    businessEffect: imobCell(r, 1),
                    aiInvestigation: imobCell(r, 2),
                  ),
              ],
              stakeholders: [
                for (final r in imobRows(v[2]))
                  MarketStakeholderItem(
                    role: imobCell(r, 0),
                    perception: imobCell(r, 1),
                  ),
              ],
            ),
          ),
        );
      },
      child: empty
          ? const _Hint('Oportunidade ainda não mapeada.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (o.thesis.isNotEmpty)
                  _Reveal(
                    child: Stack(
                      children: [
                        Positioned(
                          top: -14,
                          left: -4,
                          child: Icon(
                            Icons.format_quote_rounded,
                            size: 96,
                            color: _kOpp.withValues(alpha: 0.16),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 24, 8, 8),
                          child: _GradientText(
                            o.thesis,
                            colors: const [
                              Colors.white,
                              Color(0xFFFDE68A),
                              _kOpp,
                            ],
                            style: alnText(
                              wide ? 28 : 21,
                              weight: FontWeight.w900,
                              spacing: -0.4,
                            ).copyWith(height: 1.25),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (o.valueLosses.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _label(
                    'Onde perde valor, o efeito e onde a IA atua',
                    kAlnTextSec,
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < o.valueLosses.length; i++)
                    _Reveal(
                      delayMs: 90 * (i % 5),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Builder(
                          builder: (context) {
                            final l = o.valueLosses[i];
                            final cells = [
                              _cell(
                                'Perde valor',
                                l.title,
                                _kOpp,
                                icon: Icons.trending_down_rounded,
                              ),
                              if (l.businessEffect.isNotEmpty)
                                _cell(
                                  'Efeito no negócio',
                                  l.businessEffect,
                                  _kLeak,
                                  icon: Icons.bolt_rounded,
                                ),
                              if (l.aiInvestigation.isNotEmpty)
                                _cell(
                                  'A IA atua aqui',
                                  l.aiInvestigation,
                                  _kGap,
                                  icon: Icons.auto_awesome_rounded,
                                ),
                            ];
                            const arrow = Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(
                                Icons.arrow_forward_rounded,
                                size: 20,
                                color: kAlnTextSec,
                              ),
                            );
                            if (wide) {
                              return IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (var j = 0; j < cells.length; j++) ...[
                                      if (j > 0) const Center(child: arrow),
                                      Expanded(child: cells[j]),
                                    ],
                                  ],
                                ),
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var j = 0; j < cells.length; j++) ...[
                                  if (j > 0)
                                    const Center(
                                      child: Icon(
                                        Icons.arrow_downward_rounded,
                                        size: 18,
                                        color: kAlnTextSec,
                                      ),
                                    ),
                                  cells[j],
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                ],
                if (o.stakeholders.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _label('Quem precisa enxergar esse valor', kAlnTextSec),
                  const SizedBox(height: 12),
                  _grid(min: 260, [
                    for (final s in o.stakeholders)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B0D13),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _kOpp.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _kOpp.withValues(alpha: 0.15),
                              ),
                              child: const Icon(
                                Icons.person_rounded,
                                size: 20,
                                color: _kOpp,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.role,
                                    style: alnText(13, weight: FontWeight.w800),
                                  ),
                                  if (s.perception.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      s.perception,
                                      style: alnText(
                                        12,
                                        color: Colors.white70,
                                      ).copyWith(height: 1.4),
                                    ),
                                  ],
                                ],
                              ),
                            ),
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

// ───────────────────────────── 3 · Gap Analysis ─────────────────────────────

class _GapAnalysis extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onSave;
  const _GapAnalysis({required this.niche, required this.onSave});

  Widget _kv(String label, String value, Color color) => value.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label(label, color),
              const SizedBox(height: 3),
              Text(
                value,
                style: alnText(13, color: Colors.white70).copyWith(height: 1.4),
              ),
            ],
          ),
        );

  @override
  Widget build(BuildContext context) {
    final g = niche.gapAnalysis;
    final keys = [
      ...kGapProblemKeys,
      ...kGapOldWayKeys,
      ...kGapChainKeys,
      ...kGapProofKeys,
    ];
    final chain = [
      for (final k in kGapChainKeys) g[k],
    ].where((e) => e.isNotEmpty).toList();
    final wide = MediaQuery.sizeOf(context).width >= 860;
    return _Chapter(
      number: 3,
      title: 'O gap',
      subtitle: 'O problema nº 1, o jeito antigo, o efeito dominó e a prova',
      color: _kGap,
      onEdit: () async {
        final v = await showImobFieldsDialog(
          context,
          title: 'Gap Analysis',
          fields: [for (final k in keys) (_kGapLabels[k] ?? k, g[k], true)],
        );
        if (v == null) return;
        onSave(
          niche.copyWith(
            gapAnalysis: MarketNicheGapAnalysis({
              for (var i = 0; i < keys.length; i++) keys[i]: v[i],
            }),
          ),
        );
      },
      child: !g.hasContent
          ? const _Hint('Gap Analysis ainda não preenchido.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (g['problem_attack'].isNotEmpty)
                  _Reveal(
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(
                          colors: [_kGap.withValues(alpha: 0.20), kAlnSurface],
                        ),
                        border: Border.all(color: _kGap.withValues(alpha: 0.5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('O problema nº 1 a atacar', _kGap),
                          const SizedBox(height: 8),
                          Text(
                            g['problem_attack'],
                            style: alnText(
                              wide ? 22 : 18,
                              weight: FontWeight.w800,
                            ).copyWith(height: 1.3),
                          ),
                          const SizedBox(height: 14),
                          _grid(min: 240, gap: 16, [
                            _kv('Quando aparece', g['problem_moment'], _kGap),
                            _kv('O que se perde', g['problem_loss'], _kLeak),
                          ]),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                _grid(min: 360, [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: _panel(_kOpp),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.public_rounded,
                              size: 16,
                              color: _kOpp,
                            ),
                            const SizedBox(width: 6),
                            _label('Como o mercado resolve hoje', _kOpp),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _kv(
                          'A solução comum',
                          g['problem_market_today'],
                          _kOpp,
                        ),
                        _kv(
                          'Por que não basta',
                          g['problem_insufficient'],
                          _kLeak,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: _panel(_kLeak),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.history_rounded,
                              size: 16,
                              color: _kLeak,
                            ),
                            const SizedBox(width: 6),
                            _label('O jeito antigo', _kLeak),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _kv('Como é feito', g['old_method'], _kLeak),
                        _kv('A ineficiência', g['old_inefficiency'], _kLeak),
                        _kv(
                          'Impacto financeiro',
                          g['old_financial_impact'],
                          _kLeak,
                        ),
                      ],
                    ),
                  ),
                ]),
                if (chain.isNotEmpty) ...[
                  const SizedBox(height: 28),
                  _label('Efeito dominó', _kGap),
                  const SizedBox(height: 12),
                  _Reveal(
                    child: wide
                        ? IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var i = 0; i < chain.length; i++) ...[
                                  if (i > 0)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      child: Center(
                                        child: Icon(
                                          Icons.double_arrow_rounded,
                                          color: _kGap.withValues(
                                            alpha: 0.5 + i * 0.2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  Expanded(child: _domino(i, chain[i])),
                                ],
                              ],
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < chain.length; i++) ...[
                                if (i > 0)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 4),
                                    child: Icon(
                                      Icons.keyboard_double_arrow_down_rounded,
                                      color: _kGap,
                                    ),
                                  ),
                                _domino(i, chain[i]),
                              ],
                            ],
                          ),
                  ),
                ],
                if (g['proof_data'].isNotEmpty ||
                    g['proof_case'].isNotEmpty ||
                    g['proof_evidence'].isNotEmpty) ...[
                  const SizedBox(height: 28),
                  _Reveal(
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: _panel(_kSol, fill: 0.08, border: 0.45),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                size: 16,
                                color: _kSol,
                              ),
                              const SizedBox(width: 6),
                              _label('A prova', _kSol),
                            ],
                          ),
                          if (g['proof_data'].isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _GradientText(
                              g['proof_data'],
                              colors: const [Colors.white, _kSol],
                              style: alnText(
                                wide ? 24 : 19,
                                weight: FontWeight.w900,
                              ).copyWith(height: 1.3),
                            ),
                          ],
                          const SizedBox(height: 12),
                          _kv('Caso real', g['proof_case'], _kSol),
                          if (g['proof_evidence'].isNotEmpty)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.link_rounded,
                                  size: 14,
                                  color: kAlnTextSec,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    g['proof_evidence'],
                                    style: alnText(11.5, color: kAlnTextSec),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _domino(int i, String text) => Container(
    padding: const EdgeInsets.all(16),
    decoration: _panel(_kGap, fill: 0.07 + i * 0.07, border: 0.3 + i * 0.15),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _GradientText(
          '${i + 1}',
          colors: [_kGap, _kLeak],
          style: alnText(28 + i * 4, weight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          text,
          style: alnText(13, color: Colors.white).copyWith(height: 1.4),
        ),
      ],
    ),
  );
}

// ───────────────────────────── 4 · Solução ─────────────────────────────

class _Solution extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onSave;
  const _Solution({required this.niche, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final s = niche.solution;
    final steps = s.operationSteps
        .where((e) => e.description.isNotEmpty)
        .toList();
    final empty =
        s.whatToSell.isEmpty &&
        s.startWithCut.isEmpty &&
        s.trackResult.isEmpty &&
        steps.isEmpty &&
        s.firstConversationQuestions.isEmpty;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return _Chapter(
      number: 4,
      title: 'A solução',
      subtitle: 'O que vender, por onde começar, como medir e como conduzir',
      color: _kSol,
      onEdit: () async {
        final v = await showImobFieldsDialog(
          context,
          title: 'Solução',
          fields: [
            ('O que vender', s.whatToSell, true),
            ('Começar com o recorte', s.startWithCut, true),
            ('Como acompanhar o resultado', s.trackResult, true),
            for (final step in s.operationSteps)
              ('${step.code} · ${step.title}', step.description, true),
            (
              'Perguntas da primeira conversa (uma por linha)',
              s.firstConversationQuestions.join('\n'),
              true,
            ),
          ],
        );
        if (v == null) return;
        final all = s.operationSteps;
        onSave(
          niche.copyWith(
            solution: s.copyWith(
              whatToSell: v[0],
              startWithCut: v[1],
              trackResult: v[2],
              operationSteps: [
                for (var i = 0; i < all.length; i++)
                  all[i].copyWith(description: v[3 + i]),
              ],
              firstConversationQuestions: imobLines(v[3 + all.length]),
            ),
          ),
        );
      },
      child: empty
          ? const _Hint('Solução ainda não definida.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _grid(min: 280, [
                  for (final (label, value, icon) in [
                    ('O que vender', s.whatToSell, Icons.sell_rounded),
                    ('Começar com', s.startWithCut, Icons.flag_rounded),
                    ('Como medir', s.trackResult, Icons.speed_rounded),
                  ])
                    if (value.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              _kSol.withValues(alpha: 0.16),
                              kAlnSurface,
                            ],
                          ),
                          border: Border.all(
                            color: _kSol.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _kSol.withValues(alpha: 0.18),
                              ),
                              child: Icon(icon, size: 18, color: _kSol),
                            ),
                            const SizedBox(height: 10),
                            _label(label, _kSol),
                            const SizedBox(height: 6),
                            Text(
                              value,
                              style: alnText(
                                14,
                                weight: FontWeight.w700,
                              ).copyWith(height: 1.4),
                            ),
                          ],
                        ),
                      ),
                ]),
                if (steps.isNotEmpty) ...[
                  const SizedBox(height: 28),
                  _label('A operação, do início ao fim', kAlnTextSec),
                  const SizedBox(height: 14),
                  _Reveal(
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < steps.length; i++)
                                Expanded(
                                  child: _step(
                                    steps[i],
                                    first: i == 0,
                                    last: i == steps.length - 1,
                                    horizontal: true,
                                  ),
                                ),
                            ],
                          )
                        : Column(
                            children: [
                              for (var i = 0; i < steps.length; i++)
                                _step(
                                  steps[i],
                                  first: i == 0,
                                  last: i == steps.length - 1,
                                  horizontal: false,
                                ),
                            ],
                          ),
                  ),
                ],
                if (s.firstConversationQuestions.isNotEmpty) ...[
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      const Icon(Icons.forum_rounded, size: 16, color: _kSol),
                      const SizedBox(width: 6),
                      _label('Perguntas da primeira conversa', _kSol),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _grid(min: 340, [
                    for (final q in s.firstConversationQuestions)
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: const BoxDecoration(
                          color: Color(0xFF0B0D13),
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(16),
                            topRight: Radius.circular(16),
                            bottomRight: Radius.circular(16),
                            bottomLeft: Radius.circular(4),
                          ),
                          border: Border.fromBorderSide(
                            BorderSide(color: kAlnBorder),
                          ),
                        ),
                        child: Text(
                          '“$q”',
                          style: alnText(
                            13,
                            color: Colors.white70,
                          ).copyWith(height: 1.4),
                        ),
                      ),
                  ]),
                ],
              ],
            ),
    );
  }

  Widget _step(
    MarketOperationStep step, {
    required bool first,
    required bool last,
    required bool horizontal,
  }) {
    final dot = Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _kSol.withValues(alpha: 0.15),
        border: Border.all(color: _kSol, width: 1.5),
      ),
      child: Text(
        step.code,
        style: alnText(12, weight: FontWeight.w900, color: _kSol),
      ),
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          step.title,
          style: alnText(12.5, weight: FontWeight.w900, spacing: 0.4),
        ),
        const SizedBox(height: 4),
        Text(
          step.description,
          style: alnText(12, color: Colors.white70).copyWith(height: 1.4),
        ),
      ],
    );
    if (horizontal) {
      return Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                dot,
                Expanded(
                  child: Container(
                    height: 2,
                    color: last
                        ? Colors.transparent
                        : _kSol.withValues(alpha: 0.4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            body,
          ],
        ),
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              dot,
              Expanded(
                child: Container(
                  width: 2,
                  color: last
                      ? Colors.transparent
                      : _kSol.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: body,
            ),
          ),
        ],
      ),
    );
  }
}
