import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'widgets/fitflow_org_edit_sheet.dart';

enum _HubView { constellation, squad }

class FlowOSFitflowCtsScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;

  const FlowOSFitflowCtsScreen({
    super.key,
    required this.productId,
    this.productData,
  });

  @override
  ConsumerState<FlowOSFitflowCtsScreen> createState() =>
      _FlowOSFitflowCtsScreenState();
}

class _FlowOSFitflowCtsScreenState extends ConsumerState<FlowOSFitflowCtsScreen>
    with SingleTickerProviderStateMixin {
  List<dynamic> _cts = [];
  List<dynamic> _users = [];
  bool _isLoading = true;
  String? _error;
  String _lifecycleFilter = 'all';
  _HubView _view = _HubView.constellation;
  final _searchCtrl = TextEditingController();
  final Set<String> _expandedSlugs = {};
  late final AnimationController _pulseCtrl;

  Color get _themeColor =>
      widget.productData?['color'] as Color? ?? const Color(0xFF00F0FF);

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _load();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);

      final results = await Future.wait([
        convex.query('organizations:listAdmin', {}),
        authService.getUsers(token: token, app: 'fitflow'),
      ]);

      if (!mounted) return;
      setState(() {
        _cts = List<dynamic>.from(results[0] ?? []);
        _users = List<dynamic>.from(results[1]);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _userOrgSlug(Map<String, dynamic> user) {
    final app = user['app']?.toString() ?? '';
    final role = user['role']?.toString() ?? '';
    if (app == 'fitflow' && _isCtAdminRole(role)) {
      return user['organization_slug']?.toString() ?? '';
    }
    for (final raw in (user['extra_apps'] as List<dynamic>?) ?? []) {
      final ea = Map<String, dynamic>.from(raw as Map);
      if (ea['app'] == 'fitflow' && _isCtAdminRole(ea['role']?.toString() ?? '')) {
        return ea['organization_slug']?.toString() ?? '';
      }
    }
    return user['organization_slug']?.toString() ?? '';
  }

  bool _isCtAdminRole(String role) =>
      role == 'fitflow_admin' || role == 'fitflow_manager';

  Map<String, List<Map<String, dynamic>>> get _usersBySlug {
    final map = <String, List<Map<String, dynamic>>>{};
    for (final raw in _users) {
      final user = Map<String, dynamic>.from(raw as Map);
      final slug = _userOrgSlug(user);
      if (slug.isEmpty) continue;
      map.putIfAbsent(slug, () => []).add(user);
    }
    return map;
  }

  List<Map<String, dynamic>> get _orphanAdmins {
    return _users
        .map((u) => Map<String, dynamic>.from(u as Map))
        .where((u) => _userOrgSlug(u).isEmpty)
        .toList();
  }

  String get _searchQuery => _searchCtrl.text.trim().toLowerCase();

  bool _ctMatchesFilter(Map<String, dynamic> ct) {
    final lifecycle = ct['lifecycleStatus']?.toString() ?? 'active';
    final overdue = ct['isOverdue'] == true;
    switch (_lifecycleFilter) {
      case 'active':
        return lifecycle == 'active';
      case 'pilot':
        return lifecycle == 'pilot';
      case 'partnership':
        return lifecycle == 'partnership';
      case 'paused':
        return lifecycle == 'paused';
      case 'closed':
        return lifecycle == 'closed';
      case 'overdue':
        return overdue;
      default:
        return true;
    }
  }

  bool _ctMatchesSearch(Map<String, dynamic> ct, List<Map<String, dynamic>> admins) {
    if (_searchQuery.isEmpty) return true;
    final haystack = [
      ct['name']?.toString() ?? '',
      ct['slug']?.toString() ?? '',
      ...admins.map((a) => '${a['username']} ${a['email']}'),
    ].join(' ').toLowerCase();
    return haystack.contains(_searchQuery);
  }

  List<Map<String, dynamic>> get _filteredCts {
    final bySlug = _usersBySlug;
    return _cts
        .map((c) => Map<String, dynamic>.from(c as Map))
        .where((ct) {
          if (!_ctMatchesFilter(ct)) return false;
          final slug = ct['slug']?.toString() ?? '';
          return _ctMatchesSearch(ct, bySlug[slug] ?? []);
        })
        .toList();
  }

  List<Map<String, dynamic>> get _filteredSquadUsers {
    final q = _searchQuery;
    return _users
        .map((u) => Map<String, dynamic>.from(u as Map))
        .where((u) {
          if (q.isEmpty) return true;
          final slug = _userOrgSlug(u);
          final ct = _cts.cast<Map>().firstWhere(
                (c) => (c['slug']?.toString() ?? '') == slug,
                orElse: () => <String, dynamic>{},
              );
          final haystack =
              '${u['username']} ${u['email']} $slug ${ct['name'] ?? ''}'.toLowerCase();
          return haystack.contains(q);
        })
        .toList();
  }

  double get _totalMrr {
    return _cts.fold<double>(0, (sum, raw) {
      final ct = Map<String, dynamic>.from(raw as Map);
      final lifecycle = ct['lifecycleStatus']?.toString() ?? 'active';
      if (lifecycle == 'partnership' || lifecycle == 'closed') return sum;
      return sum + ((ct['contractedMonthlyCents'] as num?) ?? 0) / 100;
    });
  }

  int get _overdueCount =>
      _cts.where((c) => (c as Map)['isOverdue'] == true).length;

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: _themeColor),
          title: FlowAppBarTitle(
            title: 'Ecossistema FitFlow',
            icon: Icons.hub_rounded,
            gradientColors: [_themeColor, const Color(0xFF8B5CF6)],
          ),
          actions: [
            IconButton(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Atualizar',
            ),
            IconButton(
              onPressed: () async {
                final created = await context.push(
                  '/admin/products/${widget.productId}/cts/new',
                  extra: widget.productData,
                );
                if (created == true) _load();
              },
              tooltip: 'Novo CT',
              icon: Icon(Icons.add_rounded, color: _themeColor),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          child: _isLoading
              ? Center(child: CircularProgressIndicator(color: _themeColor))
              : _error != null
                  ? _buildError()
                  : CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(child: _buildHero()),
                        SliverToBoxAdapter(child: _buildControls()),
                        if (_view == _HubView.constellation) ...[
                          _buildConstellationSliver(),
                          if (_orphanAdmins.isNotEmpty)
                            SliverToBoxAdapter(child: _buildOrphanSection()),
                        ] else
                          _buildSquadSliver(),
                        const SliverToBoxAdapter(child: SizedBox(height: 24)),
                      ],
                    ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, color: Colors.redAccent, size: 48),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.redAccent)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _load, child: const Text('Tentar novamente')),
          ],
        ),
      ),
    );
  }

  Widget _buildHero() {
    final activeCount = _cts.where((c) {
      final s = (c as Map)['lifecycleStatus']?.toString() ?? 'active';
      return s == 'active' || s == 'pilot' || s == 'partnership';
    }).length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  _themeColor.withValues(alpha: 0.12),
                  const Color(0xFF8B5CF6).withValues(alpha: 0.08),
                  Colors.black.withValues(alpha: 0.2),
                ],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _NebulaOrb(color: _themeColor, animation: _pulseCtrl),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ARENA COMMAND',
                            style: GoogleFonts.orbitron(
                              color: _themeColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'CTs · Contratos · Equipe',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(child: _kpiTile('CTs ativos', '$activeCount', Icons.fitness_center_rounded)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _kpiTile(
                        'MRR FGA',
                        'R\$ ${_totalMrr.toStringAsFixed(0)}',
                        Icons.payments_rounded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: _kpiTile('Admins', '${_users.length}', Icons.shield_rounded)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _kpiTile(
                        'Alertas',
                        '$_overdueCount',
                        Icons.warning_amber_rounded,
                        alert: _overdueCount > 0,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kpiTile(String label, String value, IconData icon, {bool alert = false}) {
    final color = alert ? Colors.redAccent : _themeColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
                Text(
                  value,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControls() {
    const filters = [
      ('all', 'Todos'),
      ('active', 'Ativos'),
      ('pilot', 'Piloto'),
      ('partnership', 'Parceria'),
      ('paused', 'Pausados'),
      ('closed', 'Encerrados'),
      ('overdue', 'Inadimplentes'),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Buscar CT, slug ou admin…',
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
              prefixIcon: Icon(Icons.search_rounded, color: _themeColor.withValues(alpha: 0.8)),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: _themeColor.withValues(alpha: 0.5)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _viewToggle(_HubView.constellation, 'Constelação', Icons.hub)),
              const SizedBox(width: 8),
              Expanded(child: _viewToggle(_HubView.squad, 'Equipe', Icons.groups_rounded)),
            ],
          ),
          if (_view == _HubView.constellation) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: filters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final (id, label) = filters[index];
                  final selected = _lifecycleFilter == id;
                  return FilterChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) => setState(() => _lifecycleFilter = id),
                    selectedColor: _themeColor.withValues(alpha: 0.22),
                    checkmarkColor: _themeColor,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                      fontSize: 11,
                    ),
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _viewToggle(_HubView mode, String label, IconData icon) {
    final selected = _view == mode;
    return GestureDetector(
      onTap: () => setState(() => _view = mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: selected ? _themeColor.withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.04),
          border: Border.all(
            color: selected ? _themeColor.withValues(alpha: 0.45) : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? _themeColor : Colors.white54),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? _themeColor : Colors.white54,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  SliverList _buildConstellationSliver() {
    final list = _filteredCts;
    if (list.isEmpty) {
      return SliverList(
        delegate: SliverChildListDelegate([
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(
              child: Text('Nenhum CT encontrado.', style: TextStyle(color: Colors.white54)),
            ),
          ),
        ]),
      );
    }

    final bySlug = _usersBySlug;
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) => Padding(
          padding: EdgeInsets.fromLTRB(16, index == 0 ? 16 : 0, 16, 12),
          child: _OrbitCtCard(
            ct: list[index],
            admins: bySlug[list[index]['slug']?.toString() ?? ''] ?? [],
            themeColor: _themeColor,
            expanded: _expandedSlugs.contains(list[index]['slug']),
            pulseAnimation: _pulseCtrl,
            onToggleExpand: () {
              setState(() {
                final slug = list[index]['slug']?.toString() ?? '';
                if (_expandedSlugs.contains(slug)) {
                  _expandedSlugs.remove(slug);
                } else {
                  _expandedSlugs.add(slug);
                }
              });
            },
            onOpenCt: () => context.push(
              '/admin/products/${widget.productId}/cts/${list[index]['id']}',
              extra: widget.productData,
            ),
            onEditCt: () async {
              final saved = await showFitflowOrgEditSheet(
                context,
                ref,
                org: list[index],
                themeColor: _themeColor,
              );
              if (saved) _load();
            },
            onOpenAdmin: (user) => context.pushNamed(
              'admin_product_user_detail',
              pathParameters: {
                'id': widget.productId,
                'userId': user['id'].toString(),
              },
              extra: user,
            ),
          ),
        ),
        childCount: list.length,
      ),
    );
  }

  SliverList _buildSquadSliver() {
    final list = _filteredSquadUsers;
    if (list.isEmpty) {
      return SliverList(
        delegate: SliverChildListDelegate([
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(
              child: Text('Nenhum admin encontrado.', style: TextStyle(color: Colors.white54)),
            ),
          ),
        ]),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final user = list[index];
          final slug = _userOrgSlug(user);
          final ct = _cts.cast<Map>().firstWhere(
                (c) => (c['slug']?.toString() ?? '') == slug,
                orElse: () => <String, dynamic>{},
              );
          return Padding(
            padding: EdgeInsets.fromLTRB(16, index == 0 ? 16 : 0, 16, 8),
            child: _SquadUserTile(
              user: user,
              ctName: ct['name']?.toString(),
              ctSlug: slug.isEmpty ? null : slug,
              ctLogoUrl: ct['logoUrl']?.toString(),
              themeColor: _themeColor,
              onTap: () async {
                final res = await context.pushNamed(
                  'admin_product_user_detail',
                  pathParameters: {
                    'id': widget.productId,
                    'userId': user['id'].toString(),
                  },
                  extra: user,
                );
                if (res == true) _load();
              },
            ),
          );
        },
        childCount: list.length,
      ),
    );
  }

  Widget _buildOrphanSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Admins sem CT vinculado',
            style: GoogleFonts.inter(color: Colors.orangeAccent, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ..._orphanAdmins.map(
            (user) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SquadUserTile(
                user: user,
                themeColor: _themeColor,
                onTap: () => context.pushNamed(
                  'admin_product_user_detail',
                  pathParameters: {
                    'id': widget.productId,
                    'userId': user['id'].toString(),
                  },
                  extra: user,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NebulaOrb extends StatelessWidget {
  final Color color;
  final Animation<double> animation;

  const _NebulaOrb({required this.color, required this.animation});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = animation.value;
        return Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.35 + t * 0.2),
                blurRadius: 18 + t * 8,
                spreadRadius: 2,
              ),
            ],
            gradient: RadialGradient(
              colors: [
                color,
                const Color(0xFF8B5CF6),
                Colors.black,
              ],
            ),
          ),
          child: const Icon(Icons.hub, color: Colors.white, size: 24),
        );
      },
    );
  }
}

