import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';
import '../../imobgrowth/data/imobgrowth_repository.dart';
import 'alinhamento_theme.dart';
import 'app_perfil_card.dart';
import 'aln_page_widgets.dart';
import 'imob_strategic_widgets.dart';
import 'triforce_corretorlink_versions_screen.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kErrorsRoute = '/alinhamento/operacao/infra-ia/imobgrowth/logs-erros';
const _kChecklistPrefs = 'imob_app_checklist_v1';

const _checklist = <(String, List<ImobCheckItem>)>[
  (
    'Produto',
    [
      ImobCheckItem('onboarding', 'Onboarding do corretor',
          'Primeiro acesso guiado até a primeira captação.', Icons.waving_hand_rounded),
      ImobCheckItem('push', 'Notificações push',
          'Aviso de lead novo, follow-up e resposta de cliente.', Icons.notifications_active_rounded),
      ImobCheckItem('deeplinks', 'Deep links',
          'Abrir lead/conversa direto do WhatsApp e do e-mail.', Icons.link_rounded),
    ],
  ),
  (
    'Marca e lojas',
    [
      ImobCheckItem('icone', 'Ícone e splash',
          'Identidade final do app em todas as densidades.', Icons.image_rounded),
      ImobCheckItem('play', 'Google Play',
          'Ficha da loja, screenshots e faixa de teste interno.', Icons.android_rounded),
      ImobCheckItem('appstore', 'App Store',
          'Conta, build iOS e revisão (ou manter só PWA).', Icons.phone_iphone_rounded),
    ],
  ),
  (
    'Confiança e dados',
    [
      ImobCheckItem('dominio', 'Domínio do PWA',
          'imobgrowth.fgaos.com.br com HTTPS e instalação testada.', Icons.language_rounded),
      ImobCheckItem('termos', 'Termos e privacidade (LGPD)',
          'Links publicados no app e nas lojas.', Icons.verified_user_rounded),
      ImobCheckItem('analytics', 'Analytics de uso',
          'Eventos de ativação e retenção do app.', Icons.insights_rounded),
    ],
  ),
];

/// Página estratégica única do app ImobGrowth: visão geral, distribuição,
/// adoção/saúde (com logs de erros) e checklist de lançamento.
class TriforceImobGrowthAppScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthAppScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthAppScreen> createState() =>
      _TriforceImobGrowthAppScreenState();
}

