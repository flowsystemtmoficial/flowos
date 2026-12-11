import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../config/client_config.dart';

/// Fundo dinâmico do aplicativo utilizando as cores configuradas para a organização (White Label).
/// Contém animações suaves de glows neon flutuantes, grade cibernética e partículas,
/// garantindo excelente contraste e legibilidade com tom escuro profundo.
class AnimatedBackground extends StatefulWidget {
  final Widget child;

  const AnimatedBackground({super.key, required this.child});

  @override
  State<AnimatedBackground> createState() => _AnimatedBackgroundState();
}

class _AnimatedBackgroundState extends State<AnimatedBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 15),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          painter: _EpicBackgroundPainter(
            animationValue: _controller.value,
            primaryColor: ClientConfig.primaryColor,
            secondaryColor: ClientConfig.secondaryColor,
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _EpicBackgroundPainter extends CustomPainter {
  final double animationValue;
  final Color primaryColor;
  final Color secondaryColor;

  _EpicBackgroundPainter({
    required this.animationValue,
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Fundo Gradiente Escuro Profundo
    final bgPaint = Paint();
    final bgRect = Rect.fromLTWH(0, 0, size.width, size.height);
    
    // Mistura sutil da cor primária com preto para o gradiente de fundo
    final darkAccent = Color.lerp(Colors.black, primaryColor, 0.05)!;
    final darkSecondary = Color.lerp(Colors.black, secondaryColor, 0.03)!;

    bgPaint.shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        const Color(0xFF030305),
        darkAccent,
        darkSecondary,
        const Color(0xFF07070B),
      ],
      stops: const [0.0, 0.4, 0.7, 1.0],
    ).createShader(bgRect);
    canvas.drawRect(bgRect, bgPaint);

    // 2. Orbes de Luz Neon Fluídas (Glows)
    // Orbe 1: Canto Superior Esquerdo - Cor Primária
    final orbe1Center = Offset(
      size.width * 0.2 + math.cos(animationValue * 2 * math.pi) * 80,
      size.height * 0.15 + math.sin(animationValue * 2 * math.pi) * 60,
    );
    final orbe1Radius = size.width * 0.55;
    final orbe1Paint = Paint()
      ..shader = RadialGradient(
        colors: [
          primaryColor.withValues(alpha: 0.09 * (1.0 + 0.15 * math.sin(animationValue * 2 * math.pi))),
          primaryColor.withValues(alpha: 0.03),
          Colors.transparent,
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(Rect.fromCircle(center: orbe1Center, radius: orbe1Radius));
    canvas.drawCircle(orbe1Center, orbe1Radius, orbe1Paint);

    // Orbe 2: Canto Inferior Direito - Cor Secundária
    final orbe2Center = Offset(
      size.width * 0.8 + math.cos(animationValue * 2 * math.pi + math.pi) * 90,
      size.height * 0.85 + math.sin(animationValue * 2 * math.pi + math.pi) * 70,
    );
    final orbe2Radius = size.width * 0.6;
    final orbe2Paint = Paint()
      ..shader = RadialGradient(
        colors: [
          secondaryColor.withValues(alpha: 0.07 * (1.0 + 0.2 * math.cos(animationValue * 2 * math.pi))),
          secondaryColor.withValues(alpha: 0.02),
          Colors.transparent,
        ],
        stops: const [0.0, 0.6, 1.0],
      ).createShader(Rect.fromCircle(center: orbe2Center, radius: orbe2Radius));
    canvas.drawCircle(orbe2Center, orbe2Radius, orbe2Paint);

    // 3. Grade Cibernética (Tech Grid) com Pulsação
    final gridPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.022 + 0.012 * math.sin(animationValue * 2 * math.pi))
      ..strokeWidth = 0.7;

    const double step = 45.0;
    
    // Linhas Verticais
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    // Linhas Horizontais
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 4. Nós de Conexão (LEDs do Circuito)
    for (int i = 1; i < 6; i++) {
      for (int j = 1; j < 8; j++) {
        double px = i * (size.width / 6);
        double py = j * (size.height / 8);
        
        // Alinhando pseudo-aleatoriamente com a grade
        double gx = (px / step).round() * step;
        double gy = (py / step).round() * step;
        
        // Pulsação individualizada usando o índice para variar a fase
        double nodePhase = (i * 12.3 + j * 45.7) % 2.0;
        double blink = math.sin(animationValue * 2 * math.pi + nodePhase) * 0.5 + 0.5;
        
        if (blink > 0.4) {
          final nodePaint = Paint()
            ..color = primaryColor.withValues(alpha: 0.06 * blink)
            ..style = PaintingStyle.fill;
          canvas.drawCircle(Offset(gx, gy), 2.5, nodePaint);
          
          final corePaint = Paint()
            ..color = Colors.white.withValues(alpha: 0.15 * blink)
            ..style = PaintingStyle.fill;
          canvas.drawCircle(Offset(gx, gy), 0.8, corePaint);
        }
      }
    }

    // 5. Partículas Flutuantes
    for (int k = 0; k < 24; k++) {
      double seedX = (k * 157.61) % 1.0;
      double seedY = (k * 293.73) % 1.0;
      double speed = 0.04 + (k % 4) * 0.015;
      
      double x = size.width * seedX;
      double y = size.height * ((seedY - animationValue * speed) % 1.0);
      
      // Movimento suave de oscilação lateral
      double offset = math.sin(animationValue * 2 * math.pi + k) * 6.0;
      
      // Decidir cor da partícula com base no índice
      Color particleColor = (k % 2 == 0) ? primaryColor : secondaryColor;
      
      double opacity = 0.04 + (k % 3) * 0.03;
      double radius = 1.0 + (k % 3) * 0.6;
      
      final particlePaint = Paint()
        ..color = particleColor.withValues(alpha: opacity)
        ..style = PaintingStyle.fill;
        
      canvas.drawCircle(Offset(x + offset, y), radius, particlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _EpicBackgroundPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor;
  }
}
