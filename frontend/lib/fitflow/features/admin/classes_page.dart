import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/widgets/touch_scale_effect.dart';

class ClassesPage extends ConsumerStatefulWidget {
  final int initialTab;

  const ClassesPage({
    super.key,
    this.initialTab = 0,
  });

  @override
  ConsumerState<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends ConsumerState<ClassesPage> {
  bool _isLoading = true;
  bool _imagesLoaded = false;
  int _classesCount = 0;
  int _modalitiesCount = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAllData();
    _preloadAssets();
  }

  Future<void> _preloadAssets() async {
    try {
      await Future.wait([
        precacheImage(const AssetImage('assets/capas/fitflow_classes.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_modalities.png'), context),
      ]);
    } catch (e) {
      // Ignora erro de precarga
    }
    if (mounted) {
      setState(() {
        _imagesLoaded = true;
      });
    }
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

      // Fetch Classes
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
          _classesCount = (classesResult as List?)?.length ?? 0;
          _modalitiesCount = mods.length;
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

  void _navigateToClassesList() {
    context.push('/admin/academia/turmas/lista');
  }

  void _navigateToModalitiesList() {
    context.push('/admin/academia/turmas/modalidades_lista');
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final bool isWeb = screenWidth >= 900;
    final int crossAxisCount = isWeb ? 2 : 1;
    final double cardHeight = isWeb ? 210.0 : 150.0;

    double padding = 20.0;
    if (screenWidth >= 900) {
      padding = 40.0;
    } else if (screenWidth >= 600) {
      padding = 30.0;
    }

    final double gridWidth = screenWidth - (padding * 2);
    final double totalSpacing = (crossAxisCount - 1) * 16.0;
    final double cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final double childAspectRatio = cellWidth / cardHeight;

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
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: FlowAppBarTitle(
          title: 'Turmas e Modalidades',
          icon: Icons.fitness_center_outlined,
          gradientColors: [ClientConfig.primaryColor, ClientConfig.primaryColor.withValues(alpha: 0.7)],
        ),
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _loadAllData,
            color: ClientConfig.primaryColor,
            backgroundColor: const Color(0xFF09090B),
            child: (_isLoading || !_imagesLoaded)
                ? Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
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
                    : GridView.count(
                        padding: EdgeInsets.symmetric(horizontal: padding, vertical: 20),
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: childAspectRatio,
                        children: [
                          _buildLinkCard(
                            title: 'Turmas',
                            subtitle: 'Ver, editar, configurar horários e gerenciar aulas',
                            color: ClientConfig.primaryColor,
                            badgeText: '$_classesCount ativas',
                            imagePath: 'assets/capas/fitflow_classes.png',
                            onTap: _navigateToClassesList,
                            isWeb: isWeb,
                          ),
                          _buildLinkCard(
                            title: 'Modalidades',
                            subtitle: 'Gerenciar estilos e categorias de lutas oferecidas',
                            color: Colors.amber,
                            badgeText: '$_modalitiesCount cadastradas',
                            imagePath: 'assets/capas/fitflow_modalities.png',
                            onTap: _navigateToModalitiesList,
                            isWeb: isWeb,
                          ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }

  Widget _buildLinkCard({
    required String title,
    required String subtitle,
    required Color color,
    String? badgeText,
    Color? badgeColor,
    required String imagePath,
    required VoidCallback onTap,
    required bool isWeb,
  }) {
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
                // Imagem de capa à direita com fade linear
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
                          imagePath,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return const SizedBox.shrink();
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                // InkWell interativo
                Positioned.fill(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(24),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
                        child: Row(
                          children: [
                            // Conteúdo de Textos
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.outfit(
                                          color: Colors.white,
                                          fontSize: isWeb ? 22 : 20,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      if (badgeText != null) ...[
                                        const SizedBox(width: 8),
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
                                            style: GoogleFonts.outfit(
                                              color: badgeColor ?? color,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  // Descrição do Módulo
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
                            // Chevron à direita iluminado na cor do item
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color.withValues(alpha: 0.1),
                                border: Border.all(
                                  color: color.withValues(alpha: 0.15),
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                Icons.chevron_right_rounded,
                                color: color,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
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
