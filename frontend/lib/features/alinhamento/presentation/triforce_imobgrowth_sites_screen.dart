import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'app_perfil_card.dart';
import 'aln_page_widgets.dart';
import 'imob_strategic_widgets.dart';
import 'triforce_sites_management_screen.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kErrorsRoute = '/alinhamento/operacao/infra-ia/imobgrowth/logs-erros';
const _kChecklistPrefs = 'imob_sites_checklist_v1';
const _kApi = 'https://api.fgaos.com.br';
const _kInstitucional = 'https://imobgrowth.fgaos.com.br';

const _checklist = <(String, List<ImobCheckItem>)>[
  (
    'Presença e domínio',
    [
      ImobCheckItem('dominios', 'Domínio próprio nos clientes',
          'Cada cliente ativo com domínio próprio apontado e HTTPS válido.', Icons.dns_rounded),
      ImobCheckItem('seo', 'SEO e sitemap',
          'Títulos, descrições e sitemap por site e por imóvel.', Icons.travel_explore_rounded),
      ImobCheckItem('velocidade', 'Velocidade',
          'Fotos otimizadas e carregamento rápido no celular.', Icons.speed_rounded),
    ],
  ),
  (
    'Distribuição de imóveis',
    [
      ImobCheckItem('feed', 'Feed ZAP / VivaReal / OLX',
          'Feed VRSync validado e enviado aos portais.', Icons.rss_feed_rounded),
      ImobCheckItem('templates', 'Templates de site',
          'Mais de um visual por cliente, mantendo a marca dele.', Icons.dashboard_customize_rounded),
    ],
  ),
  (
    'Confiança e medição',
    [
      ImobCheckItem('lgpd', 'LGPD e cookies',
          'Aviso de privacidade e consentimento nos formulários.', Icons.verified_user_rounded),
      ImobCheckItem('visitas', 'Analytics de visitas',
          'Contar visitas por site para medir conversão real (hoje só há leads).', Icons.insights_rounded),
    ],
  ),
];

/// Página estratégica única dos sites ImobGrowth: visão geral, gestão dos
/// sites dos clientes, leads/saúde e site institucional + checklist.
class TriforceImobGrowthSitesScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthSitesScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthSitesScreen> createState() =>
      _TriforceImobGrowthSitesScreenState();
}

