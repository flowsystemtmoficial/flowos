import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_market_map.dart';
import '../data/imob_niche_export.dart';
import '../data/imob_niche_io.dart';
import '../data/imob_niche_map.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_ai_io_dialogs.dart';
import 'imob_export_button.dart';
import 'imob_narrative_widgets.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

part 'triforce_imobgrowth_niche_map_view.dart';

const _kFocus = Color(0xFFF59E0B);
const _kGood = Color(0xFF34D399);
const _kBad = Color(0xFFF87171);
const _kAi = Color(0xFFA78BFA);
const _kIndigo = Color(0xFF818CF8);
const _kPink = Color(0xFFF472B6);

/// Triforce › … › ImobGrowth › Nichos › `nicho` (visão narrativa)
///
/// Leitura do nicho em capítulos, no mesmo espírito da tela de Mercado: hero com a nota,
/// números que contam, "por quê", radar do Niche Score, quanto pagam e como chegar neles.
/// A edição manual (Market Data, Score) fica em `.../nichos/:id/editar`.
///
/// No modo [home] (a própria tela "Nichos") mostra só o nicho em foco, sem ranking nem os outros
/// nichos, e a barra de cima traz as [actions] de trocar/criar nicho.
/// O mapeamento completo é gerado numa IA externa (prompt pronto) e importado de volta.
class TriforceImobGrowthNicheFocusScreen extends ConsumerStatefulWidget {
  final String nicheId;
  final bool home;
  final List<Widget> actions;
  const TriforceImobGrowthNicheFocusScreen({
    super.key,
    required this.nicheId,
    this.home = false,
    this.actions = const [],
  });

  @override
  ConsumerState<TriforceImobGrowthNicheFocusScreen> createState() => _NicheFocusState();
}

class _NicheFocusState extends ConsumerState<TriforceImobGrowthNicheFocusScreen> {
  /// Importação com os dados do último build: a janela do prompt pode ficar aberta enquanto a tela atualiza.
  VoidCallback _importNow = () {};

  bool _saving = false;