class _OrbitCtCard extends StatelessWidget {
  final Map<String, dynamic> ct;
  final List<Map<String, dynamic>> admins;
  final Color themeColor;
  final bool expanded;
  final Animation<double> pulseAnimation;
  final VoidCallback onToggleExpand;
  final VoidCallback onOpenCt;
  final VoidCallback onEditCt;
  final void Function(Map<String, dynamic> user) onOpenAdmin;

  const _OrbitCtCard({
    required this.ct,
    required this.admins,
    required this.themeColor,
    required this.expanded,
    required this.pulseAnimation,
    required this.onToggleExpand,
    required this.onOpenCt,
    required this.onEditCt,
    required this.onOpenAdmin,
  });

  @override
  Widget build(BuildContext context) {
    final name = ct['name']?.toString() ?? 'CT';
    final slug = ct['slug']?.toString() ?? '';
    final lifecycle = ct['lifecycleStatus']?.toString() ?? 'active';
    final monthly = ((ct['contractedMonthlyCents'] as num?) ?? 0) / 100;
    final setup = ((ct['setupFeeCents'] as num?) ?? 0) / 100;
    final billingDay = ct['billingDay'] as int? ?? 10;
    final overdue = ct['isOverdue'] == true;
    final installs = ct['installCount'] as int? ?? 0;
    final lcColor = _lifecycleColor(lifecycle);
    final brandColor = _parseOrgColor(ct['primaryColor']?.toString()) ?? lcColor;
    final logoUrl = ct['logoUrl']?.toString() ?? '';

    return AnimatedBuilder(
      animation: pulseAnimation,
      builder: (context, _) {
        final pulse = overdue ? 0.5 + pulseAnimation.value * 0.5 : 0.0;
        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Material(
              color: const Color(0xFF12121A).withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                onTap: onToggleExpand,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: overdue
                          ? Colors.redAccent.withValues(alpha: 0.35 + pulse * 0.3)
                          : lcColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _CtOrbitRing(
                              color: brandColor,
                              adminCount: admins.length,
                              logoUrl: logoUrl.isNotEmpty ? logoUrl : null,
                              fallbackLabel: name.isNotEmpty ? name[0] : '?',
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: GoogleFonts.inter(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  Text(slug, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      _badge(_lifecycleLabel(lifecycle), lcColor),
                                      if (monthly > 0)
                                        _badge('R\$ ${monthly.toStringAsFixed(0)}/mês', Colors.tealAccent),
                                      if (lifecycle == 'partnership')
                                        _badge('SEM MENSALIDADE', Colors.purpleAccent),
                                      if (overdue) _badge('INADIMPLENTE', Colors.redAccent),
                                      _badge('$installs inst.', Colors.white38),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: onEditCt,
                              icon: Icon(Icons.edit_outlined, color: themeColor.withValues(alpha: 0.85), size: 18),
                              tooltip: 'Editar',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            ),
                            Icon(
                              expanded ? Icons.expand_less : Icons.expand_more,
                              color: Colors.white38,
                            ),
                          ],
                        ),
                      ),
                      _ContractDnaStrip(
                        monthly: monthly,
                        setup: setup,
                        billingDay: billingDay,
                        lifecycle: lifecycle,
                        setupStatus: ct['setupInvoiceStatus']?.toString(),
                        monthlyStatus: ct['monthlyInvoiceStatus']?.toString(),
                        themeColor: themeColor,
                      ),
                      if (expanded) ...[
                        const Divider(color: Colors.white10, height: 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          child: Row(
                            children: [
                              Icon(Icons.groups_rounded, size: 16, color: themeColor),
                              const SizedBox(width: 6),
                              Text(
                                '${admins.length} admin${admins.length == 1 ? '' : 's'}',
                                style: TextStyle(color: themeColor, fontWeight: FontWeight.w600, fontSize: 12),
                              ),
                              const Spacer(),
                              TextButton.icon(
                                onPressed: onOpenCt,
                                icon: const Icon(Icons.open_in_new, size: 14),
                                label: const Text('Contrato & detalhes'),
                                style: TextButton.styleFrom(foregroundColor: themeColor),
                              ),
                            ],
                          ),
                        ),
                        if (admins.isEmpty)
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Text(
                              'Nenhum admin vinculado a este slug.',
                              style: TextStyle(color: Colors.white38, fontSize: 12),
                            ),
                          )
                        else
                          ...admins.map(
                            (user) => ListTile(
                              dense: true,
                              onTap: () => onOpenAdmin(user),
                              leading: CircleAvatar(
                                backgroundColor: themeColor.withValues(alpha: 0.15),
                                child: Text(
                                  (user['username']?.toString().isNotEmpty == true
                                          ? user['username'].toString()[0]
                                          : '?')
                                      .toUpperCase(),
                                  style: TextStyle(color: themeColor, fontWeight: FontWeight.bold),
                                ),
                              ),
                              title: Text(
                                user['username']?.toString() ?? '—',
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                              ),
                              subtitle: Text(
                                user['email']?.toString() ?? '',
                                style: const TextStyle(color: Colors.white54, fontSize: 11),
                              ),
                              trailing: const Icon(Icons.chevron_right, color: Colors.white24, size: 18),
                            ),
                          ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w700),
      ),
    );
  }

