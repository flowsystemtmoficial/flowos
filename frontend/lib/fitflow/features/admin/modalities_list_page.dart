import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';

class ModalitiesListPage extends ConsumerStatefulWidget {
  const ModalitiesListPage({super.key});

  @override
  ConsumerState<ModalitiesListPage> createState() => _ModalitiesListPageState();
}

class _ModalitiesListPageState extends ConsumerState<ModalitiesListPage> {
  bool _isLoading = true;
  List<String> _modalities = [];
  List<dynamic> _classes = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) {
        throw Exception('Token não encontrado.');
      }

      // Fetch Classes for counting
      final classesResult = await client.query('categories:listByToken', {
        'token': token,
      });

      // Fetch Modalities from CT
      final ctData = await client.query('cts:getMyCT', {
        'token': token,
      });
      final List<String> mods = List<String>.from(ctData?['modalities'] ?? []);

      if (mounted) {
        setState(() {
          _classes = classesResult ?? [];
          _modalities = mods;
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

  void _navigateToModalityDetail(String modalityName) async {
    await context.push('/admin/academia/turmas/modalidade/detalhe', extra: modalityName);
  }

  void _navigateToModalityForm() async {
    final result = await context.push<bool>('/admin/academia/turmas/modalidade/formulario');
    if (result == true) {
      _loadAllData();
    }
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
          'Lista de Modalidades',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
            onPressed: () => _navigateToModalityForm(),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _loadAllData,
            color: Theme.of(context).colorScheme.primary,
            backgroundColor: const Color(0xFF09090B),
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
                    ),
                  )
                : _error != null
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                          Center(
                            child: Text(
                              _error!,
                              style: const TextStyle(color: Colors.redAccent),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      )
                    : _buildModalitiesList(),
          ),
        ),
      ),
    );
  }

  Widget _buildModalitiesList() {
    if (_modalities.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.25),
          const Center(
            child: Text(
              'Nenhuma modalidade cadastrada',
              style: TextStyle(color: Colors.white54),
            ),
          ),
        ],
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: MediaQuery.of(context).size.width >= 1100
            ? 4
            : (MediaQuery.of(context).size.width >= 800
                ? 3
                : (MediaQuery.of(context).size.width >= 600 ? 2 : 1)),
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        mainAxisExtent: 165,
      ),
      itemCount: _modalities.length,
      itemBuilder: (context, index) {
        final mod = _modalities[index];
        // Count how many classes have this modality
        final classCount = _classes.where((c) {
          final mods = List<String>.from(c['modalities'] ?? []);
          return mods.contains(mod);
        }).length;

        return _buildModalityCard(
          title: mod,
          subtitle: classCount == 1 ? '1 turma vinculada' : '$classCount turmas vinculadas',
          onTap: () => _navigateToModalityDetail(mod),
        );
      },
    );
  }

  Widget _buildModalityCard({
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    List<Color> gradientColors = [const Color(0xFF1F2937), const Color(0xFF111827), const Color(0xFF000000)];
    IconData icon = Icons.sports_martial_arts;
    String? assetPath;
    final normalized = title.toLowerCase().trim();
    
    if (normalized.contains('jiu-jitsu') || normalized.contains('jiujitsu')) {
      gradientColors = [
        const Color(0xFF3B0764), // Roxo profundo
        const Color(0xFF1D0434), // Roxo ultra escuro
        const Color(0xFF000000), // Preto absoluto
      ];
      icon = Icons.sports_martial_arts;
      assetPath = 'assets/capas/fitflow/jiujitsu.jpeg';
    } else if (normalized.contains('muay thai') || normalized.contains('muaythai')) {
      gradientColors = [
        const Color(0xFF7F1D1D), // Vermelho combate
        const Color(0xFF450A0A), // Vermelho escuro
        const Color(0xFF000000),
      ];
      icon = Icons.sports_kabaddi;
      assetPath = 'assets/capas/fitflow/muaythai.jpeg';
    } else if (normalized.contains('boxe')) {
      gradientColors = [
        const Color(0xFF1E293B), // Cinza aço / Azul escuro
        const Color(0xFF0F172A),
        const Color(0xFF000000),
      ];
      icon = Icons.sports_mma;
      assetPath = 'assets/capas/fitflow/boxe.jpeg';
    } else if (normalized.contains('mma')) {
      gradientColors = [
        const Color(0xFF064E3B), // Verde selva / UFC escuro
        const Color(0xFF022C22),
        const Color(0xFF000000),
      ];
      icon = Icons.sports_mma_outlined;
      assetPath = 'assets/capas/fitflow/mma.jpeg';
    } else if (normalized.contains('musculação') || normalized.contains('musculacao') || normalized.contains('funcional')) {
      gradientColors = [
        const Color(0xFF374151),
        const Color(0xFF1F2937),
        const Color(0xFF000000),
      ];
      icon = Icons.fitness_center;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFFFF6D00).withValues(alpha: 0.12),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF6D00).withValues(alpha: 0.05),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: Stack(
            children: [
              // 1. Base Image or Gradient
              Positioned.fill(
                child: assetPath != null
                    ? Image.asset(
                        assetPath,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: gradientColors,
                              stops: const [0.0, 0.45, 1.0],
                            ),
                          ),
                        ),
                      )
                    : Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: gradientColors,
                            stops: const [0.0, 0.45, 1.0],
                          ),
                        ),
                      ),
              ),
              
              // 2. Custom Painter for technical sporty diagonal lines
              Positioned.fill(
                child: CustomPaint(
                  painter: SportCardTexturePainter(),
                ),
              ),

              // 3. Giant Watermark Icon
              Positioned(
                right: -24,
                bottom: -24,
                child: Transform.rotate(
                  angle: -0.15,
                  child: Icon(
                    icon,
                    size: 130,
                    color: Colors.white.withValues(alpha: 0.04),
                  ),
                ),
              ),

              // 4. Soft Orange Glow Overlay (from top-left)
              Positioned(
                left: -60,
                top: -60,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF6D00).withValues(alpha: 0.06),
                        blurRadius: 40,
                        spreadRadius: 20,
                      ),
                    ],
                  ),
                ),
              ),
              
              // 5. Gradient overlay for contrast
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.1),
                        Colors.black.withValues(alpha: 0.4),
                        Colors.black.withValues(alpha: 0.85),
                      ],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              ),
              
              // 6. Info Content
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.4,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.fitness_center,
                          color: Color(0xFFFF6D00),
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            subtitle,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // 7. Chevron indicator in top-right
              Positioned(
                top: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.4),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 1.0,
                    ),
                  ),
                  child: const Icon(
                    Icons.chevron_right,
                    color: Colors.white70,
                    size: 14,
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

// Custom Painter to draw technical sports lines for texturing
class SportCardTexturePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    // Drawing parallel diagonal dynamic lines
    for (double i = -50; i < size.width + 50; i += 32) {
      canvas.drawLine(
        Offset(i, 0),
        Offset(i - 45, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