  String get nicheId => widget.nicheId;

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  static String _today() {
    final d = DateTime.now();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Future<void> _export(String kind, MarketNiche niche, ImobNicheMap map, String label) async {
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final msg = await exportImobDocument(
        kind,
        markdown: buildImobNicheMarkdown(niche, map, infraLabel: label, exportedAt: now),
        json: () => buildImobNicheJson(niche, map),
        fileName: (ext) => imobNicheExportFileName(niche.name, now, ext),
        title: '$label · ${niche.name}',
        copiedMessage: 'Nicho copiado como texto.',
      );
      if (msg != null) _snack(msg);
    } catch (e) {
      _snack('Falha ao exportar: ${'$e'.replaceFirst('Exception: ', '')}', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showPrompt(MarketNiche niche, String infraName) => showImobPrompt(
        context,
        title: 'Prompt do mapeamento do nicho',
        prompt: buildImobNicheMapPrompt(niche, infraName: infraName, sector: InfraWorkspaceScope.of(context).sector),
        onImport: _saving ? null : () => _importNow(),
      );

  Future<void> _import(CompanyRow market, MarketNiche niche, ImobNicheMap current) async {
    final result = await showImobImport<ImobNicheMapImport>(
      context,
      title: 'Importar mapeamento do nicho',
      parse: ImobNicheMap.fromAiText,
      counts: (v) => v.counts,
    );
    if (result == null) return;
    final (incoming, replace) = result;

    setState(() => _saving = true);
    try {
      final details = companyRow(market['details']);
      final structured = MarketStructuredData.fromDetails(details);
      var next = incoming.nicheSections.isEmpty
          ? niche
          : applyNicheJson(niche, incoming.json, incoming.nicheSections, replace: replace);
      next = next.copyWith(lastMappedAt: DateTime.now().toIso8601String());
      final merged = current.merge(incoming.map, replace: replace, atualizadoEm: _today());
      await ref.read(marketRepositoryProvider).save({
        'id': market['id'],
        'revision': market['revision'] ?? 0,
        'name': market['name'],
        'status': market['status'] ?? 'ativo',
        'details': {
          ...details,
          ...structured
              .copyWith(niches: [for (final n in structured.niches) n.id == niche.id ? next : n])
              .toDetailsFields(),
          ...merged.toDetailsFields(details, niche.id),
        },
      });
      ref.invalidate(businessMarketsProvider);
      _snack(replace ? 'Mapeamento substituído pela importação.' : 'Mapeamento mesclado com a importação.');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessMarketsProvider);
    final market = watchImobGrowthMarket(ref);
    final infraName = watchImobInfraContext(ref, fallbackName: InfraWorkspaceScope.of(context).label).name;
    final all = market == null ? <MarketNiche>[] : MarketStructuredData.fromDetails(companyRow(market['details'])).niches;
    final niche = all.where((n) => n.id == nicheId).firstOrNull;
    final ranking = [...all.where((n) => !n.isArquivado)]..sort((a, b) => b.score.totalScore.compareTo(a.score.totalScore));

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        leading: widget.home
            ? null
            : IconButton(
                tooltip: 'Voltar para Nichos',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go(infraPath(context, 'nichos')),
              ),
        title: Row(children: [
          const Icon(Icons.hub_rounded, color: kImobAccent),
          const SizedBox(width: 10),
          Flexible(child: Text(widget.home ? '${InfraWorkspaceScope.of(context).label} · Nichos' : '${InfraWorkspaceScope.of(context).label} · Nicho', style: alnText(18, weight: FontWeight.w800))),
          if (_saving) ...[
            const SizedBox(width: 12),
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ]),
        actions: [
          if (niche != null && !widget.home)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: OutlinedButton.icon(
                onPressed: () => context.push(infraPath(context, 'nichos/${niche.id}/editar')),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Editar'),
              ),
            ),
          ...widget.actions,
        ],
      ),
      body: async.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessMarketsProvider)),
        data: (_) {
          if (market == null) return const ImobWorkspaceGate();
          if (niche == null) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Nicho não encontrado.', style: alnText(14, weight: FontWeight.w700)),
                TextButton(onPressed: () => context.go(infraPath(context, 'nichos')), child: const Text('Voltar para Nichos')),
              ]),
            );
          }
          final d = niche.marketData;
          final hasMarket = d.hasContent;
          final hasScore = niche.score.evaluatedCount > 0;
          final hasWhy = niche.whyMarket.trim().isNotEmpty || niche.whyNow.trim().isNotEmpty;
          final tickets = d.tickets.where((t) => t.min.isNotEmpty || t.max.isNotEmpty || t.label.isNotEmpty).toList();
          final hasWay = [d.facilidadeEncontrar, d.facilidadeReunioes, d.potencialEconomico].any((s) => s.trim().isNotEmpty);
          final map = ImobNicheMap.fromDetails(companyRow(market['details']), niche.id);
          final empty = !hasMarket && !hasScore && !hasWhy && map.isEmpty;
          final rank = ranking.indexWhere((n) => n.id == niche.id) + 1;
          final sections = {...map.sections, 'Market Data': hasMarket, 'Niche Score': niche.score.evaluatedCount == 10};
          final completeness = sections.values.where((v) => v).length / sections.length;
          _importNow = () => _import(market, niche, map);
          void doPrompt() => _showPrompt(niche, infraName);

          var n = 0;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Hero(
                    niche: niche,
                    map: map,
                    rank: widget.home ? 0 : rank,
                    total: ranking.length,
                    completeness: completeness,
                    busy: _saving,
                    onPrompt: doPrompt,
                    onExport: empty ? null : (kind) => _export(kind, niche, map, InfraWorkspaceScope.of(context).label),
                  ),
                  if (empty)
                    _Empty(
                      onPrompt: doPrompt,
                      onEdit: () => context.push(infraPath(context, 'nichos/${niche.id}/editar')),
                    )
                  else ...[
                    if (hasMarket)
                      ImobChapter(
                        key: ValueKey('O tamanho do nicho'),
                        collapsible: true,
                        number: ++n,
                        title: 'O tamanho do nicho',
                        subtitle: d.cidadeFoco.isEmpty ? 'Os números que dizem se vale a pena' : 'Os números de ${d.cidadeFoco}',
                        color: kImobAccent,
                        child: _Numbers(d: d),
                      ),
                    if (!map.perfil.isEmpty)
                      ImobChapter(
                        key: ValueKey('Quem é o cliente'),
                        collapsible: true,
                        number: ++n,
                        title: 'Quem é o cliente',
                        subtitle: 'Quem decide, como opera e como fala do próprio problema',
                        color: kImobAccent,
                        child: _MapProfile(p: map.perfil),
                      ),
                    if (map.dores.isNotEmpty)
                      ImobChapter(
                        key: ValueKey('Onde dói'),
                        collapsible: true,
                        number: ++n,
                        title: 'Onde dói',
                        subtitle: 'As dores do nicho, quanto custam e com que frequência aparecem',
                        color: _kBad,
                        child: _MapPains(items: map.dores),
                      ),
                    if (hasWhy)
                      ImobChapter(
                        key: ValueKey('Por que este nicho, e por que agora'),
                        collapsible: true,
                        number: ++n,
                        title: 'Por que este nicho, e por que agora',
                        subtitle: 'A tese em duas frases',
                        color: _kIndigo,
                        child: _Why(why: niche.whyMarket, now: niche.whyNow),
                      ),
                    if (hasScore)
                      ImobChapter(
                        key: ValueKey('O Niche Score'),
                        collapsible: true,
                        number: ++n,
                        title: 'O Niche Score',
                        subtitle: 'Dez critérios, de 0 a 5: onde o nicho brilha e onde trava',
                        color: imobScoreColor(niche.score.totalScore),
                        child: _ScoreStory(niche: niche, reasons: map.justificativas, ranking: widget.home ? const [] : ranking),
                      ),
                    if (map.jornada.any((s) => !s.isEmpty))
                      ImobChapter(
                        key: ValueKey('A jornada e onde a IA entra'),
                        collapsible: true,
                        number: ++n,
                        title: 'A jornada e onde a IA entra',
                        subtitle: 'Toque numa etapa para ver o que acontece hoje neste nicho e onde a IA atua',
                        color: _kAi,
                        child: _MapJourney(stages: map.jornada),
                      ),
                    if (map.players.isNotEmpty)
                      ImobChapter(
                        key: ValueKey('Quem já atende este nicho'),
                        collapsible: true,
                        number: ++n,
                        title: 'Quem já atende este nicho',
                        subtitle: 'Concorrentes, pontos fortes, fracos e a brecha de cada um',
                        color: _kFocus,
                        child: _MapPlayers(items: map.players),
                      ),
                    if (map.gastosHoje.isNotEmpty)
                      ImobChapter(
                        key: ValueKey('Quanto gastam hoje'),
                        collapsible: true,
                        number: ++n,
                        title: 'Quanto gastam hoje',
                        subtitle: 'O que o nicho já paga, antes de nós',
                        color: _kFocus,
                        child: _Spend(items: map.gastosHoje),
                      ),
                    if (tickets.isNotEmpty)
                      ImobChapter(
                        key: ValueKey('Quanto vou cobrar'),
                        collapsible: true,
                        number: ++n,
                        title: 'Quanto vou cobrar',
                        subtitle: 'Os preços pretendidos e o valor de um cliente ao longo do tempo',
                        color: _kGood,
                        child: _Tickets(tickets: tickets, d: d),
                      ),
                    if (hasWay)
                      ImobChapter(
                        key: ValueKey('Como chegar neles'),
                        collapsible: true,
                        number: ++n,
                        title: 'Como chegar neles',
                        subtitle: 'Achar, abrir a conversa e mostrar o potencial',
                        color: _kPink,
                        child: _Path(d: d),
                      ),
                    if (!map.abordagem.isEmpty)
                      ImobChapter(
                        key: ValueKey('A abordagem'),
                        collapsible: true,
                        number: ++n,
                        title: 'A abordagem',
                        subtitle: 'O gancho, a primeira mensagem e o que responder quando travarem',
                        color: _kPink,
                        child: _MapApproach(a: map.abordagem),
                      ),
                    if (map.tendencias.isNotEmpty)
                      ImobChapter(
                        key: ValueKey('O que está mudando'),
                        collapsible: true,
                        number: ++n,
                        title: 'O que está mudando',
                        subtitle: 'Tendências que mexem com este nicho',
                        color: kImobAccent,
                        child: _MapTrends(items: map.tendencias),
                      ),
                    if (map.teses.values.any((v) => v.isNotEmpty))
                      ImobChapter(
                        key: ValueKey('A lógica da oportunidade'),
                        collapsible: true,
                        number: ++n,
                        title: 'A lógica da oportunidade',
                        subtitle: 'Cinco passos que explicam por que este nicho vale a aposta',
                        color: _kIndigo,
                        child: _MapTheses(teses: map.teses),
                      ),
                    if (map.fontes.isNotEmpty) _MapSources(items: map.fontes),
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

// ───────────────────────────── Animações e utilitários ─────────────────────────────

/// Valor numérico de uma string ("1.800", "3,5", "R$ 200") ou null.
double? _num(String s) {
  final m = RegExp(r'\d[\d.,]*').firstMatch(s);
  if (m == null) return null;
  var r = m.group(0)!;
  if (r.contains(',')) {
    r = r.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(r)) {
    r = r.replaceAll('.', '');
  }
  return double.tryParse(r);
}

// ───────────────────────────── Hero ─────────────────────────────

class _Hero extends StatelessWidget {
  final MarketNiche niche;
  final ImobNicheMap map;
  final int rank, total;
  final double completeness;
  final bool busy;
  final VoidCallback onPrompt;
  final void Function(String kind)? onExport;
  const _Hero({
    required this.niche,
    required this.map,
    required this.rank,
    required this.total,
    required this.completeness,
    required this.busy,
    required this.onPrompt,
    this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final score = niche.score.totalScore;
    final color = imobScoreColor(score);
    final badge = niche.isEmFoco ? _kFocus : (niche.isArquivado ? kAlnTextSec : kImobAccent);
    final badgeText = niche.isEmFoco ? 'NICHO EM FOCO' : (niche.isArquivado ? 'NICHO ARQUIVADO' : 'NICHO');

    final ring = SizedBox(
      width: 160,
      height: 160,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: score / 50),
        duration: const Duration(milliseconds: 1500),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Stack(alignment: Alignment.center, children: [
          SizedBox.expand(child: CustomPaint(painter: _RingPainter(v, color))),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${(v * 50).round()}', style: alnText(38, weight: FontWeight.w900, color: color)),
            Text(imobScoreLabel(score), style: alnText(11.5, color: kAlnTextSec)),
            Text('de 50', style: alnText(10, color: kAlnTextSec)),
          ]),
        ]),
      ),
    );

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        ImobLiveDot(badge),
        Text(badgeText, style: alnText(11, weight: FontWeight.w800, color: badge, spacing: 1.6)),
        if (rank > 0 && !niche.isArquivado)
          Text('#$rank de $total no ranking', style: alnText(11, color: kAlnTextSec)),
        Text('mapeado: ${niche.lastMappedLabel}', style: alnText(11, color: kAlnTextSec)),
        Text('mapeamento ${(completeness * 100).round()}%', style: alnText(11, weight: FontWeight.w700, color: _kGood)),
      ]),
      const SizedBox(height: 18),
      ImobGradientText(
        niche.name,
        colors: [Colors.white, const Color(0xFFFDE68A), badge],
        style: alnText(wide ? 44 : 31, weight: FontWeight.w900, spacing: -0.8).copyWith(height: 1.1),
      ),
      if (map.teseUmaLinha.isNotEmpty) ...[
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Text(map.teseUmaLinha, style: alnText(18, weight: FontWeight.w700, color: const Color(0xFFFDE68A)).copyWith(height: 1.4)),
        ),
      ],
      if (niche.description.isNotEmpty || map.resumo.isNotEmpty) ...[
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Text(
            [niche.description, map.resumo].where((e) => e.isNotEmpty).join('\n\n'),
            style: alnText(15, color: Colors.white70).copyWith(height: 1.55),
          ),
        ),
      ],
      const SizedBox(height: 24),
      Wrap(spacing: 10, runSpacing: 10, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _kAi,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          onPressed: onPrompt,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: const Text('Gerar prompt de IA'),
        ),
        ImobExportButton(onExport: onExport, busy: busy, emptyTooltip: 'Mapeie o nicho para exportar'),
      ]),
    ]);

    return ImobReveal(
      child: Stack(children: [
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _GlowPainter(badge)))),
        Padding(
          padding: EdgeInsets.fromLTRB(0, wide ? 56 : 36, 0, wide ? 56 : 36),
          child: wide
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

class _GlowPainter extends CustomPainter {
  final Color accent;
  _GlowPainter(this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset c, double r, Color color) => canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(colors: [color.withValues(alpha: 0.20), color.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: c, radius: r)),
        );
    glow(Offset(size.width * 0.12, size.height * 0.1), size.shortestSide * 0.9, accent);
    glow(Offset(size.width * 0.92, size.height * 0.6), size.shortestSide * 0.8, kImobAccent);
  }

  @override
  bool shouldRepaint(covariant _GlowPainter old) => old.accent != accent;
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color color;
  _RingPainter(this.value, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(9);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 10..color = kAlnBorder);
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: math.pi * 1.5,
          colors: [color.withValues(alpha: 0.4), color],
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value || old.color != color;
}

