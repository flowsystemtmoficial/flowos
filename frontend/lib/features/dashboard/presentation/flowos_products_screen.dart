import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color accentColor = Color(0xFF007788);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class FlowOSProductsScreen extends ConsumerStatefulWidget {
  const FlowOSProductsScreen({super.key});

  @override
  ConsumerState<FlowOSProductsScreen> createState() => _FlowOSProductsScreenState();
}

class _FlowOSProductsScreenState extends ConsumerState<FlowOSProductsScreen> {
  final List<Map<String, dynamic>> _allProducts = [
    {
      'id': 'barberflow',
      'name': 'Agenda OS',
      'description': 'Gestão completa de agendamentos, comissões, e controle financeiro integrado.',
      'icon': Icons.content_cut,
      'logoAsset': 'assets/logos/agendaos/logo-agendaos.png',
      'color': Colors.purpleAccent,
      'features': ['Agendamentos', 'Gestão de Comissões', 'Financeiro e Relatórios'],
      'monthly_price': 149.90,
      'setup_fee': 0.0,
      'margin_percent': 0.85,
      'eyebrow': 'GESTÃO & AGENDAMENTOS',
      'coverPath': 'assets/capas/barberflow/cover_dashboard.jpg',
    },
    {
      'id': 'grillflow',
      'name': 'GrillFlow',
      'description': 'Sistema robusto para churrascarias e restaurantes com PDV, gestão de mesas e comandas.',
      'icon': Icons.local_fire_department,
      'color': Colors.orangeAccent,
      'features': ['PDV Ágil', 'Gestão de Mesas/Comandas', 'Controle de Estoque e Cozinha'],
      'monthly_price': 199.90,
      'setup_fee': 300.0,
      'margin_percent': 0.70,
      'eyebrow': 'PDV & RESTAURANTES',
      'coverPath': 'assets/capas/grillflow/comandas.jpg',
    },
    {
      'id': 'guardian',
      'name': 'Sentinela GPS',
      'description': 'Rastreamento veicular de alta precisão com bloqueio remoto e histórico de rotas.',
      'icon': Icons.shield,
      'logoAsset': 'assets/logos/sentinelagps/sentinelagps.png',
      'color': const Color(0xFF00E5FF),
      'features': ['Rastreamento em Tempo Real', 'Bloqueio Remoto', 'Gestão de Frotas'],
      'monthly_price': 69.90,
      'setup_fee': 150.0,
      'margin_percent': 0.60,
      'eyebrow': 'RASTREAMENTO VEICULAR',
      'coverPath': 'assets/capas/guardian/cover_map.jpg',
    },
    {
      'id': 'fitflow',
      'name': 'FitFlow',
      'description': 'Gestão completa de academias, check-ins de alunos, planos de mensalidade e controle de acesso.',
      'icon': Icons.fitness_center,
      'logoAsset': 'assets/images/logo-atualizada.png',
      'color': const Color(0xFF00F0FF),
      'features': ['Check-ins & Frequência', 'Planos de Mensalidade', 'Gestão de Alunos/Matrículas'],
      'monthly_price': 129.90,
      'setup_fee': 0.0,
      'margin_percent': 0.80,
      'eyebrow': 'GESTÃO FITNESS & ACADEMIAS',
      'coverPath': 'assets/images/Login.jpeg',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);
    final permissions = getPermissions(currentUser?.email);
    
    final products = _allProducts.where((p) => permissions.hasFullAdmin || permissions.allowedProductIds.contains(p['id'])).toList();

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'PRODUTOS',
          icon: Icons.apps_outlined,
          automaticallyImplyLeading: true,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: SafeArea(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final product = products[index];
              return _buildProductCard(context, product);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildProductCard(BuildContext context, Map<String, dynamic> product) {
    final Color prodColor = product['color'] as Color;
    final String coverPath = product['coverPath'] as String;
    final String eyebrow = product['eyebrow'] as String;
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isWeb = screenWidth >= 900;
    final double cardHeight = isWeb ? 180.0 : 160.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      height: cardHeight,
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
          child: Stack(
            children: [
              // Imagem de capa com Fade à direita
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
                        coverPath,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: prodColor.withValues(alpha: 0.2),
                        ),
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
                    onTap: () {
                      context.push('/admin/products/${product['id']}', extra: product);
                    },
                    borderRadius: BorderRadius.circular(24),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
                      child: Row(
                        children: [
                          // Icon/Logo Container on the left
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: prodColor.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: prodColor.withValues(alpha: 0.2),
                                width: 1.5,
                              ),
                            ),
                            child: product.containsKey('logoAsset')
                                ? Image.asset(
                                    product['logoAsset'] as String,
                                    width: 32,
                                    height: 32,
                                    fit: BoxFit.contain,
                                  )
                                : Icon(
                                    product['icon'] as IconData,
                                    color: prodColor,
                                    size: 32,
                                  ),
                          ),
                          const SizedBox(width: 20),
                          // Conteúdo de Textos
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Eyebrow neon superior
                                Text(
                                  eyebrow,
                                  style: GoogleFonts.inter(
                                    color: prodColor,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                // Título Principal
                                Text(
                                  product['name'] as String,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: isWeb ? 22 : 20,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                // Descrição do Módulo
                                Text(
                                  product['description'] as String,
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
                          // Chevron à direita iluminado na cor do glow
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: prodColor.withValues(alpha: 0.1),
                              border: Border.all(
                                color: prodColor.withValues(alpha: 0.15),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              color: prodColor,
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
    );
  }
}