  String _lifecycleLabel(String v) {
    switch (v) {
      case 'pilot':
        return 'PILOTO';
      case 'partnership':
        return 'PARCERIA';
      case 'paused':
        return 'PAUSADO';
      case 'closed':
        return 'ENCERRADO';
      default:
        return 'ATIVO';
    }
  }

  Color _lifecycleColor(String v) {
    switch (v) {
      case 'pilot':
        return Colors.amberAccent;
      case 'partnership':
        return Colors.purpleAccent;
      case 'paused':
        return Colors.orangeAccent;
      case 'closed':
        return Colors.white38;
      default:
        return Colors.greenAccent;
    }
  }

  Color? _parseOrgColor(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    try {
      final clean = hex.replaceAll('#', '').trim();
      if (clean.length == 6) {
        return Color(int.parse('FF$clean', radix: 16));
      }
      if (clean.length == 8) {
        return Color(int.parse(clean, radix: 16));
      }
    } catch (_) {}
    return null;
  }
}

class _CtOrbitRing extends StatelessWidget {
  final Color color;
  final int adminCount;
  final String? logoUrl;
  final String fallbackLabel;

  const _CtOrbitRing({
    required this.color,
    required this.adminCount,
    this.logoUrl,
    required this.fallbackLabel,
  });

