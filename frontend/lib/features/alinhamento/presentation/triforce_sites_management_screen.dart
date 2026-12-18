import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'alinhamento_theme.dart';

const Color _siteBgCard = Color(0xFF101218);
const Color _siteCyan = Color(0xFF00E5FF);
const Color _siteEmerald = Color(0xFF10B981);
const Color _sitePurple = Color(0xFFA855F7);
const Color _siteAmber = Color(0xFFF59E0B);

class TriforceSitesManagementScreen extends StatefulWidget {
  /// Modo ImobGrowth: só os sites dos clientes ImobGrowth (sem Páginas/BioSites).
  final bool onlyInfra;

  /// Sem scroll/hero/KPIs próprios: só busca, filtros e cards (usado dentro de outra página).
  final bool embedded;

  /// Notifica a página hospedeira com a lista de sites Infra carregada (modo embedded).
  final void Function(List<Map<String, dynamic>> sites)? onSites;

  const TriforceSitesManagementScreen({
    super.key,
    this.onlyInfra = false,
    this.embedded = false,
    this.onSites,
  });

  @override
  State<TriforceSitesManagementScreen> createState() =>
      _TriforceSitesManagementScreenState();
}

class _TriforceSitesManagementScreenState
    extends State<TriforceSitesManagementScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _sites = [];
  List<Map<String, dynamic>> _bioSites = [];
  List<Map<String, dynamic>> _infraSites = [];
  String _group = 'pagina'; // 'pagina' | 'bio' | 'infra'
  String _filter = 'all'; // 'all' | 'enabled' | 'disabled' | 'fitness' | 'food' | 'services'
  final _searchCtrl = TextEditingController();
  Timer? _autoRefreshTimer;
  DateTime? _lastUpdated;

  String get _apiBase => 'https://api.fgaos.com.br';

  @override
  void initState() {
    super.initState();
    if (widget.onlyInfra) _group = 'infra';
    _loadSites();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _loadSites(silent: true),
    );
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSites({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      if (widget.onlyInfra) {
        final infra = await _fetchInfraSites();
        if (!mounted) return;
        setState(() {
          _infraSites = infra;
          _lastUpdated = DateTime.now();
          _isLoading = false;
        });
        widget.onSites?.call(infra);
        return;
      }
      final res = await http.get(Uri.parse('$_apiBase/api/pagina/sites'));
      if (res.statusCode != 200) {
        throw Exception('HTTP ${res.statusCode}: ${res.body}');
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (data['sites'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final extras = await Future.wait([_fetchBioSites(), _fetchInfraSites()]);
      if (!mounted) return;
      setState(() {
        _sites = list;
        _bioSites = extras[0];
        _infraSites = extras[1];
        _lastUpdated = DateTime.now();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        setState(() {
          _error = 'Erro ao carregar sites do pagina: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<String> _token() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_jwt_token') ?? '';
  }

  /// BioSites (BioFlow): admin enxerga todos; falha aqui não derruba a tela.
  Future<List<Map<String, dynamic>>> _fetchBioSites() async {
    try {
      final res = await http.get(
        Uri.parse('$_apiBase/api/bioflow/sites'),
        headers: {'Authorization': 'Bearer ${await _token()}'},
      );
      if (res.statusCode != 200) return _bioSites;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return (data['sites'] as List? ?? []).whereType<Map>().map((e) {
        final slug = '${e['slug'] ?? ''}';
        return <String, dynamic>{
          'id': e['id'],
          'path': '/bio/$slug',
          'title': e['title'] ?? slug,
          'category': e['template'] ?? 'biosite',
          'enabled': e['active'] != false,
          'url': 'https://sites.fgaos.com.br/bio/$slug',
          'subtitle': '${e['views_count'] ?? 0} views · ${e['clicks_count'] ?? 0} cliques',
        };
      }).toList();
    } catch (_) {
      return _bioSites;
    }
  }

  /// Infras (ImobGrowth): sites públicos de todos os clientes (rota admin).
  Future<List<Map<String, dynamic>>> _fetchInfraSites() async {
    try {
      final res = await http.get(
        Uri.parse('$_apiBase/api/imobgrowth/admin/sites'),
        headers: {'Authorization': 'Bearer ${await _token()}'},
      );
      if (res.statusCode != 200) return _infraSites;
      final list = (jsonDecode(res.body)['sites'] as List? ?? []);
      return list.whereType<Map>().map((e) {
        final slug = '${e['slug'] ?? ''}';
        final host = e['host']?.toString();
        return <String, dynamic>{
          'slug': slug,
          'path': (host != null && host.isNotEmpty) ? host : '/$slug',
          'title': e['name'] ?? slug,
          'category': 'imobgrowth',
          'enabled': e['enabled'] != false,
          if (host != null && host.isNotEmpty) 'url': 'https://$host',
        };
      }).toList();
    } catch (_) {
      return _infraSites;
    }
  }

  Future<void> _toggleInfraSite(Map<String, dynamic> site, bool newEnabled) async {
    final slug = site['slug']?.toString() ?? '';
    if (slug.isEmpty) return;
    final prev = site['enabled'] != false;
    setState(() => site['enabled'] = newEnabled);
    try {
      final res = await http.patch(
        Uri.parse('$_apiBase/api/imobgrowth/admin/sites/$slug'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${await _token()}',
        },
        body: jsonEncode({'enabled': newEnabled}),
      );
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newEnabled ? 'Site "${site['title']}" ativado!' : 'Site "${site['title']}" desativado!',
            style: alnText(12),
          ),
          backgroundColor: newEnabled ? _siteEmerald : Colors.redAccent,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => site['enabled'] = prev);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao atualizar site: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _toggleBioSite(Map<String, dynamic> site, bool newEnabled) async {
    final id = site['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final prev = site['enabled'] != false;
    setState(() => site['enabled'] = newEnabled);
    try {
      final res = await http.put(
        Uri.parse('$_apiBase/api/bioflow/sites/$id'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${await _token()}',
        },
        body: jsonEncode({'active': newEnabled}),
      );
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newEnabled ? 'BioSite "${site['title']}" ativado!' : 'BioSite "${site['title']}" desativado!',
            style: alnText(12),
          ),
          backgroundColor: newEnabled ? _siteEmerald : Colors.redAccent,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => site['enabled'] = prev);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao atualizar BioSite: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  List<Map<String, dynamic>> get _groupSites => switch (_group) {
        'bio' => _bioSites,
        'infra' => _infraSites,
        _ => _sites,
      };

  Future<void> _toggleSite(Map<String, dynamic> site, bool newEnabled) async {
    if (_group == 'bio') return _toggleBioSite(site, newEnabled);
    if (_group == 'infra') return _toggleInfraSite(site, newEnabled);
    final path = site['path']?.toString() ?? '';
    if (path.isEmpty) return;

    final prevEnabled = site['enabled'] != false;
    setState(() => site['enabled'] = newEnabled);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final res = await http.patch(
        Uri.parse('$_apiBase/api/pagina/sites'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'path': path,
          'enabled': newEnabled,
          'title': site['title']?.toString() ?? path,
          'category': site['category']?.toString() ?? 'services',
        }),
      );
      if (res.statusCode != 200) {
        throw Exception('HTTP ${res.statusCode}');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newEnabled
                ? 'Site "${site['title'] ?? path}" ativado!'
                : 'Site "${site['title'] ?? path}" desativado!',
            style: alnText(12),
          ),
          backgroundColor: newEnabled ? _siteEmerald : Colors.redAccent,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => site['enabled'] = prevEnabled);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao atualizar site: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  List<Map<String, dynamic>> get _filteredSites {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _groupSites.where((s) {
      final enabled = s['enabled'] != false;
      final cat = '${s['category'] ?? ''}'.toLowerCase();
      if (_filter == 'enabled' && !enabled) return false;
      if (_filter == 'disabled' && enabled) return false;
      if (_filter == 'fitness' && cat != 'fitness') return false;
      if (_filter == 'food' && cat != 'food') return false;
      if (_filter == 'services' && cat != 'services') return false;

      if (q.isNotEmpty) {
        final title = '${s['title'] ?? ''}'.toLowerCase();
        final path = '${s['path'] ?? ''}'.toLowerCase();
        return title.contains(q) || path.contains(q) || cat.contains(q);
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final total = _groupSites.length;
    final enabledCount = _groupSites.where((s) => s['enabled'] != false).length;
    final disabledCount = total - enabledCount;
    final filtered = _filteredSites;

    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFilterBar(total, enabledCount, disabledCount),
          const SizedBox(height: 16),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator(color: _siteEmerald)),
            )
          else if (_error != null)
            _buildErrorBox()
          else if (filtered.isEmpty)
            _buildEmptyBox()
          else
            _buildGrid(filtered),
        ],
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeroHeader(),
              const SizedBox(height: 16),
              _buildGroupTabs(),
              const SizedBox(height: 16),
              _buildKpiStrip(total, enabledCount, disabledCount),
              const SizedBox(height: 16),
              _buildFilterBar(total, enabledCount, disabledCount),
              const SizedBox(height: 18),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 64),
                  child: Center(child: CircularProgressIndicator(color: _sitePurple)),
                )
              else if (_error != null)
                _buildErrorBox()
              else if (filtered.isEmpty)
                _buildEmptyBox()
              else
                _buildGrid(filtered),
            ],
          ),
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
            _sitePurple.withValues(alpha: 0.16),
            _siteCyan.withValues(alpha: 0.08),
            const Color(0xFF12151E),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _sitePurple.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_sitePurple, _siteCyan],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(Icons.public_rounded, color: Colors.white, size: 28),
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
                      widget.onlyInfra
                          ? 'SITES · IMOBGROWTH'
                          : 'GERENCIAMENTO DE SITES · PAGINA',
                      style: alnText(20, weight: FontWeight.w900, color: Colors.white, spacing: 1.0),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _siteEmerald.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _siteEmerald.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: _siteEmerald),
                          ),
                          const SizedBox(width: 6),
                          Text(syncLabel, style: alnText(10, weight: FontWeight.w700, color: _siteEmerald)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  widget.onlyInfra
                      ? 'Ative ou desative os sites públicos dos clientes ImobGrowth diretamente do Triforce em tempo real.'
                      : 'Ative ou desative qualquer rota/página do projeto pagina diretamente do Triforce em tempo real.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: _isLoading ? null : () => _loadSites(),
            tooltip: 'Atualizar lista',
            style: IconButton.styleFrom(
              backgroundColor: _sitePurple.withValues(alpha: 0.15),
              side: BorderSide(color: _sitePurple.withValues(alpha: 0.4)),
            ),
            icon: const Icon(Icons.sync_rounded, color: _sitePurple, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupTabs() {
    if (widget.onlyInfra) return const SizedBox.shrink();
    Widget tab(String key, String label, IconData icon, int count, Color color) {
      final sel = _group == key;
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() {
          _group = key;
          _filter = 'all';
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: sel ? color.withValues(alpha: 0.18) : _siteBgCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? color : Colors.white12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: sel ? color : Colors.white54),
              const SizedBox(width: 8),
              Text(
                '$label ($count)',
                style: alnText(12.5, weight: sel ? FontWeight.w800 : FontWeight.w600, color: sel ? Colors.white : Colors.white70),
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
        tab('pagina', 'Páginas', Icons.web_rounded, _sites.length, _sitePurple),
        tab('bio', 'BioSites', Icons.link_rounded, _bioSites.length, _siteCyan),
        tab('infra', 'Infras', Icons.hub_rounded, _infraSites.length, _siteEmerald),
      ],
    );
  }

  Widget _buildKpiStrip(int total, int enabled, int disabled) {
    final (totalLabel, totalSub) = switch (_group) {
      'bio' => ('TOTAL DE BIOSITES', 'Cartões BioFlow'),
      'infra' => ('TOTAL DE INFRAS', 'Sites ImobGrowth'),
      _ => ('TOTAL DE SITES', 'Rotas no pagina'),
    };
    final cards = [
      _kpi(totalLabel, '$total', totalSub, Icons.web_rounded, _sitePurple),
      _kpi('ATIVOS (ONLINE)', '$enabled', 'Acessíveis ao público', Icons.check_circle_outline_rounded, _siteEmerald),
      _kpi('DESATIVADOS', '$disabled', 'Bloqueados no proxy', Icons.pause_circle_outline_rounded, Colors.redAccent),
      _kpi('CATEGORIAS', _group == 'pagina' ? '3' : '${_groupSites.map((s) => s['category']).toSet().length}',
          _group == 'pagina' ? 'Fitness · Food · Services' : (_group == 'bio' ? 'Templates' : 'ImobGrowth'),
          Icons.category_rounded, _siteCyan),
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

  Widget _kpi(String label, String value, String sub, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _siteBgCard,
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

  Widget _buildFilterBar(int total, int enabled, int disabled) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _siteBgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchCtrl,
            style: alnText(13),
            decoration: InputDecoration(
              hintText: 'Buscar site por nome, rota (/miraima, /gabrielsantos...) ou categoria...',
              hintStyle: alnText(12.5, color: Colors.white38),
              prefixIcon: const Icon(Icons.search_rounded, color: _sitePurple, size: 18),
              filled: true,
              fillColor: const Color(0xFF0B0D12),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Colors.white12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip('Todos ($total)', 'all', _sitePurple),
              _chip('Ativos ($enabled)', 'enabled', _siteEmerald),
              _chip('Desativados ($disabled)', 'disabled', Colors.redAccent),
              if (_group == 'pagina') ...[
                _chip('Fitness', 'fitness', _siteAmber),
                _chip('Food', 'food', const Color(0xFFF97316)),
                _chip('Services', 'services', _siteCyan),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, String key, Color color) {
    final sel = _filter == key;
    return ChoiceChip(
      label: Text(
        label,
        style: alnText(11.5, weight: sel ? FontWeight.w800 : FontWeight.w500, color: sel ? Colors.white : Colors.white70),
      ),
      selected: sel,
      selectedColor: color.withValues(alpha: 0.22),
      backgroundColor: const Color(0xFF0B0D12),
      side: BorderSide(color: sel ? color : Colors.white12),
      onSelected: (_) => setState(() => _filter = key),
    );
  }

  Widget _buildGrid(List<Map<String, dynamic>> list) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1120
            ? 3
            : (constraints.maxWidth >= 720 ? 2 : 1);
        if (cols == 1) {
          return Column(
            children: [
              for (final s in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _buildSiteCard(s),
                ),
            ],
          );
        }
        final rows = <Widget>[];
        for (int i = 0; i < list.length; i += cols) {
          final slice = list.sublist(i, (i + cols > list.length) ? list.length : i + cols);
          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int j = 0; j < cols; j++) ...[
                    if (j < slice.length)
                      Expanded(child: _buildSiteCard(slice[j]))
                    else
                      const Expanded(child: SizedBox.shrink()),
                    if (j < cols - 1) const SizedBox(width: 14),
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

  Widget _buildSiteCard(Map<String, dynamic> site) {
    final title = site['title']?.toString() ?? 'Site';
    final path = site['path']?.toString() ?? '/';
    final category = site['category']?.toString() ?? 'services';
    final enabled = site['enabled'] != false;
    final statusColor = enabled ? _siteEmerald : Colors.redAccent;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: enabled ? 1.0 : 0.72,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: _siteBgCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: enabled
                ? Colors.white.withValues(alpha: 0.09)
                : Colors.redAccent.withValues(alpha: 0.4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 3,
              color: statusColor,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: alnText(15, weight: FontWeight.w800),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          enabled ? 'ONLINE' : 'DESATIVADO',
                          style: alnText(9.5, weight: FontWeight.w800, color: statusColor),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: _sitePurple.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          category.toUpperCase(),
                          style: alnText(10, weight: FontWeight.w700, color: _sitePurple),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: path));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Rota copiada: $path'), duration: const Duration(seconds: 2)),
                            );
                          },
                          child: Text(
                            path,
                            style: alnText(12, color: _siteCyan, weight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(color: Colors.white10, height: 1),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        enabled ? 'Site ativo' : 'Site desativado',
                        style: alnText(12, color: kAlnTextSec),
                      ),
                      const SizedBox(width: 8),
                      Switch(
                        value: enabled,
                        activeThumbColor: _siteEmerald,
                        onChanged: (val) => _toggleSite(site, val),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Abrir rota no navegador',
                        onPressed: () async {
                          final direct = site['url']?.toString();
                          if (direct == null && _group == 'infra') return;
                          final uri = Uri.parse(direct ?? 'https://sites-three-beta.vercel.app$path');
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          }
                        },
                        icon: const Icon(Icons.open_in_new_rounded, size: 17, color: Colors.white54),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
          FilledButton(onPressed: _loadSites, child: const Text('Tentar novamente')),
        ],
      ),
    );
  }

  Widget _buildEmptyBox() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 54),
      decoration: BoxDecoration(
        color: _siteBgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Center(
        child: Text('Nenhum site encontrado neste filtro.', style: alnText(13.5, color: kAlnTextSec)),
      ),
    );
  }
}
