import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'business_widgets.dart';
import 'market_editor.dart';
import 'market_links_dialog.dart';
import 'market_mentor_launch.dart';
import 'market_niche_view.dart';
import 'market_thesis_view.dart';

/// Abre a Tela Dedicada do Mercado, permitindo opcionalmente já abrir um Nicho na gaveta lateral.
Future<void> openMarketDetailScreen(
  BuildContext context, {
  required CompanyRow market,
  required List<CompanyRow> infrastructures,
  required List<CompanyRow> links,
  int? initialNicheIndex,
  int initialTabIndex = 0,
  bool openNewNiche = false,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => MarketDetailScreen(
        initialMarket: market,
        initialInfrastructures: infrastructures,
        initialLinks: links,
        initialNicheIndex: initialNicheIndex,
        initialTabIndex: initialTabIndex,
        initialOpenNewNiche: openNewNiche,
      ),
    ),
  );
}

/// Card Minimalista e Transparente de Mercado (em 3 colunas).
/// Sem links de nichos, sem receita, sem trilha Atrai..Fideliza e sem botão "Visualizar Mercado":
/// o clique direto no card abre a Tela Dedicada do Mercado.
class BusinessMarketCard extends ConsumerStatefulWidget {
  final CompanyRow market;
  final List<CompanyRow> infrastructures, links;
  final bool busy;
  final VoidCallback onRemove;

  const BusinessMarketCard({
    super.key,
    required this.market,
    required this.infrastructures,
    required this.links,
    required this.busy,
    required this.onRemove,
  });

  @override
  ConsumerState<BusinessMarketCard> createState() => _BusinessMarketCardState();
}

class _BusinessMarketCardState extends ConsumerState<BusinessMarketCard> {
  bool _hovered = false;

