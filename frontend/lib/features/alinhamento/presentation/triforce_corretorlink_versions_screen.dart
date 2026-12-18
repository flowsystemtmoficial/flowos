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

class TriforceCorretorLinkVersionsScreen extends ConsumerStatefulWidget {
  const TriforceCorretorLinkVersionsScreen({
    super.key,
    this.slug = 'corretorlink',
    this.title = 'CorretorLink',
    this.pwaUrl = 'https://corretorlink.fgaos.com.br',
    this.flavorMatch = 'corretor',
    this.embedded = false,
    this.onSnapshot,
    this.tenantsLoader,
    this.defaultForce = false,
  });

  /// Sem scaffold/scroll próprios: usado como seção dentro de outra página.
  final bool embedded;

  /// Notifica a página hospedeira com releases, builds e instalações carregados.
  final void Function(
    List<Map<String, dynamic>> releases,
    List<Map<String, dynamic>> builds,
    Map<String, int> installs,
  )? onSnapshot;

  /// Quando informado, o diálogo "Gerar APK" oferece escolher o cliente
  /// (white-label) além do app padrão. Retorna pares (slug, nome).
  final Future<List<({String slug, String name})>> Function()? tenantsLoader;

  /// Valor inicial de "Atualização obrigatória" no diálogo.
  final bool defaultForce;

  /// Slug OTA / workflow do app (corretorlink, imobgrowth, grillflow).
  final String slug;
  final String title;
  final String pwaUrl;
  final String flavorMatch;

  @override
  ConsumerState<TriforceCorretorLinkVersionsScreen> createState() =>
      _TriforceCorretorLinkVersionsScreenState();
}

