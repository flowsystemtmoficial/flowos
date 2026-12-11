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
import 'triforce_imobgrowth_niche_common.dart';

const _kAccent = Color(0xFF0EA5E9);
const _kBefore = Color(0xFFF87171);
const _kAfter = Color(0xFF34D399);
const _kVoice = Color(0xFFA78BFA);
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
    if (result == null) return;
    final current = persona == null ? <String, String>{} : _personaValues(persona);
    final values = result.$1.applyTo(current, replace: result.$2);
    if ((values['name'] ?? '').isEmpty) values['name'] = 'Persona ImobGrowth';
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
    final infraCtx = watchImobInfraContext(ref);
    final market = watchImobGrowthMarket(ref);
    final focus = market == null ? null : imobFocusNiche(market);
    final active = data == null || infra == null
        ? const <BizPersona>[]
        : data.personas.where((p) => p.infrastructureId == infra.id && p.status != 'arquivada').toList();
    final persona = active.firstOrNull;

    void prompt() => showImobPrompt(
          context,
          title: 'Prompt da persona do ImobGrowth',
          prompt: buildImobPersonaPrompt(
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
          Flexible(child: Text('ImobGrowth · Persona', style: alnText(18, weight: FontWeight.w800))),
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
          if (persona == null) {
            return _EmptyPersona(
              busy: _saving,
              onCreate: () => _edit(infra, null),
              onPrompt: prompt,
              onImport: () => _import(infra, null),
            );
          }
          final niches = market == null
              ? const <MarketNiche>[]
              : MarketStructuredData.fromDetails(companyRow(market['details']))
                  .niches
                  .where((n) => n.personaIds.contains(persona.id))
                  .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              if (active.length > 1)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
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
                        'Há ${active.length} personas ativas nesta infra; o ImobGrowth usa uma só ("${persona.name}"). '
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
              _Header(
                persona: persona,
                infraName: infra.name,
                busy: _saving,
                onEdit: () => _edit(infra, persona),
                onPrompt: prompt,
                onImport: () => _import(infra, persona),
              ),
              const SizedBox(height: 16),
              _BeforeAfter(persona: persona),
              const SizedBox(height: 16),
              LayoutBuilder(builder: (context, c) {
                final voice = _Voice(persona: persona);
                final objections = _Objections(persona: persona);
                if (c.maxWidth < 900) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    voice,
                    const SizedBox(height: 16),
                    objections,
                  ]);
                }
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: voice),
                  const SizedBox(width: 16),
                  Expanded(child: objections),
                ]);
              }),
              if (niches.isNotEmpty || persona.notes.isNotEmpty) ...[
                const SizedBox(height: 16),
                ImobSection(
                  title: 'Onde ela aparece',
                  subtitle: 'Nichos que usam esta persona e observações',
                  icon: Icons.hub_rounded,
                  color: _kAccent,
                  onEdit: null,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (niches.isNotEmpty)
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final n in niches)
                          Chip(
                            avatar: Icon(n.isEmFoco ? Icons.star_rounded : Icons.hub_rounded,
                                size: 14, color: n.isEmFoco ? _kObjection : _kAccent),
                            label: Text(n.name),
                          ),
                      ]),
                    if (persona.notes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(persona.notes, style: alnText(12.5, color: kAlnTextSec)),
                    ],
                  ]),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

List<String> _lines(String s) => imobLines(s.replaceAll(RegExp(r'^\s*[-•*]\s*', multiLine: true), ''));

class _EmptyPersona extends StatelessWidget {
  final bool busy;
  final VoidCallback onCreate, onPrompt, onImport;
  const _EmptyPersona({required this.busy, required this.onCreate, required this.onPrompt, required this.onImport});

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [_kAccent.withValues(alpha: 0.4), _kVoice.withValues(alpha: 0.4)]),
                ),
                child: const Icon(Icons.person_rounded, size: 44, color: Colors.white),
              ),
              const SizedBox(height: 14),
              Text('Quem é o cliente ideal do ImobGrowth?', textAlign: TextAlign.center,
                  style: alnText(17, weight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(
                'A persona é uma só: ela guia a oferta, a marca, o comercial e os agentes de IA. '
                'Crie à mão ou gere com a IA e importe.',
                textAlign: TextAlign.center,
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 18),
              Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : onCreate,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Criar persona'),
                ),
                ImobAiButtons(onPrompt: onPrompt, onImport: busy ? null : onImport),
              ]),
            ]),
          ),
        ),
      );
}

class _Header extends StatelessWidget {
  final BizPersona persona;
  final String infraName;
  final bool busy;
  final VoidCallback onEdit, onPrompt, onImport;
  const _Header({
    required this.persona,
    required this.infraName,
    required this.busy,
    required this.onEdit,
    required this.onPrompt,
    required this.onImport,
  });