// ───────────────────────────── Capítulos ─────────────────────────────

class _Empty extends StatelessWidget {
  final VoidCallback onPrompt, onEdit;
  const _Empty({required this.onPrompt, required this.onEdit});

  @override
  Widget build(BuildContext context) => ImobReveal(
        delayMs: 200,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(children: [
            Icon(Icons.radar_rounded, size: 56, color: _kAi.withValues(alpha: 0.8)),
            const SizedBox(height: 16),
            Text('Este nicho ainda não foi mapeado', style: alnText(20, weight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              'Gere o prompt, cole numa IA com busca na web e importe o JSON.\n'
              'Aparecem aqui o perfil do cliente, as dores, a jornada com IA, os concorrentes, a nota e a abordagem.',
              textAlign: TextAlign.center,
              style: alnText(13.5, color: kAlnTextSec).copyWith(height: 1.5),
            ),
            const SizedBox(height: 18),
            Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _kAi, foregroundColor: Colors.black),
                onPressed: onPrompt,
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: const Text('Gerar prompt de IA'),
              ),
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Preencher à mão'),
              ),
            ]),
          ]),
        ),
      );
}

// ───────────────────────────── 1 · Números ─────────────────────────────

class _Numbers extends StatelessWidget {
  final MarketNicheMarketData d;
  const _Numbers({required this.d});

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String, String)>[
      (Icons.storefront_rounded, 'negócios no nicho', imobRange(d.numEmpresasMin, d.numEmpresasMax), ''),
      (Icons.trending_up_rounded, 'de crescimento ao ano', imobRange(d.crescimentoMin, d.crescimentoMax, suffix: '%'), ''),
      (Icons.groups_2_outlined, 'atendimentos por mês em cada negócio', imobRange(d.capacidadeMin, d.capacidadeMax), ''),
      (Icons.payments_outlined, 'de faturamento anual típico', imobRange(d.receitaMin, d.receitaMax, prefix: 'R\$ '), ''),
      (Icons.all_inclusive_rounded, 'de LTV por cliente', imobRange(d.ltvMin, d.ltvMax, prefix: 'R\$ '), ''),
    ].where((e) => e.$3 != '—').toList();
    if (items.isEmpty) return const ImobEmptyHint('Sem números mapeados ainda.');

    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 900 ? 3 : (c.maxWidth >= 560 ? 2 : 1);
      final w = c.maxWidth / cols;
      return Wrap(children: [
        for (var i = 0; i < items.length; i++)
          ImobReveal(
            delayMs: 90 * i,
            child: Container(
              width: w,
              padding: const EdgeInsets.fromLTRB(22, 6, 18, 28),
              decoration: BoxDecoration(border: Border(left: BorderSide(color: kImobAccent.withValues(alpha: 0.35), width: 2))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(items[i].$1, size: 18, color: kImobAccent.withValues(alpha: 0.8)),
                const SizedBox(height: 8),
                ImobCountUp(items[i].$3,
                    gradient: const [Colors.white, kImobAccent], style: alnText(36, weight: FontWeight.w900, spacing: -1)),
                const SizedBox(height: 4),
                Text(items[i].$2, style: alnText(13, color: Colors.white70).copyWith(height: 1.4)),
              ]),
            ),
          ),
      ]);
    });
  }
}

