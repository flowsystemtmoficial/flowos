import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import '../../bioflow/data/bioflow_repository.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

class TriforceBioFlowReportsScreen extends ConsumerStatefulWidget {
  const TriforceBioFlowReportsScreen({super.key});

  @override
  ConsumerState<TriforceBioFlowReportsScreen> createState() =>
      _TriforceBioFlowReportsScreenState();
}

class _TriforceBioFlowReportsScreenState
    extends ConsumerState<TriforceBioFlowReportsScreen> {
  static const _purple = Color(0xFF8B5CF6);
  static const _cyan = Color(0xFF00E5FF);
  static const _emerald = Color(0xFF10B981);
  static const _amber = Color(0xFFF59E0B);
  static const _bgCard = Color(0xFF101218);

  bool _loading = true;
  BioAnalytics _analytics = const BioAnalytics();
  double _monthlyCosts = 0;

  static const _modules = [
    (
      'BioSites Ultra-Rápidos',
      [
        'Páginas públicas SSR em sites.fgaos.com.br/bio/<slug>',
        'Templates prontos (Comércio, Cartão NFC, Barbearia, Corretor)',
        'Blocos: WhatsApp, Pix Copia e Cola, Wi-Fi, Google Review e vCard (.vcf)',
      ],
    ),
    (
      'Plaquinhas NFC & QR Dinâmicos',
      [
        'Geração em lote de códigos BF-XXXX prontos para gravação',
        'Redirect dinâmico (/t/CODIGO) com Modo Link Direto sem regravar chip',
        'Controle de ativação, pausa remota e contagem de toques',
      ],
    ),
    (
      'Distribuição, Marca & Planos',
      [
        'App Android dedicado (APK OTA via build-bioflow-apk.yml)',
        'Personalização de identidade, planos SaaS e controle de custos',
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final repo = BioFlowRepository();
      final results = await Future.wait([
        repo.getAnalytics().catchError((_) => const BioAnalytics()),
        ref
            .read(convexClientProvider)
            .query('platform_costs:list', {'platform': 'bioflow'})
            .catchError((_) => <dynamic>[]),
      ]);
      final costs = results[1] as List? ?? const [];
      double sumCosts = 0;
      for (final c in costs.whereType<Map>()) {
        sumCosts += (c['monthlyCost'] as num?)?.toDouble() ??
            (c['monthly_cost'] as num?)?.toDouble() ??
            0;
      }
      if (!mounted) return;
      setState(() {
        _analytics = results[0] as BioAnalytics;
        _monthlyCosts = sumCosts;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      mostrarAssistente: false,
      body: ListView(
        padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('BioFlow · Relatórios',
                          style: alnText(19, weight: FontWeight.w800)),
                      Text('Resumo operacional de BioSites, Plaquinhas NFC e custos',
                          style: alnText(12, color: kAlnTextSec)),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator(color: _purple)),
              )
            else ...[
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _kpi('BioSites', '${_analytics.totalSites}', _purple),
                  _kpi('Plaquinhas NFC', '${_analytics.totalTags}', _cyan),
                  _kpi('Toques NFC', '${_analytics.totalTaps}', _emerald),
                  _kpi('Visualizações', '${_analytics.totalViews}', _amber),
                  _kpi('Cliques', '${_analytics.totalClicks}', const Color(0xFFF472B6)),
                  _kpi('Custo Mensal', 'R\$ ${_monthlyCosts.toStringAsFixed(2)}', Colors.redAccent),
                ],
              ),
              const SizedBox(height: 18),
              for (final (area, items) in _modules) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _bgCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(area, style: alnText(14, weight: FontWeight.w800, color: _cyan)),
                      const SizedBox(height: 8),
                      for (final item in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text('• $item', style: alnText(12.5, color: kAlnTextSec)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ],
        ),
    );
  }

  Widget _kpi(String label, String value, Color color) {
    return Container(
      width: 180,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 4),
          Text(value, style: alnText(20, weight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }
}
