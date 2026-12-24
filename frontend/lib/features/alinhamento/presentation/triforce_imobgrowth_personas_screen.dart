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
import '../data/imob_screen_export.dart';
import 'imob_export_button.dart';
import 'imob_narrative_widgets.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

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
      'triggers': p.triggers,
      'channels': p.channels,
      'communication_care': p.communicationCare,
      'notes': p.notes,
    };

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Persona
///
/// A persona única da infraestrutura ImobGrowth, como uma ficha curta: quem é, como pensa, o que
/// trava a compra, como chegar até ela, o que quer e como fala. Pode ser gerada numa IA externa e importada.
class TriforceImobGrowthPersonasScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthPersonasScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthPersonasScreen> createState() => _PersonaState();
}

class _PersonaState extends ConsumerState<TriforceImobGrowthPersonasScreen> {
  /// Importação com os dados do último build: a janela do prompt pode ficar aberta enquanto a tela atualiza.
  VoidCallback _importNow = () {};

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
          onImport: _saving ? null : () => _importNow(),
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
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessProvider)),
        data: (_) {
          if (infra == null) return const ImobWorkspaceGate();
          _importNow = () => _import(infra, persona);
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
                    doc: imobPersonaExport(infra, persona, label: cfg.label),
                    busy: _saving,
                    onEdit: () => _edit(infra, persona),
                    onPrompt: prompt,
                  ),
                  if (persona == null)
                    const _EmptyState()
                  else ...[
                    if (_hasAny([persona.mindsetPains, persona.centralProblem, persona.inactionCost]))
                      ImobChapter(
                        number: 1,
                        title: 'Mentalidade',
                        subtitle: 'Como pensa hoje e o que está em jogo',
                        color: _kBefore,
                        collapsible: true,
                        child: _Mindset(persona: persona),
                      ),
                    if (_lines(persona.objections).isNotEmpty)
                      ImobChapter(
                        number: 2,
                        title: 'O que trava a compra',
                        subtitle: 'As objeções que aparecem antes do sim',
                        color: _kObjection,
                        collapsible: true,
                        child: _Objections(persona: persona),
                      ),
                    if (_hasAny([persona.triggers, persona.channels, persona.communicationCare]))
                      ImobChapter(
                        number: 3,
                        title: 'Como chegar até a persona',
                        subtitle: 'O que faz comprar, onde encontrar e o que cuidar ao falar',
                        color: _kAccent,
                        collapsible: true,
                        child: _Outreach(persona: persona),
                      ),
                    if (_hasAny([persona.desires, persona.aspirations]))
                      ImobChapter(
                        number: 4,
                        title: 'O que quer',
                        subtitle: 'Os desejos práticos e a ambição maior',
                        color: _kAfter,
                        collapsible: true,
                        child: _Wants(persona: persona),
                      ),
                    if (_lines(persona.languageQuotes).isNotEmpty)
                      ImobChapter(
                        number: 5,
                        title: 'Como fala',
                        subtitle: 'Frases reais que diria',
                        color: _kVoice,
                        collapsible: true,
                        child: _Voice(persona: persona),
                      ),
                    if (niches.isNotEmpty || persona.notes.isNotEmpty)
                      ImobChapter(
                        number: 6,
                        title: 'Onde aparece',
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
    p.desires, p.aspirations, p.languageQuotes, p.objections, p.triggers, p.channels, p.communicationCare,
  ];
  return fields.where((e) => e.trim().isNotEmpty).length / fields.length;
}

// ───────────────────────────── Hero ─────────────────────────────

class _Hero extends StatelessWidget {
  final BizPersona? persona;
  final String infraName;
  final bool busy;
  final VoidCallback onEdit, onPrompt;
  final ImobExportDoc? doc;
  const _Hero({
    required this.persona,
    required this.infraName,
    required this.busy,
    required this.onEdit,
    required this.onPrompt,
    required this.doc,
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
        ImobDocExportButton(doc: doc),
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

// ───────────────────────────── Blocos ─────────────────────────────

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
                  if (label.isNotEmpty) ...[
                    Text(label.toUpperCase(), style: alnText(10.5, weight: FontWeight.w800, color: color, spacing: 1.2)),
                    const SizedBox(height: 6),
                  ],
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

/// Colunas lado a lado na tela larga, empilhadas na estreita.
class _Columns extends StatelessWidget {
  final List<Widget> children;
  const _Columns({required this.children});

  @override
  Widget build(BuildContext context) => ImobReveal(
        child: LayoutBuilder(builder: (context, c) {
          final narrow = c.maxWidth < 760;
          return Flex(
            direction: narrow ? Axis.vertical : Axis.horizontal,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: narrow ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
            spacing: 18,
            children: [for (final child in children) narrow ? child : Expanded(child: child)],
          );
        }),
      );
}

// ───────────────────────────── 1 · Mentalidade ─────────────────────────────

class _Mindset extends StatelessWidget {
  final BizPersona persona;
  const _Mindset({required this.persona});

  @override
  Widget build(BuildContext context) => ImobReveal(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final line in _lines(persona.mindsetPains))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Text(line, style: alnText(14, color: Colors.white70).copyWith(height: 1.55)),
              ),
            ),
          for (final (label, value) in [
            ('Problema central', persona.centralProblem),
            ('Custo da inação', persona.inactionCost),
          ])
            if (value.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '$label: ', style: alnText(13.5, weight: FontWeight.w800, color: _kBefore)),
                  TextSpan(text: _lines(value).join(' '), style: alnText(13.5).copyWith(height: 1.5)),
                ])),
              ),
        ]),
      );
}

// ───────────────────────────── 3 · Como chegar ─────────────────────────────

class _Outreach extends StatelessWidget {
  final BizPersona persona;
  const _Outreach({required this.persona});

  @override
  Widget build(BuildContext context) => _Columns(children: [
        _Side(title: 'Gatilhos', icon: Icons.bolt_rounded, color: _kAfter, items: [('', persona.triggers)]),
        _Side(title: 'Canais', icon: Icons.campaign_rounded, color: _kAccent, items: [('', persona.channels)]),
        _Side(title: 'Cuidados', icon: Icons.shield_outlined, color: _kObjection, items: [('', persona.communicationCare)]),
      ]);
}

// ───────────────────────────── 4 · O que quer ─────────────────────────────

class _Wants extends StatelessWidget {
  final BizPersona persona;
  const _Wants({required this.persona});

  @override
  Widget build(BuildContext context) => _Columns(children: [
        _Side(title: 'Desejos práticos', icon: Icons.check_circle_outline_rounded, color: _kAfter, items: [('', persona.desires)]),
        _Side(title: 'Ambição maior', icon: Icons.flag_rounded, color: _kVoice, items: [('', persona.aspirations)]),
      ]);
}

// ───────────────────────────── 5 · Como fala ─────────────────────────────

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

// ───────────────────────────── 2 · Objeções ─────────────────────────────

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

// ───────────────────────────── 6 · Onde aparece ─────────────────────────────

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