// ───────────────────────────── 2 · Por quê ─────────────────────────────

class _Why extends StatelessWidget {
  final String why, now;
  const _Why({required this.why, required this.now});

  @override
  Widget build(BuildContext context) {
    Widget quote(String label, String text, Color color, IconData icon) => Container(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [color.withValues(alpha: 0.14), Colors.transparent],
            ),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Text(label, style: alnText(11, weight: FontWeight.w900, color: color, spacing: 1.4)),
            ]),
            const SizedBox(height: 12),
            Text(text, style: alnText(16, weight: FontWeight.w600).copyWith(height: 1.55)),
          ]),
        );

    final cards = [
      if (why.trim().isNotEmpty) quote('POR QUE ESTE MERCADO', why.trim(), _kIndigo, Icons.public_rounded),
      if (now.trim().isNotEmpty) quote('POR QUE AGORA', now.trim(), _kFocus, Icons.bolt_rounded),
    ];
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 760 || cards.length == 1) {
        return Column(children: [
          for (final (i, card) in cards.indexed)
            Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 14), child: ImobReveal(delayMs: 100 * i, child: card)),
        ]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, card) in cards.indexed) ...[
          if (i > 0) const SizedBox(width: 16),
          Expanded(child: ImobReveal(delayMs: 100 * i, child: card)),
        ],
      ]);
    });
  }
}

