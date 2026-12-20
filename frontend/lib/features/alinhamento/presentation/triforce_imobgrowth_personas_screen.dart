import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'business_personas.dart' show PersonaDialog;
import 'imob_ai_io_dialogs.dart';
import 'imob_narrative_widgets.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _kAccent = kImobAccent;
const _kBefore = Color(0xFFF87171);
const _kAfter = kImobGood;
const _kVoice = kImobAi;
const _kObjection = Color(0xFFF59E0B);

Map<String, String> _personaValues(BizPersona p) => {
      'name': p.name,
      'profile': p.profile,
      'characteristics': p.characteristics,
      'mindset_pains': p.mindsetPains,
      'central_problem': p.centralProblem,
      'inaction_cost': p.inactionCost,
      'desires': p.desires,
      'aspirations': p.aspirations,
      'transformation': p.transformation,
      'language_quotes': p.languageQuotes,
      'objections': p.objections,
      'notes': p.notes,
    };

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Persona
///
/// A persona única da infraestrutura ImobGrowth, como uma ficha: quem é, o antes e o depois,
/// como fala e o que objeta. Pode ser gerada numa IA externa e importada.
class TriforceImobGrowthPersonasScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthPersonasScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthPersonasScreen> createState() => _PersonaState();
}

class _PersonaState extends ConsumerState<TriforceImobGrowthPersonasScreen> {
  bool _saving = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // A tela se atualiza sozinha: relê persona, mercado e workspace a cada 30 s.
    _timer = Timer.periodic(kImobAutoRefresh, (_) {
      if (!mounted || _saving) return;
      ref.invalidate(businessProvider);
      ref.invalidate(businessMarketsProvider);
      ref.invalidate(imobGrowthWorkspaceProvider);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  Future<void> _run(Future<void> Function() job, String ok) async {
    setState(() => _saving = true);
    try {
      await job();
      ref.invalidate(businessProvider);
      _snack(ok);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _savePersona(BizInfra infra, BizPersona? persona, Map<String, String> values, {String status = 'ativa'}) =>
      ref.read(businessRepositoryProvider).salvar('persona', {
        'id': persona?.id,
        'infrastructure_id': infra.id,
        'status': status,
        for (final (k, _) in kImobPersonaFields) k: values[k] ?? '',
      });

  Future<void> _edit(BizInfra infra, BizPersona? persona) async {
    await showDialog<void>(context: context, builder: (_) => PersonaDialog(persona: persona, infrastructures: [infra]));
    ref.invalidate(businessProvider);
  }

  Future<void> _import(BizInfra infra, BizPersona? persona) async {
    final result = await showImobImport<ImobPersonaImport>(
      context,
      title: 'Importar persona da IA',
      parse: ImobPersonaImport.parse,
      counts: (v) => v.counts,
      allowReplace: persona != null,
    );
    if (result == null || !mounted) return;
    final current = persona == null ? <String, String>{} : _personaValues(persona);
    final values = result.$1.applyTo(current, replace: result.$2);
    if ((values['name'] ?? '').isEmpty) values['name'] = 'Persona ${InfraWorkspaceScope.of(context).label}';
    await _run(() => _savePersona(infra, persona, values), 'Persona importada.');
  }

  Future<void> _archiveOthers(BizInfra infra, List<BizPersona> others) => _run(() async {
        for (final p in others) {
          await _savePersona(infra, p, _personaValues(p), status: 'arquivada');
        }
      }, '${others.length} persona(s) arquivada(s).');



  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessProvider);
    final data = async.valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);
    final infraCtx = watchImobInfraContext(ref, fallbackName: InfraWorkspaceScope.of(context).label);
    final market = watchImobGrowthMarket(ref);
    final focus = market == null ? null : imobFocusNiche(market);
    final active = data == null || infra == null
        ? const <BizPersona>[]
        : data.personas.where((p) => p.infrastructureId == infra.id && p.status != 'arquivada').toList();
    final persona = active.firstOrNull;
    final cfg = InfraWorkspaceScope.of(context);

    void prompt() => showImobPrompt(
          context,
          title: 'Prompt da persona do ${cfg.label}',
          prompt: buildImobPersonaPrompt(
            sector: cfg.sector,
            infraName: infraCtx.name,
            mechanism: infraCtx.mechanism,
            offer: infraCtx.offer,
            focusNiche: focus == null ? '' : '${focus.name}${focus.description.isEmpty ? '' : ' (${focus.description})'}',
          ),
        );

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.person_search_rounded, color: _kAccent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Persona', style: alnText(18, weight: FontWeight.w800))),
          if (_saving) ...[
            const SizedBox(width: 12),
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ]),
      ),
      body: async.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro ao carregar: $e', style: alnText(13, color: Colors.redAccent))),
        data: (_) {
          if (infra == null) return const ImobWorkspaceGate();
          final niches = persona == null || market == null
              ? const <MarketNiche>[]
              : MarketStructuredData.fromDetails(companyRow(market['details']))
                  .niches
                  .where((n) => n.personaIds.contains(persona.id))
                  .toList();

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (active.length > 1)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _kObjection.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _kObjection.withValues(alpha: 0.45)),
                      ),
                      child: Row(children: [
                        const Icon(Icons.info_outline_rounded, color: _kObjection),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Há ${active.length} personas ativas nesta infra; o ${cfg.label} usa uma só ("${persona!.name}"). '
                            'Arquive as outras para manter tudo alinhado.',
                            style: alnText(12.5),
                          ),
                        ),
                        TextButton(
                          onPressed: _saving ? null : () => _archiveOthers(infra, active.skip(1).toList()),
                          child: const Text('Arquivar as outras'),
                        ),
                      ]),
                    ),
                  _Hero(
                    persona: persona,
                    infraName: infra.name,
                    busy: _saving,
                    onEdit: () => _edit(infra, persona),
                    onPrompt: prompt,
                    onImport: () => _import(infra, persona),
                  ),
                  if (persona == null)
                    const _EmptyState()
                  else ...[
                    if (_hasAny([persona.mindsetPains, persona.centralProblem, persona.inactionCost,
                        persona.desires, persona.aspirations, persona.transformation]))
                      ImobChapter(
                        number: 1,
                        title: 'Do ponto A ao ponto B',
                        subtitle: 'Onde ela está hoje e para onde quer chegar',
                        color: _kBefore,
                        collapsible: true,
                        child: _BeforeAfter(persona: persona),
                      ),
                    if (_lines(persona.languageQuotes).isNotEmpty)
                      ImobChapter(
                        number: 2,
                        title: 'Como ela fala',
                        subtitle: 'Frases reais que ela diria',
                        color: _kVoice,
                        collapsible: true,
                        child: _Voice(persona: persona),
                      ),
                    if (_lines(persona.objections).isNotEmpty)
                      ImobChapter(
                        number: 3,
                        title: 'O que trava a compra',
                        subtitle: 'As objeções que aparecem antes do sim',
                        color: _kObjection,
                        collapsible: true,
                        child: _Objections(persona: persona),
                      ),
                    if (niches.isNotEmpty || persona.notes.isNotEmpty)
                      ImobChapter(
                        number: 4,
                        title: 'Onde ela aparece',
                        subtitle: 'Nichos que usam esta persona e observações',
                        color: _kAccent,
                        collapsible: true,
                        child: _Where(niches: niches, notes: persona.notes),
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

bool _hasAny(List<String> v) => v.any((e) => e.trim().isNotEmpty);

List<String> _lines(String s) => imobLines(s.replaceAll(RegExp(r'^\s*[-•*]\s*', multiLine: true), ''));

/// Quanto da ficha já está preenchido (0 a 1).
double _completeness(BizPersona p) {
  final fields = [
    p.name, p.profile, p.characteristics, p.mindsetPains, p.centralProblem, p.inactionCost,
    p.desires, p.aspirations, p.transformation, p.languageQuotes, p.objections,
  ];
  return fields.where((e) => e.trim().isNotEmpty).length / fields.length;
}

// ───────────────────────────── Hero ─────────────────────────────

class _Hero extends StatelessWidget {
  final BizPersona? persona;
  final String infraName;
  final bool busy;
  final VoidCallback onEdit, onPrompt, onImport;
  const _Hero({
    required this.persona,
    required this.infraName,
    required this.busy,
    required this.onEdit,
    required this.onPrompt,
    required this.onImport,
  });

  @override
  Widget build(BuildContext context) {
    final p = persona;
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final pct = p == null ? 0.0 : _completeness(p);
    final initials = (p?.name ?? '')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    final traits = p == null ? const <String>[] : _lines(p.characteristics);

    final ring = SizedBox(
      width: 132,
      height: 132,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: pct),
        duration: const Duration(milliseconds: 1400),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Stack(alignment: Alignment.center, children: [
          SizedBox.expand(child: CustomPaint(painter: ImobRingPainter(v))),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${(v * 100).round()}%', style: alnText(26, weight: FontWeight.w900)),
            Text('preenchida', style: alnText(10.5, color: kAlnTextSec)),
          ]),
        ]),
      ),
    );

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const ImobLiveDot(),
        Text('PERSONA DA INFRA ${infraName.toUpperCase()}',
            style: alnText(11, weight: FontWeight.w800, color: _kAccent, spacing: 1.6)),
        Text('ao vivo', style: alnText(11, color: kAlnTextSec)),
      ]),
      const SizedBox(height: 18),
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(colors: [_kAccent, _kVoice]),
            boxShadow: [BoxShadow(color: _kAccent.withValues(alpha: 0.35), blurRadius: 18)],
          ),
          child: Text(initials.isEmpty ? '?' : initials, style: alnText(20, weight: FontWeight.w900)),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: ImobGradientText(
            p?.name.isNotEmpty == true ? p!.name : 'Quem é o cliente ideal do $infraName?',
            colors: const [Colors.white, Color(0xFFBAE6FD), _kVoice],
            style: alnText(wide ? 40 : 29, weight: FontWeight.w900, spacing: -0.8).copyWith(height: 1.12),
          ),
        ),
      ]),
      if (p != null && p.profile.isNotEmpty) ...[
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Text(p.profile, style: alnText(15, color: Colors.white70).copyWith(height: 1.55)),
        ),
      ] else if (p == null) ...[
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Text(
            'A persona é uma só: ela guia a oferta, a marca, o comercial e os agentes de IA. Crie à mão ou gere com a IA e importe.',
            style: alnText(15, color: Colors.white70).copyWith(height: 1.55),
          ),
        ),
      ],
      if (traits.isNotEmpty) ...[
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in traits)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: Colors.white.withValues(alpha: 0.05),
                border: Border.all(color: kAlnBorder),
              ),
              child: Text(t, style: alnText(12, weight: FontWeight.w600)),
            ),
        ]),
      ],
      const SizedBox(height: 24),
      Wrap(spacing: 10, runSpacing: 10, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _kVoice,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          onPressed: onPrompt,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: const Text('Gerar prompt de IA'),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: _kAccent,
            side: BorderSide(color: _kAccent.withValues(alpha: 0.6)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          onPressed: busy ? null : onImport,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Importar persona'),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white70,
            side: const BorderSide(color: kAlnBorder),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          onPressed: busy ? null : onEdit,
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: Text(p == null ? 'Criar persona' : 'Editar persona'),
        ),
      ]),
    ]);

    return ImobReveal(
      child: Stack(children: [
        const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: ImobGlowPainter()))),
        Padding(
          padding: EdgeInsets.fromLTRB(0, wide ? 56 : 36, 0, wide ? 56 : 36),
          child: p == null
              ? text
              : wide
                  ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      Expanded(child: text),
                      const SizedBox(width: 40),
                      ring,
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [text, const SizedBox(height: 28), ring]),
        ),
      ]),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => ImobReveal(
        delayMs: 200,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(children: [
            Icon(Icons.person_search_rounded, size: 56, color: _kVoice.withValues(alpha: 0.8)),
            const SizedBox(height: 16),
            Text('A ficha da persona aparece aqui', style: alnText(20, weight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              'Gere o prompt, cole numa IA e importe o resultado.\nA página se atualiza sozinha assim que a persona for salva.',
              textAlign: TextAlign.center,
              style: alnText(13.5, color: kAlnTextSec).copyWith(height: 1.5),
            ),
          ]),
        ),
      );
}