  Widget _buildCenterAvatar() {
    final initial = fallbackLabel.isNotEmpty ? fallbackLabel[0].toUpperCase() : '?';
    if (logoUrl != null && logoUrl!.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          normalizeUrl(logoUrl),
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _initialAvatar(initial),
        ),
      );
    }
    return _initialAvatar(initial);
  }

  Widget _initialAvatar(String initial) {
    return Text(
      initial,
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.bold,
        fontSize: 18,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ...List.generate(math.min(adminCount, 3), (i) {
            final angle = (i / math.max(adminCount, 1)) * math.pi * 2 - math.pi / 2;
            return Positioned(
              left: 28 + math.cos(angle) * 22 - 4,
              top: 28 + math.sin(angle) * 22 - 4,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 6)],
                ),
              ),
            );
          }),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.12),
              border: Border.all(color: color.withValues(alpha: 0.5), width: 2),
            ),
            alignment: Alignment.center,
            child: _buildCenterAvatar(),
          ),
        ],
      ),
    );
  }
}

class _ContractDnaStrip extends StatelessWidget {
  final double monthly;
  final double setup;
  final int billingDay;
  final String lifecycle;
  final String? setupStatus;
  final String? monthlyStatus;
  final Color themeColor;

  const _ContractDnaStrip({
    required this.monthly,
    required this.setup,
    required this.billingDay,
    required this.lifecycle,
    this.setupStatus,
    this.monthlyStatus,
    required this.themeColor,
  });

