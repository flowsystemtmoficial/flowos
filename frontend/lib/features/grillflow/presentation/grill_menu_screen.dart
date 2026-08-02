import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';

const _kBrasa = Color(0xFFFF4500);

class GrillMenuScreen extends StatelessWidget {
  const GrillMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
        title: 'Gerenciar Cardápio',
        icon: Icons.restaurant_menu,
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/grillflow/gerenciar');
              }
            },
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: () => context.push('/grillflow/novo-item'),
          ),
        ],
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
                    title: 'Todos',
                    subtitle: 'Todos os itens do cardápio',
                    icon: Icons.list_alt,
                    color: Colors.white,
                    onTap: () => context.push('/grillflow/cardapio/Todos'),
                    imagePath: 'assets/capas/grillflow/todos_cardapio.jpg',
                  ),
                  _buildLinkCard(
                    title: 'Carnes',
                    subtitle: 'Picanha, Alcatra, Maminha, etc.',
                    icon: Icons.set_meal,
                    color: _kBrasa,
                    onTap: () => context.push('/grillflow/cardapio/Carnes'),
                    imagePath: 'assets/capas/grillflow/carnes_cardapio.jpg',
                  ),
                  _buildLinkCard(
                    title: 'Adicionais',
                    subtitle: 'Itens extras para complementar',
                    icon: Icons.add_circle_outline,
                    color: Colors.blueAccent,
                    onTap: () => context.push('/grillflow/cardapio/Adicionais'),
                    imagePath: 'assets/capas/grillflow/adicionais_cardapio.jpg',
                  ),
                  _buildLinkCard(
                    title: 'Saladas',
                    subtitle: 'Opções saudáveis e verdes',
                    icon: Icons.eco,
                    color: Colors.green,
                    onTap: () => context.push('/grillflow/cardapio/Saladas'),
                    imagePath: 'assets/capas/grillflow/saladas_cardapio.jpg',
                  ),
                  _buildLinkCard(
                    title: 'Sobremesas',
                    subtitle: 'Pudim, sorvete, doces',
                    icon: Icons.icecream,
                    color: Colors.pinkAccent,
                    onTap: () => context.push('/grillflow/cardapio/Sobremesas'),
                    imagePath: 'assets/capas/grillflow/sobremesas_cardapio.jpg',
                  ),
                  _buildLinkCard(
                    title: 'Outros',
                    subtitle: 'Bebidas e outras opções',
                    icon: Icons.more_horiz,
                    color: Colors.orangeAccent,
                    onTap: () => context.push('/grillflow/cardapio/Outros'),
                    imagePath: 'assets/capas/grillflow/outros_cardapio.jpg',
                  ),
                ],
              ),
              const SizedBox(height: 120),
            ],
          ),
        ),
      ),
    ));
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
}
