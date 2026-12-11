import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

class TriforceFitflowReportsScreen extends ConsumerStatefulWidget {
  const TriforceFitflowReportsScreen({super.key});

  @override
  ConsumerState<TriforceFitflowReportsScreen> createState() =>
      _TriforceFitflowReportsScreenState();
}

class _TriforceFitflowReportsScreenState
    extends ConsumerState<TriforceFitflowReportsScreen> {
  static const _emerald = Color(0xFF10B981);
  static const _cyan = Color(0xFF22D3EE);
  static const _amber = Color(0xFFF59E0B);

  bool _loading = true;
  bool _backendPendingDeploy = false;
  String? _error;
  Map<String, dynamic>? _report;
  final _searchCtrl = TextEditingController();

  static const List<Map<String, dynamic>> _systemModules = [
    {
      'area': 'Alunos, Turmas & Presença',
      'items': [
        'Gestão de membros/alunos, instrutores e admins do CT',
        'Modalidades, turmas e grade de horários',
        'Chamada por foto e reconhecimento facial',
        'Jornada de graduação (faixas/níveis) e evolução do aluno',
      ],
    },
    {
      'area': 'Financeiro & Cobrança',
      'items': [
        'Planos recorrentes, assinaturas e controle de mensalidades',
        'Cupons de desconto e relatórios financeiros',
        'Integração Mercado Pago e PIX estático',
        'Faturas SaaS das academias (fit_invoices)',
      ],
    },
    {
      'area': 'Eventos, Campeonatos & Telão',
      'items': [
        'Criação de eventos e gestão de inscrições (exportação PDF)',
        'Chaveamento automático (brackets) com exportação em PDF',
        'Placar / Telão BJJ em tempo real',
      ],
    },
    {
      'area': 'Loja, Patrocinadores & Site',
      'items': [
        'Loja integrada (produtos, estoque e pedidos)',
        'Gestão de patrocinadores, planos e telão de patrocinadores',
        'Site público configurável, galeria de resultados e depoimentos',
      ],
    },
    {
      'area': 'Atendimento WhatsApp & IA',
      'items': [
        'Central de atendimento WhatsApp + automação VZaps',
        'Pipeline / CRM de leads e contatos',
        'Mentor IA e Memória IA dedicados à academia',
      ],
    },
    {
      'area': 'Infraestrutura & White Label',
      'items': [
        'Multi-tenant White Label (logo, cores, vídeo de login, subdomínio)',
        'Distribuição de APK Android com atualização OTA por slug',
        'Telemetria de instalações (APK/PWA/Web) e logs de erro',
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
      final client = ref.read(convexClientProvider);
      final res = await client.query('fitflow:saasReport', {});
      if (!mounted) return;
      setState(() {
        _report = res is Map ? Map<String, dynamic>.from(res) : null;
        _loading = false;
      });
    } catch (e) {
      final msg = '$e';
      if (msg.contains('404') || msg.contains('Query não encontrada')) {
        try {
          final orgsRaw = await ref.read(convexClientProvider).query('organizations:list', {});
          final orgs = _listOfMaps(orgsRaw);
          if (!mounted) return;
          setState(() {
            _backendPendingDeploy = true;
            _report = {
              'generatedAt': DateTime.now().toIso8601String(),
              'summary': {
                'totalOrganizations': orgs.length,
                'activeOrganizations': orgs
                    .where((o) =>
                        (o['lifecycleStatus'] ?? 'active') == 'active' &&
                        o['status'] != 'inactive')
                    .length,
                'members': {'total': 0, 'active': 0, 'students': 0, 'instructors': 0, 'admins': 0},
                'paymentsByStatus': const [],
                'invoicesByStatus': const [],
                'installsByPlatform': const [],
                'errorsLast7d': 0,
              },
              'paymentsMonthly': const [],
              'organizations': orgs,
              'recentErrors': const [],
              'otaReleases': const [],
            };
            _loading = false;
          });
          return;
        } catch (_) {}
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
    final members = Map<String, dynamic>.from(summary['members'] as Map? ?? const {});
    final payStatus = _listOfMaps(summary['paymentsByStatus']);
    final invStatus = _listOfMaps(summary['invoicesByStatus']);
    final installs = _listOfMaps(summary['installsByPlatform']);
    final monthly = _listOfMaps(r['paymentsMonthly']);
    final orgs = _listOfMaps(r['organizations']);
    final ota = _listOfMaps(r['otaReleases']);
    final errors = _listOfMaps(r['recentErrors']);

    final buf = StringBuffer()
      ..writeln('# Dossiê Executivo — FitFlow SaaS')
      ..writeln('Gerado em: ${r['generatedAt'] ?? DateTime.now().toIso8601String()}')
      ..writeln()
      ..writeln('## 1. Resumo Geral')
      ..writeln('- Academias / Organizações: ${_asInt(summary['totalOrganizations'])} total (${_asInt(summary['activeOrganizations'])} ativas)')
      ..writeln('- Membros: ${_asInt(members['total'])} total (${_asInt(members['active'])} ativos · ${_asInt(members['students'])} alunos · ${_asInt(members['instructors'])} instrutores · ${_asInt(members['admins'])} admins)')
      ..writeln('- Erros de app nos últimos 7 dias: ${_asInt(summary['errorsLast7d'])}')
      ..writeln();

    if (payStatus.isNotEmpty) {
      buf.writeln('## 2. Pagamentos dos Alunos (por status)');
      for (final p in payStatus) {
        buf.writeln('- ${p['status']}: ${_asInt(p['count'])} pagamentos · ${_brl(_asDouble(p['total_reais']))}');
      }
      buf.writeln();
    }

    if (invStatus.isNotEmpty) {
      buf.writeln('## 3. Faturas SaaS (Academias -> FitFlow)');
      for (final inv in invStatus) {
        buf.writeln('- ${inv['status']}: ${_asInt(inv['count'])} faturas · ${_brl(_asDouble(inv['total_reais']))}');
      }
      buf.writeln();
    }

    if (monthly.isNotEmpty) {
      buf.writeln('## 4. Evolução Mensal (Últimos 6 meses)');
      for (final m in monthly) {
        buf.writeln('- ${m['month']}: ${_asInt(m['count'])} cobranças · Recebido ${_brl(_asDouble(m['paid_reais']))} / Total ${_brl(_asDouble(m['total_reais']))}');
      }
      buf.writeln();
    }

    if (installs.isNotEmpty) {
      buf.writeln('## 5. Instalações por Plataforma');
      for (final i in installs) {
        buf.writeln('- ${i['platform']}: ${_asInt(i['total'])}');
      }
      buf.writeln();
    }

    if (orgs.isNotEmpty) {
      buf.writeln('## 6. Academias & White Label (${orgs.length})');
      for (final o in orgs) {
        buf.writeln(
          '- **${o['name']}** (@${o['slug'] ?? '-'}) | Plano: ${o['platform_plan'] ?? '-'} | Status: ${o['lifecycle_status'] ?? o['status'] ?? '-'} | Membros: ${_asInt(o['membersActive'])}/${_asInt(o['membersTotal'])} | Receita paga: ${_brl(_asDouble(o['paidReais']))} | App: ${o['app_name'] ?? 'FitFlow'} (${o['package_id'] ?? '-'} v${o['version_name'] ?? '-'})',
        );
      }
      buf.writeln();
    }

    if (ota.isNotEmpty) {
      buf.writeln('## 7. Releases OTA Android (${ota.length})');
      for (final rel in ota) {
        buf.writeln('- @${rel['slug']}: v${rel['version_name']} (code ${rel['version_code']})');
      }
      buf.writeln();
    }

    if (errors.isNotEmpty) {
      buf.writeln('## 8. Erros Recentes (${errors.length})');
      for (final e in errors) {
        buf.writeln('- [${e['platform'] ?? '-'} · ${e['screen'] ?? '-'}] ${e['message']}');
      }
      buf.writeln();
    }

    buf.writeln('## 9. Funcionalidades do Sistema FitFlow');
    for (final mod in _systemModules) {
      buf.writeln('### ${mod['area']}');
      for (final item in (mod['items'] as List)) {
        buf.writeln('- $item');
      }
      buf.writeln();
    }

    buf
      ..writeln('---')
      ..writeln('Instrução sugerida para a IA: Analise os dados acima do SaaS FitFlow, identifique gargalos de retenção, oportunidades de receita/upsell por academia, riscos operacionais e recomende os 5 próximos passos de maior impacto.');
    return buf.toString();
  }

  Future<void> _copyText(String text, String okMsg) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(okMsg, style: alnText(12.5, weight: FontWeight.w700)),
        backgroundColor: _emerald,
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
            const Icon(Icons.auto_awesome_rounded, color: _emerald, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Dossiê FitFlow para IA',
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
            style: FilledButton.styleFrom(backgroundColor: _emerald),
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
                ? const Center(child: CircularProgressIndicator(color: _emerald))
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
                        color: _emerald,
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
                  color: _emerald.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.assessment_rounded,
                    color: _emerald, size: 20),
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
                          child: Text('FitFlow · Relatórios do SaaS',
                              overflow: TextOverflow.ellipsis,
                              style: alnText(16, weight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: _emerald.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                                color: _emerald.withValues(alpha: 0.45)),
                          ),
                          child: Text(
                            'EXPORTAÇÃO IA',
                            style: alnText(10,
                                weight: FontWeight.w800, color: _emerald),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Visão consolidada do ecossistema FitFlow + exportação completa em Markdown ou JSON para IA',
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
                          'JSON completo do FitFlow copiado!',
                        ),
                icon: const Icon(Icons.data_object_rounded, size: 16),
                label: const Text('Copiar JSON'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _emerald),
                onPressed: _report == null
                    ? null
                    : () => _copyText(
                          _buildAiMarkdownDossier(),
                          'Dossiê completo copiado! Cole em qualquer IA.',
                        ),
                icon: const Icon(Icons.auto_awesome_rounded,
                    size: 16, color: Colors.black),
                label: Text('Exportar para IA',
                    style: alnText(12.5,
                        weight: FontWeight.w800, color: Colors.black)),
              ),
              IconButton(
                tooltip: 'Atualizar',
                onPressed: _loading ? null : _load,
                icon: _loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: _emerald),
                      )
                    : const Icon(Icons.refresh_rounded,
                        size: 20, color: Colors.white70),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final summary =
        Map<String, dynamic>.from(_report?['summary'] as Map? ?? const {});
    final members =
        Map<String, dynamic>.from(summary['members'] as Map? ?? const {});
    final payStatus = _listOfMaps(summary['paymentsByStatus']);
    final installs = _listOfMaps(summary['installsByPlatform']);
    final monthly = _listOfMaps(_report?['paymentsMonthly']);
    final orgs = _listOfMaps(_report?['organizations']);
    final ota = _listOfMaps(_report?['otaReleases']);
    final errors = _listOfMaps(_report?['recentErrors']);

    double paidTotal = 0;
    double pendingTotal = 0;
    for (final p in payStatus) {
      final st = p['status']?.toString() ?? '';
      final val = _asDouble(p['total_reais']);
      if (['paid', 'confirmed', 'received', 'completed'].contains(st)) {
        paidTotal += val;
      } else if (st == 'pending') {
        pendingTotal += val;
      }
    }

    final totalInstalls =
        installs.fold<int>(0, (s, r) => s + _asInt(r['total']));

    final q = _searchCtrl.text.trim().toLowerCase();
    final filteredOrgs = q.isEmpty
        ? orgs
        : orgs
            .where((o) =>
                (o['name']?.toString().toLowerCase().contains(q) ?? false) ||
                (o['slug']?.toString().toLowerCase().contains(q) ?? false))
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
                    'O endpoint fitflow:saasReport ainda não foi publicado na VPS (exibindo apenas a lista de academias). Faça commit e git push para main para carregar membros, receita e instalações reais.',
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
                  title: 'Academias / Tenants',
                  value: '${_asInt(summary['totalOrganizations'])}',
                  subtitle:
                      '${_asInt(summary['activeOrganizations'])} ativas · ${ota.length} apps com OTA',
                  color: _emerald,
                  icon: Icons.apartment_rounded,
                ),
                _kpi(
                  width: cardW,
                  title: 'Membros no Ecossistema',
                  value: '${_asInt(members['total'])}',
                  subtitle:
                      '${_asInt(members['active'])} ativos · ${_asInt(members['students'])} alunos · ${_asInt(members['instructors'])} instrutores',
                  color: _cyan,
                  icon: Icons.groups_rounded,
                ),
                _kpi(
                  width: cardW,
                  title: 'Receita Confirmada',
                  value: _brl(paidTotal),
                  subtitle: 'Pendente: ${_brl(pendingTotal)}',
                  color: _amber,
                  icon: Icons.payments_rounded,
                ),
                _kpi(
                  width: cardW,
                  title: 'Instalações & Saúde',
                  value: '$totalInstalls apps',
                  subtitle:
                      'Erros (7d): ${_asInt(summary['errorsLast7d'])} · ${installs.map((i) => '${i['platform']}:${i['total']}').join(' · ')}',
                  color: const Color(0xFF8B5CF6),
                  icon: Icons.health_and_safety_rounded,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        _buildMonthlyRevenueCard(monthly),
        const SizedBox(height: 20),
        _buildOrganizationsCard(filteredOrgs),
        const SizedBox(height: 20),
        _buildErrorsAndOtaRow(errors, ota),
        const SizedBox(height: 20),
        _buildSystemModulesCard(),
      ],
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
          Text('Funcionalidades do Sistema FitFlow',
              style: alnText(14, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Módulos ativos incluídos na exportação para IA',
              style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 960
                  ? 3
                  : (constraints.maxWidth >= 600 ? 2 : 1);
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
                          Text(
                            mod['area'] as String,
                            style: alnText(12.5,
                                weight: FontWeight.w800, color: _emerald),
                          ),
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
                                        size: 12, color: _emerald),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      item as String,
                                      style: alnText(11.5, color: Colors.white70),
                                    ),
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

  Widget _buildMonthlyRevenueCard(List<Map<String, dynamic>> monthly) {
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
          Text('Evolução Mensal de Recebimentos',
              style: alnText(14, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Últimos 6 meses consolidados do FitFlow',
              style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 16),
          if (monthly.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text('Sem pagamentos nos últimos 6 meses.',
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
                            Text(
                              _brl(_asDouble(m['paid_reais'])),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: alnText(10, color: kAlnTextSec),
                            ),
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
                                        colors: [_emerald, _cyan],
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

  Widget _buildOrganizationsCard(List<Map<String, dynamic>> orgs) {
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Academias & White Label (${orgs.length})',
                      style: alnText(14, weight: FontWeight.w700)),
                  Text('Membros ativos, receita paga e pacote do app por organização',
                      style: alnText(11.5, color: kAlnTextSec)),
                ],
              ),
              SizedBox(
                width: 260,
                child: TextField(
                  controller: _searchCtrl,
                  style: alnText(12.5),
                  decoration: InputDecoration(
                    hintText: 'Filtrar academia ou @slug...',
                    hintStyle: alnText(12, color: kAlnTextSec),
                    prefixIcon:
                        const Icon(Icons.search_rounded, size: 17, color: kAlnTextSec),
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
          if (orgs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text('Nenhuma academia encontrada.',
                    style: alnText(12.5, color: kAlnTextSec)),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: orgs.length,
              separatorBuilder: (_, _) =>
                  const Divider(color: kAlnBorder, height: 14),
              itemBuilder: (context, index) {
                final o = orgs[index];
                final active = o['lifecycle_status'] == 'active' &&
                    o['status'] != 'inactive';
                return Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: active ? _emerald : const Color(0xFFF87171),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${o['name'] ?? '-'} (@${o['slug'] ?? '-'})',
                              style: alnText(13, weight: FontWeight.w700),
                            ),
                            Text(
                              '${o['app_name'] ?? 'FitFlow'} · ${o['package_id'] ?? '-'} · Plano: ${o['platform_plan'] ?? '-'}',
                              style: alnText(11, color: kAlnTextSec),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_asInt(o['membersActive'])}/${_asInt(o['membersTotal'])} membros',
                          style: alnText(12, color: Colors.white70),
                        ),
                        const SizedBox(width: 14),
                        Text(
                          _brl(_asDouble(o['paidReais'])),
                          style: alnText(12.5,
                              weight: FontWeight.w700, color: _emerald),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildErrorsAndOtaRow(
    List<Map<String, dynamic>> errors,
    List<Map<String, dynamic>> ota,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCols = constraints.maxWidth >= 860;
        final errCard = Container(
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
              if (errors.isEmpty)
                Text('Nenhum erro recente registrado.',
                    style: alnText(12, color: kAlnTextSec))
              else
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

        final otaCard = Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Releases OTA Android (${ota.length})',
                  style: alnText(14, weight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (ota.isEmpty)
                Text('Nenhum release OTA publicado.',
                    style: alnText(12, color: kAlnTextSec))
              else
                for (final r in ota.take(8))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('@${r['slug']}',
                            style: alnText(12, weight: FontWeight.w600)),
                        Text('v${r['version_name']} (${r['version_code']})',
                            style: alnText(11.5, color: _cyan)),
                      ],
                    ),
                  ),
            ],
          ),
        );

        if (!twoCols) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [errCard, const SizedBox(height: 16), otaCard],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: errCard),
            const SizedBox(width: 16),
            Expanded(child: otaCard),
          ],
        );
      },
    );
  }
}
