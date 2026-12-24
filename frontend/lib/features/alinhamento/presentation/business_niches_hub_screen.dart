import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business_market.dart';
import '../data/company_map.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'business_market_card.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kNicheCyan = Color(0xFF38BDF8);
const _kNicheGold = Color(0xFFFBBF24);
const _kNicheMint = Color(0xFF10B981);
const _kNichePurple = Color(0xFF8B5CF6);

class _NicheEntry {
  final CompanyRow market;
  final MarketStructuredData structured;
  final int index;
  final MarketNiche niche;

  const _NicheEntry({
    required this.market,
    required this.structured,
    required this.index,
    required this.niche,
  });

  String get marketName => '${market['name'] ?? 'Mercado'}';
  bool get marketAtivo => '${market['status'] ?? 'ativo'}' == 'ativo';
  int get scoreTotal => niche.score.totalScore;
  bool get isMapeado =>
      scoreTotal > 0 ||
      niche.opportunity.thesis.trim().isNotEmpty ||
      niche.solution.whatToSell.trim().isNotEmpty ||
      niche.marketData.hasContent;
}

/// Central unificada de todos os Nichos de todos os Mercados do INFRA IA.
class BusinessNichesHubScreen extends ConsumerStatefulWidget {
  const BusinessNichesHubScreen({super.key});

  @override
  ConsumerState<BusinessNichesHubScreen> createState() => _BusinessNichesHubScreenState();
}

