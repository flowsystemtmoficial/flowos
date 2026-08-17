import 'package:flutter/material.dart';

/// Fundo do aplicativo utilizando a imagem definida no Design System.
/// Inclui o overlay preto semi-transparente obrigatório (45% opacidade)
/// para garantir 100% de legibilidade dos dados.
class AnimatedBackground extends StatelessWidget {
  final Widget child;

  const AnimatedBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // Detecta se é uma tela de celular (largura menor que 600)
    final isMobile = MediaQuery.of(context).size.width < 600;
    
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.black, // Cor de fallback
        image: DecorationImage(
          image: AssetImage('assets/capas/background.png'),
          fit: BoxFit.cover,
          alignment: Alignment.center,
        ),
      ),
      child: ColoredBox(
        color: const Color(0xFF000000).withValues(alpha: isMobile ? 0.80 : 0.80),
        child: child,
      ),
    );
  }
}
