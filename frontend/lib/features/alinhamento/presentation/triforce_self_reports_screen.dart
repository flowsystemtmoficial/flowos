import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

class TriforceSelfReportsScreen extends ConsumerStatefulWidget {
  const TriforceSelfReportsScreen({super.key});

  @override
  ConsumerState<TriforceSelfReportsScreen> createState() =>
      _TriforceSelfReportsScreenState();
}

class _TriforceSelfReportsScreenState
    extends ConsumerState<TriforceSelfReportsScreen> {
  static const _purple = Color(0xFF8B5CF6);
  static const _cyan = Color(0xFF00E5FF);
  static const _emerald = Color(0xFF10B981);
  static const _amber = Color(0xFFF59E0B);
  static const _bgCard = Color(0xFF101218);

  bool _loading = true;
  String? _error;
  int _installsCount = 0;
  int _domainsCount = 0;
  int _chipsCount = 0;
  double _monthlyCosts = 0.0;
  final Map<String, int> _platforms = {};
  final _searchCtrl = TextEditingController();

  static const List<Map<String, dynamic>> _systemModules = [
    {
      'area': 'Alinhamento, Pilares & Execução',
      'items': [
        'Zona de Alinhamento, Pilares, Visões, Metas e Odisseia',
        'Zona de Ação, Tarefas, Planner, Hábitos e Revisão Espaçada',
        'Segundo Cérebro (Notas, Conceitos, Mapas Mentais, E-mails, Links)',
      ],
    },
    {
      'area': 'Operação, IA & Infraestrutura',
      'items': [
        'Mentor IA / Jarvis com memória semântica e briefings diários',
        'Domínios & DNS, Chips & Linhas, Monitor VPS e Consumo de API',
        'Central de Atendimento WhatsApp, Leads e Extração Maps',
      ],
    },
    {
      'area': 'Gestão de Ecossistema SaaS (Holding)',
      'items': [
        'Administração central de FitFlow, Sentinela GPS, AutoFlow, Agenda OS, GrillFlow, ConectaPlay e CorretorLink',
        'Builds APK na nuvem (OTA), White Label, Planos e Brand Studio',
        'Rateio automático de custos operacionais entre plataformas',
      ],
    },
    {
      'area': 'Financeiro & Negócio',
      'items': [
        'Dashboard de Sobrevivência, Pró-labore, Impostos e Reservas',
        'Central de Fornecedores com cálculo unitário e frete fixo',
        'Atalho global de busca de telas (Ctrl+K ou /)',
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
        convex
            .query('app_clients:list', {'limit': 300})
            .catchError((_) => <dynamic>[]),
        convex
            .query('platform_costs:list', {'platform': 'triforce'})
            .catchError((_) => <dynamic>[]),
        convex.query('operacao:listDomains', {}).catchError((_) => <dynamic>[]),
        convex.query('fga_chips:list', {}).catchError((_) => <dynamic>[]),
      ]);

      final installs = (results[0] as List? ?? []).whereType<Map>().where((c) {
        final f = (c['appFlavor'] ?? c['app_flavor'] ?? '')
            .toString()
            .toLowerCase();
        return f.contains('triforce') || f.contains('alinhamento');
      });

      final platMap = <String, int>{};
      var totalInstalls = 0;
      for (final c in installs) {
        totalInstalls++;
        final p = (c['platform'] ?? 'unknown').toString().toLowerCase();
        platMap[p] = (platMap[p] ?? 0) + 1;
      }

      var costsTotal = 0.0;
      for (final item in (results[1] as List? ?? []).whereType<Map>()) {
        if (item['ativo'] == false) continue;
        final v = item['valor'];
        final numVal = v is num ? v.toDouble() : double.tryParse('$v') ?? 0.0;
        final rec = (item['recorrencia'] ?? 'mensal').toString().toLowerCase();
        final sharedList =
            item['platforms'] is List ? (item['platforms'] as List) : [];
        final div = sharedList.isNotEmpty ? sharedList.length : 1;
        final share = numVal / div;
        if (rec == 'mensal') {
          costsTotal += share;
        } else if (rec == 'anual') {
          costsTotal += share / 12.0;
        }
      }

      final domains = (results[2] as List? ?? []).length;
      final chips = (results[3] as List? ?? []).length;

      if (!mounted) return;
      setState(() {
        _installsCount = totalInstalls;
        _monthlyCosts = costsTotal;
        _domainsCount = domains;
        _chipsCount = chips;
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
      'platform': 'triforce',
      'generatedAt': DateTime.now().toIso8601String(),
      'activeInstalls': _installsCount,
      'domains': _domainsCount,
      'chips': _chipsCount,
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
        backgroundColor: _cyan,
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
                        color: _purple.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.analytics_rounded,
                          color: _purple, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Triforce · Relatórios do Sistema',
                            style: alnText(16, weight: FontWeight.w800)),
                        Text(
                            'Infraestrutura central, custos rateados e arquitetura de módulos',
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
                          size: 16, color: _purple),
                      label: Text('Exportar JSON',
                          style: alnText(12,
                              weight: FontWeight.w700, color: _purple)),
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
                                  strokeWidth: 2, color: _purple),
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
                ? const Center(child: CircularProgressIndicator(color: _purple))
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
                                  'Instalações Ativas',
                                  '$_installsCount',
                                  Icons.devices_rounded,
                                  _purple,
                                ),
                                _kpiCard(
                                  'Domínios Ativos',
                                  '$_domainsCount',
                                  Icons.language_rounded,
                                  _cyan,
                                ),
                                _kpiCard(
                                  'Chips Gerenciados',
                                  '$_chipsCount',
                                  Icons.sim_card_rounded,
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
                            TextField(
                              controller: _searchCtrl,
                              style: alnText(13),
                              decoration: InputDecoration(
                                hintText: 'Filtrar módulos e funcionalidades...',
                                hintStyle: alnText(12.5, color: kAlnTextSec),
                                prefixIcon: const Icon(Icons.search_rounded,
                                    color: _purple),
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
                                      color: _purple.withValues(alpha: 0.25)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(mod['area'].toString(),
                                        style: alnText(14,
                                            weight: FontWeight.w800,
                                            color: _purple)),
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
      width: 245,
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