class _BusinessNichesHubScreenState extends ConsumerState<BusinessNichesHubScreen> {
  final _buscaCtrl = TextEditingController();
  String _filtroStatus = 'foco'; // foco | ativos | conheco | mapeados | arquivados | todos
  String _filtroMercadoId = 'todos';
  String _ordenacao = 'foco_score'; // foco_score | score | az
  bool _saving = false;

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  Future<void> _atualizarNicho(_NicheEntry entry, MarketNiche updatedNiche) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final nextNiches = [...entry.structured.niches];
      nextNiches[entry.index] = updatedNiche;
      final nextStructured = entry.structured.copyWith(niches: nextNiches);
      final details = Map<String, dynamic>.from(companyRow(entry.market['details']));
      details.addAll(nextStructured.toDetailsFields());
      await ref.read(marketRepositoryProvider).save({
        ...entry.market,
        'details': details,
      });
      ref.invalidate(businessMarketsProvider);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _abrirNicho(
    _NicheEntry entry,
    List<CompanyRow> infras,
    List<CompanyRow> links,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MarketDetailScreen(
          initialMarket: entry.market,
          initialInfrastructures: infras,
          initialLinks: links,
          initialNicheIndex: entry.index,
        ),
      ),
    ).then((_) => ref.invalidate(businessMarketsProvider));
  }

  @override
  Widget build(BuildContext context) {
    final asyncData = ref.watch(businessMarketsProvider);

    return AlnScaffold(
      navIndex: AlnBottomNav.business,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _kNicheCyan.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kNicheCyan.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.workspaces_rounded, color: _kNicheCyan, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Nichos · Explorador de Oportunidades',
                style: alnText(18, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        color: _kNicheCyan,
        onRefresh: () async => ref.invalidate(businessMarketsProvider),
        child: asyncData.when(
          loading: () => const Center(child: CircularProgressIndicator(color: _kNicheCyan)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessMarketsProvider)),
          data: (raw) {
            final markets = companyRows(raw['markets']);
            final infras = companyRows(raw['infrastructures']);
            final links = companyRows(raw['links']);

            final todos = <_NicheEntry>[];
            for (final m in markets) {
              final structured = MarketStructuredData.fromDetails(companyRow(m['details']));
              for (int i = 0; i < structured.niches.length; i++) {
                todos.add(_NicheEntry(
                  market: m,
                  structured: structured,
                  index: i,
                  niche: structured.niches[i],
                ));
              }
            }

            final q = _buscaCtrl.text.trim().toLowerCase();
            final filtrados = todos.where((e) {
              if (_filtroMercadoId != 'todos' && '${e.market['id']}' != _filtroMercadoId) {
                return false;
              }
              final matchStatus = switch (_filtroStatus) {
                'ativos' => !e.niche.isArquivado,
                'foco' => e.niche.isEmFoco,
                'conheco' => e.niche.conhecoAlguem,
                'mapeados' => e.isMapeado,
                'arquivados' => e.niche.isArquivado,
                _ => true,
              };
              if (!matchStatus) return false;
              if (q.isNotEmpty) {
                return e.niche.name.toLowerCase().contains(q) ||
                    e.marketName.toLowerCase().contains(q) ||
                    e.niche.description.toLowerCase().contains(q) ||
                    e.niche.opportunity.thesis.toLowerCase().contains(q) ||
                    e.niche.solution.whatToSell.toLowerCase().contains(q);
              }
              return true;
            }).toList();

            switch (_ordenacao) {
              case 'score':
                filtrados.sort((a, b) => b.scoreTotal.compareTo(a.scoreTotal));
                break;
              case 'az':
                filtrados.sort((a, b) => a.niche.name.toLowerCase().compareTo(b.niche.name.toLowerCase()));
                break;
              default:
                filtrados.sort((a, b) {
                  final fa = a.niche.isEmFoco ? 0 : 1;
                  final fb = b.niche.isEmFoco ? 0 : 1;
                  if (fa != fb) return fa.compareTo(fb);
                  final ca = a.niche.conhecoAlguem ? 0 : 1;
                  final cb = b.niche.conhecoAlguem ? 0 : 1;
                  if (ca != cb) return ca.compareTo(cb);
                  return b.scoreTotal.compareTo(a.scoreTotal);
                });
            }

            final focoCount = todos.where((e) => e.niche.isEmFoco).length;
            final conhecoCount = todos.where((e) => e.niche.conhecoAlguem).length;
            final mapeadosCount = todos.where((e) => e.isMapeado).length;
            final melhorScore = todos.fold<int>(0, (m, e) => e.scoreTotal > m ? e.scoreTotal : m);

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
              children: [
                LayoutBuilder(
                  builder: (context, kpiConstraints) {
                    final cards = [
                      _kpiCard('Total de Nichos', '${todos.length}', '${markets.length} mercados', _kNicheCyan, Icons.workspaces_rounded),
                      _kpiCard('Em Foco', '$focoCount', 'Prioridades atuais', _kNicheGold, Icons.center_focus_strong_rounded),
                      _kpiCard('Conheço Alguém', '$conhecoCount', 'Acesso facilitado', _kNicheMint, Icons.handshake_rounded),
                      _kpiCard('Mapeados', '$mapeadosCount', 'Com tese, solução ou score', _kNichePurple, Icons.analytics_outlined),
                      _kpiCard('Melhor Score', '$melhorScore/50', 'Maior nota de atratividade', _kNicheGold, Icons.emoji_events_outlined),
                    ];
                    if (kpiConstraints.maxWidth >= 700) {
                      return Row(
                        children: [
                          for (var i = 0; i < cards.length; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Expanded(child: cards[i]),
                          ],
                        ],
                      );
                    }
                    final halfW = (kpiConstraints.maxWidth - 10) / 2;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final card in cards) SizedBox(width: halfW, child: card),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, c) {
                    final wide = c.maxWidth >= 780;
                    final searchField = TextField(
                      controller: _buscaCtrl,
                      onChanged: (_) => setState(() {}),
                      style: alnText(13),
                      decoration: InputDecoration(
                        hintText: 'Buscar nicho, mercado, tese ou o que vender...',
                        hintStyle: alnText(13, color: kAlnTextSec),
                        prefixIcon: const Icon(Icons.search_rounded, color: kAlnTextSec),
                        filled: true,
                        fillColor: kAlnSurface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kAlnBorder)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kAlnBorder)),
                      ),
                    );
                    final marketDropdown = Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: kAlnSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _filtroMercadoId,
                          dropdownColor: kAlnSurface,
                          style: alnText(12.5, weight: FontWeight.w600),
                          items: [
                            DropdownMenuItem(value: 'todos', child: Text('Todos os mercados (${markets.length})')),
                            for (final m in markets)
                              DropdownMenuItem(value: '${m['id']}', child: Text('${m['name']}')),
                          ],
                          onChanged: (v) => setState(() => _filtroMercadoId = v ?? 'todos'),
                        ),
                      ),
                    );
                    final sortDropdown = Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: kAlnSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _ordenacao,
                          dropdownColor: kAlnSurface,
                          style: alnText(12.5, weight: FontWeight.w600),
                          icon: const Icon(Icons.sort_rounded, size: 17, color: _kNicheCyan),
                          items: const [
                            DropdownMenuItem(value: 'foco_score', child: Text('Foco + Score')),
                            DropdownMenuItem(value: 'score', child: Text('Maior Score')),
                            DropdownMenuItem(value: 'az', child: Text('Ordem A–Z')),
                          ],
                          onChanged: (v) => setState(() => _ordenacao = v ?? 'foco_score'),
                        ),
                      ),
                    );
                    if (wide) {
                      return Row(
                        children: [
                          Expanded(child: searchField),
                          const SizedBox(width: 10),
                          marketDropdown,
                          const SizedBox(width: 10),
                          sortDropdown,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        searchField,
                        const SizedBox(height: 10),
                        Wrap(spacing: 10, runSpacing: 10, children: [marketDropdown, sortDropdown]),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (id, label) in [
                      ('ativos', 'Ativos (${todos.where((e) => !e.niche.isArquivado).length})'),
                      ('foco', '🎯 Em Foco ($focoCount)'),
                      ('conheco', '🤝 Conheço alguém ($conhecoCount)'),
                      ('mapeados', '⚡ Mapeados ($mapeadosCount)'),
                      ('arquivados', '📦 Arquivados (${todos.where((e) => e.niche.isArquivado).length})'),
                      ('todos', 'Todos (${todos.length})'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _filtroStatus == id,
                        selectedColor: _kNicheCyan.withValues(alpha: 0.24),
                        onSelected: (_) => setState(() => _filtroStatus = id),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (filtrados.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: kAlnSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.workspaces_rounded, size: 40, color: _kNicheCyan),
                        const SizedBox(height: 10),
                        Text('Nenhum nicho encontrado neste filtro', style: alnText(15, weight: FontWeight.w800)),
                      ],
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final cols = w >= 860 ? 3 : (w >= 560 ? 2 : 1);
                      const gap = 12.0;
                      final cardW = (w - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final entry in filtrados)
                            SizedBox(
                              width: cardW,
                              child: _buildNicheCard(entry, infras, links),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _kpiCard(String label, String valor, String sub, Color cor, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cor, size: 15),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: alnText(11, color: kAlnTextSec), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 4),
          Text(valor, style: alnText(19, weight: FontWeight.w900, color: cor)),
          const SizedBox(height: 2),
          Text(sub, style: alnText(10, color: kAlnTextSec.withValues(alpha: 0.8)), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildNicheCard(_NicheEntry entry, List<CompanyRow> infras, List<CompanyRow> links) {
    final n = entry.niche;
    final resumo = n.solution.whatToSell.trim().isNotEmpty
        ? n.solution.whatToSell.trim()
        : (n.opportunity.thesis.trim().isNotEmpty
            ? n.opportunity.thesis.trim()
            : n.description.trim());

    return InkWell(
      onTap: () => _abrirNicho(entry, infras, links),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _kNicheCyan.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      entry.marketName,
                      style: alnText(10, weight: FontWeight.w700, color: _kNicheCyan),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (entry.scoreTotal > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: _kNichePurple.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('${entry.scoreTotal}/50', style: alnText(10, weight: FontWeight.w800, color: const Color(0xFFC4B5FD))),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(n.name, style: alnText(14.5, weight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (resumo.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(resumo, style: alnText(11.5, color: kAlnTextSec), maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: n.conhecoAlguem ? 'Conheço alguém do ramo' : 'Marcar: conheço alguém',
                  icon: Icon(
                    n.conhecoAlguem ? Icons.handshake_rounded : Icons.handshake_outlined,
                    size: 16,
                    color: n.conhecoAlguem ? _kNicheMint : kAlnTextSec,
                  ),
                  onPressed: _saving ? null : () => _atualizarNicho(entry, n.copyWith(conhecoAlguem: !n.conhecoAlguem)),
                ),
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: n.isEmFoco ? 'Tirar de foco' : 'Colocar em foco',
                  icon: Icon(
                    n.isEmFoco ? Icons.center_focus_strong_rounded : Icons.center_focus_weak_rounded,
                    size: 16,
                    color: n.isEmFoco ? _kNicheGold : kAlnTextSec,
                  ),
                  onPressed: _saving ? null : () => _atualizarNicho(entry, n.copyWith(status: n.isEmFoco ? 'ativo' : 'foco')),
                ),
                const Spacer(),
                Text('Abrir →', style: alnText(11, weight: FontWeight.w700, color: _kNicheCyan)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