  @override
  Widget build(BuildContext context) {
    final initials = persona.name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    final traits = _lines(persona.characteristics);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_kAccent.withValues(alpha: 0.16), _kVoice.withValues(alpha: 0.10), kAlnSurface],
        ),
        border: Border.all(color: _kAccent.withValues(alpha: 0.4)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 76,
          height: 76,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(colors: [_kAccent, _kVoice]),
            boxShadow: [BoxShadow(color: _kAccent.withValues(alpha: 0.35), blurRadius: 18)],
          ),
          child: Text(initials.isEmpty ? '?' : initials, style: alnText(26, weight: FontWeight.w900)),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.lock_rounded, size: 11, color: _kAccent),
              const SizedBox(width: 4),
              Text('PERSONA DA INFRA ${infraName.toUpperCase()}',
                  style: alnText(10.5, weight: FontWeight.w900, color: _kAccent, spacing: 1)),
            ]),
            const SizedBox(height: 4),
            Text(persona.name, style: alnText(24, weight: FontWeight.w900)),
            if (persona.profile.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(persona.profile, style: alnText(13, color: Colors.white70)),
            ],
            if (traits.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final t in traits)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: Colors.white.withValues(alpha: 0.05),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: Text(t, style: alnText(11.5, weight: FontWeight.w600)),
                  ),
              ]),
            ],
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: busy ? null : onEdit,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Editar persona'),
              ),
              ImobAiButtons(onPrompt: onPrompt, onImport: busy ? null : onImport),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _Column extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<(String, String)> items;
  const _Column({required this.title, required this.icon, required this.color, required this.items});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Text(title, style: alnText(14, weight: FontWeight.w900, color: color)),
          ]),
          const SizedBox(height: 10),
          for (final (label, value) in items)
            if (value.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label.toUpperCase(), style: alnText(9.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 0.8)),
                  const SizedBox(height: 2),
                  Text(value, style: alnText(12.5, color: Colors.white70)),
                ]),
              ),
          if (items.every((e) => e.$2.isEmpty)) const ImobEmptyHint('Ainda não preenchido.'),
        ]),
      );
}

class _BeforeAfter extends StatelessWidget {
  final BizPersona persona;
  const _BeforeAfter({required this.persona});

  @override
  Widget build(BuildContext context) {
    final before = _Column(title: 'Hoje (Ponto A)', icon: Icons.sentiment_dissatisfied_rounded, color: _kBefore, items: [
      ('Mentalidade e dores', persona.mindsetPains),
      ('Problema central', persona.centralProblem),
      ('Custo da inação', persona.inactionCost),
    ]);
    final after = _Column(title: 'Depois (Ponto B)', icon: Icons.sentiment_very_satisfied_rounded, color: _kAfter, items: [
      ('Desejos', persona.desires),
      ('Aspirações', persona.aspirations),
      ('Transformação', persona.transformation),
    ]);
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 760) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          before,
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Icon(Icons.arrow_downward_rounded, color: kAlnTextSec),
          ),
          after,
        ]);
      }
      return IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: before),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(shape: BoxShape.circle, color: _kAccent.withValues(alpha: 0.15)),
                child: const Icon(Icons.arrow_forward_rounded, color: _kAccent),
              ),
            ),
          ),
          Expanded(child: after),
        ]),
      );
    });
  }
}

class _Voice extends StatelessWidget {
  final BizPersona persona;
  const _Voice({required this.persona});

  @override
  Widget build(BuildContext context) {
    final quotes = _lines(persona.languageQuotes).map((q) => q.replaceAll(RegExp(r'^["“]|["”]$'), '')).toList();
    return ImobSection(
      title: 'Como ela fala',
      subtitle: 'Frases reais que ela diria',
      icon: Icons.record_voice_over_rounded,
      color: _kVoice,
      onEdit: null,
      child: quotes.isEmpty
          ? const ImobEmptyHint('Sem frases ainda.')
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < quotes.length; i++)
                Align(
                  alignment: i.isEven ? Alignment.centerLeft : Alignment.centerRight,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 420),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: _kVoice.withValues(alpha: i.isEven ? 0.12 : 0.06),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(14),
                        topRight: const Radius.circular(14),
                        bottomLeft: Radius.circular(i.isEven ? 2 : 14),
                        bottomRight: Radius.circular(i.isEven ? 14 : 2),
                      ),
                    ),
                    child: Text('“${quotes[i]}”', style: alnText(12.5, color: Colors.white)),
                  ),
                ),
            ]),
    );
  }
}

class _Objections extends StatelessWidget {
  final BizPersona persona;
  const _Objections({required this.persona});

  @override
  Widget build(BuildContext context) {
    final items = _lines(persona.objections);
    return ImobSection(
      title: 'Objeções',
      subtitle: 'O que trava a compra',
      icon: Icons.block_rounded,
      color: _kObjection,
      onEdit: null,
      child: items.isEmpty
          ? const ImobEmptyHint('Sem objeções registradas.')
          : Column(children: [
              for (final o in items)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B0D13),
                    borderRadius: BorderRadius.circular(10),
                    border: Border(left: BorderSide(color: _kObjection.withValues(alpha: 0.7), width: 3)),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.pan_tool_alt_outlined, size: 15, color: _kObjection),
                    const SizedBox(width: 8),
                    Expanded(child: Text(o, style: alnText(12.5, color: Colors.white70))),
                  ]),
                ),
            ]),
    );
  }
}
