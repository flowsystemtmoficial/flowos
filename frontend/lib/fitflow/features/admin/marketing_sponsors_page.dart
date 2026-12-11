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

class MarketingSponsorsPage extends ConsumerStatefulWidget {
  const MarketingSponsorsPage({super.key});

  @override
  ConsumerState<MarketingSponsorsPage> createState() => _MarketingSponsorsPageState();
}

class _MarketingSponsorsPageState extends ConsumerState<MarketingSponsorsPage> {
  bool _isLoading = true;
  String? _error;
  List<dynamic> _sponsors = [];
  int _plansCount = 0;

  String? _subdomain;
  String? _customDomain;
  String? _ctId;

  late OrgBrandColors _brand;

  void _syncBrandColors() {
    _brand = OrgBrandColors.fromRef(ref);
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final sponsorsRes = await client.query('sponsors:list', {'token': token});
      final plansRes = await client.query('sponsorPlans:list', {'token': token});
      final me = await client.query('members:getMe', {'token': token});
      final ct = me?['member']?['ct'];

      if (mounted) {
        setState(() {
          _sponsors = sponsorsRes as List<dynamic>? ?? [];
          _plansCount = (plansRes as List?)?.length ?? 0;
          if (ct != null) {
            _subdomain = ct['subdomain'] as String?;
            _customDomain = ct['customDomain'] as String?;
            _ctId = ct['_id'] as String?;
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _showTvLinkOptions() {
    return SponsorTvLinkSheet.show(
      context,
      subdomain: _subdomain,
      customDomain: _customDomain,
      ctId: _ctId,
    );
  }

  Future<void> _onReorderItem(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }
    final item = _sponsors.removeAt(oldIndex);
    _sponsors.insert(newIndex, item);
    setState(() {});

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final orders = <Map<String, dynamic>>[];
      for (int i = 0; i < _sponsors.length; i++) {
        orders.add({
          'id': _sponsors[i]['_id'],
          'order': i,
        });
      }

      await client.mutation('sponsors:reorder', {
        'token': token,
        'orders': orders,
      });
      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao reordenar: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  Future<void> _navigateToSponsorDetail(dynamic sponsor) async {
    final sponsorMap = Map<String, dynamic>.from(sponsor as Map);
    final result = await context.push<bool>('/admin/academia/patrocinadores/detalhe', extra: sponsorMap);
    if (result == true) {
      await _loadData();
    }
  }

  Future<void> _navigateToSponsorEdit([Map<String, dynamic>? sponsor]) async {
    final result = await context.push<bool>('/admin/academia/patrocinadores/formulario', extra: sponsor);
    if (result == true) {
      await _loadData();
    }
  }

  void _navigateToPlansList() {
    context.push('/admin/academia/patrocinadores/planos');
  }

  Widget _buildPlansBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: GlassCard(
        borderRadius: 16,
        padding: EdgeInsets.zero,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _navigateToPlansList,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _brand.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.monetization_on_outlined, color: _brand.primary, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Planos de Apoio',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        Text(
                          '$_plansCount ${_plansCount == 1 ? 'plano cadastrado' : 'planos cadastrados'}',
                          style: const TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.white38),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSponsorsContent({required ScrollPhysics physics}) {
    if (_sponsors.isEmpty) {
      return ListView(
        physics: physics,
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.35,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.handshake_outlined, size: 48, color: Colors.white24),
                  const SizedBox(height: 16),
                  const Text('Nenhum patrocinador cadastrado', style: TextStyle(color: Colors.white38, fontSize: 14)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => _navigateToSponsorEdit(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brand.primary,
                      foregroundColor: _brand.onPrimary,
                    ),
                    child: const Text('Cadastrar Primeiro'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWeb = kIsWeb || constraints.maxWidth > 800;
        final double maxWidth = isWeb ? 1200 : double.infinity;

        if (constraints.maxWidth > 800) {
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: GridView.builder(
                physics: physics,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: constraints.maxWidth > 1200 ? 3 : 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  mainAxisExtent: 180,
                ),
                itemCount: _sponsors.length,
                itemBuilder: (context, index) => _buildSponsorCard(_sponsors[index], true),
              ),
            ),
          );
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: ReorderableListView.builder(
              physics: physics,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              itemCount: _sponsors.length,
              onReorder: _onReorderItem,
              itemBuilder: (context, index) => _buildSponsorCard(_sponsors[index], false),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSponsorCard(dynamic s, bool isGrid) {
    final id = s['_id'] as String;
    final logoUrl = s['logoUrl'] as String?;
    final name = s['name'] ?? 'Patrocinador';
    const bool isWeb = kIsWeb;

    return Container(
      key: ValueKey(id),
      margin: !isGrid
          ? (isWeb ? const EdgeInsets.only(bottom: 8) : const EdgeInsets.only(bottom: 12))
          : EdgeInsets.zero,
      child: GlassCard(
        borderRadius: isWeb ? 16 : 20,
        padding: EdgeInsets.zero,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(isWeb ? 16 : 20),
            onTap: () => _navigateToSponsorDetail(s),
            child: Padding(
              padding: const EdgeInsets.all(14.0),
              child: isGrid
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.03),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            padding: const EdgeInsets.all(12),
                            child: logoUrl != null
                                ? Image.network(logoUrl, fit: BoxFit.contain)
                                : const Icon(Icons.business, color: Colors.white30, size: 40),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 54,
                            height: 54,
                            color: Colors.white.withValues(alpha: 0.03),
                            padding: const EdgeInsets.all(6),
                            child: logoUrl != null
                                ? Image.network(logoUrl, fit: BoxFit.contain)
                                : const Icon(Icons.business, color: Colors.white30, size: 28),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.chevron_right, color: Colors.white38, size: 20),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(authNotifierProvider);
    _syncBrandColors();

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
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: _brand.secondary.withValues(alpha: 0.25),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Patrocinadores',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.tv, color: Colors.white),
            tooltip: 'Telão da TV',
            onPressed: _showTvLinkOptions,
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: _loadData,
          ),
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: () => _navigateToSponsorEdit(),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _isLoading
              ? Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(_brand.primary),
                  ),
                )
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildPlansBanner(),
                        if (_sponsors.isNotEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                            child: Text(
                              'Arraste os patrocinadores para ordenar a exibição',
                              style: TextStyle(color: Colors.white38, fontSize: 11, fontStyle: FontStyle.italic),
                            ),
                          ),
                        Expanded(
                          child: RefreshIndicator(
                            onRefresh: _loadData,
                            color: _brand.primary,
                            child: _buildSponsorsContent(
                              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                            ),
                          ),
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}
