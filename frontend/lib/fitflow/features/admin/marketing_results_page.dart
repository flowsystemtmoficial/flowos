import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';

class MarketingResultsPage extends ConsumerStatefulWidget {
  const MarketingResultsPage({super.key});

  @override
  ConsumerState<MarketingResultsPage> createState() => _MarketingResultsPageState();
}

class _MarketingResultsPageState extends ConsumerState<MarketingResultsPage> {
  bool _isLoading = true;
  String? _error;

  int _testimonialsPendingCount = 0;
  int _galleryPhotosCount = 0;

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

      if (token == null) throw Exception('Token não encontrado.');

      final ctRes = await client.query('cts:getMyCT', {'token': token});
      final testimonialsRes = await client.query('testimonials:listByCT', {'token': token});

      if (mounted) {
        setState(() {
          if (ctRes != null && ctRes['gallery'] != null) {
            final gallery = ctRes['gallery'];
            final itemsList = gallery['items'] as List<dynamic>? ?? [];
            _galleryPhotosCount = itemsList.length;
          }

          if (testimonialsRes != null) {
            final list = testimonialsRes as List<dynamic>;
            _testimonialsPendingCount = list.where((t) => t['status'] == 'pending').length;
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

  void _navigateToGallery() {
    context.push('/admin/academia/resultados/galeria');
  }

  void _navigateToTestimonials() {
    context.push('/admin/academia/resultados/depoimentos');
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
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Color(0xFF1F2937),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Resultados e Depoimentos',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: _loadData,
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                  ),
                )
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                  : RefreshIndicator(
                      onRefresh: _loadData,
                      color: const Color(0xFF00F0FF),
                      child: GridView.count(
                        padding: const EdgeInsets.all(16),
                        crossAxisCount: _getCrossAxisCount(context),
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 1.15,
                        children: [
                          _buildLinkCard(
                            title: 'Galeria & Conquistas',
                            subtitle: 'Adicione fotos e números de destaque',
                            icon: Icons.photo_library_outlined,
                            color: const Color(0xFF00F0FF),
                            badgeText: '$_galleryPhotosCount fotos',
                            imagePath: 'assets/capas/Resultados.png',
                            onTap: _navigateToGallery,
                          ),
                          _buildLinkCard(
                            title: 'Depoimentos',
                            subtitle: 'Aprovar ou rejeitar depoimentos',
                            icon: Icons.rate_review_outlined,
                            color: const Color(0xFF00F0FF),
                            badgeText: '$_testimonialsPendingCount pendentes',
                            badgeColor: _testimonialsPendingCount > 0 ? Colors.amberAccent : null,
                            onTap: _navigateToTestimonials,
                          ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }

  int _getCrossAxisCount(BuildContext context) {
    final double width = MediaQuery.of(context).size.width;
    if (width > 1100) return 5;
    if (width > 800) return 4;
    if (width > 550) return 3;
    return 2;
  }

  Widget _buildLinkCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    String? badgeText,
    Color? badgeColor,
    String? imagePath,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF09090B),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF1F2937),
                width: 1.5,
              ),
            ),
            child: Stack(
              children: [
                if (imagePath != null)
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0.15,
                      child: Image.asset(
                        imagePath,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => const SizedBox(),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          const Color(0xFF09090B).withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: color.withValues(alpha: 0.2),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              icon,
                              color: color,
                              size: 24,
                            ),
                          ),
                          if (badgeText != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: (badgeColor ?? color).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: (badgeColor ?? color).withValues(alpha: 0.3),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                badgeText,
                                style: TextStyle(
                                  color: badgeColor ?? color,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              height: 1.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              height: 1.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