class _TriforceImobGrowthAppScreenState
    extends ConsumerState<TriforceImobGrowthAppScreen> {
  static const _sky = Color(0xFF0EA5E9);
  static const _emerald = Color(0xFF10B981);
  static const _amber = Color(0xFFF59E0B);
  static const _red = Color(0xFFEF4444);
  static const _card = kImobCard;

  List<Map<String, dynamic>> _releases = [];
  List<Map<String, dynamic>> _builds = [];
  Map<String, int> _installs = {};
  Map<String, int> _byVersion = {};

  List<Map<String, dynamic>> _errors = [];
  bool _errorsLoading = true;
  String? _errorsFail;

  int _checkDone = 0;
  int _checkTotal = 0;

  @override
  void initState() {
    super.initState();
    _loadErrors();
    _loadAdoption();
  }

  // ── Dados ──────────────────────────────────────────────────────────────────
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
        'sourceApps': ['imobgrowth', 'imobgrowth_site'],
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorsFail = 'Não foi possível carregar os erros agora.';
        _errorsLoading = false;
      });
    }
  }

  Future<void> _loadAdoption() async {
    try {
      final res = await ref
          .read(convexClientProvider)
          .query('app_clients:list', {'limit': 300});
      final byVersion = <String, int>{};
      if (res is List) {
        for (final item in res.whereType<Map>()) {
          final flavor = (item['appFlavor'] ?? item['app_flavor'] ?? '')
              .toString()
              .toLowerCase();
          if (!flavor.contains('imob')) continue;
          final v = (item['appVersion'] ?? item['app_version'] ?? item['version'] ?? '')
              .toString()
              .trim();
          if (v.isEmpty) continue;
          byVersion[v] = (byVersion[v] ?? 0) + 1;
        }
      }
      if (mounted) setState(() => _byVersion = byVersion);
    } catch (_) {}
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

  Map<String, dynamic>? get _latestRelease =>
      _releases.isNotEmpty ? _releases.first : null;

  String get _latestVersionName {
    final r = _latestRelease;
    if (r == null) return '—';
    return '${r['versionName'] ?? r['version_name'] ?? '—'}';
  }

  Map<String, dynamic>? get _lastBuild =>
      _builds.isNotEmpty ? _builds.first : null;

  bool get _forceActive => _releases.any((r) => r['force'] == true);

  int get _totalInstalls => _installs.values.fold(0, (a, b) => a + b);

  bool get _lastBuildFailed {
    final b = _lastBuild;
    if (b == null) return false;
    final c = b['conclusion']?.toString() ?? '';
    return c == 'failure' || c == 'timed_out';
  }

  (String, Color, IconData) get _health {
    if (_lastBuildFailed || _errors24h >= 10) {
      return ('Precisa de atenção', _red, Icons.warning_rounded);
    }
    if (_errors24h > 0) {
      return ('Estável, com erros recentes', _amber, Icons.info_rounded);
    }
    return ('Saudável', _emerald, Icons.check_circle_rounded);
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
                const AppPerfilCard(infra: 'imobgrowth', app: 'app'),
                const SizedBox(height: 28),
                _section(
                  '01',
                  'Versões & Distribuição',
                  'Releases OTA, builds na nuvem e canais de instalação',
                  Icons.system_update_rounded,
                  _emerald,
                  TriforceCorretorLinkVersionsScreen(
                    slug: 'imobgrowth',
                    title: 'ImobGrowth',
                    pwaUrl: 'https://imobgrowth.fgaos.com.br',
                    flavorMatch: 'imob',
                    embedded: true,
                    tenantsLoader: () async => [
                      for (final t in await ref.read(imobAdminTenantsProvider.future))
                        (slug: t.slug, name: t.name),
                    ],
                    onSnapshot: (rel, builds, installs) {
                      if (!mounted) return;
                      setState(() {
                        _releases = rel;
                        _builds = builds;
                        _installs = installs;
                      });
                    },
                  ),
                ),
                const SizedBox(height: 28),
                _section(
                  '02',
                  'Adoção & Saúde',
                  'Quem está em qual versão e o que está quebrando',
                  Icons.monitor_heart_rounded,
                  _sky,
                  _healthBody(),
                ),
                const SizedBox(height: 28),
                _section(
                  '03',
                  'Roadmap & Checklist de lançamento',
                  'O que falta para o app ser um produto de loja',
                  Icons.flag_rounded,
                  _amber,
                  _roadmapBody(),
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
    final b = _lastBuild;
    final bConclusion = b == null
        ? '—'
        : (b['status'] == 'in_progress' || b['status'] == 'queued')
            ? 'Compilando'
            : (b['conclusion'] == 'success' ? 'Sucesso' : 'Falhou');
    return ImobStrategicHero(
      title: 'ImobGrowth App',
      subtitle:
          'Central estratégica do aplicativo: versão, adoção, saúde e lançamento',
      icon: Icons.phone_iphone_rounded,
      color: _sky,
      health: _health,
      kpis: [
        _kpi('Versão atual', _latestVersionName, Icons.new_releases_rounded, _emerald),
        _kpi('Instalações', '$_totalInstalls', Icons.download_done_rounded, _sky),
        _kpi('Último build', bConclusion, Icons.build_circle_rounded,
            _lastBuildFailed ? _red : _emerald),
        _kpi('Update obrigatório', _forceActive ? 'Ativo' : 'Não', Icons.lock_rounded,
            _forceActive ? _amber : Colors.white54),
        _kpi('Erros 24h', _errorsLoading ? '…' : '$_errors24h',
            Icons.bug_report_rounded, _errors24h > 0 ? _red : _emerald),
        _kpi('Lançamento', '$_checkDone/$_checkTotal', Icons.flag_rounded, _amber),
      ],
    );
  }

  Widget _kpi(String label, String value, IconData icon, Color color) =>
      ImobKpiTile(label: label, value: value, icon: icon, color: color);

  Widget _section(String n, String title, String subtitle, IconData icon,
          Color color, Widget child) =>
      ImobStrategicSection(
        number: n,
        title: title,
        subtitle: subtitle,
        icon: icon,
        color: color,
        child: child,
      );

  Widget _panel({required Widget child, Color? border}) =>
      ImobPanel(border: border, child: child);

  // ── Adoção & saúde ─────────────────────────────────────────────────────────
  Widget _healthBody() {
    final latest = _latestVersionName;
    final maxCount =
        _byVersion.values.fold<int>(1, (a, b) => b > a ? b : a);
    final versions = _byVersion.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Erros agrupados por versão.
    final errByVersion = <String, int>{};
    for (final e in _errors) {
      final v = (e['appVersion'] ?? '').toString();
      if (v.isEmpty) continue;
      errByVersion[v] =
          (errByVersion[v] ?? 0) + ((e['occurrenceCount'] as num?)?.toInt() ?? 1);
    }
    final worst = errByVersion.entries.isEmpty
        ? null
        : (errByVersion.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value)))
            .first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Instalações por versão',
                  style: alnText(14, weight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                  'Versões antigas indicam usuários sem a última atualização.',
                  style: alnText(11.5, color: kAlnTextSec)),
              const SizedBox(height: 12),
              if (versions.isEmpty)
                Text(
                    'Os aparelhos ainda não reportam a versão instalada. Quando reportarem, a distribuição aparece aqui.',
                    style: alnText(12, color: kAlnTextSec))
              else
                for (final v in versions.take(8))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 90,
                          child: Text('v${v.key}',
                              style: alnText(12.5, weight: FontWeight.w700)),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: LinearProgressIndicator(
                              value: v.value / maxCount,
                              minHeight: 10,
                              backgroundColor: Colors.white10,
                              valueColor: AlwaysStoppedAnimation(
                                  v.key == latest ? _emerald : _amber),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                            '${v.value}${v.key == latest ? ' · atual' : ''}',
                            style: alnText(11.5, color: kAlnTextSec)),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _panel(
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
                        'Logs de Erros · ${_errorsLoading ? '…' : '${_errors.length} abertos'}',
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
              if (worst != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                      'Versão com mais ocorrências: v${worst.key} (${worst.value})',
                      style: alnText(11.5, color: _amber)),
                ),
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
                Text('Nenhum erro aberto no app ou no site. 🎉',
                    style: alnText(12, color: _emerald))
              else
                for (final e in _errors.take(6)) _errorTile(e),
            ],
          ),
        ),
      ],
    );
  }

  Widget _errorTile(Map<String, dynamic> e) {
    final isSite = e['sourceApp']?.toString() == 'imobgrowth_site';
    final count = (e['occurrenceCount'] as num?)?.toInt() ?? 1;
    final version = (e['appVersion'] ?? '').toString();
    return InkWell(
      onTap: () => context.go(_kErrorsRoute),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kAlnBorder),
        ),
        child: Row(
          children: [
            Icon(isSite ? Icons.language_rounded : Icons.phone_iphone_rounded,
                size: 16, color: isSite ? const Color(0xFF14B8A6) : _sky),
            const SizedBox(width: 10),
            Expanded(
              child: Text('${e['message'] ?? 'Erro sem mensagem'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(12)),
            ),
            const SizedBox(width: 10),
            if (version.isNotEmpty)
              Text('v$version  ', style: alnText(11, color: kAlnTextSec)),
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

  // ── Roadmap ────────────────────────────────────────────────────────────────
  Widget _roadmapBody() {
    return ImobChecklistView(
      prefsKey: _kChecklistPrefs,
      groups: _checklist,
      onProgress: (done, total) {
        if (!mounted || (done == _checkDone && total == _checkTotal)) return;
        setState(() {
          _checkDone = done;
          _checkTotal = total;
        });
      },
    );
  }
}
