import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/theme/org_brand_colors.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/widgets/glass_card.dart';
import 'widgets/sponsor_tv_link_sheet.dart';

class SponsorPlansListPage extends ConsumerStatefulWidget {
  const SponsorPlansListPage({super.key});

  @override
  ConsumerState<SponsorPlansListPage> createState() => _SponsorPlansListPageState();
}

class _SponsorPlansListPageState extends ConsumerState<SponsorPlansListPage> {
  bool _isLoadingPlans = true;
  String? _plansError;
  List<dynamic> _plans = [];
  String? _subdomain;
  String? _customDomain;
  String? _ctId;

  @override
  void initState() {
    super.initState();
    _loadPlans();
    _loadCtInfo();
  }

  Future<void> _loadCtInfo() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) return;

      final me = await client.query('members:getMe', {'token': token});
      final ct = me?['member']?['ct'];
      if (!mounted || ct == null) return;

      setState(() {
        _subdomain = ct['subdomain'] as String?;
        _customDomain = ct['customDomain'] as String?;
        _ctId = ct['_id'] as String?;
      });
    } catch (_) {}
  }

  Future<void> _showTvLinkOptions() {
    return SponsorTvLinkSheet.show(
      context,
      subdomain: _subdomain,
      customDomain: _customDomain,
      ctId: _ctId,
    );
  }

  Future<void> _loadPlans() async {
    setState(() {
      _isLoadingPlans = true;
      _plansError = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final list = await client.query('sponsorPlans:list', {'token': token});

      if (mounted) {
        setState(() {
          _plans = list as List<dynamic>? ?? [];
          _isLoadingPlans = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _plansError = e.toString().replaceAll('Exception: ', '');
          _isLoadingPlans = false;
        });
      }
    }
  }

  Future<void> _toggleActive(String id, bool active) async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('sponsorPlans:update', {
        'token': token,
        'id': id,
        'active': !active,
      });

      await _loadPlans();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  Future<void> _deletePlan(String id) async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('sponsorPlans:remove', {
        'token': token,
        'id': id,
      });

      await _loadPlans();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Plano excluído.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  Future<void> _onReorderPlanItem(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }
    final item = _plans.removeAt(oldIndex);
    _plans.insert(newIndex, item);

    setState(() {});

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final List<Map<String, dynamic>> orders = [];
      for (int i = 0; i < _plans.length; i++) {
        orders.add({
          'id': _plans[i]['_id'],
          'order': i,
        });
      }

      await client.mutation('sponsorPlans:reorder', {
        'token': token,
        'orders': orders,
      });

      await _loadPlans();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao reordenar: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  Future<void> _navigateToPlanEdit([Map<String, dynamic>? plan]) async {
    final result = await context.push<bool>('/admin/academia/patrocinadores/plano', extra: plan);
    if (result == true) {
      await _loadPlans();
    }
  }

  Widget _buildPlansTab(OrgBrandColors brand) {
    if (_isLoadingPlans) {
      return Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation(brand.primary),
        ),
      );
    }
    if (_plansError != null) {
      return Center(child: Text(_plansError!, style: const TextStyle(color: Colors.redAccent)));
    }
    if (_plans.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.card_membership_outlined, size: 48, color: Colors.white24),
            const SizedBox(height: 16),
            const Text('Nenhum plano cadastrado', style: TextStyle(color: Colors.white38, fontSize: 14)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => _navigateToPlanEdit(),
              style: ElevatedButton.styleFrom(
                backgroundColor: brand.primary,
                foregroundColor: brand.onPrimary,
              ),
              child: const Text('Cadastrar Primeiro'),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWeb = kIsWeb || constraints.maxWidth > 800;
        final double maxWidth = isWeb ? 1200 : double.infinity;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Text(
                'Arraste os planos para ordenar a exibição',
                style: TextStyle(color: Colors.white38, fontSize: 11, fontStyle: FontStyle.italic),
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: constraints.maxWidth > 800
                      ? GridView.builder(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 90),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                            mainAxisExtent: 220,
                          ),
                          itemCount: _plans.length,
                          itemBuilder: (context, index) => _buildPlanCard(_plans[index], true, brand),
                        )
                      : ReorderableListView.builder(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 90),
                          itemCount: _plans.length,
                          onReorderItem: _onReorderPlanItem,
                          itemBuilder: (context, index) => _buildPlanCard(_plans[index], false, brand),
                        ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPlanCard(dynamic p, bool isGrid, OrgBrandColors brand) {
    final id = p['_id'] as String;
    final name = p['name'] ?? 'Plano';
    final desc = p['description'] ?? '';
    final amount = (p['amount'] as num?)?.toDouble() ?? 0.0;
    final active = p['active'] as bool? ?? false;
    final benefits = p['benefits'] as List<dynamic>? ?? [];

    const bool isWeb = kIsWeb;

    return Container(
      key: ValueKey(id),
      margin: !isGrid ? (isWeb ? const EdgeInsets.only(bottom: 8) : const EdgeInsets.only(bottom: 16)) : EdgeInsets.zero,
      child: GlassCard(
        borderRadius: isWeb ? 16 : 24,
        padding: const EdgeInsets.all(isWeb ? 10.0 : 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Name & Price row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      if (desc.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          desc,
                          style: const TextStyle(color: Colors.white54, fontSize: 11),
                          maxLines: isGrid ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'R\$ ${amount.toStringAsFixed(2).replaceAll('.', ',')}',
                  style: TextStyle(color: brand.primary, fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(color: Colors.white10, height: 1),
            const SizedBox(height: 12),

            // Benefits
            if (benefits.isNotEmpty) ...[
              const Text('BENEFÍCIOS E ENTREGAS', style: TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
              const SizedBox(height: 8),
              ...benefits.take(isGrid ? 2 : 10).map((b) => Padding(
                    padding: const EdgeInsets.only(bottom: 4.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check, color: Colors.greenAccent, size: 12),
                        const SizedBox(width: 8),
                        Expanded(child: Text(b.toString(), style: const TextStyle(color: Colors.white70, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                  )),
              const SizedBox(height: 12),
            ],

            if (isGrid) const Spacer() else const SizedBox(height: 16),

            // Actions Panel
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text('Ativo', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 30,
                      child: Transform.scale(
                        scale: 0.8,
                        child: Switch(
                          value: active,
                          onChanged: (_) => _toggleActive(id, active),
                          activeThumbColor: brand.primary,
                          activeTrackColor: brand.primary.withValues(alpha: 0.3),
                          inactiveThumbColor: Colors.white30,
                          inactiveTrackColor: Colors.white10,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.edit_outlined, color: brand.primary, size: 20),
                      onPressed: () => _navigateToPlanEdit(p),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (context) => AlertDialog(
                            backgroundColor: const Color(0xFF161616),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            title: const Text('Excluir Plano', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                            content: const Text('Deseja excluir este plano de apoio? Apoiadores vinculados impedirão a exclusão.', style: TextStyle(color: Colors.white70, fontSize: 13)),
                            actions: [
                              TextButton(
                                onPressed: () => context.pop(),
                                child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                              ),
                              ElevatedButton(
                                onPressed: () {
                                  context.pop();
                                  _deletePlan(id);
                                },
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                                child: const Text('Excluir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(authNotifierProvider);
    final brand = OrgBrandColors.fromRef(ref);

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: brand.secondary.withValues(alpha: 0.25),
                    width: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Planos de Apoio',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.tv, color: Colors.white),
            tooltip: 'Telão da TV',
            onPressed: _showTvLinkOptions,
          ),
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: () => _navigateToPlanEdit(),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _buildPlansTab(brand),
        ),
      ),
    );
  }
}