// ───────────────────────────── 1 · Ponto A → Ponto B ─────────────────────────────

class _Side extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<(String, String)> items;
  const _Side({required this.title, required this.icon, required this.color, required this.items});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(22, 6, 18, 6),
        decoration: BoxDecoration(border: Border(left: BorderSide(color: color.withValues(alpha: 0.45), width: 2))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Text(title, style: alnText(18, weight: FontWeight.w900, color: color)),
          ]),
          const SizedBox(height: 16),
          for (final (label, value) in items)
            if (value.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label.toUpperCase(), style: alnText(10.5, weight: FontWeight.w800, color: color, spacing: 1.2)),
                  const SizedBox(height: 6),
                  for (final line in _lines(value))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(line, style: alnText(13.5, color: Colors.white70).copyWith(height: 1.5)),
                    ),
                ]),
              ),
          if (items.every((e) => e.$2.trim().isEmpty)) const ImobEmptyHint('Ainda não preenchido.'),
        ]),
      );
}

class _BeforeAfter extends StatelessWidget {
  final BizPersona persona;
  const _BeforeAfter({required this.persona});

  @override
  Widget build(BuildContext context) {
    final before = _Side(title: 'Hoje (Ponto A)', icon: Icons.sentiment_dissatisfied_rounded, color: _kBefore, items: [
      ('Mentalidade e dores', persona.mindsetPains),
      ('Problema central', persona.centralProblem),
      ('Custo da inação', persona.inactionCost),
    ]);
    final after = _Side(title: 'Depois (Ponto B)', icon: Icons.sentiment_very_satisfied_rounded, color: _kAfter, items: [
      ('Desejos', persona.desires),
      ('Aspirações', persona.aspirations),
      ('Transformação', persona.transformation),
    ]);
    return ImobReveal(
      child: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < 760) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            before,
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Icon(Icons.arrow_downward_rounded, color: kAlnTextSec)),
            after,
          ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: before),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(shape: BoxShape.circle, color: _kAccent.withValues(alpha: 0.15)),
              child: const Icon(Icons.arrow_forward_rounded, color: _kAccent),
            ),
          ),
          Expanded(child: after),
        ]);
      }),
    );
  }
}

