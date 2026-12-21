import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_market_map.dart';
import '../data/imob_screen_export.dart' show imobMappingExport;
import '../data/infra_competitors.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_epic_widgets.dart';
import 'imob_export_button.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _kMarket = Color(0xFF38BDF8);
const _kCompetitors = Color(0xFFF472B6);
const _kNiches = Color(0xFFF59E0B);
const _kPains = Color(0xFFF87171);
const _kPersona = Color(0xFFA78BFA);

/// Triforce › Operação › Infraestruturas de IA › `<infra>` › Mapeamento › Visão geral
///
/// Junta mercado, concorrentes, nichos, dores e persona numa tela só. Só lê: cada
/// capítulo abre a tela onde o dado é editado.
class InfraMappingScreen extends ConsumerWidget {
  const InfraMappingScreen({super.key});

  Map<String, dynamic> _details(CompanyRow market) {
    final raw = market['details'];
    try {
      return companyRow(raw is String ? jsonDecode(raw) : raw);
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = InfraWorkspaceScope.of(context);
    final markets = ref.watch(businessMarketsProvider);
    final business = ref.watch(businessProvider);
    final market = watchImobGrowthMarket(ref);
    final data = business.valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);
    final error = (markets.valueOrNull == null ? markets.error : null) ??
        (data == null ? business.error : null);

    Widget body;
    if (error != null) {
      body = Center(child: Text('Erro ao carregar: $error', style: alnText(13, color: Colors.redAccent)));
    } else if (markets.valueOrNull == null || data == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (market == null || infra == null) {
      body = const ImobWorkspaceGate();
    } else {
      body = _Content(
        market: market,
        details: _details(market),
        persona: data.personas.where((p) => p.infrastructureId == infra.id && p.status != 'arquivada').firstOrNull,
      );
    }

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.map_rounded, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Mapeamento', style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () {
              ref.invalidate(businessProvider);
              ref.invalidate(businessMarketsProvider);
            },
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      body: body,
    );
  }
}

class _Content extends StatelessWidget {
  final CompanyRow market;
  final Map<String, dynamic> details;
  final BizPersona? persona;
  const _Content({required this.market, required this.details, required this.persona});