  Future<void> _toggleAtivo() async {
    final market = widget.market;
    final isAtivo = (market['status'] ?? 'ativo') == 'ativo';
    final nextStatus = isAtivo ? 'arquivado' : 'ativo';
    final currentRev = (market['revision'] as num?)?.toInt() ?? 0;
    final updatedRow = <String, dynamic>{
      ...market,
      'status': nextStatus,
      'revision': currentRev,
    };
    try {
      await ref.read(marketRepositoryProvider).save(updatedRow);
      ref.invalidate(businessMarketsProvider);
    } catch (_) {
      final freshData = await ref.read(marketRepositoryProvider).list();
      final freshMarkets = companyRows(freshData['markets']);
      final found = freshMarkets.where((m) => m['id'] == market['id']).toList();
      if (found.isNotEmpty) {
        final latestRev = (found.first['revision'] as num?)?.toInt() ?? currentRev;
        await ref.read(marketRepositoryProvider).save({
          ...updatedRow,
          'revision': latestRev,
        });
        ref.invalidate(businessMarketsProvider);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final market = widget.market;
    final details = companyRow(market['details']);
    final ddra = DdraScore.fromDetails(details);
    final structured = MarketStructuredData.fromDetails(details, skipNiches: true);
    final description = '${details['description'] ?? ''}'.trim();
    final nicheCount = (market['niche_count'] as num?)?.toInt() ?? structured.nicheCount;
    final isAtivo = (market['status'] ?? 'ativo') == 'ativo';
    final infraCount = market['infrastructure_count'] ?? 0;

    final accentColor = ddra.cortado
        ? const Color(0xFFEF4444)
        : (ddra.total >= 17 ? const Color(0xFF10B981) : kBizCyan);

    void openDedicated() {
      openMarketDetailScreen(
        context,
        market: market,
        infrastructures: widget.infrastructures,
        links: widget.links,
      );
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? accentColor.withValues(alpha: 0.75)
                : kAlnBorder.withValues(alpha: 0.85),
            width: _hovered ? 1.4 : 1.0,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            hoverColor: accentColor.withValues(alpha: 0.04),
            splashColor: accentColor.withValues(alpha: 0.08),
            highlightColor: Colors.transparent,
            onTap: openDedicated,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── 1. Topo: Badges de Metadados (Status + Nichos + DDRA + Seta) ──
                  Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: widget.busy ? null : _toggleAtivo,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: isAtivo
                                ? const Color(0xFF10B981).withValues(alpha: 0.16)
                                : const Color(0xFF64748B).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isAtivo
                                  ? const Color(0xFF10B981).withValues(alpha: 0.55)
                                  : const Color(0xFF64748B).withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isAtivo
                                      ? const Color(0xFF34D399)
                                      : const Color(0xFF94A3B8),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                isAtivo ? 'Ativo' : 'Arquivado',
                                style: alnText(
                                  10.5,
                                  weight: FontWeight.w700,
                                  color: isAtivo
                                      ? const Color(0xFF34D399)
                                      : const Color(0xFF94A3B8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: kBizCyan.withValues(
                              alpha: _hovered ? 0.7 : 0.4,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.layers_outlined,
                              size: 12,
                              color: kBizCyan,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$nicheCount ${nicheCount == 1 ? 'nicho' : 'nichos'}',
                              style: alnText(
                                10.5,
                                weight: FontWeight.w800,
                                color: kBizCyan,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (ddra.temNotas) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: ddra.statusCor.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            ddra.cortado ? 'CORTADA' : '${ddra.total}/20',
                            style: alnText(
                              10,
                              weight: FontWeight.w800,
                              color: ddra.statusCor,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 6),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _hovered
                              ? accentColor.withValues(alpha: 0.14)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.arrow_outward_rounded,
                          size: 15,
                          color: _hovered ? accentColor : kAlnTextSec,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // ── 1.1 Título Completo sem cortes + Infras ──
                  Text(
                    '${market['name']}',
                    maxLines: 2,
                    softWrap: true,
                    style: alnText(
                      16.5,
                      weight: FontWeight.w800,
                      color: _hovered ? accentColor : Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$infraCount infra(s) vinculada(s)',
                    style: alnText(10.5, color: kAlnTextSec),
                  ),

                  const SizedBox(height: 12),

                  // ── 2. Descrição Enxuta ──
                  Text(
                    description.isNotEmpty
                        ? description
                        : 'Clique para abrir o mercado, explorar o contexto do setor e estruturar os nichos.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(
                      12,
                      color: description.isNotEmpty
                          ? const Color(0xFFCBD5E1)
                          : kAlnTextSec,
                    ),
                  ),

                  // ── 3. Indicadores Rápidos do Contexto do Setor (se houver) ──
                  if (structured.sectorContext.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final stat in structured.sectorContext.take(3))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: kAlnBorder.withValues(alpha: 0.8),
                              ),
                            ),
                            child: RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${stat.value} ',
                                    style: alnText(
                                      10.5,
                                      weight: FontWeight.w800,
                                      color: const Color(0xFF38BDF8),
                                    ),
                                  ),
                                  TextSpan(
                                    text: stat.label,
                                    style: alnText(10, color: kAlnTextSec),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// TELA DEDICADA DO MERCADO + PAINEL LATERAL DESLIZANTE DE NICHOS
// ============================================================================

class MarketDetailScreen extends ConsumerStatefulWidget {
  final CompanyRow initialMarket;
  final List<CompanyRow> initialInfrastructures;
  final List<CompanyRow> initialLinks;
  final int? initialNicheIndex;
  final int initialTabIndex;
  final bool initialOpenNewNiche;

  const MarketDetailScreen({
    super.key,
    required this.initialMarket,
    required this.initialInfrastructures,
    required this.initialLinks,
    this.initialNicheIndex,
    this.initialTabIndex = 0,
    this.initialOpenNewNiche = false,
  });

  @override
  ConsumerState<MarketDetailScreen> createState() => _MarketDetailScreenState();
}

class _MarketDetailScreenState extends ConsumerState<MarketDetailScreen> {
  late CompanyRow _localMarket;
  bool _showThesisInline = false;
  bool _savingQuick = false;
  Timer? _autoRefreshTimer;

  // Controle do painel lateral do Nicho
  int? _activeNicheIndex;
  int _activeNicheTab = 0;
  bool _isCreatingNiche = false;
  bool _isNicheFullScreen = false;
  String _nicheFilter = 'ativos'; // 'ativos' | 'foco' | 'arquivados' | 'todos'

  bool get _isWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    _localMarket = widget.initialMarket;
    _activeNicheIndex = widget.initialNicheIndex;
    _activeNicheTab = widget.initialTabIndex;
    _isCreatingNiche = widget.initialOpenNewNiche;
    if (!_isWidgetTest) {
      _autoRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        if (mounted &&
            !_savingQuick &&
            !ref.read(businessMarketsProvider).isLoading) {
          ref.invalidate(businessMarketsProvider);
        }
      });
    }
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  CompanyRow _resolveCurrentMarket(AsyncValue<CompanyRow> asyncData) {
    final data = asyncData.valueOrNull;
    if (data != null) {
      final list = companyRows(data['markets']);
      final found = list.where((m) => m['id'] == _localMarket['id']).toList();
      if (found.isNotEmpty) {
        return found.first;
      }
    }
    return _localMarket;
  }

  List<CompanyRow> _resolveInfras(AsyncValue<CompanyRow> asyncData) {
    final data = asyncData.valueOrNull;
    if (data != null && data['infrastructures'] is List) {
      return companyRows(data['infrastructures']);
    }
    return widget.initialInfrastructures;
  }

  List<CompanyRow> _resolveLinks(AsyncValue<CompanyRow> asyncData) {
    final data = asyncData.valueOrNull;
    if (data != null && data['links'] is List) {
      return companyRows(data['links']);
    }
    return widget.initialLinks;
  }

  Future<void> _saveStructured(
    CompanyRow market,
    MarketStructuredData nextStructured,
  ) async {
    if (!mounted) return;
    setState(() => _savingQuick = true);
    try {
      final details = companyRow(market['details']);
      final nextDetails = <String, dynamic>{
        ...details,
        ...nextStructured.toDetailsFields(),
      };
      final currentRev = (market['revision'] as num?)?.toInt() ?? 0;
      final updatedRow = <String, dynamic>{
        ...market,
        'revision': currentRev,
        'name': market['name'],
        'details': nextDetails,
        'status': market['status'] ?? 'ativo',
      };
      if (mounted) {
        setState(() {
          _localMarket = <String, dynamic>{
            ...updatedRow,
            'revision': currentRev + 1,
          };
        });
      }
      try {
        if (!mounted) return;
        await ref.read(marketRepositoryProvider).save(updatedRow);
      } catch (_) {
        if (!mounted) return;
        // Se a revisão mudou no banco em paralelo, sincroniza a revisão atual e salva novamente
        final freshData = await ref.read(marketRepositoryProvider).list();
        final freshMarkets = companyRows(freshData['markets']);
        final found = freshMarkets
            .where((m) => m['id'] == market['id'])
            .toList();
        if (found.isNotEmpty) {
          final latestRev = (found.first['revision'] as num?)?.toInt() ?? currentRev;
          final retryRow = <String, dynamic>{
            ...updatedRow,
            'revision': latestRev,
          };
          if (!mounted) return;
          await ref.read(marketRepositoryProvider).save(retryRow);
          if (mounted) {
            setState(() {
              _localMarket = <String, dynamic>{
                ...retryRow,
                'revision': latestRev + 1,
              };
            });
          }
        }
      }
      if (mounted) {
        ref.invalidate(businessMarketsProvider);
      }
    } finally {
      if (mounted) setState(() => _savingQuick = false);
    }
  }

  Future<void> _promptAddSectorStat(
    CompanyRow market,
    MarketStructuredData structured,
  ) async {
    final valCtrl = TextEditingController();
    final labelCtrl = TextEditingController();
    final added = await showDialog<MarketSectorStat>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(
          'Adicionar contexto do setor',
          style: alnText(15, weight: FontWeight.w700),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: valCtrl,
                decoration: const InputDecoration(
                  labelText: 'Número / Indicador em destaque',
                  hintText: 'Ex.: +500 mil, +70 mil, +90 mil, 30%',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: labelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Contexto / Descrição do indicador',
                  hintText:
                      'Ex.: clínicas e consultórios, de no-show médio na agenda',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (valCtrl.text.trim().isEmpty ||
                  labelCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(
                ctx,
                MarketSectorStat(
                  value: valCtrl.text.trim(),
                  label: labelCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    if (added != null) {
      await _saveStructured(
        market,
        structured.copyWith(sectorContext: [...structured.sectorContext, added]),
      );
    }
  }

  Future<void> _promptAddStageItem(
    CompanyRow market,
    MarketStructuredData structured,
    MarketValueChainStage stage,
  ) async {
    final itemCtrl = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(
          'Adicionar em ${stage.title}',
          style: alnText(15, weight: FontWeight.w700),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: TextField(
            controller: itemCtrl,
            decoration: InputDecoration(
              labelText:
                  'Item de ${stage.title} (ou vários separados por · ou vírgula)',
              hintText: 'Ex.: ${stage.joinedItems}',
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (itemCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, itemCtrl.text.trim());
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    if (added != null) {
      final parts = added
          .split(RegExp(r'[·,;]+'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final nextChain = structured.valueChain.map((s) {
        if (s.key == stage.key) {
          return s.copyWith(items: [...s.items, ...parts]);
        }
        return s;
      }).toList();
      await _saveStructured(
        market,
        structured.copyWith(valueChain: nextChain),
      );
    }
  }

  Future<void> _removeStageItem(
    CompanyRow market,
    MarketStructuredData structured,
    MarketValueChainStage stage,
    int itemIndex,
  ) async {
    final nextItems = [...stage.items];
    if (itemIndex >= 0 && itemIndex < nextItems.length) {
      nextItems.removeAt(itemIndex);
    }
    final nextChain = structured.valueChain.map((s) {
      if (s.key == stage.key) {
        return s.copyWith(items: nextItems);
      }
      return s;
    }).toList();
    await _saveStructured(
      market,
      structured.copyWith(valueChain: nextChain),
    );
  }

  void _openNicheInLateral({int? index, int tabIndex = 0, bool isNew = false}) {
    setState(() {
      if (isNew) {
        _isCreatingNiche = true;
        _activeNicheIndex = null;
        _activeNicheTab = tabIndex;
      } else {
        _isCreatingNiche = false;
        _activeNicheIndex = index;
        _activeNicheTab = tabIndex;
      }
    });
  }

  void _closeLateral() {
    setState(() {
      _activeNicheIndex = null;
      _isCreatingNiche = false;
      _isNicheFullScreen = false;
    });
  }

  Future<void> _handleSaveLateralNiche(
    CompanyRow market,
    MarketStructuredData structured,
    MarketNiche savedNiche,
  ) async {
    if (!mounted) return;
    final updatedNiches = [...structured.niches];
    int nextIndex;
    if (!_isCreatingNiche &&
        _activeNicheIndex != null &&
        _activeNicheIndex! >= 0 &&
        _activeNicheIndex! < updatedNiches.length) {
      updatedNiches[_activeNicheIndex!] = savedNiche;
      nextIndex = _activeNicheIndex!;
    } else {
      updatedNiches.add(savedNiche);
      nextIndex = updatedNiches.length - 1;
    }

    await _saveStructured(market, structured.copyWith(niches: updatedNiches));
    if (mounted) {
      setState(() {
        _isCreatingNiche = false;
        _activeNicheIndex = nextIndex;
      });
    }
  }

  Future<void> _openLinkInfrasDialog(
    BuildContext context,
    CompanyRow market,
    List<CompanyRow> allInfras,
    Set<dynamic> linkedIds,
  ) async {
    final marketId = market['id'];
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text(
            'Vincular infraestruturas ao mercado',
            style: alnText(16, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 480,
            child: allInfras.isEmpty
                ? Text(
                    'Nenhuma infraestrutura cadastrada ainda.',
                    style: alnText(13, color: kAlnTextSec),
                  )
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final infra in allInfras)
                        CheckboxListTile(
                          value: linkedIds.contains(infra['id']),
                          onChanged: (v) async {
                            final nextVal = v == true;
                            setDialogState(() {
                              if (nextVal) {
                                linkedIds.add(infra['id']);
                              } else {
                                linkedIds.remove(infra['id']);
                              }
                            });
                            try {
                              await ref
                                  .read(marketRepositoryProvider)
                                  .link(marketId, infra['id'], nextVal);
                              ref.invalidate(businessMarketsProvider);
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Erro ao vincular: $e')),
                                );
                              }
                            }
                          },
                          title: Text(
                            '${infra['name']}',
                            style: alnText(13.5, weight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            [
                              if ('${infra['niche'] ?? ''}'.isNotEmpty)
                                'Nicho: ${infra['niche']}',
                              if ('${infra['market'] ?? ''}'.isNotEmpty)
                                'Mercado: ${infra['market']}',
                            ].join(' · '),
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                        ),
                    ],
                  ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Concluído'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncMarkets = ref.watch(businessMarketsProvider);
    final market = _resolveCurrentMarket(asyncMarkets);
    final infrastructures = _resolveInfras(asyncMarkets);
    final links = _resolveLinks(asyncMarkets);

    final details = companyRow(market['details']);
    final ddra = DdraScore.fromDetails(details);
    final structured = MarketStructuredData.fromDetails(details);
    final description = '${details['description'] ?? ''}'.trim();
    final nicheCount = structured.nicheCount;
    final linkedInfras = links
        .where((l) => l['market_id'] == market['id'])
        .map((l) => l['infrastructure_id'])
        .toSet();

    final hasValidActiveNiche = !_isCreatingNiche &&
        _activeNicheIndex != null &&
        _activeNicheIndex! >= 0 &&
        _activeNicheIndex! < structured.niches.length;
    final isLateralOpen = _isCreatingNiche || hasValidActiveNiche;

    final MarketNiche? currentLateralNiche = _isCreatingNiche
        ? MarketNiche.createDefault(name: '')
        : (hasValidActiveNiche ? structured.niches[_activeNicheIndex!] : null);

    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.business),
      // ── Top Bar Executiva da Tela Dedicada do Mercado ──
      appBar: AppBar(
          backgroundColor: kAlnSurface,
          elevation: 0,
          leadingWidth: 132,
          leading: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_rounded, size: 17),
              label: const Text('Mercados', maxLines: 1, softWrap: false),
            ),
          ),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  '${market['name']}',
                  overflow: TextOverflow.ellipsis,
                  style: alnText(18, weight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: kBizCyan.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kBizCyan.withValues(alpha: 0.45)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.layers_outlined,
                      size: 13,
                      color: kBizCyan,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$nicheCount ${nicheCount == 1 ? 'nicho' : 'nichos'}',
                      style: alnText(
                        11,
                        weight: FontWeight.w800,
                        color: kBizCyan,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _openLinkInfrasDialog(
                  context,
                  market,
                  infrastructures,
                  linkedInfras,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.hub_rounded,
                        size: 13,
                        color: Color(0xFF38BDF8),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${linkedInfras.length} ${linkedInfras.length == 1 ? 'infra' : 'infras'}',
                        style: alnText(
                          11,
                          weight: FontWeight.w800,
                          color: const Color(0xFF38BDF8),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.add_link_rounded,
                        size: 12,
                        color: Color(0xFF38BDF8),
                      ),
                    ],
                  ),
                ),
              ),
              if (ddra.temNotas) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: ddra.statusCor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: ddra.statusCor.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    ddra.cortado ? 'CORTADA' : '${ddra.total}/20 pts',
                    style: alnText(
                      11,
                      weight: FontWeight.w700,
                      color: ddra.statusCor,
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: _savingQuick
                  ? null
                  : () async {
                      final isCurrentlyAtivo =
                          (market['status'] ?? 'ativo') == 'ativo';
                      final nextStatus =
                          isCurrentlyAtivo ? 'arquivado' : 'ativo';
                      final currentRev =
                          (market['revision'] as num?)?.toInt() ?? 0;
                      final updated = <String, dynamic>{
                        ...market,
                        'status': nextStatus,
                        'revision': currentRev,
                      };
                      setState(() {
                        _localMarket = <String, dynamic>{
                          ...updated,
                          'revision': currentRev + 1,
                        };
                      });
                      try {
                        await ref.read(marketRepositoryProvider).save(updated);
                        ref.invalidate(businessMarketsProvider);
                      } catch (_) {
                        final fresh =
                            await ref.read(marketRepositoryProvider).list();
                        final list = companyRows(fresh['markets']);
                        final found = list
                            .where((m) => m['id'] == market['id'])
                            .toList();
                        if (found.isNotEmpty) {
                          final latestRev =
                              (found.first['revision'] as num?)?.toInt() ??
                              currentRev;
                          await ref.read(marketRepositoryProvider).save({
                            ...updated,
                            'revision': latestRev,
                          });
                          ref.invalidate(businessMarketsProvider);
                        }
                      }
                    },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: (market['status'] ?? 'ativo') == 'ativo'
                      ? const Color(0xFF10B981).withValues(alpha: 0.18)
                      : const Color(0xFF64748B).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: (market['status'] ?? 'ativo') == 'ativo'
                        ? const Color(0xFF10B981).withValues(alpha: 0.6)
                        : const Color(0xFF64748B).withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (market['status'] ?? 'ativo') == 'ativo'
                            ? const Color(0xFF10B981)
                            : const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      (market['status'] ?? 'ativo') == 'ativo'
                          ? 'Ativo'
                          : 'Inativo',
                      style: alnText(
                        11,
                        weight: FontWeight.w700,
                        color: (market['status'] ?? 'ativo') == 'ativo'
                            ? const Color(0xFF34D399)
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => _openLinkInfrasDialog(
                context,
                market,
                infrastructures,
                linkedInfras,
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF38BDF8), width: 1),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(
                Icons.hub_rounded,
                size: 14,
                color: Color(0xFF38BDF8),
              ),
              label: Text(
                'Infraestruturas (${linkedInfras.length})',
                style: alnText(
                  11,
                  weight: FontWeight.w700,
                  color: const Color(0xFF38BDF8),
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () =>
                  setState(() => _showThesisInline = !_showThesisInline),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF6366F1), width: 1),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                visualDensity: VisualDensity.compact,
              ),
              icon: Icon(
                _showThesisInline
                    ? Icons.visibility_off_outlined
                    : Icons.alt_route_rounded,
                size: 14,
                color: const Color(0xFF818CF8),
              ),
              label: Text(
                _showThesisInline ? 'Ocultar Tese' : 'Tese (1 a 5)',
                style: alnText(
                  11,
                  weight: FontWeight.w700,
                  color: const Color(0xFF818CF8),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Analisar com Mentor',
              onPressed: () => launchMarketMentor(context, market),
              icon: const Icon(
                Icons.auto_awesome_outlined,
                size: 18,
                color: Color(0xFF818CF8),
              ),
            ),
            IconButton(
              tooltip: 'Editar mercado',
              onPressed: () => editBusinessMarket(context, market),
              icon: const Icon(Icons.edit_outlined, size: 18),
            ),
            IconButton(
              tooltip: 'Excluir mercado',
              onPressed: _savingQuick
                  ? null
                  : () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: kAlnSurface,
                          title: Text('Excluir mercado', style: alnText(16, weight: FontWeight.w800)),
                          content: Text(
                            'Deseja excluir "${market['name']}" e todos os seus nichos?',
                            style: alnText(13, color: kAlnTextSec),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('Cancelar'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: const Text('Excluir'),
                            ),
                          ],
                        ),
                      );
                      if (ok != true) return;
                      await ref.read(marketRepositoryProvider).remove(market);
                      ref.invalidate(businessMarketsProvider);
                      if (context.mounted) Navigator.of(context).pop();
                    },
              icon: const Icon(
                Icons.delete_outline,
                size: 18,
                color: Color(0xFFF87171),
              ),
            ),
            const SizedBox(width: 8),
          ],
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, color: kAlnBorder),
          ),
        ),

        // ── Corpo Master-Detail: Mercado à esquerda + Gaveta Lateral do Nicho à direita ──
        body: LayoutBuilder(
          builder: (context, constraints) {
            final isWideScreen = constraints.maxWidth >= 920;

            final marketMainContent = SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── Subheader com descrição do mercado ──
                      if (description.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: kAlnBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.compass_calibration_outlined,
                                size: 18,
                                color: kBizCyan,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  description,
                                  style: alnText(
                                    13,
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // ── Visualização Rápida: Linha de Raciocínio (1 a 5) ──
                      if (_showThesisInline) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(
                                0xFF6366F1,
                              ).withValues(alpha: 0.4),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.alt_route_rounded,
                                    color: Color(0xFF818CF8),
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'LINHA DE RACIOCÍNIO ESTRATÉGICO',
                                      style: alnText(
                                        12,
                                        weight: FontWeight.w800,
                                        color: const Color(0xFF818CF8),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.open_in_new,
                                      size: 16,
                                      color: Colors.white70,
                                    ),
                                    tooltip: 'Visualizar em tela cheia',
                                    onPressed: () =>
                                        showMarketThesisDialog(context, market),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.close,
                                      size: 16,
                                      color: Colors.white70,
                                    ),
                                    tooltip: 'Ocultar',
                                    onPressed: () => setState(
                                      () => _showThesisInline = false,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              MarketThesisTimeline(
                                market: market,
                                compact: true,
                              ),
                            ],
                          ),
                        ),
                      ],

                      // ── 1. CONTEXTO DO SETOR ──
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: kAlnBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.bar_chart_rounded,
                                      size: 17,
                                      color: Color(0xFF38BDF8),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'CONTEXTO DO SETOR',
                                      style: alnText(
                                        11.5,
                                        weight: FontWeight.w800,
                                        color: const Color(0xFF38BDF8),
                                      ),
                                    ),
                                  ],
                                ),
                                TextButton.icon(
                                  onPressed: _savingQuick
                                      ? null
                                      : () => _promptAddSectorStat(
                                          market,
                                          structured,
                                        ),
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                  ),
                                  icon: const Icon(Icons.add, size: 14),
                                  label: Text(
                                    'Adicionar contexto',
                                    style: alnText(
                                      11,
                                      weight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (structured.sectorContext.isEmpty)
                              InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: _savingQuick
                                    ? null
                                    : () => _promptAddSectorStat(
                                        market,
                                        structured,
                                      ),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: kAlnBorder.withValues(alpha: 0.7),
                                    ),
                                  ),
                                  child: Text(
                                    'Nenhum indicador do setor cadastrado. Clique para adicionar números e indicadores deste mercado.',
                                    style: alnText(11.5, color: kAlnTextSec),
                                  ),
                                ),
                              )
                            else
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (
                                    int i = 0;
                                    i < structured.sectorContext.length;
                                    i++
                                  )
                                    Container(
                                      constraints: const BoxConstraints(
                                        minWidth: 145,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: const Color(
                                            0xFF38BDF8,
                                          ).withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                structured
                                                    .sectorContext[i]
                                                    .value,
                                                style: alnText(
                                                  18,
                                                  weight: FontWeight.w900,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                structured
                                                    .sectorContext[i]
                                                    .label,
                                                style: alnText(
                                                  11,
                                                  color: kAlnTextSec,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(width: 8),
                                          InkWell(
                                            onTap: _savingQuick
                                                ? null
                                                : () {
                                                    final next = [
                                                      ...structured
                                                          .sectorContext,
                                                    ]..removeAt(i);
                                                    _saveStructured(
                                                      market,
                                                      structured.copyWith(
                                                        sectorContext: next,
                                                      ),
                                                    );
                                                  },
                                            child: const Icon(
                                              Icons.close,
                                              size: 14,
                                              color: Colors.white38,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ── 2. ONDE A IA ENTRA NA JORNADA (Atrai · Captura · Converte · Entrega · Fideliza) ──
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: kAlnBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.timeline_rounded,
                                  size: 17,
                                  color: Color(0xFF818CF8),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'ONDE A IA ENTRA NA JORNADA (ATRAI · CAPTURA · CONVERTE · ENTREGA · FIDELIZA)',
                                    style: alnText(
                                      11.5,
                                      weight: FontWeight.w800,
                                      color: const Color(0xFF818CF8),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            LayoutBuilder(
                              builder: (context, jConstraints) {
                                final isWideJourney = jConstraints.maxWidth >= 880;
                                final cols = isWideJourney ? 5 : 1;
                                const gap = 10.0;
                                final colW = isWideJourney
                                    ? (jConstraints.maxWidth - gap * (cols - 1)) / cols
                                    : jConstraints.maxWidth;
                                const stageColors = [
                                  Color(0xFF38BDF8),
                                  Color(0xFF818CF8),
                                  Color(0xFF10B981),
                                  Color(0xFFF59E0B),
                                  Color(0xFFF472B6),
                                ];
                                return Wrap(
                                  spacing: gap,
                                  runSpacing: gap,
                                  children: [
                                    for (int sIdx = 0; sIdx < structured.valueChain.length; sIdx++) ...[
                                      Builder(
                                        builder: (context) {
                                          final stage = structured.valueChain[sIdx];
                                          final stageColor = stageColors[sIdx % stageColors.length];
                                          return Container(
                                            width: colW,
                                            constraints: isWideJourney
                                                ? const BoxConstraints(minHeight: 132)
                                                : const BoxConstraints(),
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: stageColor.withValues(alpha: 0.05),
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: stageColor.withValues(alpha: 0.35),
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                      alignment: Alignment.center,
                                                      decoration: BoxDecoration(
                                                        color: stageColor.withValues(alpha: 0.2),
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        '0${sIdx + 1}',
                                                        style: alnText(10, weight: FontWeight.w900, color: stageColor),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Expanded(
                                                      child: Text(
                                                        stage.title,
                                                        style: alnText(12.5, weight: FontWeight.w800, color: Colors.white),
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                    InkWell(
                                                      onTap: _savingQuick
                                                          ? null
                                                          : () => _promptAddStageItem(market, structured, stage),
                                                      borderRadius: BorderRadius.circular(5),
                                                      child: Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                                        decoration: BoxDecoration(
                                                          color: stageColor.withValues(alpha: 0.2),
                                                          borderRadius: BorderRadius.circular(5),
                                                          border: Border.all(color: stageColor.withValues(alpha: 0.5)),
                                                        ),
                                                        child: Text(
                                                          '+',
                                                          style: alnText(12, weight: FontWeight.w900, color: stageColor),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 10),
                                                if (stage.items.isEmpty)
                                                  InkWell(
                                                    onTap: _savingQuick
                                                        ? null
                                                        : () => _promptAddStageItem(market, structured, stage),
                                                    child: Text(
                                                      'Clique em + para adicionar',
                                                      style: alnText(11, color: kAlnTextSec),
                                                    ),
                                                  )
                                                else
                                                  Wrap(
                                                    spacing: 6,
                                                    runSpacing: 6,
                                                    children: [
                                                      for (int itemIdx = 0; itemIdx < stage.items.length; itemIdx++)
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                                          decoration: BoxDecoration(
                                                            color: Colors.black.withValues(alpha: 0.22),
                                                            borderRadius: BorderRadius.circular(999),
                                                            border: Border.all(color: stageColor.withValues(alpha: 0.4)),
                                                          ),
                                                          child: Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              Flexible(
                                                                child: Text(
                                                                  stage.items[itemIdx],
                                                                  style: alnText(11, color: const Color(0xFFE2E8F0)),
                                                                ),
                                                              ),
                                                              const SizedBox(width: 5),
                                                              InkWell(
                                                                onTap: _savingQuick
                                                                    ? null
                                                                    : () => _removeStageItem(market, structured, stage, itemIdx),
                                                                child: const Icon(Icons.close, size: 12, color: Colors.white54),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ── 3. NICHOS DO MERCADO (Abre na lateral!) ──
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: kBizCyan.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.hub_outlined,
                                      size: 17,
                                      color: kBizCyan,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'NICHOS DO MERCADO ($nicheCount)',
                                      style: alnText(
                                        11.5,
                                        weight: FontWeight.w800,
                                        color: kBizCyan,
                                      ),
                                    ),
                                  ],
                                ),
                                FilledButton.tonalIcon(
                                  onPressed: _savingQuick
                                      ? null
                                      : () => _openNicheInLateral(isNew: true),
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                  ),
                                  icon: const Icon(Icons.add, size: 15),
                                  label: Text(
                                    'Adicionar nicho',
                                    style: alnText(
                                      11.5,
                                      weight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (structured.niches.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Builder(
                                builder: (context) {
                                  final focoCount = structured.niches.where((n) => n.isEmFoco).length;
                                  final conhecoCount = structured.niches.where((n) => n.conhecoAlguem).length;
                                  final arquivadosCount = structured.niches.where((n) => n.isArquivado).length;
                                  final ativosCount = structured.niches.length - arquivadosCount;
                                  final temNaoFocadosAtivos =
                                      focoCount > 0 && structured.niches.any((n) => !n.isEmFoco && !n.isArquivado);

                                  return Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      for (final (id, label) in [
                                        ('ativos', 'Ativos ($ativosCount)'),
                                        ('foco', '🎯 Em Foco ($focoCount)'),
                                        ('conheco', '🤝 Conheço alguém ($conhecoCount)'),
                                        ('arquivados', '📦 Arquivados ($arquivadosCount)'),
                                        ('todos', 'Todos (${structured.niches.length})'),
                                      ])
                                        ChoiceChip(
                                          selected: _nicheFilter == id,
                                          label: Text(label, style: alnText(11, weight: FontWeight.w700)),
                                          visualDensity: VisualDensity.compact,
                                          onSelected: (_) => setState(() => _nicheFilter = id),
                                        ),
                                      if (temNaoFocadosAtivos)
                                        ActionChip(
                                          avatar: const Icon(Icons.archive_outlined, size: 14, color: Color(0xFFFBBF24)),
                                          label: Text(
                                            'Arquivar não-focados',
                                            style: alnText(11, weight: FontWeight.w700, color: const Color(0xFFFBBF24)),
                                          ),
                                          visualDensity: VisualDensity.compact,
                                          onPressed: _savingQuick
                                              ? null
                                              : () {
                                                  final next = [
                                                    for (final n in structured.niches)
                                                      n.isEmFoco ? n : n.copyWith(status: 'arquivado'),
                                                  ];
                                                  _saveStructured(market, structured.copyWith(niches: next));
                                                },
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ],
                            const SizedBox(height: 12),
                            if (structured.niches.isEmpty)
                              InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: _savingQuick
                                    ? null
                                    : () => _openNicheInLateral(isNew: true),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: kAlnBorder.withValues(alpha: 0.7),
                                    ),
                                  ),
                                  child: Text(
                                    'Nenhum nicho adicionado ainda. Clique em "Adicionar nicho" para abrir o painel lateral vazio e mapear Oportunidade, Solução e A conta.',
                                    style: alnText(12, color: kAlnTextSec),
                                  ),
                                ),
                              )
                            else
                              LayoutBuilder(
                                builder: (context, nicheConstraints) {
                                  final isTwoCols = nicheConstraints.maxWidth >= 540;
                                  const spacing = 12.0;
                                  final cardWidth = isTwoCols
                                      ? (nicheConstraints.maxWidth - spacing) / 2
                                      : nicheConstraints.maxWidth;

                                  final indicesFiltrados = <int>[
                                    for (int i = 0; i < structured.niches.length; i++)
                                      if (_nicheFilter == 'todos' ||
                                          (_nicheFilter == 'ativos' && !structured.niches[i].isArquivado) ||
                                          (_nicheFilter == 'foco' && structured.niches[i].isEmFoco) ||
                                          (_nicheFilter == 'conheco' && structured.niches[i].conhecoAlguem) ||
                                          (_nicheFilter == 'arquivados' && structured.niches[i].isArquivado))
                                        i,
                                  ]..sort((a, b) {
                                      final fa = structured.niches[a].isEmFoco ? 0 : 1;
                                      final fb = structured.niches[b].isEmFoco ? 0 : 1;
                                      return fa.compareTo(fb);
                                    });

                                  if (indicesFiltrados.isEmpty) {
                                    return Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: kAlnBorder.withValues(alpha: 0.6)),
                                      ),
                                      child: Text(
                                        'Nenhum nicho neste filtro.',
                                        style: alnText(12, color: kAlnTextSec),
                                      ),
                                    );
                                  }

                                  return Wrap(
                                    spacing: spacing,
                                    runSpacing: spacing,
                                    children: [
                                      for (final i in indicesFiltrados)
                                        SizedBox(
                                          width: cardWidth,
                                          child: Builder(
                                            builder: (ctx) {
                                              final niche = structured.niches[i];
                                              final isSelected =
                                                  !_isCreatingNiche &&
                                                  _activeNicheIndex == i;
                                              final focoColor = const Color(0xFFFBBF24);

                                              return Opacity(
                                                opacity: niche.isArquivado ? 0.62 : 1.0,
                                                child: InkWell(
                                                  borderRadius: BorderRadius.circular(
                                                    12,
                                                  ),
                                                  onTap: () => _openNicheInLateral(
                                                    index: i,
                                                    tabIndex: 0,
                                                  ),
                                                  child: AnimatedContainer(
                                                    duration: const Duration(
                                                      milliseconds: 180,
                                                    ),
                                                    padding: const EdgeInsets.all(14),
                                                    decoration: BoxDecoration(
                                                      color: niche.isEmFoco
                                                          ? focoColor.withValues(alpha: 0.08)
                                                          : isSelected
                                                          ? kBizCyan.withValues(
                                                              alpha: 0.06,
                                                            )
                                                          : Colors.transparent,
                                                      borderRadius:
                                                          BorderRadius.circular(12),
                                                      border: Border.all(
                                                        color: niche.isEmFoco
                                                            ? focoColor
                                                            : isSelected
                                                            ? kBizCyan
                                                            : kAlnBorder,
                                                        width: (niche.isEmFoco || isSelected) ? 1.5 : 1.0,
                                                      ),
                                                    ),
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment.stretch,
                                                      children: [
                                                        Row(
                                                          children: [
                                                            Container(
                                                              padding:
                                                                  const EdgeInsets.symmetric(
                                                                    horizontal: 7,
                                                                    vertical: 2,
                                                                  ),
                                                              decoration: BoxDecoration(
                                                                color: (niche.isEmFoco ? focoColor : kBizCyan)
                                                                    .withValues(
                                                                      alpha: 0.16,
                                                                    ),
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      5,
                                                                    ),
                                                              ),
                                                              child: Text(
                                                                niche.isEmFoco ? '🎯 FOCO' : '#${i + 1}',
                                                                style: alnText(
                                                                  10,
                                                                  weight:
                                                                      FontWeight.w800,
                                                                  color: niche.isEmFoco ? focoColor : kBizCyan,
                                                                ),
                                                              ),
                                                            ),
                                                            const SizedBox(width: 8),
                                                            Expanded(
                                                              child: Text(
                                                                niche.name,
                                                                style: alnText(
                                                                  14,
                                                                  weight:
                                                                      FontWeight.w800,
                                                                ),
                                                              ),
                                                            ),
                                                             IconButton(
                                                              icon: Icon(
                                                                niche.conhecoAlguem
                                                                    ? Icons.handshake_rounded
                                                                    : Icons.handshake_outlined,
                                                                size: 17,
                                                                color: niche.conhecoAlguem
                                                                    ? const Color(0xFF10B981)
                                                                    : kAlnTextSec,
                                                              ),
                                                              tooltip: niche.conhecoAlguem
                                                                  ? 'Conheço alguém do ramo (ativo)'
                                                                  : 'Marcar: conheço alguém do ramo',
                                                              onPressed: _savingQuick
                                                                  ? null
                                                                  : () {
                                                                      final next = [...structured.niches];
                                                                      next[i] = niche.copyWith(
                                                                        conhecoAlguem: !niche.conhecoAlguem,
                                                                      );
                                                                      _saveStructured(
                                                                        market,
                                                                        structured.copyWith(niches: next),
                                                                      );
                                                                    },
                                                            ),
                                                            IconButton(
                                                              icon: Icon(
                                                                niche.isEmFoco
                                                                    ? Icons.center_focus_strong_rounded
                                                                    : Icons.center_focus_weak_rounded,
                                                                size: 17,
                                                                color: niche.isEmFoco ? focoColor : kAlnTextSec,
                                                              ),
                                                              tooltip: niche.isEmFoco
                                                                  ? 'Tirar de foco'
                                                                  : 'Colocar em foco',
                                                              onPressed: _savingQuick
                                                                  ? null
                                                                  : () {
                                                                      final next = [...structured.niches];
                                                                      next[i] = niche.copyWith(
                                                                        status: niche.isEmFoco ? 'ativo' : 'foco',
                                                                      );
                                                                      _saveStructured(
                                                                        market,
                                                                        structured.copyWith(niches: next),
                                                                      );
                                                                    },
                                                            ),
                                                            IconButton(
                                                              icon: Icon(
                                                                niche.isArquivado
                                                                    ? Icons.unarchive_outlined
                                                                    : Icons.archive_outlined,
                                                                size: 16,
                                                                color: kAlnTextSec,
                                                              ),
                                                              tooltip: niche.isArquivado
                                                                  ? 'Reativar nicho'
                                                                  : 'Arquivar nicho',
                                                              onPressed: _savingQuick
                                                                  ? null
                                                                  : () {
                                                                      final next = [...structured.niches];
                                                                      next[i] = niche.copyWith(
                                                                        status: niche.isArquivado ? 'ativo' : 'arquivado',
                                                                      );
                                                                      _saveStructured(
                                                                        market,
                                                                        structured.copyWith(niches: next),
                                                                      );
                                                                    },
                                                            ),
                                                            IconButton(
                                                              icon: const Icon(
                                                                Icons.delete_outline,
                                                                size: 16,
                                                                color: Color(
                                                                  0xFFEF4444,
                                                                ),
                                                              ),
                                                              tooltip: 'Remover nicho',
                                                              onPressed: _savingQuick
                                                                  ? null
                                                                  : () {
                                                                      final next = [
                                                                        ...structured
                                                                            .niches,
                                                                      ]..removeAt(i);
                                                                      if (_activeNicheIndex ==
                                                                          i) {
                                                                        _closeLateral();
                                                                      }
                                                                      _saveStructured(
                                                                        market,
                                                                        structured
                                                                            .copyWith(
                                                                              niches:
                                                                                  next,
                                                                            ),
                                                                      );
                                                                    },
                                                            ),
                                                          ],
                                                        ),
                                                      if (niche
                                                          .description
                                                          .isNotEmpty) ...[
                                                        const SizedBox(height: 4),
                                                        Text(
                                                          niche.description,
                                                          style: alnText(
                                                            11.5,
                                                            color: kAlnTextSec,
                                                          ),
                                                        ),
                                                      ],
                                                      if (niche.lastMappedAt != null) ...[
                                                        const SizedBox(height: 6),
                                                        Row(
                                                          children: [
                                                            const Icon(
                                                              Icons.event_available_rounded,
                                                              size: 12,
                                                              color: Color(0xFF10B981),
                                                            ),
                                                            const SizedBox(width: 4),
                                                            Text(
                                                              'Mapeado em ${niche.lastMappedLabel}',
                                                              style: alnText(
                                                                10.5,
                                                                weight: FontWeight.w600,
                                                                color: const Color(0xFF10B981),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                      const SizedBox(height: 10),
                                                      Wrap(
                                                        spacing: 6,
                                                        runSpacing: 6,
                                                        crossAxisAlignment:
                                                            WrapCrossAlignment.center,
                                                        children: [
                                                          _NicheTabChip(
                                                            icon: Icons
                                                                .table_chart_outlined,
                                                            label: 'Market Data',
                                                            color: kBizCyan,
                                                            onTap: () =>
                                                                _openNicheInLateral(
                                                                  index: i,
                                                                  tabIndex: 0,
                                                                ),
                                                          ),
                                                          _NicheTabChip(
                                                            icon: Icons
                                                                .lightbulb_outline_rounded,
                                                            label: 'Oportunidade',
                                                            color: const Color(
                                                              0xFF38BDF8,
                                                            ),
                                                            onTap: () =>
                                                                _openNicheInLateral(
                                                                  index: i,
                                                                  tabIndex: 3,
                                                                ),
                                                          ),
                                                          _NicheTabChip(
                                                            icon: Icons
                                                                .account_tree_outlined,
                                                            label: 'Solução',
                                                            color: const Color(
                                                              0xFF818CF8,
                                                            ),
                                                            onTap: () =>
                                                                _openNicheInLateral(
                                                                  index: i,
                                                                  tabIndex: 6,
                                                                ),
                                                          ),
                                                          _NicheTabChip(
                                                            icon: Icons
                                                                .calculate_outlined,
                                                            label: 'A conta',
                                                            color: const Color(
                                                              0xFF10B981,
                                                            ),
                                                            onTap: () =>
                                                                _openNicheInLateral(
                                                                  index: i,
                                                                  tabIndex: 7,
                                                                ),
                                                          ),
                                                          const SizedBox(width: 4),
                                                          Row(
                                                            mainAxisSize:
                                                                MainAxisSize.min,
                                                            children: [
                                                              const Icon(
                                                                Icons
                                                                    .view_sidebar_outlined,
                                                                size: 13,
                                                                color: kBizCyan,
                                                              ),
                                                              const SizedBox(
                                                                width: 4,
                                                              ),
                                                              Text(
                                                                isSelected
                                                                    ? 'Aberto na lateral'
                                                                    : 'Abrir na lateral',
                                                                style: alnText(
                                                                  10.5,
                                                                  weight:
                                                                      FontWeight.w700,
                                                                  color: kBizCyan,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                          ],
                        ),
                      ),

                      // ── 3. Bloco D.D.R.A ──
                      if (ddra.temNotas) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: ddra.cortado
                                  ? const Color(
                                      0xFFEF4444,
                                    ).withValues(alpha: 0.4)
                                  : kAlnBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    ddra.cortado
                                        ? Icons.gavel_rounded
                                        : Icons.analytics_outlined,
                                    size: 16,
                                    color: ddra.statusCor,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'MECANISMO D.D.R.A',
                                    style: alnText(
                                      11,
                                      weight: FontWeight.w800,
                                      color: kAlnTextSec,
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: ddra.statusCor.withValues(
                                        alpha: 0.15,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: ddra.statusCor.withValues(
                                          alpha: 0.3,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      ddra.statusTexto,
                                      style: alnText(
                                        10.5,
                                        weight: FontWeight.w700,
                                        color: ddra.statusCor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _buildDdraPill(
                                    'D',
                                    'DOR',
                                    ddra.dor,
                                    'O problema incomoda de verdade?',
                                  ),
                                  _buildDdraPill(
                                    'D',
                                    'DINHEIRO',
                                    ddra.dinheiro,
                                    'Gera ou economiza caixa?',
                                  ),
                                  _buildDdraPill(
                                    'R',
                                    'REPETIÇÃO',
                                    ddra.repeticao,
                                    'Acontece igual em parecidas?',
                                  ),
                                  _buildDdraPill(
                                    'A',
                                    'ACESSO',
                                    ddra.acesso,
                                    'Chega em quem assina o contrato?',
                                    isAcesso: true,
                                    isCortado: ddra.cortado,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],

                      // ── 4. Vínculos de Infraestrutura ──
                      if (linkedInfras.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: kAlnBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final infra in linkedInfras)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  title: Text(
                                    '${infra['name']}',
                                    style: alnText(12),
                                  ),
                                  trailing: const Icon(Icons.link, size: 16),
                                  onTap: () => linkMarketsDialog(
                                    context,
                                    '${infra['id']}',
                                    '${infra['name']}',
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );

            // Se nenhum nicho estiver aberto na lateral, mostra apenas o conteúdo principal
            if (!isLateralOpen || currentLateralNiche == null) {
              return marketMainContent;
            }

            final lateralPanelWidth = _isNicheFullScreen
                ? constraints.maxWidth
                : (isWideScreen
                    ? (constraints.maxWidth * 0.60).clamp(600.0, 920.0)
                    : constraints.maxWidth);

            final lateralPanel = SizedBox(
              width: lateralPanelWidth,
              height: constraints.maxHeight,
              child: MarketNichePlaybookPanel(
                key: ValueKey(
                  'lateral_${currentLateralNiche.id}_${_activeNicheIndex}_${_isCreatingNiche}_$_activeNicheTab',
                ),
                initialNiche: currentLateralNiche,
                initialTabIndex: _activeNicheTab,
                isNew: _isCreatingNiche,
                isFullScreen: _isNicheFullScreen,
                onToggleFullScreen: () {
                  setState(() => _isNicheFullScreen = !_isNicheFullScreen);
                },
                allNiches: structured.niches,
                activeNicheIndex: _activeNicheIndex,
                onSelectNicheIndex: (idx) =>
                    _openNicheInLateral(index: idx, tabIndex: _activeNicheTab),
                onNewNicheRequested: () => _openNicheInLateral(isNew: true),
                onClose: _closeLateral,
                onSave: (savedNiche) =>
                    _handleSaveLateralNiche(market, structured, savedNiche),
              ),
            );

            // Experiência Notion Side Peek:
            // A tela de mercado continua inteira por trás sem dividir nem espremer.
            // O painel lateral sobrepõe à direita com backdrop escurecido suave que fecha ao clicar fora.
            return Stack(
              children: [
                Positioned.fill(child: marketMainContent),
                if (!_isNicheFullScreen)
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: _closeLateral,
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.52),
                      ),
                    ),
                  ),
                Align(alignment: Alignment.centerRight, child: lateralPanel),
              ],
            );
          },
        ),
    );
  }

  Widget _buildDdraPill(
    String letter,
    String label,
    int score,
    String tooltip, {
    bool isAcesso = false,
    bool isCortado = false,
  }) {
    final color = isCortado
        ? const Color(0xFFEF4444)
        : (score >= 4
              ? const Color(0xFF10B981)
              : (score >= 3
                    ? const Color(0xFF38BDF8)
                    : const Color(0xFFFBBF24)));

    return Tooltip(
      message: '$label: $tooltip',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                letter,
                style: alnText(10, weight: FontWeight.w900, color: color),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$label: ',
              style: alnText(10, weight: FontWeight.w700, color: Colors.white70),
            ),
            Text(
              score > 0 ? '$score/5' : '-',
              style: alnText(11, weight: FontWeight.w800, color: color),
            ),
            if (isAcesso && isCortado) ...[
              const SizedBox(width: 4),
              const Icon(Icons.cancel, size: 12, color: Color(0xFFEF4444)),
            ],
          ],
        ),
      ),
    );
  }
}

class _NicheTabChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _NicheTabChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: alnText(11, weight: FontWeight.w700, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
