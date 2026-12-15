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

class TriforceBioFlowVersionsScreen extends ConsumerStatefulWidget {
  const TriforceBioFlowVersionsScreen({super.key});

  @override
  ConsumerState<TriforceBioFlowVersionsScreen> createState() =>
      _TriforceBioFlowVersionsScreenState();
}

class _TriforceBioFlowVersionsScreenState
    extends ConsumerState<TriforceBioFlowVersionsScreen> {
  static const _purple = Color(0xFF8B5CF6);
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
            .getAndroidBuildRuns(token: token, workflow: 'bioflow')
            .catchError((_) => <Map<String, dynamic>>[]),
      ]);

      final allReleases = results[0];
      final buildRuns = results[1];
      final filtered = allReleases.where((r) {
        final slug = (r['slug']?.toString() ?? '').toLowerCase();
        return slug.contains('bioflow');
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
              if (!flavor.contains('bioflow')) continue;
              final plat =
                  (item['platform'] ?? 'unknown').toString().toLowerCase();
              installs[plat] = (installs[plat] ?? 0) + 1;
            }
          }
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _otaReleases = filtered;
        _buildRuns = buildRuns;
        if (installs.isNotEmpty || _installByPlatform.isEmpty) {
          _installByPlatform = installs;
        }
        _loading = false;
      });
      _syncFastPolling(buildRuns);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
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
    final slug = rel['slug']?.toString() ?? 'bioflow';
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
        SnackBar(content: Text('Erro ao atualizar OTA: $e'), backgroundColor: Colors.redAccent),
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
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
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
      await ref.read(authServiceProvider).deleteAndroidOta(token: token, slug: slug);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao remover: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _openTriggerBuildDialog() async {
    final latest = _otaReleases.isNotEmpty ? _otaReleases.first : null;
    final currentCode =
        int.tryParse('${latest?['versionCode'] ?? latest?['version_code'] ?? 0}') ?? 0;
    final currentName =
        (latest?['versionName'] ?? latest?['version_name'] ?? '1.0.0').toString();

    final vNameCtrl = TextEditingController(text: currentName);
    final vCodeCtrl = TextEditingController(text: '${currentCode + 1}');
    final notesCtrl = TextEditingController();
    var force = false;
    var sending = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: _bgCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _purple.withValues(alpha: 0.4)),
          ),
          title: Row(
            children: [
              const Icon(Icons.android_rounded, color: _emerald, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Gerar APK BioFlow (OTA)',
                    style: alnText(16, weight: FontWeight.w800)),
              ),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Dispara o workflow GitHub Actions (build-bioflow-apk.yml) com flavor bioflow + main_bioflow.dart e publica o APK no OTA.',
                    style: alnText(12, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: vNameCtrl,
                          style: alnText(13),
                          decoration: InputDecoration(
                            labelText: 'Version Name',
                            labelStyle: alnText(12, color: kAlnTextSec),
                            filled: true,
                            fillColor: kAlnSurfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: vCodeCtrl,
                          keyboardType: TextInputType.number,
                          style: alnText(13),
                          decoration: InputDecoration(
                            labelText: 'Version Code',
                            labelStyle: alnText(12, color: kAlnTextSec),
                            filled: true,
                            fillColor: kAlnSurfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 3,
                    style: alnText(13),
                    decoration: InputDecoration(
                      labelText: 'Notas da versão (opcional)',
                      labelStyle: alnText(12, color: kAlnTextSec),
                      filled: true,
                      fillColor: kAlnSurfaceAlt,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: force,
                    activeThumbColor: _amber,
                    title: Text('Atualização obrigatória', style: alnText(13)),
                    onChanged: (v) => setS(() => force = v),
                  ),
                ],
              ),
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
                      final vName = vNameCtrl.text.trim();
                      final vCode = int.tryParse(vCodeCtrl.text.trim()) ?? 1;
                      if (vName.isEmpty) return;
                      setS(() => sending = true);
                      try {
                        final prefs = await SharedPreferences.getInstance();
                        final token = prefs.getString('auth_jwt_token') ?? '';
                        await ref.read(authServiceProvider).triggerPlatformApkBuild(
                              token: token,
                              platform: 'bioflow',
                              slug: 'bioflow',
                              versionName: vName,
                              versionCode: vCode,
                              force: force,
                              releaseNotes: notesCtrl.text.trim(),
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Build do BioFlow v$vName ($vCode) iniciado na nuvem!',
                                  style: alnText(12.5, weight: FontWeight.w700, color: Colors.black)),
                              backgroundColor: _emerald,
                            ),
                          );
                        }
                        await _load(silent: true);
                      } catch (e) {
                        setS(() => sending = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Erro ao iniciar build: $e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    },
              icon: sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                    )
                  : const Icon(Icons.rocket_launch_rounded, size: 17, color: Colors.black),
              label: Text(
                sending ? 'Iniciando...' : 'Gerar APK',
                style: alnText(13, weight: FontWeight.w800, color: Colors.black),
              ),
            ),
          ],
        ),
      ),
    );
    vNameCtrl.dispose();
    vCodeCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const apkUrl = 'https://api.fgaos.com.br/downloads/android/bioflow/app.apk';
    const webUrl = 'https://sites.fgaos.com.br';

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      mostrarAssistente: false,
      body: ListView(
        padding: const EdgeInsets.all(20),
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
                    Text('BioFlow · Versões & Distribuição',
                        style: alnText(19, weight: FontWeight.w800)),
                    Text('Canais Android APK (OTA), BioSites Web e builds em nuvem',
                        style: alnText(12, color: kAlnTextSec)),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _emerald),
                      onPressed: _openTriggerBuildDialog,
                      icon: const Icon(Icons.android_rounded, size: 18, color: Colors.black),
                      label: Text('Gerar APK (Nuvem)',
                          style: alnText(12.5, weight: FontWeight.w800, color: Colors.black)),
                    ),
                    IconButton(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _channelCard('Android APK (OTA)', apkUrl, Icons.android_rounded, _emerald),
                _channelCard('Páginas Públicas (BioSites)', webUrl, Icons.language_rounded, _cyan),
              ],
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator(color: _purple)),
              )
            else ...[
              _sectionCard(
                'Builds na Nuvem (${_buildRuns.length})',
                _buildRuns.isEmpty
                    ? Text('Nenhum build recente encontrado.',
                        style: alnText(12.5, color: kAlnTextSec))
                    : Column(
                        children: _buildRuns.take(6).map((r) {
                          final status = (r['conclusion'] ?? r['status'] ?? 'unknown').toString();
                          final color = status == 'success'
                              ? _emerald
                              : (status == 'failure' ? Colors.redAccent : _amber);
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.build_circle_outlined, color: color, size: 20),
                            title: Text(
                              '${r['display_title'] ?? r['name'] ?? 'Build BioFlow'}',
                              style: alnText(13, weight: FontWeight.w700),
                            ),
                            subtitle: Text('Status: $status', style: alnText(11.5, color: color)),
                            trailing: r['html_url'] != null
                                ? IconButton(
                                    icon: const Icon(Icons.open_in_new_rounded, size: 17, color: _cyan),
                                    onPressed: () => _open(r['html_url'].toString()),
                                  )
                                : null,
                          );
                        }).toList(),
                      ),
              ),
              const SizedBox(height: 12),
              _sectionCard(
                'Releases OTA Publicados (${_otaReleases.length})',
                _otaReleases.isEmpty
                    ? Text(_releasesError ?? 'Nenhum release OTA publicado para BioFlow.',
                        style: alnText(12.5, color: kAlnTextSec))
                    : Column(
                        children: _otaReleases.map((rel) {
                          final slug = (rel['slug'] ?? 'bioflow').toString();
                          final vName = (rel['versionName'] ?? rel['version_name'] ?? '1.0.0').toString();
                          final vCode = (rel['versionCode'] ?? rel['version_code'] ?? 1).toString();
                          final forced = rel['force'] == true;
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('$slug · v$vName ($vCode)',
                                style: alnText(13, weight: FontWeight.w700)),
                            subtitle: Text(
                              forced ? 'Atualização obrigatória' : 'Atualização opcional',
                              style: alnText(11.5, color: forced ? _amber : kAlnTextSec),
                            ),
                            trailing: Wrap(
                              spacing: 4,
                              children: [
                                IconButton(
                                  tooltip: 'Alternar obrigatório',
                                  icon: Icon(
                                    forced ? Icons.lock_rounded : Icons.lock_open_rounded,
                                    size: 18,
                                    color: _amber,
                                  ),
                                  onPressed: () => _toggleForce(rel),
                                ),
                                IconButton(
                                  tooltip: 'Remover OTA',
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      size: 18, color: Colors.redAccent),
                                  onPressed: () => _deleteOta(slug),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              ),
              const SizedBox(height: 12),
              _sectionCard(
                'Instalações por Plataforma',
                _installByPlatform.isEmpty
                    ? Text('Nenhuma instalação registrada para BioFlow.',
                        style: alnText(12.5, color: kAlnTextSec))
                    : Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: _installByPlatform.entries
                            .map((e) => Chip(
                                  label: Text('${e.key.toUpperCase()}: ${e.value}',
                                      style: alnText(12, weight: FontWeight.w700)),
                                  backgroundColor: kAlnSurfaceAlt,
                                ))
                            .toList(),
                      ),
              ),
            ],
          ],
        ),
    );
  }

  Widget _channelCard(String title, String url, IconData icon, Color color) {
    return Container(
      width: 390,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: alnText(13.5, weight: FontWeight.w800)),
                Text(url, style: alnText(11.5, color: kAlnTextSec), overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy_rounded, size: 17, color: kAlnTextSec),
            onPressed: () => _copy(url, title),
          ),
          IconButton(
            icon: Icon(Icons.open_in_new_rounded, size: 17, color: color),
            onPressed: () => _open(url),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard(String title, Widget child) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