// ───────────────────────────── 2 · Como ela fala ─────────────────────────────

class _Voice extends StatelessWidget {
  final BizPersona persona;
  const _Voice({required this.persona});

  @override
  Widget build(BuildContext context) {
    final quotes = _lines(persona.languageQuotes).map((q) => q.replaceAll(RegExp(r'^["“]|["”]$'), '')).toList();
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 760 ? 2 : 1;
      final w = (c.maxWidth - (cols - 1) * 16) / cols;
      return Wrap(spacing: 16, runSpacing: 16, children: [
        for (var i = 0; i < quotes.length; i++)
          ImobReveal(
            delayMs: 80 * (i % 8),
            child: Container(
              width: w,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              decoration: BoxDecoration(
                color: _kVoice.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _kVoice.withValues(alpha: 0.25)),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.format_quote_rounded, size: 26, color: _kVoice.withValues(alpha: 0.8)),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(quotes[i], style: alnText(14.5, color: Colors.white).copyWith(height: 1.5, fontStyle: FontStyle.italic)),
                  ),
                ),
              ]),
            ),
          ),
      ]);
    });
  }
}

// ───────────────────────────── 3 · Objeções ─────────────────────────────

class _Objections extends StatelessWidget {
  final BizPersona persona;
  const _Objections({required this.persona});

