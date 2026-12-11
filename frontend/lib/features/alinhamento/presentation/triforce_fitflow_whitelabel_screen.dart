import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/utils/url_helper.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'triforce_brand_studio_screen.dart';

const Color _wlBgCard = Color(0xFF101218);
const Color _wlCyan = Color(0xFF00E5FF);
const Color _wlPurple = Color(0xFFA855F7);
const Color _wlEmerald = Color(0xFF10B981);
const Color _wlAmber = Color(0xFFF59E0B);

class TriforceFitflowWhiteLabelScreen extends ConsumerStatefulWidget {
  const TriforceFitflowWhiteLabelScreen({super.key});

  @override
  ConsumerState<TriforceFitflowWhiteLabelScreen> createState() =>
      _TriforceFitflowWhiteLabelScreenState();
}

class _TriforceFitflowWhiteLabelScreenState
    extends ConsumerState<TriforceFitflowWhiteLabelScreen> {
  bool _isLoading = true;
  int _activeTab = 0;
  String? _error;
  List<Map<String, dynamic>> _organizations = [];
  final Map<String, Map<String, dynamic>> _orgInstallStats = {};
  final Map<String, Map<String, dynamic>> _otaBySlug = {};
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAll();
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final convex = ref.read(convexClientProvider);
      final rawOrgs = await convex.query('organizations:list', {});
      final orgs = (rawOrgs as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      if (!mounted) return;
      setState(() {
        _organizations = orgs;
        _isLoading = false;
      });

      unawaited(_loadInstallStats(orgs));
      unawaited(_loadOtaReleases());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Erro ao carregar academias white label: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadInstallStats(List<Map<String, dynamic>> orgs) async {
    final convex = ref.read(convexClientProvider);
    final nextStats = <String, Map<String, dynamic>>{};
    for (final org in orgs) {
      final orgId = org['_id']?.toString() ?? org['id']?.toString() ?? '';
      if (orgId.isEmpty) continue;
      try {
        final stats = await convex.query('app_clients:stats', {
          'organizationId': orgId,
        });
        if (stats is Map) {
          nextStats[orgId] = Map<String, dynamic>.from(stats);
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _orgInstallStats
        ..clear()
        ..addAll(nextStats);
    });
  }

  Future<void> _loadOtaReleases() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final releases =
          await ref.read(authServiceProvider).getAndroidOtaReleases(token: token);
      if (!mounted) return;
      setState(() {
        _otaBySlug
          ..clear()
          ..addEntries(
            releases.map((r) => MapEntry(r['slug'].toString(), r)),
          );
      });
    } catch (_) {}
  }

  Color _parseHex(String? raw, {Color fallback = _wlCyan}) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final clean = raw.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final v = int.tryParse('FF$clean', radix: 16);
      if (v != null) return Color(v);
    } else if (clean.length == 8) {
      final v = int.tryParse(clean, radix: 16);
      if (v != null) return Color(v);
    }
    return fallback;
  }

  String _normalizeUrl(String raw) => normalizeUrl(raw);

  String _defaultPackageId(String slug) {
    final s = slug.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return 'br.com.fitflow.${s.isEmpty ? 'academia' : s}';
  }

  List<Map<String, dynamic>> get _filteredOrgs {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _organizations;
    return _organizations.where((o) {
      final name = '${o['name'] ?? ''}'.toLowerCase();
      final slug = '${o['slug'] ?? ''}'.toLowerCase();
      final appName = '${o['appName'] ?? ''}'.toLowerCase();
      final pkg = '${o['packageId'] ?? ''}'.toLowerCase();
      return name.contains(q) ||
          slug.contains(q) ||
          appName.contains(q) ||
          pkg.contains(q);
    }).toList();
  }

  int _sumInstalls(String key) {
    int total = 0;
    for (final stats in _orgInstallStats.values) {
      final totals = Map<String, dynamic>.from(stats['totals'] as Map? ?? {});
      total += (totals[key] as int? ?? 0);
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredOrgs;
    final totalApk = _sumInstalls('apk');
    final totalPwaWeb =
        _sumInstalls('pwa_ios') + _sumInstalls('pwa_android') + _sumInstalls('web');
    final totalOta = _otaBySlug.length;

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1400),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTabSwitcher(),
                const SizedBox(height: 18),
                if (_activeTab == 0)
                  const TriforceBrandStudioScreen(
                    initialEcosystem: 'fit_flow',
                    lockEcosystem: true,
                    embedded: true,
                  )
                else ...[
                  _buildHeroHeader(),
                  const SizedBox(height: 16),
                  _buildKpiStrip(totalApk, totalPwaWeb, totalOta),
                  const SizedBox(height: 16),
                  _buildSearchBar(),
                  const SizedBox(height: 18),
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 64),
                      child: Center(
                        child: CircularProgressIndicator(color: _wlPurple),
                      ),
                    )
                  else if (_error != null)
                    _buildErrorBox()
                  else if (filtered.isEmpty)
                    _buildEmptyState()
                  else
                    _buildGrid(filtered),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabSwitcher() {
    Widget tab(int idx, IconData icon, String label, Color accent) {
      final selected = _activeTab == idx;
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _activeTab = idx),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? accent.withValues(alpha: 0.16) : _wlBgCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? accent : Colors.white12,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: selected ? accent : kAlnTextSec),
              const SizedBox(width: 8),
              Text(
                label,
                style: alnText(
                  13,
                  weight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? Colors.white : kAlnTextSec,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        tab(0, Icons.brush_rounded, 'Marca do App (FitFlow)', _wlEmerald),
        tab(1, Icons.apartment_rounded, 'Marcas White Label (${_organizations.length})', _wlPurple),
      ],
    );
  }

  Widget _buildHeroHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _wlPurple.withValues(alpha: 0.16),
            _wlCyan.withValues(alpha: 0.08),
            const Color(0xFF12151E),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _wlPurple.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_wlPurple, _wlCyan],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: _wlPurple.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(Icons.palette_rounded, color: Colors.white, size: 28),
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
                      'BRANDING WHITE LABEL',
                      style: alnText(20, weight: FontWeight.w900, color: Colors.white, spacing: 1.0),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _wlCyan.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: _wlCyan.withValues(alpha: 0.45)),
                      ),
                      child: Text(
                        'FITFLOW STUDIO',
                        style: alnText(10, weight: FontWeight.w800, color: _wlCyan),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  'Identidade visual, cores, package_id, distribuição APK/PWA/Web e controle de releases OTA das academias parceiras.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: _isLoading ? null : _loadAll,
            tooltip: 'Recarregar',
            style: IconButton.styleFrom(
              backgroundColor: _wlPurple.withValues(alpha: 0.15),
              side: BorderSide(color: _wlPurple.withValues(alpha: 0.4)),
            ),
            icon: const Icon(Icons.sync_rounded, color: _wlPurple, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiStrip(int totalApk, int totalPwaWeb, int totalOta) {
    final cards = [
      _kpiCard('ACADEMIAS WHITE LABEL', '${_organizations.length}', 'Marcas configuradas', Icons.storefront_rounded, _wlPurple),
      _kpiCard('INSTALAÇÕES APK', '$totalApk', 'Android nativo', Icons.android_rounded, _wlEmerald),
      _kpiCard('PWA + WEB', '$totalPwaWeb', 'Acessos navegador/iOS', Icons.language_rounded, _wlCyan),
      _kpiCard('RELEASES OTA', '$totalOta', 'Feeds ativos', Icons.cloud_sync_rounded, _wlAmber),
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
        color: _wlBgCard,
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

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchCtrl,
      style: alnText(13),
      decoration: InputDecoration(
        hintText: 'Buscar academia por nome, slug, appName ou packageId...',
        hintStyle: alnText(13, color: Colors.white38),
        prefixIcon: const Icon(Icons.search_rounded, color: _wlPurple, size: 19),
        suffixIcon: _searchCtrl.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear_rounded, size: 16),
                onPressed: () => _searchCtrl.clear(),
              )
            : null,
        filled: true,
        fillColor: const Color(0xFF13151D),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _wlPurple),
        ),
      ),
    );
  }

  Widget _buildGrid(List<Map<String, dynamic>> orgs) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1120
            ? 3
            : (constraints.maxWidth >= 720 ? 2 : 1);
        if (cols == 1) {
          return Column(
            children: [
              for (final org in orgs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _buildOrgCard(org),
                ),
            ],
          );
        }
        final rows = <Widget>[];
        for (int i = 0; i < orgs.length; i += cols) {
          final slice = orgs.sublist(i, (i + cols > orgs.length) ? orgs.length : i + cols);
          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int j = 0; j < cols; j++) ...[
                    if (j < slice.length)
                      Expanded(child: _buildOrgCard(slice[j]))
                    else
                      const Expanded(child: SizedBox.shrink()),
                    if (j < cols - 1) const SizedBox(width: 16),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }

  Widget _buildOrgCard(Map<String, dynamic> org) {
    final name = org['name']?.toString() ?? 'Sem nome';
    final slug = org['slug']?.toString() ?? 'sem-slug';
    final appName = org['appName']?.toString() ?? name;
    final packageId = org['packageId']?.toString() ?? _defaultPackageId(slug);
    final primaryHex = org['primaryColor']?.toString() ?? '#00F0FF';
    final secondaryHex = org['secondaryColor']?.toString() ?? '#0B0C10';
    final primaryColor = _parseHex(primaryHex, fallback: _wlCyan);
    final secondaryColor = _parseHex(secondaryHex, fallback: const Color(0xFF0B0C10));
    final logoUrl = org['logoUrl']?.toString() ?? '';

    final orgId = org['_id']?.toString() ?? org['id']?.toString() ?? '';
    final stats = _orgInstallStats[orgId];
    final totals = Map<String, dynamic>.from(stats?['totals'] as Map? ?? {});
    final apk = totals['apk'] as int? ?? 0;
    final pwa = (totals['pwa_ios'] as int? ?? 0) + (totals['pwa_android'] as int? ?? 0);
    final web = totals['web'] as int? ?? 0;

    final ota = _otaBySlug[slug];

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _wlBgCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: primaryColor.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner de Preview das Cores da Marca
          Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primaryColor.withValues(alpha: 0.45),
                  secondaryColor.withValues(alpha: 0.85),
                ],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '@$slug',
                    style: alnText(11, weight: FontWeight.w700, color: Colors.white),
                  ),
                ),
                const Spacer(),
                if (ota != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _wlEmerald.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _wlEmerald.withValues(alpha: 0.6)),
                    ),
                    child: Text(
                      'OTA v${ota['versionName'] ?? '?'}',
                      style: alnText(10, weight: FontWeight.w800, color: Colors.white),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Sem OTA',
                      style: alnText(10, color: Colors.white70),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.05),
                        border: Border.all(color: primaryColor.withValues(alpha: 0.7), width: 2),
                      ),
                      child: logoUrl.isNotEmpty
                          ? ClipOval(
                              child: Image.network(
                                _normalizeUrl(logoUrl),
                                width: 54,
                                height: 54,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    Icon(Icons.fitness_center_rounded, color: primaryColor),
                              ),
                            )
                          : Icon(Icons.fitness_center_rounded, color: primaryColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: alnText(16, weight: FontWeight.w800, color: Colors.white),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'App: $appName',
                            style: alnText(11.5, color: kAlnTextSec),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            packageId,
                            style: alnText(10.5, color: Colors.white38),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Swatches de cores
                Row(
                  children: [
                    _colorPill('Primária', primaryHex, primaryColor),
                    const SizedBox(width: 8),
                    _colorPill('Secundária', secondaryHex, secondaryColor),
                  ],
                ),
                const SizedBox(height: 12),
                // Distribuição
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _distBadge('APK', apk, _wlEmerald),
                      _distBadge('PWA', pwa, _wlCyan),
                      _distBadge('Web', web, _wlPurple),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _showEditDialog(org),
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor.withValues(alpha: 0.16),
                          foregroundColor: primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: primaryColor.withValues(alpha: 0.4)),
                          ),
                        ),
                        icon: const Icon(Icons.palette_outlined, size: 15),
                        label: Text('Editar Branding', style: alnText(12, weight: FontWeight.w700, color: primaryColor)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _showOtaDialog(org),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.cloud_sync_rounded, size: 15),
                      label: Text('OTA', style: alnText(12, weight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _colorPill(String label, String hex, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.white24),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '$label · $hex',
                style: alnText(10.5, color: Colors.white70),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _distBadge(String label, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 5),
        Text('$label: $count', style: alnText(11, weight: FontWeight.w700, color: Colors.white70)),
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
          Expanded(child: Text(_error!, style: alnText(13, color: Colors.white))),
          FilledButton(onPressed: _loadAll, child: const Text('Tentar novamente')),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 60),
      decoration: BoxDecoration(
        color: _wlBgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Center(
        child: Text(
          'Nenhuma academia white label encontrada.',
          style: alnText(14, color: kAlnTextSec),
        ),
      ),
    );
  }

  Future<void> _showEditDialog(Map<String, dynamic> org) async {
    final slug = org['slug']?.toString() ?? '';
    final nameCtrl = TextEditingController(text: org['name']?.toString() ?? '');
    final slugCtrl = TextEditingController(text: slug);
    final primaryCtrl = TextEditingController(text: org['primaryColor']?.toString() ?? '#00F0FF');
    final secondaryCtrl = TextEditingController(text: org['secondaryColor']?.toString() ?? '#0B0C10');
    final logoCtrl = TextEditingController(text: org['logoUrl']?.toString() ?? '');
    final appNameCtrl = TextEditingController(text: org['appName']?.toString() ?? org['name']?.toString() ?? '');
    final packageCtrl = TextEditingController(text: org['packageId']?.toString() ?? _defaultPackageId(slug));
    final versionNameCtrl = TextEditingController(text: org['versionName']?.toString() ?? '1.0.0');
    final versionCodeCtrl = TextEditingController(text: org['versionCode']?.toString() ?? '1');
    final videoCtrl = TextEditingController(text: org['loginVideoUrl']?.toString() ?? '');

    bool isSaving = false;
    bool isUploadingLogo = false;
    const presets = ['#00F0FF', '#FF5722', '#8B5CF6', '#10B981', '#EC4899', '#3B82F6', '#EAB308', '#EF4444'];

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: const Color(0xFF161822),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Colors.white12),
          ),
          title: Row(
            children: [
              const Icon(Icons.palette_rounded, color: _wlCyan),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Editar Branding · ${org['name'] ?? slug}',
                  style: alnText(16, weight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _field('Nome da Academia', nameCtrl),
                  const SizedBox(height: 12),
                  _field('Slug (Subdomínio)', slugCtrl),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _field('Cor Primária (Hex)', primaryCtrl, onChanged: (_) => setModalState(() {})),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 40,
                        height: 40,
                        margin: const EdgeInsets.only(top: 18),
                        decoration: BoxDecoration(
                          color: _parseHex(primaryCtrl.text),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white24),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: presets.map((hex) {
                      return GestureDetector(
                        onTap: () => setModalState(() => primaryCtrl.text = hex),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: _parseHex(hex),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: primaryCtrl.text.toLowerCase() == hex.toLowerCase()
                                  ? Colors.white
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _field('Cor Secundária (Hex)', secondaryCtrl, onChanged: (_) => setModalState(() {})),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 40,
                        height: 40,
                        margin: const EdgeInsets.only(top: 18),
                        decoration: BoxDecoration(
                          color: _parseHex(secondaryCtrl.text, fallback: const Color(0xFF0B0C10)),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white24),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: _field('URL da Logo', logoCtrl)),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: isUploadingLogo
                              ? null
                              : () async {
                                  final picker = ImagePicker();
                                  final image = await picker.pickImage(source: ImageSource.gallery);
                                  if (image == null) return;
                                  setModalState(() => isUploadingLogo = true);
                                  try {
                                    final bytes = await image.readAsBytes();
                                    final prefs = await SharedPreferences.getInstance();
                                    final token = prefs.getString('auth_jwt_token') ?? '';
                                    final url = await ref.read(authServiceProvider).uploadFile(
                                          token: token,
                                          fileBytes: bytes,
                                          filename: image.name,
                                        );
                                    setModalState(() => logoCtrl.text = url);
                                  } catch (e) {
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(content: Text('Erro no upload: $e'), backgroundColor: Colors.redAccent),
                                      );
                                    }
                                  } finally {
                                    setModalState(() => isUploadingLogo = false);
                                  }
                                },
                          icon: isUploadingLogo
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.cloud_upload_rounded, size: 16),
                          label: Text(isUploadingLogo ? 'Enviando...' : 'Upload'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _field('Nome do App White Label', appNameCtrl),
                  const SizedBox(height: 12),
                  _field('Package ID (Android)', packageCtrl),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _field('Versão (Name)', versionNameCtrl)),
                      const SizedBox(width: 10),
                      Expanded(child: _field('Version Code', versionCodeCtrl)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _field('URL Vídeo de Login (opcional)', videoCtrl),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
            ),
            FilledButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      setModalState(() => isSaving = true);
                      try {
                        await ref.read(convexClientProvider).mutation('organizations:updateBranding', {
                          'organizationId': org['_id']?.toString() ?? org['id']?.toString(),
                          'name': nameCtrl.text.trim(),
                          'slug': slugCtrl.text.trim(),
                          'primaryColor': primaryCtrl.text.trim(),
                          'secondaryColor': secondaryCtrl.text.trim(),
                          'logoUrl': logoCtrl.text.trim(),
                          'appName': appNameCtrl.text.trim(),
                          'packageId': packageCtrl.text.trim(),
                          'versionName': versionNameCtrl.text.trim(),
                          'versionCode': int.tryParse(versionCodeCtrl.text.trim()) ?? 1,
                          'serverUrl': 'http://167.172.136.42:4000',
                          'loginVideoUrl': videoCtrl.text.trim(),
                        });
                        await _loadAll();
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Branding atualizado com sucesso!'),
                              backgroundColor: _wlEmerald,
                            ),
                          );
                        }
                      } catch (e) {
                        setModalState(() => isSaving = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('Erro ao salvar: $e'), backgroundColor: Colors.redAccent),
                          );
                        }
                      }
                    },
              style: FilledButton.styleFrom(backgroundColor: _wlCyan, foregroundColor: Colors.black),
              child: Text(isSaving ? 'Salvando...' : 'Salvar Branding'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController ctrl, {ValueChanged<String>? onChanged}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: alnText(11.5, weight: FontWeight.w700, color: Colors.white70)),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          onChanged: onChanged,
          style: alnText(13),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFF0F1117),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.white12),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _wlCyan),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showOtaDialog(Map<String, dynamic> org) async {
    final slug = org['slug']?.toString() ?? '';
    final ota = _otaBySlug[slug];
    if (ota == null) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF161822),
          title: const Text('OTA não publicado', style: TextStyle(color: Colors.white, fontSize: 16)),
          content: Text(
            'Nenhum release OTA Android publicado para "$slug" ainda.',
            style: alnText(13, color: kAlnTextSec),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
          ],
        ),
      );
      return;
    }

    bool force = ota['force'] == true;
    bool isSaving = false;
    bool isDeleting = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: const Color(0xFF161822),
          title: Text('OTA · $slug', style: alnText(16, weight: FontWeight.w800)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Versão: v${ota['versionName']} (code ${ota['versionCode']})',
                style: alnText(13, color: kAlnTextSec),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: _wlCyan,
                title: Text('Atualização obrigatória', style: alnText(13, weight: FontWeight.w700)),
                value: force,
                onChanged: isSaving || isDeleting
                    ? null
                    : (val) async {
                        setModalState(() => isSaving = true);
                        try {
                          final prefs = await SharedPreferences.getInstance();
                          final token = prefs.getString('auth_jwt_token') ?? '';
                          final updated = await ref.read(authServiceProvider).setAndroidOtaForce(
                                token: token,
                                slug: slug,
                                force: val,
                              );
                          if (mounted) setState(() => _otaBySlug[slug] = updated);
                          setModalState(() {
                            force = val;
                            isSaving = false;
                          });
                        } catch (e) {
                          setModalState(() => isSaving = false);
                        }
                      },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving || isDeleting ? null : () => Navigator.pop(ctx),
              child: const Text('Fechar'),
            ),
            TextButton(
              onPressed: isSaving || isDeleting
                  ? null
                  : () async {
                      setModalState(() => isDeleting = true);
                      try {
                        final prefs = await SharedPreferences.getInstance();
                        final token = prefs.getString('auth_jwt_token') ?? '';
                        await ref.read(authServiceProvider).deleteAndroidOta(token: token, slug: slug);
                        if (mounted) setState(() => _otaBySlug.remove(slug));
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (_) {
                        setModalState(() => isDeleting = false);
                      }
                    },
              child: Text(
                isDeleting ? 'Removendo...' : 'Remover OTA',
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
