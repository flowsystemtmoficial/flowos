import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

class TriforceSentinelaReportsScreen extends ConsumerStatefulWidget {
  const TriforceSentinelaReportsScreen({super.key});

  @override
  ConsumerState<TriforceSentinelaReportsScreen> createState() =>
      _TriforceSentinelaReportsScreenState();
}

class _TriforceSentinelaReportsScreenState
    extends ConsumerState<TriforceSentinelaReportsScreen> {
  static const _cyan = Color(0xFF00E5FF);
  static const _emerald = Color(0xFF10B981);
  static const _amber = Color(0xFFF59E0B);

  bool _loading = true;
  bool _backendPendingDeploy = false;
  String? _error;
  Map<String, dynamic>? _report;
  final _searchCtrl = TextEditingController();

  static const List<Map<String, dynamic>> _systemModules = [
    {
      'area': 'Rastreamento & Telemetria em Tempo Real',
      'items': [
        'Mapa ao vivo com atualização contínua (GT06 / J16 / Traccar)',
        'Status de ignição, velocidade, bateria e modo sleep/descanso',
        'Histórico de rotas, paradas e fechamento inteligente de viagens',
      ],
    },
    {
      'area': 'Segurança & Comandos Remotos',
      'items': [
        'Bloqueio e desbloqueio remoto de combustível/ignição',
        'Cercas virtuais e alertas em tempo real via FCM Push',
        'Terminal de comandos diretos para rastreadores (IMEI)',
      ],
    },
    {
      'area': 'Gestão de Clientes, Frota & Cobrança',
      'items': [
        'Cadastro de clientes, veículos (placa/modelo/IMEI) e contratos',
        'Planos mensais, MRR e geração de faturas',
        'Controle de inadimplência e integração Asaas / PIX',
      ],
    },
    {
      'area': 'Infraestrutura, Marca & Distribuição',
      'items': [
        'Personalização de marca (logo, vídeo de login e cor neon)',
        'Distribuição Android APK e PWA Web (Android/iOS)',
        'Telemetria de instalações e monitoramento de logs de erro',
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
        _backendPendingDeploy = false;
      });
    }
    try {
      final res =
          await ref.read(convexClientProvider).query('sentinela:saasReport', {});
      if (!mounted) return;
      setState(() {
        _report = res is Map ? Map<String, dynamic>.from(res) : null;
        _loading = false;
      });
    } catch (e) {
      final msg = '$e';
      if (msg.contains('404') || msg.contains('Query não encontrada')) {
        if (!mounted) return;
        setState(() {
          _backendPendingDeploy = true;
          _report = {
            'generatedAt': DateTime.now().toIso8601String(),
            'summary': {
              'totalClients': 0,
              'activeClients': 0,
              'mrr': 0,
              'vehicles': {'total': 0, 'ignition_on': 0, 'blocked': 0, 'online_15m': 0},
              'invoicesByStatus': const [],
              'installsByPlatform': const [],
              'errorsLast7d': 0,
            },
            'invoicesMonthly': const [],
            'clients': const [],
            'vehicles': const [],
            'recentErrors': const [],
          };
          _loading = false;
        });
        return;
      }
      if (!mounted) return;
      setState(() {
        _error = msg;
        _loading = false;
      });
    }
  }

  int _asInt(dynamic v) => (v as num?)?.toInt() ?? 0;
  double _asDouble(dynamic v) => (v as num?)?.toDouble() ?? 0.0;
  String _brl(num value) => 'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';

  List<Map<String, dynamic>> _listOfMaps(dynamic raw) => (raw as List? ?? const [])
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();

  String _buildAiMarkdownDossier() {
    final r = _report ?? const <String, dynamic>{};
    final summary = Map<String, dynamic>.from(r['summary'] as Map? ?? const {});
    final vehicles = Map<String, dynamic>.from(summary['vehicles'] as Map? ?? const {});
    final invStatus = _listOfMaps(summary['invoicesByStatus']);
    final installs = _listOfMaps(summary['installsByPlatform']);
    final monthly = _listOfMaps(r['invoicesMonthly']);
    final clients = _listOfMaps(r['clients']);
    final errors = _listOfMaps(r['recentErrors']);

    final buf = StringBuffer()
      ..writeln('# Dossiê Executivo — Sentinela GPS')
      ..writeln('Gerado em: ${r['generatedAt'] ?? DateTime.now().toIso8601String()}')
      ..writeln()
      ..writeln('## 1. Resumo Geral')
      ..writeln('- Clientes: ${_asInt(summary['totalClients'])} total (${_asInt(summary['activeClients'])} ativos)')
      ..writeln('- MRR estimado (clientes ativos): ${_brl(_asDouble(summary['mrr']))}')
      ..writeln('- Veículos: ${_asInt(vehicles['total'])} total (${_asInt(vehicles['online_15m'])} online últimos 15m · ${_asInt(vehicles['ignition_on'])} ignição ligada · ${_asInt(vehicles['blocked'])} bloqueados)')
      ..writeln('- Erros de app nos últimos 7 dias: ${_asInt(summary['errorsLast7d'])}')
      ..writeln();

    if (invStatus.isNotEmpty) {
      buf.writeln('## 2. Faturas (por status)');
      for (final inv in invStatus) {
        buf.writeln('- ${inv['status']}: ${_asInt(inv['count'])} faturas · ${_brl(_asDouble(inv['total_reais']))}');
      }
      buf.writeln();
    }

    if (monthly.isNotEmpty) {
      buf.writeln('## 3. Evolução Mensal (Últimos 6 meses)');
      for (final m in monthly) {
        buf.writeln('- ${m['month']}: ${_asInt(m['count'])} faturas · Recebido ${_brl(_asDouble(m['paid_reais']))} / Total ${_brl(_asDouble(m['total_reais']))}');
      }
      buf.writeln();
    }

    if (installs.isNotEmpty) {
      buf.writeln('## 4. Instalações por Plataforma');
      for (final i in installs) {
        buf.writeln('- ${i['platform']}: ${_asInt(i['total'])}');
      }
      buf.writeln();
    }

    if (clients.isNotEmpty) {
      buf.writeln('## 5. Clientes (${clients.length})');
      for (final c in clients.take(100)) {
        buf.writeln('- **${c['name']}** (${c['email'] ?? '-'}) | Status: ${c['status'] ?? '-'} | Mensalidade: ${_brl(_asDouble(c['monthly_fee']))}');
      }
      buf.writeln();
    }

    if (errors.isNotEmpty) {
      buf.writeln('## 6. Erros Recentes (${errors.length})');
      for (final e in errors) {
        buf.writeln('- [${e['platform'] ?? '-'} · ${e['screen'] ?? '-'}] ${e['message']}');
      }
      buf.writeln();
    }

    buf.writeln('## 7. Funcionalidades do Sistema Sentinela GPS');
    for (final mod in _systemModules) {
      buf.writeln('### ${mod['area']}');
      for (final item in (mod['items'] as List)) {
        buf.writeln('- $item');
      }
      buf.writeln();
    }

    buf
      ..writeln('---')
      ..writeln('Instrução sugerida para a IA: Analise os dados acima do Sentinela GPS, avalie saúde da frota, inadimplência/MRR, churn e sugira os 5 próximos passos prioritários.');
    return buf.toString();
  }

  Future<void> _copyText(String text, String okMsg) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(okMsg, style: alnText(12.5, weight: FontWeight.w700, color: Colors.black)),
        backgroundColor: _cyan,
      ),
    );
  }

  void _openPreviewDialog() {
    final md = _buildAiMarkdownDossier();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Row(
          children: [
            const Icon(Icons.auto_awesome_rounded, color: _cyan, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Dossiê Sentinela GPS para IA',
                  style: alnText(16, weight: FontWeight.w800)),
            ),
          ],
        ),
        content: SizedBox(
          width: 720,
          height: 460,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF0B0D13),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kAlnBorder),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                md,
                style: alnText(12, color: Colors.white70).copyWith(height: 1.5),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _cyan),
            onPressed: () {
              Navigator.pop(ctx);
              _copyText(md, 'Dossiê em Markdown copiado para colar na IA!');
            },
            icon: const Icon(Icons.copy_all_rounded, size: 17, color: Colors.black),
            label: Text('Copiar tudo',
                style: alnText(12.5, weight: FontWeight.w800, color: Colors.black)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      mostrarAssistente: false,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _loading && _report == null
                ? const Center(child: CircularProgressIndicator(color: _cyan))
                : _error != null && _report == null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline_rounded,
                                color: Color(0xFFF87171), size: 36),
                            const SizedBox(height: 10),
                            Text('Erro ao carregar relatório: $_error',
                                style: alnText(13, color: Colors.white70)),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _load,
                              child: const Text('Tentar novamente'),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: _cyan,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(20),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1260),
                              child: _buildBody(),
                            ),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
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
                  color: _cyan.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.assessment_rounded, color: _cyan, size: 20),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text('Sentinela GPS · Relatórios do SaaS',
                              overflow: TextOverflow.ellipsis,
                              style: alnText(16, weight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: _cyan.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: _cyan.withValues(alpha: 0.45)),
                          ),
                          child: Text('EXPORTAÇÃO IA',
                              style: alnText(10, weight: FontWeight.w800, color: _cyan)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Frota, clientes, faturamento e exportação completa em Markdown ou JSON para IA',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _report == null ? null : _openPreviewDialog,
                icon: const Icon(Icons.visibility_outlined, size: 16),
                label: const Text('Pré-visualizar'),
              ),
              OutlinedButton.icon(
                onPressed: _report == null
                    ? null
                    : () => _copyText(
                          const JsonEncoder.withIndent('  ').convert({
                            ...?_report,
                            'systemModules': _systemModules,
                          }),
                          'JSON completo do Sentinela GPS copiado!',
                        ),
                icon: const Icon(Icons.data_object_rounded, size: 16),
                label: const Text('Copiar JSON'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _cyan),
                onPressed: _report == null
                    ? null
                    : () => _copyText(
                          _buildAiMarkdownDossier(),
                          'Dossiê completo copiado! Cole em qualquer IA.',
                        ),
                icon: const Icon(Icons.auto_awesome_rounded, size: 16, color: Colors.black),
                label: Text('Exportar para IA',
                    style: alnText(12.5, weight: FontWeight.w800, color: Colors.black)),
              ),
              IconButton(
                tooltip: 'Atualizar',
                onPressed: _loading ? null : _load,
                icon: _loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: _cyan),
                      )
                    : const Icon(Icons.refresh_rounded, size: 20, color: Colors.white70),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final summary = Map<String, dynamic>.from(_report?['summary'] as Map? ?? const {});
    final vehicles = Map<String, dynamic>.from(summary['vehicles'] as Map? ?? const {});
    final invStatus = _listOfMaps(summary['invoicesByStatus']);
    final installs = _listOfMaps(summary['installsByPlatform']);
    final monthly = _listOfMaps(_report?['invoicesMonthly']);
    final clients = _listOfMaps(_report?['clients']);
    final errors = _listOfMaps(_report?['recentErrors']);

    double paidTotal = 0;
    double pendingTotal = 0;
    for (final inv in invStatus) {
      final st = inv['status']?.toString() ?? '';
      final val = _asDouble(inv['total_reais']);
      if (['paid', 'confirmed', 'received'].contains(st)) {
        paidTotal += val;
      } else if (st == 'pending' || st == 'overdue') {
        pendingTotal += val;
      }
    }
    final totalInstalls = installs.fold<int>(0, (s, r) => s + _asInt(r['total']));

    final q = _searchCtrl.text.trim().toLowerCase();
    final filteredClients = q.isEmpty
        ? clients
        : clients
            .where((c) =>
                (c['name']?.toString().toLowerCase().contains(q) ?? false) ||
                (c['email']?.toString().toLowerCase().contains(q) ?? false))
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_backendPendingDeploy) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _amber.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_upload_outlined, color: _amber, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'O endpoint sentinela:saasReport ainda não foi publicado na VPS. Faça commit e git push para main para carregar os dados reais.',
                    style: alnText(12, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 1020
                ? 4
                : (constraints.maxWidth >= 640 ? 2 : 1);
            final cardW = (constraints.maxWidth - (cols - 1) * 14) / cols;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _kpi(
                  width: cardW,
                  title: 'Clientes & MRR',
                  value: '${_asInt(summary['totalClients'])}',
                  subtitle:
                      '${_asInt(summary['activeClients'])} ativos · MRR ${_brl(_asDouble(summary['mrr']))}',
                  color: _cyan,
                  icon: Icons.people_alt_rounded,
                ),
                _kpi(
                  width: cardW,
                  title: 'Veículos Rastreados',
                  value: '${_asInt(vehicles['total'])}',
                  subtitle:
                      '${_asInt(vehicles['online_15m'])} online · ${_asInt(vehicles['ignition_on'])} ignição on · ${_asInt(vehicles['blocked'])} bloq.',
                  color: _emerald,
                  icon: Icons.directions_car_rounded,
                ),
                _kpi(
                  width: cardW,
                  title: 'Faturas Recebidas',
                  value: _brl(paidTotal),
                  subtitle: 'Em aberto/vencido: ${_brl(pendingTotal)}',
                  color: _amber,
                  icon: Icons.payments_rounded,
                ),
                _kpi(
                  width: cardW,
                  title: 'Instalações & Saúde',
                  value: '$totalInstalls apps',
                  subtitle: 'Erros (7d): ${_asInt(summary['errorsLast7d'])}',
                  color: const Color(0xFF8B5CF6),
                  icon: Icons.health_and_safety_rounded,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        _buildMonthlyCard(monthly),
        const SizedBox(height: 20),
        _buildClientsCard(filteredClients),
        const SizedBox(height: 20),
        _buildSystemModulesCard(),
        if (errors.isNotEmpty) ...[
          const SizedBox(height: 20),
          _buildErrorsCard(errors),
        ],
      ],
    );
  }

  Widget _kpi({
    required double width,
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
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
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(12, color: kAlnTextSec)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(value, style: alnText(22, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: alnText(11, color: kAlnTextSec)),
        ],
      ),
    );
  }

  Widget _buildMonthlyCard(List<Map<String, dynamic>> monthly) {
    final maxVal = monthly.fold<double>(
      1,
      (m, r) => _asDouble(r['paid_reais']) > m ? _asDouble(r['paid_reais']) : m,
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Evolução Mensal de Faturamento',
              style: alnText(14, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Últimos 6 meses do Sentinela GPS',
              style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 16),
          if (monthly.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text('Sem faturas nos últimos 6 meses.',
                    style: alnText(12.5, color: kAlnTextSec)),
              ),
            )
          else
            SizedBox(
              height: 150,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final m in monthly)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(_brl(_asDouble(m['paid_reais'])),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: alnText(10, color: kAlnTextSec)),
                            const SizedBox(height: 4),
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: FractionallySizedBox(
                                  heightFactor: (_asDouble(m['paid_reais']) / maxVal)
                                      .clamp(0.06, 1.0),
                                  child: Container(
                                    width: 28,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [_cyan, _emerald],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text('${m['month'] ?? ''}',
                                style: alnText(10.5, color: kAlnTextSec)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildClientsCard(List<Map<String, dynamic>> clients) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Clientes (${clients.length})',
                  style: alnText(14, weight: FontWeight.w700)),
              SizedBox(
                width: 240,
                child: TextField(
                  controller: _searchCtrl,
                  style: alnText(12.5),
                  decoration: InputDecoration(
                    hintText: 'Filtrar cliente ou e-mail...',
                    hintStyle: alnText(12, color: kAlnTextSec),
                    prefixIcon: const Icon(Icons.search_rounded, size: 17, color: kAlnTextSec),
                    isDense: true,
                    filled: true,
                    fillColor: kAlnSurfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: kAlnBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: kAlnBorder),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (clients.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text('Nenhum cliente encontrado.',
                    style: alnText(12.5, color: kAlnTextSec)),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: clients.take(40).length,
              separatorBuilder: (_, _) => const Divider(color: kAlnBorder, height: 14),
              itemBuilder: (_, index) {
                final c = clients[index];
                final active = c['status'] == 'active';
                return Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: active ? _emerald : const Color(0xFFF87171),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${c['name'] ?? '-'}',
                              style: alnText(13, weight: FontWeight.w700)),
                          Text('${c['email'] ?? '-'} · ${c['phone'] ?? '-'}',
                              style: alnText(11, color: kAlnTextSec)),
                        ],
                      ),
                    ),
                    Text(_brl(_asDouble(c['monthly_fee'])),
                        style: alnText(12.5, weight: FontWeight.w700, color: _cyan)),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildSystemModulesCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Funcionalidades do Sistema Sentinela GPS',
              style: alnText(14, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Módulos ativos incluídos na exportação para IA',
              style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 840 ? 2 : 1;
              final cardW = (constraints.maxWidth - (cols - 1) * 12) / cols;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final mod in _systemModules)
                    Container(
                      width: cardW,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: kAlnSurfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(mod['area'] as String,
                              style: alnText(12.5, weight: FontWeight.w800, color: _cyan)),
                          const SizedBox(height: 8),
                          for (final item in (mod['items'] as List))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 4),
                                    child: Icon(Icons.check_circle_outline_rounded,
                                        size: 12, color: _cyan),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(item as String,
                                        style: alnText(11.5, color: Colors.white70)),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildErrorsCard(List<Map<String, dynamic>> errors) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Últimos Erros (${errors.length})',
              style: alnText(14, weight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final e in errors.take(8))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '[${e['platform'] ?? '-'} · ${e['screen'] ?? '-'}] ${e['message'] ?? ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: alnText(11.5, color: Colors.white70),
              ),
            ),
        ],
      ),
    );
  }
}