  @override
  Widget build(BuildContext context) {
    final items = _lines(persona.objections);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < items.length; i++)
        ImobReveal(
          delayMs: 80 * (i % 8),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 6, 18, 6),
            margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(border: Border(left: BorderSide(color: _kObjection.withValues(alpha: 0.6), width: 2))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ImobGradientText(
                '${i + 1}'.padLeft(2, '0'),
                colors: [_kObjection, _kObjection.withValues(alpha: 0.25)],
                style: alnText(26, weight: FontWeight.w900, spacing: -1),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(items[i], style: alnText(14, color: Colors.white70).copyWith(height: 1.5)),
                ),
              ),
            ]),
          ),
        ),
    ]);
  }
}

// ───────────────────────────── 4 · Onde ela aparece ─────────────────────────────

class _Where extends StatelessWidget {
  final List<MarketNiche> niches;
  final String notes;
  const _Where({required this.niches, required this.notes});

  @override
  Widget build(BuildContext context) => ImobReveal(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (niches.isNotEmpty)
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final n in niches)
                Chip(
                  avatar: Icon(n.isEmFoco ? Icons.star_rounded : Icons.hub_rounded,
                      size: 16, color: n.isEmFoco ? _kObjection : _kAccent),
                  label: Text(n.name),
                ),
            ]),
          if (notes.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Text(notes, style: alnText(13.5, color: Colors.white60).copyWith(height: 1.55)),
            ),
          ],
        ]),
      );
}
