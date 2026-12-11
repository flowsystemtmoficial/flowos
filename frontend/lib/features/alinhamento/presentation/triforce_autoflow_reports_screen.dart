import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

class TriforceAutoflowReportsScreen extends ConsumerStatefulWidget {
  const TriforceAutoflowReportsScreen({super.key});

  @override
  ConsumerState<TriforceAutoflowReportsScreen> createState() =>
      _TriforceAutoflowReportsScreenState();
}

class _TriforceAutoflowReportsScreenState
    extends ConsumerState<TriforceAutoflowReportsScreen> {
  static const _teal = Color(0xFF14B8A6);
  static const _emerald = Color(0xFF10B981);
  static const _amber = Color(0xFFF59E0B);
  static const _bgCard = Color(0xFF101218);

  bool _loading = true;
  String? _error;
  int _orgsCount = 0;
  int _installsCount = 0;
  double _monthlyCosts = 0.0;
  final Map<String, int> _platforms = {};
  final _searchCtrl = TextEditingController();

  static const List<Map<String, dynamic>> _systemModules = [
    {
      'area': 'Gestão de Estoque & Veículos',
      'items': [
        'Cadastro completo de veículos (placa, chassi, ano, versão e FIPE)',
        'Galeria de fotos, checklist de entrada e histórico de revisões',
        'Controle de status (disponível, reservado, em preparação, vendido)',
      ],
    },
    {
      'area': 'CRM, Atendimento & Propostas',
      'items': [
        'Funil de leads interessados por veículo e origem de campanha',
        'Simulação de financiamento, entrada e avaliação de troca',
        'Geração de ficha e compartilhamento rápido com cliente via WhatsApp',
      ],
    },
    {
      'area': 'Financeiro, Margem & Despesas',
      'items': [
        'Custo de aquisição + despesas de preparação/oficina por veículo',
        'Apuração automática de lucro líquido e margem por venda',
        'Controle de custos fixos e assinaturas da revenda',
      ],
    },
    {
      'area': 'Infraestrutura, Marca & Distribuição',
      'items': [
        'Personalização de marca (logo, cores, slogan e vídeo de abertura)',
        'Distribuição Android APK (OTA) e PWA Web (Android/iOS)',
        'Monitoramento de instalações ativas e logs de erro em tempo real',
      ],
    },
  ];

  @override
  void initState() {
    super.initState();
    _load();
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final convex = ref.read(convexClientProvider);
      final results = await Future.wait([
        convex.query('organizations:list', {}).catchError((_) => <dynamic>[]),
        convex
            .query('app_clients:list', {'limit': 300})
            .catchError((_) => <dynamic>[]),
        convex
            .query('fga_platform_costs:list', {'platform': 'autoflow'})
            .catchError((_) => <dynamic>[]),
      ]);

      final orgs = (results[0] as List? ?? [])
          .whereType<Map>()
          .where((o) =>
              (o['appFlavor'] ?? o['app_flavor'] ?? 'autoflow')
                  .toString()
                  .toLowerCase()
                  .contains('autoflow') ||
              (o['segment'] ?? '').toString().toLowerCase().contains('auto'))
          .length;

      final installs = (results[1] as List? ?? []).whereType<Map>().where((c) =>
          (c['appFlavor'] ?? c['app_flavor'] ?? '')
              .toString()
              .toLowerCase()
              .contains('autoflow'));

      final platMap = <String, int>{};
      var totalInstalls = 0;
      for (final c in installs) {
        totalInstalls++;
        final p = (c['platform'] ?? 'unknown').toString().toLowerCase();
        platMap[p] = (platMap[p] ?? 0) + 1;
      }

      var costsTotal = 0.0;
      for (final item in (results[2] as List? ?? []).whereType<Map>()) {
        final v = item['valor'];
        final numVal = v is num ? v.toDouble() : double.tryParse('$v') ?? 0.0;
        final rec = (item['recorrencia'] ?? 'mensal').toString().toLowerCase();
        if (rec == 'mensal') {
          costsTotal += numVal;
        } else if (rec == 'anual') {
          costsTotal += numVal / 12.0;
        }
      }

      if (!mounted) return;
      setState(() {
        _orgsCount = orgs;
        _installsCount = totalInstalls;
        _monthlyCosts = costsTotal;
        _platforms
          ..clear()
          ..addAll(platMap);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _copyReportJson() async {
    final payload = {
      'platform': 'autoflow',
      'generatedAt': DateTime.now().toIso8601String(),
      'organizations': _orgsCount,
      'activeInstalls': _installsCount,
      'monthlyCost': _monthlyCosts,
      'installsByPlatform': _platforms,
      'modules': _systemModules,
    };
    await Clipboard.setData(
        ClipboardData(text: const JsonEncoder.withIndent('  ').convert(payload)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Relatório JSON copiado!',
            style: alnText(12.5, weight: FontWeight.w700, color: Colors.black)),
        backgroundColor: _teal,
      ),
    );
  }

  String _fmtBrl(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filteredModules = _systemModules.where((m) {
      if (q.isEmpty) return true;
      final area = m['area'].toString().toLowerCase();
      final items = (m['items'] as List).join(' ').toLowerCase();
      return area.contains(q) || items.contains(q);
    }).toList();

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      mostrarAssistente: false,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: const BoxDecoration(
              color: kAlnSurface,
              border: Border(bottom: BorderSide(color: kAlnBorder)),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _teal.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.analytics_rounded,
                          color: _teal, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('AutoFlow · Relatórios do SaaS',
                            style: alnText(16, weight: FontWeight.w800)),
                        Text(
                            'Métricas operacionais, instalações e arquitetura de módulos',
                            style: alnText(11.5, color: kAlnTextSec)),
                      ],
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _copyReportJson,
                      icon: const Icon(Icons.copy_all_rounded,
                          size: 16, color: _teal),
                      label: Text('Exportar JSON',
                          style: alnText(12, weight: FontWeight.w700, color: _teal)),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Atualizar',
                      onPressed: _loading ? null : _load,
                      icon: _loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: _teal),
                            )
                          : const Icon(Icons.refresh_rounded,
                              color: Colors.white70),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _teal))
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1120),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_error != null)
                              Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.redAccent.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(_error!, style: alnText(12)),
                              ),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                _kpiCard(
                                  'Lojas / Revendas',
                                  '$_orgsCount',
                                  Icons.storefront_rounded,
                                  _teal,
                                ),
                                _kpiCard(
                                  'Instalações Ativas',
                                  '$_installsCount',
                                  Icons.devices_rounded,
                                  _emerald,
                                ),
                                _kpiCard(
                                  'Custo Mensal (OPEX)',
                                  _fmtBrl(_monthlyCosts),
                                  Icons.payments_outlined,
                                  _amber,
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            if (_platforms.isNotEmpty) ...[
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: _bgCard,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: kAlnBorder),
                                ),
                                child: Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    for (final e in _platforms.entries)
                                      Chip(
                                        backgroundColor: kAlnSurface,
                                        label: Text('${e.key}: ${e.value}',
                                            style: alnText(12,
                                                weight: FontWeight.w700,
                                                color: _teal)),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                            ],
                            TextField(
                              controller: _searchCtrl,
                              style: alnText(13),
                              decoration: InputDecoration(
                                hintText: 'Filtrar módulos e funcionalidades...',
                                hintStyle: alnText(12.5, color: kAlnTextSec),
                                prefixIcon: const Icon(Icons.search_rounded,
                                    color: _teal),
                                filled: true,
                                fillColor: _bgCard,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                            const SizedBox(height: 14),
                            for (final mod in filteredModules)
                              Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: _bgCard,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                      color: _teal.withValues(alpha: 0.25)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(mod['area'].toString(),
                                        style: alnText(14,
                                            weight: FontWeight.w800,
                                            color: _teal)),
                                    const SizedBox(height: 8),
                                    for (final item in (mod['items'] as List))
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 4),
                                        child: Row(
                                          children: [
                                            const Icon(
                                                Icons.check_circle_outline,
                                                size: 14,
                                                color: _emerald),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(item.toString(),
                                                  style: alnText(12.5,
                                                      color: Colors.white70)),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _kpiCard(String title, String value, IconData icon, Color color) {
    return Container(
      width: 260,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: alnText(11, color: kAlnTextSec)),
                const SizedBox(height: 2),
                Text(value,
                    style: alnText(18, weight: FontWeight.w900, color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