// ───────────────────────────── 3 · Niche Score ─────────────────────────────

class _ScoreStory extends StatelessWidget {
  final MarketNiche niche;
  final Map<String, String> reasons;
  final List<MarketNiche> ranking;
  const _ScoreStory({required this.niche, required this.reasons, required this.ranking});

  @override
  Widget build(BuildContext context) {
    final s = niche.score;
    final values = [for (final (k, _, _) in kImobScoreCriteria) imobScoreOf(s, k)];
    final total = s.totalScore;
    final color = imobScoreColor(total);
    final order = [for (var i = 0; i < values.length; i++) i]..sort((a, b) => values[b].compareTo(values[a]));
    final strong = [for (final i in order) if (values[i] >= 4) i];
    final weak = [for (final i in order.reversed) if (values[i] > 0 && values[i] <= 2) i];

    Widget chips(String title, Color c, IconData icon, List<int> idx) => idx.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, size: 15, color: c),
                const SizedBox(width: 6),
                Text(title, style: alnText(11, weight: FontWeight.w900, color: c, spacing: 1.2)),
              ]),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final i in idx)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: c.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.withValues(alpha: 0.4)),
                    ),
                    child: Text('${kImobScoreCriteria[i].$2} · ${values[i]}/5', style: alnText(12, weight: FontWeight.w700)),
                  ),
              ]),
            ]),
          );

    final radar = SizedBox(
      width: 340,
      height: 340,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1300),
        curve: Curves.easeOutBack,
        builder: (context, t, _) => CustomPaint(
          painter: _RadarPainter(values: values, color: color, t: t, labels: [for (final c in kImobScoreCriteria) c.$2]),
        ),
      ),
    );

    final bars = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      chips('PONTOS FORTES', _kGood, Icons.thumb_up_alt_rounded, strong),
      chips('PONTOS DE ATENÇÃO', _kBad, Icons.warning_amber_rounded, weak),
      const SizedBox(height: 4),
      for (final (n, i) in order.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(
                  '${kImobScoreCriteria[i].$2}${kNicheScoreWeights[kImobScoreCriteria[i].$1] == null ? '' : ' · peso ${kNicheScoreWeights[kImobScoreCriteria[i].$1]}'}',
                  style: alnText(12.5, weight: FontWeight.w700),
                ),
              ),
              Text(values[i] == 0 ? '—' : '${values[i]}/5', style: alnText(12.5, weight: FontWeight.w900, color: imobScoreColor(values[i] * 10))),
            ]),
            const SizedBox(height: 5),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: values[i] / 5),
              duration: Duration(milliseconds: 900 + 70 * n),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 7,
                  backgroundColor: kAlnBorder,
                  color: imobScoreColor(values[i] * 10),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(kImobScoreCriteria[i].$3, style: alnText(10.5, color: kAlnTextSec)),
            if (reasons[kImobScoreCriteria[i].$1] != null) ...[
              const SizedBox(height: 3),
              Text(reasons[kImobScoreCriteria[i].$1]!, style: alnText(12, color: Colors.white70).copyWith(height: 1.4)),
            ],
          ]),
        ),
    ]);

    final compare = ranking.length > 1 ? _Compare(current: niche, ranking: ranking) : const SizedBox.shrink();

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 860;
      final body = wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              radar,
              const SizedBox(width: 40),
              Expanded(child: bars),
            ])
          : Column(children: [Center(child: radar), const SizedBox(height: 24), bars]);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('$total/50 · ${imobScoreLabel(total)} · ${s.evaluatedCount} de 10 critérios avaliados',
            style: alnText(13, weight: FontWeight.w800, color: color)),
        const SizedBox(height: 18),
        body,
        if (ranking.length > 1) ...[const SizedBox(height: 28), compare],
      ]);
    });
  }
}