class _TriforceImobGrowthSitesScreenState
    extends ConsumerState<TriforceImobGrowthSitesScreen> {
  static const _teal = Color(0xFF14B8A6);
  static const _emerald = Color(0xFF10B981);
  static const _amber = Color(0xFFF59E0B);
  static const _red = Color(0xFFEF4444);
  static const _sky = Color(0xFF0EA5E9);

  List<Map<String, dynamic>> _overview = [];
  bool _overviewLoading = true;
  String? _overviewFail;

  /// Estado liga/desliga vindo da lista embutida (mais recente que o overview).
  Map<String, bool> _enabledOverride = {};

  List<Map<String, dynamic>> _errors = [];
  bool _errorsLoading = true;
  String? _errorsFail;

  int _checkDone = 0;
  int _checkTotal = 0;

  @override
  void initState() {
    super.initState();
    _loadOverview();
    _loadErrors();
  }

  // ── Dados ──────────────────────────────────────────────────────────────────
  Future<void> _loadOverview() async {
    setState(() {
      _overviewLoading = true;
      _overviewFail = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final res = await http.get(
        Uri.parse('$_kApi/api/imobgrowth/admin/sites/overview'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final list = (jsonDecode(res.body)['sites'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() {
        _overview = list;
        _overviewLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _overviewFail = 'Não foi possível carregar leads e imóveis dos sites agora.';
        _overviewLoading = false;
      });
    }
  }

  Future<void> _loadErrors() async {
    setState(() {
      _errorsLoading = true;
      _errorsFail = null;
    });
    try {
      final res = await ref.read(convexClientProvider).query('app_errors:list', {
        'status': 'open',
        'search': '',
        'sourceApp': 'all',
        'sourceApps': ['imobgrowth_site'],
        'sort': 'recent',
      });
      if (!mounted) return;
      setState(() {
        _errors = (res as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _errorsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorsFail = 'Não foi possível carregar os erros agora.';
        _errorsLoading = false;
      });
    }
  }

  DateTime? _when(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    return DateTime.tryParse(raw.toString())?.toLocal();
  }

  int get _errors24h {
    final limit = DateTime.now().subtract(const Duration(hours: 24));
    return _errors.where((e) {
      final d = _when(e['lastSeenAt']);
      return d != null && d.isAfter(limit);
    }).length;
  }

  bool _isOn(Map<String, dynamic> s) =>
      _enabledOverride[s['slug']] ?? (s['enabled'] != false);

  int _n(Map<String, dynamic> s, String k) => (s[k] as num?)?.toInt() ?? 0;

  List<Map<String, dynamic>> get _active =>
      _overview.where((s) => s['status'] == 'active' && _isOn(s)).toList();

  int get _disabledCount => _overview.where((s) => !_isOn(s)).length;

  int get _withDomain => _overview
      .where((s) => (s['host'] ?? '').toString().isNotEmpty)
      .length;

  int get _propertiesOnSite =>
      _active.fold(0, (a, s) => a + _n(s, 'propertiesOnSite'));

  int get _leads30d => _overview.fold(0, (a, s) => a + _n(s, 'leads30d'));

  List<Map<String, dynamic>> get _withoutLeads =>
      _active.where((s) => _n(s, 'leads30d') == 0).toList();

  (String, Color, IconData) get _health {
    if (_errors24h >= 10) {
      return ('Precisa de atenção', _red, Icons.warning_rounded);
    }
    if (_errors24h > 0 ||
        (_active.isNotEmpty && _withoutLeads.length == _active.length)) {
      return ('Atenção moderada', _amber, Icons.info_rounded);
    }
    return ('Saudável', _emerald, Icons.check_circle_rounded);
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Link copiado!',
            style: alnText(12.5, weight: FontWeight.w700, color: Colors.black)),
        backgroundColor: _emerald,
      ),
    );
  }

  String _ago(DateTime? d) {
    if (d == null) return '—';
    final diff = DateTime.now().difference(d);
    if (diff.inDays >= 1) return 'há ${diff.inDays}d';
    if (diff.inHours >= 1) return 'há ${diff.inHours}h';
    return 'há ${diff.inMinutes.clamp(1, 59)}min';
  }

  // ── UI ─────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      mostrarAssistente: false,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _hero(),
                const SizedBox(height: 16),
                const AppPerfilCard(infra: 'imobgrowth', app: 'sites'),
                const SizedBox(height: 28),
                ImobStrategicSection(
                  number: '01',
                  title: 'Sites dos clientes',
                  subtitle: 'Ligar, desligar, abrir e copiar o link de cada site',
                  icon: Icons.public_rounded,
                  color: _emerald,
                  child: TriforceSitesManagementScreen(
                    onlyInfra: true,
                    embedded: true,
                    onSites: (sites) {
                      if (!mounted) return;
                      setState(() {
                        _enabledOverride = {
                          for (final s in sites)
                            if (s['slug'] != null) '${s['slug']}': s['enabled'] != false,
                        };
                      });
                    },
                  ),
                ),
                const SizedBox(height: 28),
                ImobStrategicSection(
                  number: '02',
                  title: 'Leads, conversão & saúde',
                  subtitle: 'Quanto cada site gera de contato e o que está quebrando',
                  icon: Icons.monitor_heart_rounded,
                  color: _sky,
                  child: _leadsBody(),
                ),
                const SizedBox(height: 28),
                ImobStrategicSection(
                  number: '03',
                  title: 'Site institucional & checklist',
                  subtitle: 'O site do próprio ImobGrowth e o que falta para escalar',
                  icon: Icons.flag_rounded,
                  color: _amber,
                  child: _institutionalBody(),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _hero() {
    final loading = _overviewLoading;
    String v(int n) => loading ? '…' : '$n';
    return ImobStrategicHero(
      title: 'ImobGrowth Sites',
      subtitle:
          'Central estratégica dos sites: presença, leads, saúde e distribuição',
      icon: Icons.public_rounded,
      color: _teal,
      health: _health,
      kpis: [
        ImobKpiTile(label: 'Sites ativos', value: v(_active.length), icon: Icons.check_circle_rounded, color: _emerald),
        ImobKpiTile(label: 'Desligados', value: v(_disabledCount), icon: Icons.pause_circle_rounded, color: _disabledCount > 0 ? _amber : Colors.white54),
        ImobKpiTile(label: 'Domínio próprio', value: v(_withDomain), icon: Icons.dns_rounded, color: _sky),
        ImobKpiTile(label: 'Imóveis no ar', value: v(_propertiesOnSite), icon: Icons.home_work_rounded, color: _teal),
        ImobKpiTile(label: 'Leads 30 dias', value: v(_leads30d), icon: Icons.person_add_alt_1_rounded, color: _emerald),
        ImobKpiTile(label: 'Erros 24h', value: _errorsLoading ? '…' : '$_errors24h', icon: Icons.bug_report_rounded, color: _errors24h > 0 ? _red : _emerald),
      ],
    );
  }

  // ── Leads e saúde ──────────────────────────────────────────────────────────
  Widget _leadsBody() {
    final ranked = [..._overview]
      ..sort((a, b) => _n(b, 'leads30d').compareTo(_n(a, 'leads30d')));
    final noLeads = _withoutLeads;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ImobPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Leads por site · últimos 30 dias',
                        style: alnText(14, weight: FontWeight.w700)),
                  ),
                  IconButton(
                    tooltip: 'Atualizar',
                    onPressed: _overviewLoading ? null : _loadOverview,
                    icon: const Icon(Icons.refresh_rounded,
                        size: 18, color: Colors.white70),
                  ),
                ],
              ),
              Text(
                  'Conversão = leads ÷ imóveis publicados. Ainda não há contador de visitas.',
                  style: alnText(11.5, color: kAlnTextSec)),
              const SizedBox(height: 12),
              if (_overviewLoading)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(
                      child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))),
                )
              else if (_overviewFail != null)
                Text(_overviewFail!, style: alnText(12, color: _red))
              else if (ranked.isEmpty)
                Text('Nenhum site cadastrado ainda.',
                    style: alnText(12, color: kAlnTextSec))
              else ...[
                if (noLeads.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _amber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _amber.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_rounded, size: 16, color: _amber),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                              '${noLeads.length} site(s) ativo(s) sem nenhum lead em 30 dias: ${noLeads.take(4).map((s) => s['name']).join(', ')}${noLeads.length > 4 ? '…' : ''}',
                              style: alnText(11.5, color: _amber)),
                        ),
                      ],
                    ),
                  ),
                for (final s in ranked) _leadRow(s),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        ImobPanel(
          border: _errors.isNotEmpty ? _red.withValues(alpha: 0.35) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.bug_report_rounded, size: 18, color: _red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                        'Erros dos sites · ${_errorsLoading ? '…' : '${_errors.length} abertos'}',
                        style: alnText(14, weight: FontWeight.w700)),
                  ),
                  IconButton(
                    tooltip: 'Atualizar',
                    onPressed: _errorsLoading ? null : _loadErrors,
                    icon: const Icon(Icons.refresh_rounded,
                        size: 18, color: Colors.white70),
                  ),
                  TextButton(
                    onPressed: () => context.go(_kErrorsRoute),
                    child: Text('Ver todos',
                        style: alnText(12, weight: FontWeight.w700, color: _sky)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (_errorsLoading)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(
                      child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))),
                )
              else if (_errorsFail != null)
                FlowErrorView(error: _errorsFail!, onRetry: _loadErrors, compact: true)
              else if (_errors.isEmpty)
                Text('Nenhum erro aberto nos sites. 🎉',
                    style: alnText(12, color: _emerald))
              else
                for (final e in _errors.take(6)) _errorTile(e),
            ],
          ),
        ),
      ],
    );
  }

  Widget _leadRow(Map<String, dynamic> s) {
    final on = _isOn(s);
    final leads = _n(s, 'leads30d');
    final props = _n(s, 'propertiesOnSite');
    final per = s['leadsPerProperty'];
    final host = (s['host'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kImobCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAlnBorder),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 230,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.circle, size: 8, color: on ? _emerald : _red),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text('${s['name'] ?? s['slug']}',
                          overflow: TextOverflow.ellipsis,
                          style: alnText(13, weight: FontWeight.w800)),
                    ),
                  ],
                ),
                Text(host.isNotEmpty ? host : '/${s['slug']}',
                    overflow: TextOverflow.ellipsis,
                    style: alnText(11, color: kAlnTextSec)),
              ],
            ),
          ),
          _stat('Leads', '$leads', leads > 0 ? _emerald : kAlnTextSec),
          _stat('Formulário', '${_n(s, 'leadsForm30d')}', Colors.white70),
          _stat('WhatsApp', '${_n(s, 'leadsWhatsapp30d')}', Colors.white70),
          _stat('Imóveis', '$props', Colors.white70),
          _stat('Leads/imóvel', per == null ? '—' : '$per', _sky),
          _stat('Último lead', _ago(_when(s['lastLeadAt'])), kAlnTextSec),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return SizedBox(
      width: 86,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: alnText(14, weight: FontWeight.w800, color: color)),
          Text(label, style: alnText(10.5, color: kAlnTextSec)),
        ],
      ),
    );
  }

  Widget _errorTile(Map<String, dynamic> e) {
    final count = (e['occurrenceCount'] as num?)?.toInt() ?? 1;
    return InkWell(
      onTap: () => context.go(_kErrorsRoute),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: kImobCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kAlnBorder),
        ),
        child: Row(
          children: [
            const Icon(Icons.language_rounded, size: 16, color: _teal),
            const SizedBox(width: 10),
            Expanded(
              child: Text('${e['message'] ?? 'Erro sem mensagem'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(12)),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: _red.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text('×$count',
                  style: alnText(11, weight: FontWeight.w800, color: _red)),
            ),
          ],
        ),
      ),
    );
  }

  // ── Institucional + checklist ──────────────────────────────────────────────
  Widget _institutionalBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ImobPanel(
          border: _teal.withValues(alpha: 0.35),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.rocket_launch_rounded, size: 18, color: _teal),
                  const SizedBox(width: 8),
                  Text('Site do ImobGrowth',
                      style: alnText(14, weight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                  'A vitrine comercial do produto: apresentação, produtos e planos publicados na Precificação.',
                  style: alnText(11.5, color: kAlnTextSec)),
              const SizedBox(height: 12),
              _linkRow('Página inicial', _kInstitucional),
              _linkRow('Planos', '$_kInstitucional/planos'),
              _linkRow('Produto · App', '$_kInstitucional/produtos/app'),
              _linkRow('Vitrine pública de sites (API)',
                  '$_kApi/api/imobgrowth/public/sites'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ImobChecklistView(
          prefsKey: _kChecklistPrefs,
          groups: _checklist,
          onProgress: (done, total) {
            if (!mounted || (done == _checkDone && total == _checkTotal)) return;
            setState(() {
              _checkDone = done;
              _checkTotal = total;
            });
          },
        ),
      ],
    );
  }

  Widget _linkRow(String label, String url) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 210,
            child: Text(label, style: alnText(12.5, weight: FontWeight.w700)),
          ),
          Expanded(
            child: Text(url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: alnText(11.5, color: kAlnTextSec)),
          ),
          IconButton(
            tooltip: 'Copiar link',
            onPressed: () => _copy(url),
            icon: const Icon(Icons.copy_rounded, size: 16, color: Colors.white70),
          ),
          IconButton(
            tooltip: 'Abrir',
            onPressed: () => _open(url),
            icon: const Icon(Icons.open_in_new_rounded, size: 16, color: _teal),
          ),
        ],
      ),
    );
  }
}
