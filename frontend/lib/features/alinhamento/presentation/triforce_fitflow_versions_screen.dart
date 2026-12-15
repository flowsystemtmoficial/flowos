import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

const Color _verBgCard = Color(0xFF101218);
const Color _verCyan = Color(0xFF00E5FF);
const Color _verEmerald = Color(0xFF10B981);
const Color _verPurple = Color(0xFFA855F7);
const Color _verAmber = Color(0xFFF59E0B);

class TriforceFitflowVersionsScreen extends ConsumerStatefulWidget {
  const TriforceFitflowVersionsScreen({super.key});

  @override
  ConsumerState<TriforceFitflowVersionsScreen> createState() =>
      _TriforceFitflowVersionsScreenState();
}

class _TriforceFitflowVersionsScreenState
    extends ConsumerState<TriforceFitflowVersionsScreen> {
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _error;
  Timer? _autoRefreshTimer;
  Timer? _fastPollTimer;
  DateTime? _lastUpdated;

  int _activeTab = 0; // 0 = Releases OTA, 1 = CTs & Versões, 2 = Dispositivos
  String _devicePlatformFilter = 'all';
  final _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _otaReleases = [];
  String? _releasesError;
  List<Map<String, dynamic>> _buildRuns = [];
  List<Map<String, dynamic>> _organizations = [];
  List<Map<String, dynamic>> _clients = [];
  Map<String, dynamic> _globalStats = {};
  final Map<String, Map<String, dynamic>> _orgStats = {};

  @override
  void initState() {
    super.initState();
    _loadAll();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _loadAll(silent: true),
    );
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _fastPollTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _syncFastPolling(List<Map<String, dynamic>> runs) {
    final hasActive = runs.any((r) {
      final st = r['status']?.toString();
      return st == 'queued' || st == 'in_progress';
    });
    if (hasActive && _fastPollTimer == null) {
      _fastPollTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _loadAll(silent: true),
      );
    } else if (!hasActive && _fastPollTimer != null) {
      _fastPollTimer?.cancel();
      _fastPollTimer = null;
    }
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    _releasesError = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final convex = ref.read(convexClientProvider);
      final authService = ref.read(authServiceProvider);

      final results = await Future.wait([
        authService.getAndroidOtaReleases(token: token).catchError((Object _) {
          _releasesError =
              'Falha ao carregar os releases (verifique a conexão). Use o botão de atualizar para tentar de novo.';
          return <Map<String, dynamic>>[];
        }),
        convex.query('organizations:list', {}).catchError((_) => <dynamic>[]),
        convex.query('app_clients:stats', {}).catchError((_) => <String, dynamic>{}),
        convex.query('app_clients:list', {'limit': 120}).catchError((_) => <dynamic>[]),
        authService.getAndroidBuildRuns(token: token).catchError((_) => <Map<String, dynamic>>[]),
      ]);

      final orgs = (results[1] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final clients = (results[3] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final buildRuns = results[4] as List<Map<String, dynamic>>;

      if (!mounted) return;
      setState(() {
        _otaReleases = results[0] as List<Map<String, dynamic>>;
        _buildRuns = buildRuns;
        _organizations = orgs;
        _globalStats = Map<String, dynamic>.from(results[2] as Map? ?? {});
        _clients = clients;
        _lastUpdated = DateTime.now();
        _isLoading = false;
      });
      _syncFastPolling(buildRuns);

      unawaited(_loadPerOrgStats(orgs));
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        setState(() {
          _error = 'Erro ao carregar versões do FitFlow: $e';
          _isLoading = false;
        });
      }
    } finally {
      _isRefreshing = false;
    }
  }

  Future<void> _loadPerOrgStats(List<Map<String, dynamic>> orgs) async {
    final convex = ref.read(convexClientProvider);
    final next = <String, Map<String, dynamic>>{};
    for (final org in orgs) {
      final id = org['_id']?.toString() ?? org['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      try {
        final s = await convex.query('app_clients:stats', {'organizationId': id});
        if (s is Map) next[id] = Map<String, dynamic>.from(s);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _orgStats
        ..clear()
        ..addAll(next);
    });
  }

  Future<void> _downloadApk(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _copy(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado!', style: alnText(12)),
        backgroundColor: _verEmerald,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totals = Map<String, dynamic>.from(_globalStats['totals'] as Map? ?? {});
    final apkTotal = totals['apk'] as int? ?? 0;
    final pwaWebTotal =
        (totals['pwa_ios'] as int? ?? 0) +
        (totals['pwa_android'] as int? ?? 0) +
        (totals['web'] as int? ?? 0);
    final forcedCount = _otaReleases.where((r) => r['force'] == true).length;

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeroHeader(),
            const SizedBox(height: 16),
            _buildKpiStrip(apkTotal, pwaWebTotal, forcedCount),
            const SizedBox(height: 16),
            if (_buildRuns.isNotEmpty) ...[
              _buildCloudBuildsPanel(),
              const SizedBox(height: 16),
            ],
            _buildTabAndSearchBar(),
            const SizedBox(height: 18),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 64),
                child: Center(child: CircularProgressIndicator(color: _verCyan)),
              )
            else if (_error != null)
              _buildErrorBox()
            else if (_activeTab == 0)
              _buildOtaReleasesTab()
            else if (_activeTab == 1)
              _buildOrgsVersionsTab()
            else
              _buildDevicesTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroHeader() {
    final syncLabel = _lastUpdated == null
        ? 'AUTO-SYNC · 20s'
        : 'AUTO-SYNC · ${_lastUpdated!.hour.toString().padLeft(2, '0')}:${_lastUpdated!.minute.toString().padLeft(2, '0')}:${_lastUpdated!.second.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _verCyan.withValues(alpha: 0.14),
            _verEmerald.withValues(alpha: 0.08),
            const Color(0xFF12151E),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _verCyan.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_verCyan, _verEmerald],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(Icons.system_update_rounded, color: Colors.black, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'VERSÕES & DISTRIBUIÇÃO',
                      style: alnText(20, weight: FontWeight.w900, color: Colors.white, spacing: 1.0),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _verEmerald.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _verEmerald.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: _verEmerald),
                          ),
                          const SizedBox(width: 6),
                          Text(syncLabel, style: alnText(10, weight: FontWeight.w700, color: _verEmerald)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  'Central de releases OTA Android, controle de versionamento por academia (CT), links /baixar e dispositivos conectados.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: () => _showPublishCloudDialog(),
            style: FilledButton.styleFrom(
              backgroundColor: _verEmerald,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            ),
            icon: const Icon(Icons.cloud_upload_rounded, size: 17),
            label: Text('Publicar Versão', style: alnText(12, weight: FontWeight.w800, color: Colors.black)),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: _showDeployGuideDialog,
            style: OutlinedButton.styleFrom(
              foregroundColor: _verCyan,
              side: BorderSide(color: _verCyan.withValues(alpha: 0.45)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            icon: const Icon(Icons.rocket_launch_rounded, size: 16),
            label: Text('Como Publicar', style: alnText(12, weight: FontWeight.w700, color: _verCyan)),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: _isLoading ? null : () => _loadAll(),
            tooltip: 'Sincronizar agora',
            style: IconButton.styleFrom(
              backgroundColor: _verCyan.withValues(alpha: 0.12),
              side: BorderSide(color: _verCyan.withValues(alpha: 0.4)),
            ),
            icon: const Icon(Icons.sync_rounded, color: _verCyan, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiStrip(int apkTotal, int pwaWebTotal, int forcedCount) {
    final cards = [
      _kpiCard('RELEASES OTA', '${_otaReleases.length}', '$forcedCount obrigatório(s)', Icons.cloud_sync_rounded, _verCyan),
      _kpiCard('INSTALAÇÕES APK', '$apkTotal', 'Android nativo', Icons.android_rounded, _verEmerald),
      _kpiCard('PWA + WEB', '$pwaWebTotal', 'iOS / Navegador', Icons.language_rounded, _verPurple),
      _kpiCard('CTs CONFIGURADOS', '${_organizations.length}', 'Academias no ecossistema', Icons.fitness_center_rounded, _verAmber),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 760) {
          return Row(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                Expanded(child: cards[i]),
                if (i < cards.length - 1) const SizedBox(width: 12),
              ],
            ],
          );
        }
        return GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.9,
          children: cards,
        );
      },
    );
  }

  Widget _kpiCard(String label, String value, String sub, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _verBgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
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
                Text(label, style: alnText(10, weight: FontWeight.w700, color: kAlnTextSec), overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(value, style: alnText(20, weight: FontWeight.w900, color: Colors.white)),
                Text(sub, style: alnText(10.5, color: color.withValues(alpha: 0.85)), overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabAndSearchBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _verBgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _tabPill(0, 'Releases OTA (${_otaReleases.length})', Icons.cloud_sync_rounded, _verCyan),
          _tabPill(1, 'Versões por CT (${_organizations.length})', Icons.storefront_rounded, _verAmber),
          _tabPill(2, 'Dispositivos (${_clients.length})', Icons.devices_rounded, _verEmerald),
          SizedBox(
            width: 300,
            child: TextField(
              controller: _searchCtrl,
              style: alnText(12.5),
              decoration: InputDecoration(
                hintText: 'Filtrar por slug, CT, versão ou dispositivo...',
                hintStyle: alnText(12, color: Colors.white38),
                prefixIcon: const Icon(Icons.search_rounded, size: 17, color: _verCyan),
                filled: true,
                fillColor: const Color(0xFF0B0D12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Colors.white12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabPill(int idx, String label, IconData icon, Color color) {
    final sel = _activeTab == idx;
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: sel ? color : kAlnTextSec),
          const SizedBox(width: 6),
          Text(
            label,
            style: alnText(12, weight: sel ? FontWeight.w800 : FontWeight.w500, color: sel ? Colors.white : Colors.white70),
          ),
        ],
      ),
      selected: sel,
      selectedColor: color.withValues(alpha: 0.2),
      backgroundColor: const Color(0xFF0B0D12),
      side: BorderSide(color: sel ? color : Colors.white12),
      onSelected: (_) => setState(() => _activeTab = idx),
    );
  }

  Widget _buildOtaReleasesTab() {
    final q = _searchCtrl.text.trim().toLowerCase();
    final list = _otaReleases.where((r) {
      if (q.isEmpty) return true;
      final slug = '${r['slug'] ?? ''}'.toLowerCase();
      final ver = '${r['versionName'] ?? ''}'.toLowerCase();
      return slug.contains(q) || ver.contains(q);
    }).toList();

    if (list.isEmpty) {
      return _emptyBox(
        _releasesError ?? 'Nenhum release OTA encontrado.',
        'Publique um APK pelo Dashboard (apk-publish ou wl-apk) para gerenciar aqui.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final ota in list) ...[
          _buildOtaCard(ota),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  String? _formatDateTime(dynamic raw) {
    if (raw == null) return null;
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return null;
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y às $hh:$mm';
  }

  Widget _buildCloudBuildsPanel() {
    final activeCount = _buildRuns.where((r) {
      final st = r['status']?.toString();
      return st == 'queued' || st == 'in_progress';
    }).length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _verBgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (activeCount > 0 ? _verCyan : Colors.white12).withValues(alpha: activeCount > 0 ? 0.5 : 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                activeCount > 0 ? Icons.sync_rounded : Icons.cloud_done_rounded,
                size: 16,
                color: activeCount > 0 ? _verCyan : _verEmerald,
              ),
              const SizedBox(width: 8),
              Text(
                activeCount > 0
                    ? 'BUILD EM TEMPO REAL ($activeCount em andamento · atualiza a cada 5s)'
                    : 'HISTÓRICO DE BUILDS NA NUVEM (GITHUB ACTIONS)',
                style: alnText(11, weight: FontWeight.w800, color: activeCount > 0 ? _verCyan : kAlnTextSec, spacing: 0.6),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final run in _buildRuns.take(4)) _buildRunChip(run),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRunChip(Map<String, dynamic> run) {
    final status = run['status']?.toString() ?? '';
    final conclusion = run['conclusion']?.toString() ?? '';
    final runNumber = run['runNumber']?.toString() ?? '?';
    final currentStep = run['currentStep']?.toString();
    final completedSteps = (run['completedSteps'] as num?)?.toInt() ?? 0;
    final totalSteps = (run['totalSteps'] as num?)?.toInt() ?? 0;
    final htmlUrl = run['htmlUrl']?.toString() ?? '';
    final createdAt = _formatDateTime(run['createdAt']);

    final isRunning = status == 'in_progress' || status == 'queued';
    final isSuccess = conclusion == 'success';
    final isCancelled = conclusion == 'cancelled';

    final Color color = isRunning
        ? _verCyan
        : isSuccess
            ? _verEmerald
            : isCancelled
                ? _verAmber
                : Colors.redAccent;

    final String label = status == 'queued'
        ? 'Na fila'
        : status == 'in_progress'
            ? 'Compilando'
            : isSuccess
                ? 'Sucesso'
                : isCancelled
                    ? 'Cancelado'
                    : 'Falhou';

    return Container(
      width: 290,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0D12),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isRunning)
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 2, color: color),
                )
              else
                Icon(
                  isSuccess
                      ? Icons.check_circle_rounded
                      : isCancelled
                          ? Icons.cancel_rounded
                          : Icons.error_rounded,
                  size: 14,
                  color: color,
                ),
              const SizedBox(width: 6),
              Text('#$runNumber · $label', style: alnText(12, weight: FontWeight.w800, color: color)),
              const Spacer(),
              if (htmlUrl.isNotEmpty)
                InkWell(
                  onTap: () => _downloadApk(htmlUrl),
                  child: Text('Logs ↗', style: alnText(11, weight: FontWeight.w700, color: _verCyan)),
                ),
            ],
          ),
          if (createdAt != null) ...[
            const SizedBox(height: 4),
            Text(createdAt, style: alnText(10.5, color: kAlnTextSec)),
          ],
          if (isRunning && totalSteps > 0) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: completedSteps / totalSteps,
                minHeight: 4,
                backgroundColor: Colors.white10,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Etapa $completedSteps/$totalSteps: ${currentStep ?? 'Executando...'}',
              style: alnText(10.5, color: Colors.white70),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ] else if (isRunning && currentStep != null) ...[
            const SizedBox(height: 4),
            Text(currentStep, style: alnText(10.5, color: Colors.white70)),
          ],
        ],
      ),
    );
  }

  Widget _buildOtaCard(Map<String, dynamic> ota) {
    final slug = ota['slug']?.toString() ?? 'fitflow';
    final versionName = ota['versionName']?.toString() ?? '?';
    final versionCode = ota['versionCode']?.toString() ?? '?';
    final force = ota['force'] == true;
    final notes = ota['releaseNotes']?.toString().trim() ?? '';
    final generatedAt = _formatDateTime(ota['updatedAt'] ?? ota['createdAt']);
    final downloadUrl = ota['apkUrl']?.toString().trim().isNotEmpty == true
        ? ota['apkUrl'].toString().trim()
        : 'https://api.fgaos.com.br/downloads/android/$slug/app.apk';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _verBgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (force ? _verAmber : _verCyan).withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _verCyan.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.android_rounded, color: _verCyan, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(slug.toUpperCase(), style: alnText(15, weight: FontWeight.w800)),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: _verEmerald.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'v$versionName (code $versionCode)',
                              style: alnText(11, weight: FontWeight.w800, color: _verEmerald),
                            ),
                          ),
                          if (force) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: _verAmber.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text('OBRIGATÓRIA', style: alnText(10, weight: FontWeight.w800, color: _verAmber)),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          InkWell(
                            onTap: () => _copy(downloadUrl, 'Link do APK'),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(downloadUrl, style: alnText(11.5, color: kAlnTextSec)),
                                const SizedBox(width: 6),
                                const Icon(Icons.copy_rounded, size: 12, color: Colors.white38),
                              ],
                            ),
                          ),
                          if (generatedAt != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.schedule_rounded, size: 12, color: _verCyan),
                                const SizedBox(width: 4),
                                Text(
                                  'Gerada em $generatedAt',
                                  style: alnText(11.5, color: _verCyan, weight: FontWeight.w600),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton.icon(
                    onPressed: () => _downloadApk(downloadUrl),
                    style: FilledButton.styleFrom(
                      backgroundColor: _verCyan.withValues(alpha: 0.16),
                      foregroundColor: _verCyan,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      side: BorderSide(color: _verCyan.withValues(alpha: 0.45)),
                    ),
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: Text('Baixar APK', style: alnText(11.5, weight: FontWeight.w800, color: _verCyan)),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () => _showEditNotesDialog(slug, notes),
                    tooltip: 'Editar notas da versão',
                    icon: const Icon(Icons.notes_rounded, color: _verCyan, size: 19),
                  ),
                  Text('Obrigatória', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(width: 6),
                  Switch(
                    value: force,
                    activeThumbColor: _verAmber,
                    onChanged: (val) => _toggleOtaForce(slug, val),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () => _confirmDeleteOta(slug),
                    tooltip: 'Remover publicação OTA',
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                  ),
                ],
              ),
            ],
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white10),
              ),
              child: Text(
                'Changelog: $notes',
                style: alnText(11.5, color: Colors.white70),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOrgsVersionsTab() {
    final q = _searchCtrl.text.trim().toLowerCase();
    final orgs = _organizations.where((o) {
      if (q.isEmpty) return true;
      final name = '${o['name'] ?? ''}'.toLowerCase();
      final slug = '${o['slug'] ?? ''}'.toLowerCase();
      final ver = '${o['versionName'] ?? ''}'.toLowerCase();
      return name.contains(q) || slug.contains(q) || ver.contains(q);
    }).toList();

    if (orgs.isEmpty) {
      return _emptyBox('Nenhuma academia encontrada.', 'Tente limpar o filtro de busca.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final org in orgs) ...[
          _buildOrgVersionCard(org),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildOrgVersionCard(Map<String, dynamic> org) {
    final id = org['_id']?.toString() ?? org['id']?.toString() ?? '';
    final name = org['name']?.toString() ?? 'Sem nome';
    final slug = org['slug']?.toString() ?? '';
    final vName = org['versionName']?.toString() ?? '1.0.0';
    final vCode = org['versionCode']?.toString() ?? '1';
    final packageId = org['packageId']?.toString() ?? 'br.com.fitflow.$slug';

    final stats = _orgStats[id];
    final totals = Map<String, dynamic>.from(stats?['totals'] as Map? ?? {});
    final apk = totals['apk'] as int? ?? 0;
    final pwa = (totals['pwa_ios'] as int? ?? 0) + (totals['pwa_android'] as int? ?? 0);
    final web = totals['web'] as int? ?? 0;

    final otaMatch = _otaReleases.where((r) => r['slug']?.toString() == slug).firstOrNull;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _verBgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name, style: alnText(15, weight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: _verCyan.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('@$slug', style: alnText(10.5, weight: FontWeight.w700, color: _verCyan)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Config: v$vName (code $vCode) · $packageId',
                style: alnText(11.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 10,
                children: [
                  Text('APK: $apk', style: alnText(11, weight: FontWeight.w700, color: _verEmerald)),
                  Text('PWA: $pwa', style: alnText(11, weight: FontWeight.w700, color: _verCyan)),
                  Text('Web: $web', style: alnText(11, weight: FontWeight.w700, color: _verPurple)),
                  Text(
                    otaMatch != null
                        ? 'OTA: v${otaMatch['versionName']} (code ${otaMatch['versionCode']})'
                        : 'OTA: não publicado',
                    style: alnText(11, weight: FontWeight.w700, color: otaMatch != null ? _verAmber : Colors.white38),
                  ),
                ],
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (otaMatch != null)
                FilledButton.icon(
                  onPressed: () => _downloadApk(
                    otaMatch['apkUrl']?.toString().trim().isNotEmpty == true
                        ? otaMatch['apkUrl'].toString().trim()
                        : 'https://api.fgaos.com.br/downloads/android/$slug/app.apk',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _verCyan.withValues(alpha: 0.16),
                    foregroundColor: _verCyan,
                    side: BorderSide(color: _verCyan.withValues(alpha: 0.45)),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 15),
                  label: Text('Baixar APK', style: alnText(12, weight: FontWeight.w700, color: _verCyan)),
                ),
              OutlinedButton.icon(
                onPressed: () => _showEditVersionDialog(org),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _verAmber,
                  side: BorderSide(color: _verAmber.withValues(alpha: 0.45)),
                ),
                icon: const Icon(Icons.edit_rounded, size: 15),
                label: Text('Editar Versão', style: alnText(12, weight: FontWeight.w700, color: _verAmber)),
              ),
              FilledButton.icon(
                onPressed: () => _showPublishCloudDialog(initialOrg: org),
                style: FilledButton.styleFrom(
                  backgroundColor: _verEmerald.withValues(alpha: 0.18),
                  foregroundColor: _verEmerald,
                  side: BorderSide(color: _verEmerald.withValues(alpha: 0.45)),
                ),
                icon: const Icon(Icons.cloud_upload_rounded, size: 15),
                label: Text('Publicar APK', style: alnText(12, weight: FontWeight.w700, color: _verEmerald)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDevicesTab() {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = _clients.where((c) {
      final platform = '${c['platform'] ?? ''}'.toLowerCase();
      if (_devicePlatformFilter != 'all' && platform != _devicePlatformFilter) return false;
      if (q.isEmpty) return true;
      final label = '${c['userName'] ?? c['userEmail'] ?? c['deviceModel'] ?? ''}'.toLowerCase();
      final ver = '${c['appVersion'] ?? ''}'.toLowerCase();
      return label.contains(q) || ver.contains(q) || platform.contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in [
              ('all', 'Todos'),
              ('apk', 'APK'),
              ('pwa_ios', 'PWA iOS'),
              ('pwa_android', 'PWA Android'),
              ('web', 'Web'),
            ])
              ChoiceChip(
                label: Text(p.$2, style: alnText(11.5)),
                selected: _devicePlatformFilter == p.$1,
                selectedColor: _verEmerald.withValues(alpha: 0.2),
                onSelected: (_) => setState(() => _devicePlatformFilter = p.$1),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          _emptyBox('Nenhum dispositivo registrado neste filtro.', 'Os acessos aparecem automaticamente conforme os usuários abrem o app.')
        else
          for (final c in filtered) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: _verBgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.devices_rounded, color: _verEmerald, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${c['userName'] ?? c['userEmail'] ?? c['deviceModel'] ?? 'Dispositivo'}',
                          style: alnText(13, weight: FontWeight.w700),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${c['platform'] ?? '—'} · ${c['deviceModel'] ?? c['osVersion'] ?? ''}',
                          style: alnText(11, color: kAlnTextSec),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _verCyan.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'v${c['appVersion'] ?? '—'}',
                      style: alnText(11, weight: FontWeight.w800, color: _verCyan),
                    ),
                  ),
                ],
              ),
            ),
          ],
      ],
    );
  }

  Future<void> _toggleOtaForce(String slug, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      await ref.read(authServiceProvider).setAndroidOtaForce(
            token: token,
            slug: slug,
            force: value,
          );
      await _loadAll(silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao atualizar OTA: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _confirmDeleteOta(String slug) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161822),
        title: const Text('Remover release OTA?', style: TextStyle(color: Colors.white)),
        content: Text('Apagar o APK e o feed OTA de "$slug"?', style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      await ref.read(authServiceProvider).deleteAndroidOta(token: token, slug: slug);
      await _loadAll(silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao remover OTA: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _showEditNotesDialog(String slug, String currentNotes) async {
    final notesCtrl = TextEditingController(text: currentNotes);
    bool saving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: const Color(0xFF161822),
          title: Text('Changelog · ${slug.toUpperCase()}', style: alnText(16, weight: FontWeight.w800)),
          content: SizedBox(
            width: 420,
            child: TextField(
              controller: notesCtrl,
              maxLines: 3,
              style: alnText(13),
              decoration: const InputDecoration(
                labelText: 'Notas da versão',
                hintText: 'Ex: Correção no check-in QR Code e melhorias de performance',
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setModalState(() => saving = true);
                      try {
                        final prefs = await SharedPreferences.getInstance();
                        final token = prefs.getString('auth_jwt_token') ?? '';
                        await ref.read(authServiceProvider).setAndroidOtaForce(
                              token: token,
                              slug: slug,
                              releaseNotes: notesCtrl.text.trim(),
                            );
                        await _loadAll(silent: true);
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        setModalState(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Salvando...' : 'Salvar Notas'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPublishCloudDialog({Map<String, dynamic>? initialOrg}) async {
    String selectedSlug = initialOrg?['slug']?.toString() ?? 'fitflow';

    Map<String, dynamic>? findOrg(String slug) {
      if (slug == 'fitflow') return null;
      return _organizations.where((o) => o['slug']?.toString() == slug).firstOrNull;
    }

    int nextCodeFor(String slug) {
      final org = findOrg(slug);
      final orgCode = int.tryParse(org?['versionCode']?.toString() ?? '') ?? 0;
      final ota = _otaReleases.where((r) => r['slug']?.toString() == slug).firstOrNull;
      final otaCode = int.tryParse(ota?['versionCode']?.toString() ?? '') ?? 0;
      return (orgCode > otaCode ? orgCode : otaCode) + 1;
    }

    String defaultNameFor(String slug) {
      final org = findOrg(slug);
      final ota = _otaReleases.where((r) => r['slug']?.toString() == slug).firstOrNull;
      return org?['versionName']?.toString() ?? ota?['versionName']?.toString() ?? '1.0.1';
    }

    final vNameCtrl = TextEditingController(text: defaultNameFor(selectedSlug));
    final vCodeCtrl = TextEditingController(text: '${nextCodeFor(selectedSlug)}');
    final notesCtrl = TextEditingController();
    bool autoIncrement = true;
    bool force = false;
    bool sending = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: const Color(0xFF161822),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _verEmerald.withValues(alpha: 0.35)),
          ),
          title: Row(
            children: [
              const Icon(Icons.cloud_upload_rounded, color: _verEmerald),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Publicar APK na Nuvem (OTA)', style: alnText(16, weight: FontWeight.w800)),
              ),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Destino / Academia', style: alnText(11.5, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: selectedSlug,
                    dropdownColor: const Color(0xFF161822),
                    style: alnText(13),
                    items: [
                      const DropdownMenuItem(value: 'fitflow', child: Text('FitFlow Padrão (fitflow)')),
                      for (final o in _organizations)
                        if ((o['slug']?.toString() ?? '').isNotEmpty)
                          DropdownMenuItem(
                            value: o['slug'].toString(),
                            child: Text('${o['name'] ?? o['slug']} (@${o['slug']})'),
                          ),
                    ],
                    onChanged: sending
                        ? null
                        : (val) {
                            if (val == null) return;
                            setModalState(() {
                              selectedSlug = val;
                              vNameCtrl.text = defaultNameFor(val);
                              vCodeCtrl.text = '${nextCodeFor(val)}';
                            });
                          },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: vNameCtrl,
                          style: alnText(13),
                          decoration: const InputDecoration(labelText: 'Version Name (ex: 1.0.2)'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: vCodeCtrl,
                          keyboardType: TextInputType.number,
                          style: alnText(13),
                          decoration: const InputDecoration(labelText: 'Version Code'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: _verEmerald,
                    title: Text('Auto-incrementar versionCode (+1)', style: alnText(12.5, weight: FontWeight.w700)),
                    subtitle: Text('Garante código maior que o último OTA publicado', style: alnText(11, color: kAlnTextSec)),
                    value: autoIncrement,
                    onChanged: sending ? null : (v) => setModalState(() => autoIncrement = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: _verAmber,
                    title: Text('Atualização obrigatória (force)', style: alnText(12.5, weight: FontWeight.w700)),
                    subtitle: Text('Bloqueia o app até o aluno instalar a nova versão', style: alnText(11, color: kAlnTextSec)),
                    value: force,
                    onChanged: sending ? null : (v) => setModalState(() => force = v),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 3,
                    style: alnText(13),
                    decoration: const InputDecoration(
                      labelText: 'Notas da versão (Changelog)',
                      hintText: 'Ex: Melhorias no check-in e correções gerais',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: sending ? null : () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton.icon(
              onPressed: sending
                  ? null
                  : () async {
                      setModalState(() => sending = true);
                      try {
                        final org = findOrg(selectedSlug);
                        final prefs = await SharedPreferences.getInstance();
                        final token = prefs.getString('auth_jwt_token') ?? '';
                        final vName = vNameCtrl.text.trim();
                        final vCode = int.tryParse(vCodeCtrl.text.trim()) ?? nextCodeFor(selectedSlug);

                        final res = await ref.read(authServiceProvider).triggerFitflowApkBuild(
                              token: token,
                              slug: selectedSlug,
                              versionName: vName,
                              versionCode: vCode,
                              autoIncrement: autoIncrement,
                              force: force,
                              releaseNotes: notesCtrl.text.trim(),
                              appName: org?['appName']?.toString() ?? org?['name']?.toString(),
                              packageId: org?['packageId']?.toString(),
                              primaryColor: org?['primaryColor']?.toString(),
                              secondaryColor: org?['secondaryColor']?.toString(),
                            );

                        if (org != null) {
                          await ref.read(convexClientProvider).mutation('organizations:updateBranding', {
                            'organizationId': org['_id']?.toString() ?? org['id']?.toString(),
                            'name': org['name']?.toString() ?? '',
                            'slug': selectedSlug,
                            'primaryColor': org['primaryColor']?.toString() ?? '#00F0FF',
                            'secondaryColor': org['secondaryColor']?.toString() ?? '#0B0C10',
                            'logoUrl': org['logoUrl']?.toString() ?? '',
                            'appName': org['appName']?.toString() ?? org['name']?.toString() ?? '',
                            'packageId': org['packageId']?.toString() ?? '',
                            'versionName': vName,
                            'versionCode': res['versionCode'] ?? vCode,
                            'serverUrl': 'http://167.172.136.42:4000',
                            'loginVideoUrl': org['loginVideoUrl']?.toString() ?? '',
                          }).catchError((_) {});
                        }

                        await _loadAll(silent: true);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Build na nuvem disparado para $selectedSlug (v$vName · code ${res['versionCode']})!',
                              ),
                              backgroundColor: _verEmerald,
                            ),
                          );
                        }
                      } catch (e) {
                        setModalState(() => sending = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              content: Text(e.toString().replaceFirst('AuthException: ', '')),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    },
              style: FilledButton.styleFrom(backgroundColor: _verEmerald, foregroundColor: Colors.black),
              icon: sending
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : const Icon(Icons.rocket_launch_rounded, size: 16),
              label: Text(sending ? 'Disparando...' : 'Disparar Build na Nuvem'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditVersionDialog(Map<String, dynamic> org) async {
    final vNameCtrl = TextEditingController(text: org['versionName']?.toString() ?? '1.0.0');
    final vCodeCtrl = TextEditingController(text: org['versionCode']?.toString() ?? '1');
    bool saving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: const Color(0xFF161822),
          title: Text('Versão · ${org['name'] ?? org['slug']}', style: alnText(16, weight: FontWeight.w800)),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: vNameCtrl,
                  style: alnText(13),
                  decoration: const InputDecoration(labelText: 'Version Name (ex: 1.0.2)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: vCodeCtrl,
                  keyboardType: TextInputType.number,
                  style: alnText(13),
                  decoration: const InputDecoration(labelText: 'Version Code (inteiro crescente)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setModalState(() => saving = true);
                      try {
                        await ref.read(convexClientProvider).mutation('organizations:updateBranding', {
                          'organizationId': org['_id']?.toString() ?? org['id']?.toString(),
                          'name': org['name']?.toString() ?? '',
                          'slug': org['slug']?.toString() ?? '',
                          'primaryColor': org['primaryColor']?.toString() ?? '#00F0FF',
                          'secondaryColor': org['secondaryColor']?.toString() ?? '#0B0C10',
                          'logoUrl': org['logoUrl']?.toString() ?? '',
                          'appName': org['appName']?.toString() ?? org['name']?.toString() ?? '',
                          'packageId': org['packageId']?.toString() ?? '',
                          'versionName': vNameCtrl.text.trim(),
                          'versionCode': int.tryParse(vCodeCtrl.text.trim()) ?? 1,
                          'serverUrl': 'http://167.172.136.42:4000',
                          'loginVideoUrl': org['loginVideoUrl']?.toString() ?? '',
                        });
                        await _loadAll(silent: true);
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        setModalState(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Salvando...' : 'Salvar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDeployGuideDialog() async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161822),
        title: Row(
          children: [
            const Icon(Icons.rocket_launch_rounded, color: _verCyan),
            const SizedBox(width: 10),
            Text('Como Publicar Novas Versões', style: alnText(16, weight: FontWeight.w800)),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _guideItem('1. Web / PWA (Vercel)', 'Push na branch main (frontend/) ou ação "deploy" no Dashboard FGA.'),
              const SizedBox(height: 10),
              _guideItem('2. APK Padrão + OTA (/baixar)', 'Atualize version: em frontend/pubspec.yaml e rode "apk-publish" no Dashboard FGA.'),
              const SizedBox(height: 10),
              _guideItem('3. APK White Label + OTA', 'Suba o versionCode na aba "Versões por CT" e rode "wl-apk" no Dashboard FGA.'),
              const SizedBox(height: 10),
              _guideItem('4. Play Store (.aab)', 'Atualize version: em frontend/pubspec.yaml e rode "aab" no Dashboard FGA.'),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
        ],
      ),
    );
  }

  Widget _guideItem(String title, String desc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: alnText(13, weight: FontWeight.w800, color: _verCyan)),
        const SizedBox(height: 2),
        Text(desc, style: alnText(12, color: kAlnTextSec)),
      ],
    );
  }

  Widget _buildErrorBox() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.redAccent),
          const SizedBox(width: 12),
          Expanded(child: Text(_error!, style: alnText(13))),
          FilledButton(onPressed: _loadAll, child: const Text('Tentar novamente')),
        ],
      ),
    );
  }

  Widget _emptyBox(String title, String sub) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 54, horizontal: 20),
      decoration: BoxDecoration(
        color: _verBgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Center(
        child: Column(
          children: [
            const Icon(Icons.system_update_alt_rounded, size: 42, color: Colors.white24),
            const SizedBox(height: 12),
            Text(title, style: alnText(14, weight: FontWeight.w700, color: Colors.white70)),
            const SizedBox(height: 4),
            Text(sub, style: alnText(12, color: kAlnTextSec), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