/// Barras horizontais com os outros nichos, para ver onde este se posiciona.
class _Compare extends StatelessWidget {
  final MarketNiche current;
  final List<MarketNiche> ranking;
  const _Compare({required this.current, required this.ranking});

  @override
  Widget build(BuildContext context) {
    final top = ranking.take(6).toList();
    if (!top.any((n) => n.id == current.id)) top[top.length - 1] = current;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('COMPARADO COM OS OUTROS NICHOS',
          style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
      const SizedBox(height: 12),
      for (final (i, n) in top.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            SizedBox(
              width: 190,
              child: Text(n.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(12, weight: n.id == current.id ? FontWeight.w900 : FontWeight.w500,
                      color: n.id == current.id ? Colors.white : Colors.white60)),
            ),
            Expanded(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: n.score.totalScore / 50),
                duration: Duration(milliseconds: 800 + 90 * i),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: n.id == current.id ? 10 : 6,
                    backgroundColor: kAlnBorder,
                    color: n.id == current.id ? _kFocus : imobScoreColor(n.score.totalScore).withValues(alpha: 0.5),
                  ),
                ),
              ),
            ),
            SizedBox(width: 44, child: Text('${n.score.totalScore}', textAlign: TextAlign.right, style: alnText(12, weight: FontWeight.w800))),
          ]),
        ),
    ]);
  }
}

