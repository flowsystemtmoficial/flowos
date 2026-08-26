import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/widgets/touch_scale_effect.dart';

class ModalitiesListPage extends ConsumerStatefulWidget {
  final bool isTab;
  const ModalitiesListPage({super.key, this.isTab = false});

  @override
  ConsumerState<ModalitiesListPage> createState() => ModalitiesListPageState();
}

class ModalitiesListPageState extends ConsumerState<ModalitiesListPage> {
  bool _isLoading = true;
  List<String> _modalities = [];
  List<dynamic> _classes = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    loadAllData();
  }

  Future<void> loadAllData() async {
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
      loadAllData();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isTab) {
      return RefreshIndicator(
        onRefresh: loadAllData,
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
      );
    }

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
            onRefresh: loadAllData,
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
      padding: EdgeInsets.only(left: 16, right: 16, bottom: 16, top: widget.isTab ? 112 : 16),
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
    Color glowColor = const Color(0xFFFF6D00); // Laranja neon default
    final normalized = title.toLowerCase().trim();
    
    if (normalized.contains('jiu-jitsu') || normalized.contains('jiujitsu')) {
      gradientColors = [
        const Color(0xFF3B0764), // Roxo profundo
        const Color(0xFF1D0434), // Roxo ultra escuro
        const Color(0xFF000000), // Preto absoluto
      ];
      icon = Icons.sports_martial_arts;
      assetPath = 'assets/capas/fitflow/jiujitsu.jpeg';
      glowColor = const Color(0xFFC084FC); // Roxo claro/neon
    } else if (normalized.contains('muay thai') || normalized.contains('muaythai')) {
      gradientColors = [
        const Color(0xFF7F1D1D), // Vermelho combate
        const Color(0xFF450A0A), // Vermelho escuro
        const Color(0xFF000000),
      ];
      icon = Icons.sports_kabaddi;
      assetPath = 'assets/capas/fitflow/muaythai.jpeg';
      glowColor = const Color(0xFFF87171); // Vermelho claro/neon
    } else if (normalized.contains('boxe')) {
      gradientColors = [
        const Color(0xFF1E293B), // Cinza aço / Azul escuro
        const Color(0xFF0F172A),
        const Color(0xFF000000),
      ];
      icon = Icons.sports_mma;
      assetPath = 'assets/capas/fitflow/boxe.jpeg';
      glowColor = const Color(0xFF60A5FA); // Azul claro/neon
    } else if (normalized.contains('mma')) {
      gradientColors = [
        const Color(0xFF064E3B), // Verde selva / UFC escuro
        const Color(0xFF022C22),
        const Color(0xFF000000),
      ];
      icon = Icons.sports_mma_outlined;
      assetPath = 'assets/capas/fitflow/mma.jpeg';
      glowColor = const Color(0xFF4ADE80); // Verde claro/neon
    } else if (normalized.contains('kickboxing') || normalized.contains('kick boxing')) {
      gradientColors = [
        const Color(0xFF7C2D12), // Marrom escuro / Bronze
        const Color(0xFF431407), // Terracota escuro
        const Color(0xFF000000),
      ];
      icon = Icons.sports_martial_arts_outlined;
      assetPath = 'assets/capas/kickboxing.jpeg';
      glowColor = const Color(0xFFFB923C); // Laranja claro / Neon
    } else if (normalized.contains('musculação') || normalized.contains('musculacao') || normalized.contains('funcional')) {
      gradientColors = [
        const Color(0xFF374151),
        const Color(0xFF1F2937),
        const Color(0xFF000000),
      ];
      icon = Icons.fitness_center;
      glowColor = const Color(0xFFFBBF24); // Amarelo/Laranja claro/neon
    }

    return TouchScaleEffect(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF16161C).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 15,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Stack(
              children: [
                // 0. Gradiente sutil de fundo com base na modalidade
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: gradientColors.map((c) => c.withValues(alpha: 0.15)).toList(),
                        stops: const [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                ),
                // 1. Imagem de capa à direita com fade se disponível
                if (assetPath != null)
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FractionallySizedBox(
                        widthFactor: 0.7,
                        child: ShaderMask(
                          shaderCallback: (rect) {
                            return LinearGradient(
                              begin: Alignment.centerRight,
                              end: Alignment.centerLeft,
                              colors: [
                                Colors.black.withValues(alpha: 0.55),
                                Colors.transparent,
                              ],
                            ).createShader(rect);
                          },
                          blendMode: BlendMode.dstIn,
                          child: Image.asset(
                            assetPath,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return const SizedBox.shrink();
                            },
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  // Marca d'água gigante no fundo
                  Positioned(
                    right: -24,
                    bottom: -24,
                    child: Transform.rotate(
                      angle: -0.15,
                      child: Icon(
                        icon,
                        size: 130,
                        color: Colors.white.withValues(alpha: 0.02),
                      ),
                    ),
                  ),

                // 2. Textura de linhas esportivas
                Positioned.fill(
                  child: CustomPaint(
                    painter: SportCardTexturePainter(),
                  ),
                ),

                // 3. Conteúdo principal
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
                  child: Row(
                    children: [
                      // Texto
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Eyebrow superior neon
                            Text(
                              'MODALIDADE',
                              style: GoogleFonts.inter(
                                color: glowColor,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            // Título Principal
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            // Descrição / Quantidade de turmas
                            Text(
                              subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Chevron iluminado
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: glowColor.withValues(alpha: 0.1),
                          border: Border.all(
                            color: glowColor.withValues(alpha: 0.15),
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: glowColor,
                          size: 20,
                        ),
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