  @override
  Widget build(BuildContext context) {
    final cfg = InfraWorkspaceScope.of(context);
    final map = ImobMarketMap.fromDetails(details);
    final competitors = CompetitorMap.fromDetails(details).concorrentes;
    final niches = [for (final e in imobNichesOf(market)) e.$2]
      ..sort((a, b) => a.isEmFoco != b.isEmFoco
          ? (a.isEmFoco ? -1 : 1)
          : b.score.totalScore.compareTo(a.score.totalScore));
    final focus = niches.where((n) => n.isEmFoco).firstOrNull;
    final pains = focus?.painMap.pains ?? const <MarketPainItem>[];
    final loss = focus?.account.additionalContributionPerMonth ?? 0;
    final sizes = [('TAM', map.tam), ('SAM', map.sam), ('SOM', map.som)].where((s) => !s.$2.isEmpty).toList();
    final hasMarket = map.resumo.isNotEmpty ||
        map.teseUmaLinha.isNotEmpty ||
        sizes.isNotEmpty ||
        map.segmentos.isNotEmpty ||
        map.tendencias.isNotEmpty;

    void open(String sub) => context.go('${cfg.basePath}/$sub');

    // Etapas do mapeamento, na ordem do menu: (preenchida, o que falta, tela).
    final steps = [
      (hasMarket, 'Mapear o mercado', 'mercado'),
      (competitors.isNotEmpty, 'Levantar os concorrentes', 'concorrentes'),
      (focus != null, niches.isEmpty ? 'Cadastrar nichos e escolher o foco' : 'Escolher o nicho em foco', 'nichos'),
      (pains.isNotEmpty, 'Mapear as dores do nicho em foco', 'dores'),
      (persona != null, 'Definir a persona', 'personas'),
    ];
    final missing = steps.where((s) => !s.$1).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _hero(context, cfg, map, steps.length - missing.length, steps.length),
            const SizedBox(height: 16),
            _strategicLine(focus, pains.firstOrNull, loss),
            const SizedBox(height: 24),
            ImobChapter(
              number: 1,
              title: 'Mercado',
              subtitle: 'Tamanho, segmentos e para onde está indo',
              color: _kMarket,
              editLabel: 'Abrir',
              onEdit: () => open('mercado'),
              child: hasMarket ? _market(map, sizes) : const ImobEmptyHint('Mercado ainda não mapeado.'),
            ),
            ImobChapter(
              number: 2,
              title: 'Concorrentes',
              subtitle: 'Onde eles deixam brecha',
              color: _kCompetitors,
              editLabel: 'Abrir',
              onEdit: () => open('concorrentes'),
              child: competitors.isEmpty
                  ? const ImobEmptyHint('Nenhum concorrente levantado.')
                  : imobGrid([
                      for (final c in competitors)
                        _card(_kCompetitors, c.nome, [
                          ('Brecha', c.brecha),
                          ('Ponto fraco', c.fraqueza),
                          ('A partir de', c.menorPreco),
                        ]),
                    ]),
            ),
            ImobChapter(
              number: 3,
              title: 'Nichos',
              subtitle: 'O foco primeiro, depois os de maior nota',
              color: _kNiches,
              editLabel: 'Abrir',
              onEdit: () => open('nichos'),
              child: niches.isEmpty
                  ? const ImobEmptyHint('Nenhum nicho cadastrado.')
                  : imobGrid([for (final n in niches) _niche(n, () => open('nichos/${n.id}'))]),
            ),
            ImobChapter(
              number: 4,
              title: 'Dores',
              subtitle: focus == null ? 'Do nicho em foco' : 'Do nicho em foco: ${focus.name}',
              color: _kPains,
              editLabel: 'Abrir',
              onEdit: () => open('dores'),
              child: pains.isEmpty
                  ? const ImobEmptyHint('Nenhuma dor mapeada no nicho em foco.')
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      imobGrid([
                        for (final p in pains)
                          _card(_kPains, p.title, [
                            ('Quando acontece', p.moment),
                            ('Como resolve hoje', p.today),
                            ('O que se perde', p.loss),
                          ]),
                      ]),
                      if (loss > 0) ...[
                        const SizedBox(height: 14),
                        Text('Perda estimada: ${imobBrl(loss)} por mês',
                            style: alnText(18, weight: FontWeight.w900, color: _kNiches)),
                        if (focus!.painMap.premises.isNotEmpty)
                          Text(focus.painMap.premises, style: alnText(11.5, color: kAlnTextSec)),
                      ],
                    ]),
            ),
            ImobChapter(
              number: 5,
              title: 'Persona',
              subtitle: persona?.name ?? 'Quem compra',
              color: _kPersona,
              editLabel: 'Abrir',
              onEdit: () => open('personas'),
              child: persona == null
                  ? const ImobEmptyHint('Persona ainda não definida.')
                  : imobGrid([
                      for (final (title, text) in [
                        ('Problema central', persona!.centralProblem),
                        ('Desejos', persona!.desires),
                        ('Objeções', persona!.objections),
                        ('Gatilhos de compra', persona!.triggers),
                        ('Canais', persona!.channels),
                        ('Custo da inação', persona!.inactionCost),
                      ])
                        if (text.trim().isNotEmpty) _card(_kPersona, title, [('', text)]),
                    ]),
            ),
            if (missing.isNotEmpty) ...[
              Text('Próximos passos', style: alnText(20, weight: FontWeight.w900)),
              const SizedBox(height: 10),
              for (final s in missing)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(12),
                    child: ListTile(
                      leading: Icon(Icons.radio_button_unchecked_rounded, color: cfg.accent),
                      title: Text(s.$2, style: alnText(13.5, weight: FontWeight.w700)),
                      trailing: const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
                      onTap: () => open(s.$3),
                    ),
                  ),
                ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _hero(BuildContext context, InfraWorkspaceConfig cfg, ImobMarketMap map, int filled, int total) => Container(
        padding: const EdgeInsets.all(22),
        decoration: imobPanel(cfg.accent),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 24,
          runSpacing: 18,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                imobLabel('Visão estratégica do mapeamento', cfg.accent),
                const SizedBox(height: 8),
                Text(
                  map.teseUmaLinha.isEmpty ? 'A tese do mercado ainda não foi escrita.' : map.teseUmaLinha,
                  style: alnText(22, weight: FontWeight.w900).copyWith(height: 1.25),
                ),
                const SizedBox(height: 14),
                ImobDocExportButton(doc: imobMappingExport(market, persona, label: cfg.label)),
              ]),
            ),
            ImobProgressRing(
              filled: filled,
              total: total,
              caption: 'mapeado',
              colors: [cfg.accent, _kPersona],
            ),
          ],
        ),
      );

  /// Quem, onde, o que dói e quanto custa, só com o que está salvo; o que falta aparece como lacuna.
  Widget _strategicLine(MarketNiche? focus, MarketPainItem? pain, double loss) {
    TextSpan part(String? value, String gap, Color color) {
      final ok = value != null && value.trim().isNotEmpty;
      return TextSpan(
        text: ok ? value.trim() : '[$gap]',
        style: TextStyle(
          color: ok ? color : kAlnTextSec,
          fontWeight: FontWeight.w900,
          fontStyle: ok ? FontStyle.normal : FontStyle.italic,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: imobPanel(_kNiches),
      child: Text.rich(
        TextSpan(children: [
          const TextSpan(text: 'Para '),
          part(persona?.name, 'persona a definir', _kPersona),
          const TextSpan(text: ', no nicho '),
          part(focus?.name, 'nicho em foco a escolher', _kNiches),
          const TextSpan(text: ', a dor principal é '),
          part(pain?.title, 'dor a mapear', _kPains),
          const TextSpan(text: ' e a perda estimada é de '),
          part(loss > 0 ? '${imobBrl(loss)} por mês' : null, 'conta a fazer', _kNiches),
          const TextSpan(text: '.'),
        ]),
        style: alnText(16).copyWith(height: 1.6),
      ),
    );
  }

  Widget _market(ImobMarketMap map, List<(String, ImobSize)> sizes) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (map.resumo.isNotEmpty) ...[
          Text(map.resumo, style: alnText(13.5).copyWith(height: 1.5)),
          const SizedBox(height: 14),
        ],
        if (sizes.isNotEmpty) ...[
          imobGrid([for (final (name, size) in sizes) _card(_kMarket, '$name · ${size.valor}', [('', size.conta)])], min: 220),
          const SizedBox(height: 12),
        ],
        if (map.segmentos.isNotEmpty) ...[
          imobGrid([
            for (final s in map.segmentos)
              _card(_kMarket, s.nome, [
                ('Quantidade', s.quantidade),
                ('Ticket', s.ticket),
                ('Dor principal', s.dorPrincipal),
                ('Canal', s.canal),
              ]),
          ]),
          const SizedBox(height: 12),
        ],
        if (map.tendencias.isNotEmpty) _card(_kMarket, 'Tendências', [('', map.tendencias.map((t) => '• $t').join('\n'))]),
      ]);

  Widget _niche(MarketNiche n, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: imobPanel(_kNiches, border: n.isEmFoco ? 0.9 : 0.25),
          child: Row(children: [
            ImobScoreRing(total: n.score.totalScore, size: 56, showLabel: false),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (n.isEmFoco) imobLabel('Em foco', _kNiches),
                Text(n.name.isEmpty ? 'Sem nome' : n.name, style: alnText(14.5, weight: FontWeight.w800)),
                if (n.description.isNotEmpty)
                  Text(n.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
              ]),
            ),
          ]),
        ),
      );

  /// Cartão com título e pares rótulo/texto; pares vazios somem.
  Widget _card(Color color, String title, List<(String, String)> fields) => Container(
        padding: const EdgeInsets.all(14),
        decoration: imobPanel(color),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: alnText(14.5, weight: FontWeight.w800)),
          for (final (label, text) in fields)
            if (text.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              if (label.isNotEmpty) imobLabel(label, color),
              Text(text.trim(), style: alnText(12.5, color: kAlnTextSec).copyWith(height: 1.45)),
            ],
        ]),
      );
}