class _RadarPainter extends CustomPainter {
  final List<int> values;
  final List<String> labels;
  final Color color;
  final double t;
  _RadarPainter({required this.values, required this.color, required this.t, required this.labels});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 48;
    final n = values.length;
    Offset point(int i, double r) {
      final a = -math.pi / 2 + 2 * math.pi * i / n;
      return center + Offset(math.cos(a) * r, math.sin(a) * r);
    }

    final grid = Paint()
      ..color = kAlnBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var level = 1; level <= 5; level++) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = point(i, radius * level / 5);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path..close(), grid);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(center, point(i, radius), grid);
    }

    final k = t.clamp(0.0, 1.0);
    final shape = Path();
    for (var i = 0; i < n; i++) {
      final p = point(i, radius * values[i].clamp(0, 5) / 5 * k);
      i == 0 ? shape.moveTo(p.dx, p.dy) : shape.lineTo(p.dx, p.dy);
    }
    shape.close();
    canvas.drawPath(
      shape,
      Paint()
        ..shader = RadialGradient(colors: [color.withValues(alpha: 0.5), color.withValues(alpha: 0.12)])
            .createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawPath(shape, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2.2);
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(point(i, radius * values[i].clamp(0, 5) / 5 * k), 3.5, Paint()..color = color);
      final tp = TextPainter(
        text: TextSpan(text: labels[i], style: alnText(10, color: kAlnTextSec)),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: 2,
      )..layout(maxWidth: 84);
      final p = point(i, radius + 24);
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) =>
      old.values.toString() != values.toString() || old.color != color || old.t != t;
}

// ───────────────────────────── 4 · Gastos de hoje ─────────────────────────────

class _Spend extends StatelessWidget {
  final List<ImobNicheSpend> items;
  const _Spend({required this.items});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final g in items)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: kAlnBorder))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 14, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(g.valor.isEmpty ? '—' : g.valor, style: alnText(20, weight: FontWeight.w900, color: _kFocus)),
                Text(g.item, style: alnText(14, color: Colors.white70)),
              ]),
              if (g.fonte.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(g.fonte, style: alnText(10.5, color: kAlnTextSec)),
              ],
            ]),
          ),
      ]);
}

// ───────────────────────────── 5 · Tickets ─────────────────────────────

class _Tickets extends StatelessWidget {
  final List<MarketTicketItem> tickets;
  final MarketNicheMarketData d;
  const _Tickets({required this.tickets, required this.d});