  @override
  Widget build(BuildContext context) {
    final isPartnership = lifecycle == 'partnership';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _dnaSegment(
              'Adesão',
              isPartnership
                  ? 'Isento'
                  : setup > 0
                      ? 'R\$ ${setup.toStringAsFixed(0)}'
                      : '—',
              _statusColor(setupStatus),
            ),
          ),
          Container(width: 1, height: 28, color: Colors.white10),
          Expanded(
            child: _dnaSegment(
              'Mensal',
              isPartnership
                  ? 'R\$ 0'
                  : monthly > 0
                      ? 'R\$ ${monthly.toStringAsFixed(0)}'
                      : 'Padrão FGA',
              isPartnership ? Colors.purpleAccent : _statusColor(monthlyStatus),
            ),
          ),
          Container(width: 1, height: 28, color: Colors.white10),
          Expanded(
            child: _dnaSegment(
              'Venc.',
              isPartnership ? '—' : 'dia $billingDay',
              themeColor,
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String? status) {
    switch (status) {
      case 'paid':
        return Colors.greenAccent;
      case 'pending':
        return Colors.amberAccent;
      case 'overdue':
        return Colors.redAccent;
      default:
        return Colors.white38;
    }
  }

  Widget _dnaSegment(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 9)),
        const SizedBox(height: 2),
        Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _SquadUserTile extends StatelessWidget {
  final Map<String, dynamic> user;
  final String? ctName;
  final String? ctSlug;
  final String? ctLogoUrl;
  final Color themeColor;
  final VoidCallback onTap;

  const _SquadUserTile({
    required this.user,
    this.ctName,
    this.ctSlug,
    this.ctLogoUrl,
    required this.themeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final photo = user['photo_url']?.toString();
    return Material(
      color: const Color(0xFF16161C),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: themeColor.withValues(alpha: 0.12),
                backgroundImage: photo != null && photo.isNotEmpty
                    ? NetworkImage(normalizeUrl(photo))
                    : null,
                child: photo == null || photo.isEmpty
                    ? Text(
                        (user['username']?.toString().isNotEmpty == true
                                ? user['username'].toString()[0]
                                : '?')
                            .toUpperCase(),
                        style: TextStyle(color: themeColor, fontWeight: FontWeight.bold),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user['username']?.toString() ?? '—',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      user['email']?.toString() ?? '',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    if (ctSlug != null && ctSlug!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (ctLogoUrl != null && ctLogoUrl!.isNotEmpty) ...[
                            ClipOval(
                              child: Image.network(
                                normalizeUrl(ctLogoUrl),
                                width: 14,
                                height: 14,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              ctName != null ? '$ctName · $ctSlug' : ctSlug!,
                              style: TextStyle(color: themeColor.withValues(alpha: 0.85), fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white30),
            ],
          ),
        ),
      ),
    );
  }
}
