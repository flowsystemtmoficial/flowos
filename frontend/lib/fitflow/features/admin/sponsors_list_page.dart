import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/widgets/glass_card.dart';

class SponsorsListPage extends ConsumerStatefulWidget {
  const SponsorsListPage({super.key});

  @override
  ConsumerState<SponsorsListPage> createState() => _SponsorsListPageState();
}

class _SponsorsListPageState extends ConsumerState<SponsorsListPage> {
  bool _isLoadingSponsors = true;
  String? _sponsorsError;
  List<dynamic> _sponsors = [];

  @override
  void initState() {
    super.initState();
    _loadSponsors();
  }

  Future<void> _loadSponsors() async {
    setState(() {
      _isLoadingSponsors = true;
      _sponsorsError = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final list = await client.query('sponsors:list', {'token': token});

      if (mounted) {
        setState(() {
          _sponsors = list as List<dynamic>? ?? [];
          _isLoadingSponsors = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _sponsorsError = e.toString().replaceAll('Exception: ', '');
          _isLoadingSponsors = false;
        });
      }
    }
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

      final List<Map<String, dynamic>> orders = [];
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

      await _loadSponsors();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao reordenar: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  Future<void> _navigateToSponsorDetail(dynamic sponsor) async {
    final Map<String, dynamic> sponsorMap = Map<String, dynamic>.from(sponsor as Map);
    final result = await context.push<bool>('/admin/academia/patrocinadores/detalhe', extra: sponsorMap);
    if (result == true) {
      await _loadSponsors();
    }
  }

  Future<void> _navigateToSponsorEdit([Map<String, dynamic>? sponsor]) async {
    final result = await context.push<bool>('/admin/academia/patrocinadores/formulario', extra: sponsor);
    if (result == true) {
      await _loadSponsors();
    }
  }

  Widget _buildSponsorsTab() {
    if (_isLoadingSponsors) {
      return const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFF00F0FF))));
    }
    if (_sponsorsError != null) {
      return Center(child: Text(_sponsorsError!, style: const TextStyle(color: Colors.redAccent)));
    }
    if (_sponsors.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.handshake_outlined, size: 48, color: Colors.white24),
            const SizedBox(height: 16),
            const Text('Nenhum patrocinador cadastrado', style: TextStyle(color: Colors.white38, fontSize: 14)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => _navigateToSponsorEdit(),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00F0FF)),
              child: const Text('Cadastrar Primeiro', style: TextStyle(color: Colors.black)),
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
                'Arraste os patrocinadores para ordenar a exibição',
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
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: constraints.maxWidth > 1200 ? 3 : 2,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                            mainAxisExtent: 180,
                          ),
                          itemCount: _sponsors.length,
                          itemBuilder: (context, index) => _buildSponsorCard(_sponsors[index], true),
                        )
                      : ReorderableListView.builder(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 90),
                          itemCount: _sponsors.length,
                          onReorderItem: _onReorderItem,
                          itemBuilder: (context, index) => _buildSponsorCard(_sponsors[index], false),
                        ),
                ),
              ),
            ),
          ],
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
                      const Icon(
                        Icons.chevron_right,
                        color: Colors.white38,
                        size: 20,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
        title: const Text(
          'Patrocinadores',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: () => _navigateToSponsorEdit(),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _buildSponsorsTab(),
        ),
      ),
    );
  }
}