  @override
  Widget build(BuildContext context) {
    final maxVal = tickets.map((t) => _num(t.max.isNotEmpty ? t.max : t.min) ?? 0).fold<double>(0, math.max);
    final ltv = _num(d.ltvMax.isNotEmpty ? d.ltvMax : d.ltvMin);

    final cards = [
      for (final (i, t) in tickets.indexed)
        ImobReveal(
          delayMs: 100 * i,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_kGood.withValues(alpha: 0.13), Colors.transparent],
              ),
              border: Border.all(color: _kGood.withValues(alpha: 0.3)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: _kGood.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(999)),
                child: Text(t.type.toUpperCase(), style: alnText(10, weight: FontWeight.w900, color: _kGood, spacing: 1)),
              ),
              const SizedBox(height: 12),
              ImobCountUp(imobRange(t.min, t.max, prefix: 'R\$ '),
                  gradient: const [Colors.white, _kGood], style: alnText(28, weight: FontWeight.w900, spacing: -0.5)),
              const SizedBox(height: 4),
              Text(t.label.isEmpty ? 'Serviço' : t.label, style: alnText(13, color: Colors.white70)),
              if (maxVal > 0) ...[
                const SizedBox(height: 14),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: ((_num(t.max.isNotEmpty ? t.max : t.min) ?? 0) / maxVal).clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 1100),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: v, minHeight: 5, backgroundColor: kAlnBorder, color: _kGood),
                  ),
                ),
              ],
            ]),
          ),
        ),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 900 ? 3 : (c.maxWidth >= 560 ? 2 : 1);
        final w = (c.maxWidth - (cols - 1) * 14) / cols;
        return Wrap(spacing: 14, runSpacing: 14, children: [for (final card in cards) SizedBox(width: w, child: card)]);
      }),
      if (ltv != null && ltv > 0) ...[
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF0B0D13),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kAlnBorder),
          ),
          child: Row(children: [
            const Icon(Icons.all_inclusive_rounded, color: kImobAccent),
            const SizedBox(width: 14),
            Expanded(
              child: Text.rich(TextSpan(style: alnText(13.5, color: Colors.white70).copyWith(height: 1.5), children: [
                const TextSpan(text: 'Cada cliente deste nicho vale '),
                TextSpan(
                    text: imobRange(d.ltvMin, d.ltvMax, prefix: 'R\$ '),
                    style: alnText(14, weight: FontWeight.w900, color: kImobAccent)),
                const TextSpan(text: ' ao longo da retenção.'),
              ])),
            ),
          ]),
        ),
      ],
    ]);
  }
}

// ───────────────────────────── 5 · Como chegar ─────────────────────────────

class _Path extends StatelessWidget {
  final MarketNicheMarketData d;
  const _Path({required this.d});

  @override
  Widget build(BuildContext context) {
    final steps = [
      (Icons.search_rounded, 'ACHAR', 'Onde e como encontrar', d.facilidadeEncontrar, kImobAccent),
      (Icons.handshake_outlined, 'ABRIR A CONVERSA', 'Como chegar no decisor', d.facilidadeReunioes, _kPink),
      (Icons.savings_outlined, 'MOSTRAR O POTENCIAL', 'O que ele ganha', d.potencialEconomico, _kFocus),
    ].where((s) => s.$4.trim().isNotEmpty).toList();

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 860;
      Widget step(int i) {
        final s = steps[i];
        return ImobReveal(
          delayMs: 120 * i,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: s.$5.withValues(alpha: 0.07),
              border: Border.all(color: s.$5.withValues(alpha: 0.3)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: s.$5.withValues(alpha: 0.2)),
                  child: Icon(s.$1, size: 18, color: s.$5),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(s.$2, style: alnText(11, weight: FontWeight.w900, color: s.$5, spacing: 1.3))),
                Text('${i + 1}', style: alnText(24, weight: FontWeight.w900, color: s.$5.withValues(alpha: 0.35))),
              ]),
              const SizedBox(height: 4),
              Text(s.$3, style: alnText(11.5, color: kAlnTextSec)),
              const SizedBox(height: 12),
              Text(s.$4.trim(), style: alnText(14, color: Colors.white70).copyWith(height: 1.55)),
            ]),
          ),
        );
      }

      if (!wide) {
        return Column(children: [
          for (var i = 0; i < steps.length; i++) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 14), child: step(i)),
        ]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0) const SizedBox(width: 14),
          Expanded(child: step(i)),
        ],
      ]);
    });
  }
}