class _TriforceCorretorLinkVersionsScreenState
    extends ConsumerState<TriforceCorretorLinkVersionsScreen> {
  static const _emerald = Color(0xFF10B981);
  static const _cyan = Color(0xFF00E5FF);
  static const _amber = Color(0xFFF59E0B);
  static const _bgCard = Color(0xFF101218);

  bool _loading = true;
  List<Map<String, dynamic>> _otaReleases = [];
  String? _releasesError;
  Map<String, int> _installByPlatform = {};
  List<Map<String, dynamic>> _buildRuns = [];
  Timer? _fastPollTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _fastPollTimer?.cancel();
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
        (_) => _load(silent: true),
      );
    } else if (!hasActive && _fastPollTimer != null) {
      _fastPollTimer?.cancel();
      _fastPollTimer = null;
    }
  }

  Future<void> _load({bool silent = false}) async {
    _releasesError = null;
    if (!silent && mounted) setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);

      final results = await Future.wait([
        authService
            .getAndroidOtaReleases(token: token)
            .catchError((Object _) {
              _releasesError =
                  'Falha ao carregar os releases (verifique a conexão). Use o botão de atualizar para tentar de novo.';
              return <Map<String, dynamic>>[];
            }),
        authService
            .getAndroidBuildRuns(token: token, workflow: widget.slug)
            .catchError((_) => <Map<String, dynamic>>[]),
      ]);

      final allReleases = results[0];
      final buildRuns = results[1];
      final filtered = allReleases.where((r) {
        final slug = (r['slug']?.toString() ?? '').toLowerCase();
        return slug.contains(widget.flavorMatch);
      }).toList();

      final installs = <String, int>{};
      if (!silent || _installByPlatform.isEmpty) {
        try {
          final res = await ref
              .read(convexClientProvider)
              .query('app_clients:list', {'limit': 300});
          if (res is List) {
            for (final item in res.whereType<Map>()) {
              final flavor = (item['appFlavor'] ?? item['app_flavor'] ?? '')
                  .toString()
                  .toLowerCase();
              if (!flavor.contains(widget.flavorMatch)) continue;
              final plat =
                  (item['platform'] ?? 'unknown').toString().toLowerCase();
              installs[plat] = (installs[plat] ?? 0) + 1;
            }
          }
        } catch (_) {}
      } else {
        installs.addAll(_installByPlatform);
      }

      if (!mounted) return;
      setState(() {
        _otaReleases = filtered;
        _buildRuns = buildRuns;
        _installByPlatform = installs;
        _loading = false;
      });
      _syncFastPolling(buildRuns);
      widget.onSnapshot?.call(filtered, buildRuns, installs);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  String? _formatDateTime(dynamic raw) {
    if (raw == null) return null;
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return null;
    String p(int n) => n.toString().padLeft(2, '0');
    return '${p(dt.day)}/${p(dt.month)} ${p(dt.hour)}:${p(dt.minute)}';
  }

  Future<void> _copy(String text, String msg) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg,
            style: alnText(12.5, weight: FontWeight.w700, color: Colors.black)),
        backgroundColor: _emerald,
      ),
    );
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _toggleForce(Map<String, dynamic> rel) async {
    final slug = rel['slug']?.toString() ?? widget.slug;
    final currentForce = rel['force'] == true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      await ref.read(authServiceProvider).setAndroidOtaForce(
            token: token,
            slug: slug,
            force: !currentForce,
          );
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao atualizar OTA: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _deleteOta(String slug) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _bgCard,
        title: Text('Remover OTA?', style: alnText(16, weight: FontWeight.w800)),
        content: Text('Apagar o APK e o feed OTA de "$slug"?',
            style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      await ref
          .read(authServiceProvider)
          .deleteAndroidOta(token: token, slug: slug);
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Erro ao remover OTA: $e'),
            backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _openTriggerBuildDialog() async {
    final latest = _otaReleases.isNotEmpty ? _otaReleases.first : null;
    final currentCode =
        int.tryParse('${latest?['versionCode'] ?? latest?['version_code'] ?? 0}') ??
            0;
    final currentName =
        (latest?['versionName'] ?? latest?['version_name'] ?? '1.0.0')
            .toString();

    final versionNameCtrl = TextEditingController(text: currentName);
    final versionCodeCtrl = TextEditingController(text: '${currentCode + 1}');
    final notesCtrl = TextEditingController();
    var force = widget.defaultForce;
    var sending = false;

    // ImobGrowth: permite gerar o APK de um cliente (white-label) além do app padrão.
    final isImob = widget.tenantsLoader != null;
    var tenants = <({String slug, String name})>[];
    if (widget.tenantsLoader != null) {
      try {
        tenants = await widget.tenantsLoader!();
      } catch (_) {}
    }
    if (!mounted) return;
    String? orgSlug; // null = app padrão
    String targetSlug() => orgSlug == null ? widget.slug : '${widget.slug}-$orgSlug';
    void syncVersion() {
      final rel = _otaReleases.cast<Map<String, dynamic>?>().firstWhere(
            (r) => r?['slug']?.toString() == targetSlug(),
            orElse: () => null,
          );
      final code = int.tryParse('${rel?['versionCode'] ?? rel?['version_code'] ?? 0}') ?? 0;
      versionCodeCtrl.text = '${code + 1}';
      versionNameCtrl.text =
          (rel?['versionName'] ?? rel?['version_name'] ?? '1.0.0').toString();
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: _bgCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _emerald.withValues(alpha: 0.45)),
          ),
          title: Row(
            children: [
              const Icon(Icons.cloud_upload_rounded, color: _emerald, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Gerar APK ${widget.title} (OTA)',
                    style: alnText(16, weight: FontWeight.w800)),
              ),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Dispara o workflow GitHub Actions (flavor ${widget.slug} · main_${widget.slug}.dart) e publica automaticamente em https://api.fgaos.com.br/downloads/android/${widget.slug}/app.apk.',
                  style: alnText(12, color: kAlnTextSec),
                ),
                if (isImob) ...[
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String?>(
                    initialValue: orgSlug,
                    isExpanded: true,
                    dropdownColor: _bgCard,
                    style: alnText(13),
                    decoration: InputDecoration(
                      labelText: 'Cliente',
                      labelStyle: alnText(11.5, color: kAlnTextSec),
                      filled: true,
                      fillColor: kAlnSurface,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                          value: null,
                          child: Text('App padrão ${widget.title}')),
                      for (final t in tenants)
                        DropdownMenuItem<String?>(
                          value: t.slug,
                          child: Text('${t.name} (${t.slug})',
                              overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: sending
                        ? null
                        : (v) => setModalState(() {
                              orgSlug = v;
                              syncVersion();
                            }),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Publica em https://api.fgaos.com.br/downloads/android/${targetSlug()}/app.apk',
                    style: alnText(11, color: kAlnTextSec),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: versionNameCtrl,
                        style: alnText(13),
                        decoration: InputDecoration(
                          labelText: 'Version Name (ex: 1.0.1)',
                          labelStyle: alnText(11.5, color: kAlnTextSec),
                          filled: true,
                          fillColor: kAlnSurface,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: versionCodeCtrl,
                        keyboardType: TextInputType.number,
                        style: alnText(13),
                        decoration: InputDecoration(
                          labelText: 'Version Code',
                          labelStyle: alnText(11.5, color: kAlnTextSec),
                          filled: true,
                          fillColor: kAlnSurface,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  style: alnText(13),
                  decoration: InputDecoration(
                    labelText: 'Notas da versão / Changelog (opcional)',
                    labelStyle: alnText(11.5, color: kAlnTextSec),
                    filled: true,
                    fillColor: kAlnSurface,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: force,
                  activeTrackColor: _amber,
                  onChanged: (v) => setModalState(() => force = v),
                  title: Text('Atualização obrigatória (Force Update)',
                      style: alnText(12.5, weight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _emerald),
              onPressed: sending
                  ? null
                  : () async {
                      setModalState(() => sending = true);
                      try {
                        final prefs = await SharedPreferences.getInstance();
                        final token = prefs.getString('auth_jwt_token') ?? '';
                        final vName = versionNameCtrl.text.trim().isEmpty
                            ? '1.0.0'
                            : versionNameCtrl.text.trim();
                        final vCode =
                            int.tryParse(versionCodeCtrl.text.trim()) ??
                                (currentCode + 1);
                        final res = await ref
                            .read(authServiceProvider)
                            .triggerPlatformApkBuild(
                              token: token,
                              platform: widget.slug,
                              slug: targetSlug(),
                              orgSlug: orgSlug ?? '',
                              versionName: vName,
                              versionCode: vCode,
                              force: force,
                              releaseNotes: notesCtrl.text.trim(),
                            );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Build na nuvem disparado para ${orgSlug ?? widget.title} (v$vName · code ${res['versionCode']})!',
                              style: alnText(12.5,
                                  weight: FontWeight.w700, color: Colors.black),
                            ),
                            backgroundColor: _emerald,
                          ),
                        );
                        await Future.delayed(const Duration(seconds: 2));
                        await _load(silent: true);
                      } catch (e) {
                        setModalState(() => sending = false);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Erro ao disparar build: $e'),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                      }
                    },
              icon: sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black),
                    )
                  : const Icon(Icons.rocket_launch_rounded,
                      size: 17, color: Colors.black),
              label: Text(
                sending ? 'Disparando...' : 'Disparar Build na Nuvem',
                style: alnText(13, weight: FontWeight.w800, color: Colors.black),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCloudBuildsPanel() {
    final activeCount = _buildRuns.where((r) {
      final st = r['status']?.toString();
      return st == 'queued' || st == 'in_progress';
    }).length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (activeCount > 0 ? _emerald : Colors.white12)
              .withValues(alpha: activeCount > 0 ? 0.5 : 1),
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
                color: _emerald,
              ),
              const SizedBox(width: 8),
              Text(
                activeCount > 0
                    ? 'BUILD EM TEMPO REAL ($activeCount em andamento · atualiza a cada 5s)'
                    : 'HISTÓRICO DE BUILDS NA NUVEM (GITHUB ACTIONS)',
                style: alnText(11,
                    weight: FontWeight.w800,
                    color: activeCount > 0 ? _emerald : kAlnTextSec,
                    spacing: 0.6),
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
        ? _cyan
        : isSuccess
            ? _emerald
            : isCancelled
                ? _amber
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
      width: 280,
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
              Text('#$runNumber · $label',
                  style: alnText(12, weight: FontWeight.w800, color: color)),
              const Spacer(),
              if (htmlUrl.isNotEmpty)
                InkWell(
                  onTap: () => _open(htmlUrl),
                  child: Text('Logs ↗',
                      style: alnText(11, weight: FontWeight.w700, color: _cyan)),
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

  @override
  Widget build(BuildContext context) {
    final apkDirect =
        'https://api.fgaos.com.br/downloads/android/${widget.slug}/app.apk';
    final pwaUrl = widget.pwaUrl;

    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment: Alignment.centerRight, child: _actionsRow()),
          const SizedBox(height: 12),
          _contentColumn(apkDirect, pwaUrl),
        ],
      );
    }

    return AlnScaffold(
      navIndex: widget.slug == 'imobgrowth'
          ? AlnBottomNav.infraIa
          : AlnBottomNav.plataformas,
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
                        color: _emerald.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.system_update_rounded,
                          color: _emerald, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${widget.title} · Versões & Distribuição',
                              overflow: TextOverflow.ellipsis,
                              style: alnText(16, weight: FontWeight.w800)),
                          Text(
                              'Canais Android APK (OTA), PWA Web e instalações ativas',
                              style: alnText(11.5, color: kAlnTextSec)),
                        ],
                      ),
                    ),
                  ],
                ),
                _actionsRow(),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: _contentColumn(apkDirect, pwaUrl),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contentColumn(String apkDirect, String pwaUrl) {
    return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          _channelCard(
                            title: 'Android APK (OTA)',
                            subtitle: apkDirect,
                            icon: Icons.android_rounded,
                            color: _emerald,
                            onCopy: () =>
                                _copy(apkDirect, 'Link do APK copiado!'),
                            onOpen: () => _open(apkDirect),
                          ),
                          _channelCard(
                            title: 'PWA Web (Android & iOS)',
                            subtitle: pwaUrl,
                            icon: Icons.language_rounded,
                            color: _cyan,
                            onCopy: () => _copy(pwaUrl, 'Link do PWA copiado!'),
                            onOpen: () => _open(pwaUrl),
                          ),
                        ],
                      ),
                      if (_buildRuns.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        _buildCloudBuildsPanel(),
                      ],
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: kAlnSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: kAlnBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Instalações por Plataforma',
                                style: alnText(14, weight: FontWeight.w700)),
                            const SizedBox(height: 10),
                            if (_installByPlatform.isEmpty)
                              Text(
                                  'Nenhuma instalação registrada para ${widget.title}.',
                                  style: alnText(12, color: kAlnTextSec))
                            else
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final e in _installByPlatform.entries)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: kAlnSurfaceAlt,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: kAlnBorder),
                                      ),
                                      child: Text(
                                        '${e.key}: ${e.value}',
                                        style: alnText(12.5,
                                            weight: FontWeight.w700,
                                            color: _emerald),
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: kAlnSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: kAlnBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Releases OTA Publicados (${_otaReleases.length})',
                                style: alnText(14, weight: FontWeight.w700)),
                            const SizedBox(height: 10),
                            if (_otaReleases.isEmpty)
                              Text(
                                  _releasesError ?? 'Nenhum release OTA encontrado para ${widget.title}.',
                                  style: alnText(12, color: kAlnTextSec))
                            else
                              for (final rel in _otaReleases)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: _bgCard,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: kAlnBorder),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  '@${rel['slug']} · v${rel['versionName'] ?? rel['version_name']} (${rel['versionCode'] ?? rel['version_code']})',
                                                  style: alnText(13,
                                                      weight: FontWeight.w800),
                                                ),
                                                if (rel['force'] == true) ...[
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 6,
                                                        vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: _amber.withValues(
                                                          alpha: 0.16),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              5),
                                                    ),
                                                    child: Text(
                                                      'OBRIGATÓRIA',
                                                      style: alnText(9.5,
                                                          weight:
                                                              FontWeight.w800,
                                                          color: _amber),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            if ((rel['apkUrl'] ??
                                                    rel['apk_url']) !=
                                                null)
                                              Text(
                                                '${rel['apkUrl'] ?? rel['apk_url']}',
                                                style: alnText(11,
                                                    color: kAlnTextSec),
                                              ),
                                            if ((rel['releaseNotes'] ?? '')
                                                .toString()
                                                .trim()
                                                .isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 4),
                                                child: Text(
                                                  rel['releaseNotes']
                                                      .toString()
                                                      .trim(),
                                                  style: alnText(11.5,
                                                      color: Colors.white70),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: rel['force'] == true
                                            ? 'Desativar atualização obrigatória'
                                            : 'Tornar atualização obrigatória',
                                        onPressed: () => _toggleForce(rel),
                                        icon: Icon(
                                          rel['force'] == true
                                              ? Icons.lock_rounded
                                              : Icons.lock_open_rounded,
                                          color: rel['force'] == true
                                              ? _amber
                                              : Colors.white38,
                                          size: 18,
                                        ),
                                      ),
                                      if ((rel['apkUrl'] ?? rel['apk_url']) !=
                                          null)
                                        IconButton(
                                          tooltip: 'Baixar APK',
                                          onPressed: () => _open(
                                              '${rel['apkUrl'] ?? rel['apk_url']}'),
                                          icon: const Icon(
                                              Icons.download_rounded,
                                              color: _emerald,
                                              size: 19),
                                        ),
                                      IconButton(
                                        tooltip: 'Remover OTA',
                                        onPressed: () => _deleteOta(
                                            rel['slug']?.toString() ??
                                                widget.slug),
                                        icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            color: Colors.redAccent,
                                            size: 18),
                                      ),
                                    ],
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ],
                  );
  }

  Widget _actionsRow() {
    return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _emerald),
                      onPressed: _openTriggerBuildDialog,
                      icon: const Icon(Icons.android_rounded,
                          size: 18, color: Colors.black),
                      label: Text(
                        'Gerar APK (Nuvem)',
                        style: alnText(12.5,
                            weight: FontWeight.w800, color: Colors.black),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Atualizar',
                      onPressed: _loading ? null : () => _load(),
                      icon: _loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: _emerald),
                            )
                          : const Icon(Icons.refresh_rounded,
                              color: Colors.white70),
                    ),
                  ],
                );
  }

  Widget _channelCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onCopy,
    required VoidCallback onOpen,
  }) {
    return Container(
      width: 540,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: alnText(13.5, weight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(11.5, color: kAlnTextSec)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copiar link',
            onPressed: onCopy,
            icon:
                const Icon(Icons.copy_rounded, size: 17, color: Colors.white70),
          ),
          IconButton(
            tooltip: 'Abrir',
            onPressed: onOpen,
            icon: Icon(Icons.open_in_new_rounded, size: 17, color: color),
          ),
        ],
      ),
    );
  }
}
