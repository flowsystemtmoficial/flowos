import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/flow_header.dart';

const _kBackground = Color(0xFF0B0C10);
const _kBrasa = Color(0xFFFF4500);
const _kAmbar = Color(0xFFFFB300);

class RestaurantDashboardScreen extends ConsumerStatefulWidget {
  const RestaurantDashboardScreen({super.key});

  @override
  ConsumerState<RestaurantDashboardScreen> createState() => _RestaurantDashboardScreenState();
}

class _RestaurantDashboardScreenState extends ConsumerState<RestaurantDashboardScreen> {
  void _navigateToMesas() {
    context.go('/grillflow/mesas');
  }

  void _navigateToCardapio() {
    context.go('/grillflow/cardapio');
  }

  Widget _buildLinkCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    String? imagePath,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
          child: Container(
            decoration: BoxDecoration(
              color: imagePath == null ? const Color(0xFF09090B).withOpacity(0.8) : null,
              image: imagePath != null
                  ? DecorationImage(
                      image: AssetImage(imagePath),
                      fit: BoxFit.cover,
                      colorFilter: ColorFilter.mode(
                        Colors.black.withOpacity(0.6),
                        BlendMode.darken,
                      ),
                    )
                  : null,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF1F2937),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: color, size: 36),
                const Spacer(),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 13,
                    height: 1.4,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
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
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const FlowHeader(
        title: 'Gerenciamento',
        icon: Icons.restaurant,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: MediaQuery.of(context).size.width >= 1100 ? 5 : (MediaQuery.of(context).size.width >= 800 ? 4 : (MediaQuery.of(context).size.width >= 550 ? 3 : 2)),
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 0.9,
                children: [
                  _buildLinkCard(
                    title: 'Mesas',
                    subtitle: 'Gerencie as mesas do salão',
                    icon: Icons.table_restaurant_outlined,
                    color: _kBrasa,
                    onTap: _navigateToMesas,
                    imagePath: 'assets/capas/grillflow/mesas.png',
                  ),
                  _buildLinkCard(
                    title: 'Comandas',
                    subtitle: 'Gerencie comandas e pedidos',
                    icon: Icons.receipt_long_outlined,
                    color: Colors.blueAccent,
                    onTap: () {
                      context.go('/grillflow/comandas');
                    },
                    imagePath: 'assets/capas/grillflow/comandas.jpg',
                  ),
                  _buildLinkCard(
                    title: 'Cardápio',
                    subtitle: 'Gerencie categorias, produtos e preços',
                    icon: Icons.menu_book_outlined,
                    color: _kAmbar,
                    onTap: _navigateToCardapio,
                    imagePath: 'assets/capas/grillflow/cardapio.png',
                  ),
                  _buildLinkCard(
                    title: 'Equipe',
                    subtitle: 'Gerencie seus funcionários',
                    icon: Icons.people_outline,
                    color: Colors.purpleAccent,
                    onTap: () {
                      context.push('/grillflow/equipe');
                    },
                    imagePath: 'assets/capas/grillflow/equipe.png',
                  ),
                  _buildLinkCard(
                    title: 'Caixa',
                    subtitle: 'Abertura, fechamento e histórico',
                    icon: Icons.point_of_sale,
                    color: Colors.green,
                    onTap: () {
                      context.push('/grillflow/caixa');
                    },
                    imagePath: 'assets/capas/grillflow/comandas.jpg',
                  ),
                ],
              ),
              const SizedBox(height: 120),
            ],
          ),
        ),
      ),
    );
  }
}
