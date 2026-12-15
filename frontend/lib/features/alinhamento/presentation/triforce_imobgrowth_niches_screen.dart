import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_narrative_widgets.dart' show kImobAutoRefresh;
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';
import 'triforce_imobgrowth_niche_focus_screen.dart';

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Nichos
///
/// Mostra só o nicho em foco, com o mapeamento completo dele (a tela do nicho em modo `home`).
/// Os outros nichos não aparecem na tela: ficam atrás de "Trocar nicho" na barra de cima.
/// Sem nicho em foco, pede para escolher ou criar um.
class TriforceImobGrowthNichesScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthNichesScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthNichesScreen> createState() => _NichesState();
}

class _NichesState extends ConsumerState<TriforceImobGrowthNichesScreen> {
  bool _saving = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // A tela se atualiza sozinha: relê o mercado e o workspace a cada 30 s.
    _timer = Timer.periodic(kImobAutoRefresh, (_) {
      if (!mounted || _saving) return;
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

  List<MarketNiche> _all(CompanyRow market) => MarketStructuredData.fromDetails(companyRow(market['details'])).niches;

  Future<void> _save(CompanyRow market, List<MarketNiche> niches, String ok) async {
    setState(() => _saving = true);
    try {
      await saveImobNiches(ref, market, niches);
      _snack(ok);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setFocus(CompanyRow market, MarketNiche n) =>
      _save(market, setImobFocus(_all(market), n.id), '"${n.name}" agora é o nicho em foco.');

  /// Cria o nicho e já o coloca em foco (o anterior volta a "ativo").
  Future<void> _create(CompanyRow market) async {
    final hint = InfraWorkspaceScope.of(context).nicheHint;
    final result = await showDialog<(String, String)>(context: context, builder: (_) => _NewNicheDialog(hint: hint));
    if (result == null) return;
    final created = MarketNiche.createDefault(name: result.$1, description: result.$2);
    await _save(market, setImobFocus([..._all(market), created], created.id), 'Nicho "${created.name}" criado e em foco.');
  }

  Future<void> _switch(CompanyRow market, String? currentId) async {
    final options = [
      for (final n in _all(market))
        if (!n.isArquivado && n.id != currentId) n,
    ]..sort((a, b) => b.score.totalScore.compareTo(a.score.totalScore));
    final picked = await showDialog<MarketNiche>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: kAlnSurface,
        title: Text('Trocar o nicho em foco', style: alnText(16, weight: FontWeight.w800)),
        children: [
          if (options.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
              child: Text('Não há outro nicho ainda. Crie um novo.', style: alnText(13, color: kAlnTextSec)),
            ),
          for (final n in options)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, n),
              child: Row(children: [
                Expanded(child: Text(n.name, style: alnText(14, weight: FontWeight.w700))),
                if (n.score.totalScore > 0)
                  Text('${n.score.totalScore}/50', style: alnText(12, weight: FontWeight.w800, color: imobScoreColor(n.score.totalScore))),
              ]),
            ),
        ],
      ),
    );
    if (picked != null) await _setFocus(market, picked);
  }

  Widget _menu(CompanyRow market, String? currentId) => PopupMenuButton<String>(
        tooltip: 'Nichos',
        enabled: !_saving,
        icon: const Icon(Icons.swap_horiz_rounded, color: kAlnTextSec),
        onSelected: (v) => v == 'new' ? _create(market) : _switch(market, currentId),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'switch', child: Text('Trocar nicho')),
          PopupMenuItem(value: 'new', child: Text('Novo nicho')),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessMarketsProvider);
    final market = watchImobGrowthMarket(ref);
    final focus = market == null ? null : imobFocusNiche(market);
    final cfg = InfraWorkspaceScope.of(context);

    if (market != null && focus != null) {
      return TriforceImobGrowthNicheFocusScreen(
        nicheId: focus.id,
        home: true,
        actions: [
          _menu(market, focus.id),
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () => ref.invalidate(businessMarketsProvider),
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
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
          Icon(Icons.hub_rounded, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Nichos', style: alnText(18, weight: FontWeight.w800))),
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
        error: (e, _) => Center(child: Text('Erro ao carregar nichos: $e', style: alnText(13, color: Colors.redAccent))),
        data: (_) {
          if (market == null) return const ImobWorkspaceGate();
          final hasNiches = _all(market).any((n) => !n.isArquivado);
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.star_outline_rounded, size: 56, color: Color(0xFFF59E0B)),
                  const SizedBox(height: 16),
                  Text('Escolha o nicho do ${cfg.label}', style: alnText(20, weight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(
                    'Esta tela foca num nicho só e mapeia tudo sobre ele: perfil do cliente, dores, jornada com IA, '
                    'concorrentes, nota e abordagem. Ele também guia as Dores, a oferta e o comercial.',
                    textAlign: TextAlign.center,
                    style: alnText(13.5, color: kAlnTextSec).copyWith(height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: cfg.accent),
                      onPressed: _saving ? null : () => _create(market),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Novo nicho'),
                    ),
                    if (hasNiches)
                      OutlinedButton.icon(
                        onPressed: _saving ? null : () => _switch(market, null),
                        icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                        label: const Text('Escolher um nicho existente'),
                      ),
                  ]),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NewNicheDialog extends StatefulWidget {
  final String hint;
  const _NewNicheDialog({required this.hint});

  @override
  State<_NewNicheDialog> createState() => _NewNicheDialogState();
}

class _NewNicheDialogState extends State<_NewNicheDialog> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Novo nicho', style: alnText(16, weight: FontWeight.w800)),
        content: SizedBox(
          width: 520,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: 'Nome do nicho', errorText: _error, hintText: widget.hint),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _description,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Problema central (opcional)', alignLabelWithHint: true),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kImobAccent),
            onPressed: () {
              if (_name.text.trim().isEmpty) return setState(() => _error = 'Informe o nome.');
              Navigator.pop(context, (_name.text.trim(), _description.text.trim()));
            },
            child: const Text('Criar'),
          ),
        ],
      );
}
