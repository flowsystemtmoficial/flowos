import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';

/// Camada atmosférica animada para a tela de login (dojo / arena digital).
class LoginArenaBackground extends StatefulWidget {
  final Color accentColor;

  const LoginArenaBackground({
    super.key,
    required this.accentColor,
  });

  @override
  State<LoginArenaBackground> createState() => _LoginArenaBackgroundState();
}

class _LoginArenaBackgroundState extends State<LoginArenaBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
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
          painter: _ArenaPainter(
            progress: _controller.value,
            accent: widget.accentColor,
          ),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}

class _ArenaPainter extends CustomPainter {
  final double progress;
  final Color accent;

  _ArenaPainter({required this.progress, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.38);

    _drawVignette(canvas, size);
    _drawOrbs(canvas, size, center);
    _drawGrid(canvas, size);
    _drawScanLine(canvas, size);
    _drawRing(canvas, center);
  }

  void _drawVignette(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.2),
        radius: 1.1,
        colors: [
          Colors.transparent,
          Colors.black.withValues(alpha: 0.18),
          Colors.black.withValues(alpha: 0.42),
        ],
        stops: const [0.4, 0.75, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  void _drawOrbs(Canvas canvas, Size size, Offset center) {
    final orbs = [
      (Offset(size.width * 0.15, size.height * 0.22), 0.0),
      (Offset(size.width * 0.88, size.height * 0.18), 0.33),
      (Offset(size.width * 0.72, size.height * 0.72), 0.66),
    ];

    for (final (origin, phase) in orbs) {
      final t = (progress + phase) % 1.0;
      final drift = math.sin(t * math.pi * 2) * 12;
      final pos = origin.translate(0, drift);
      final radius = size.shortestSide * (0.22 + math.sin(t * math.pi) * 0.04);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: 0.22),
            accent.withValues(alpha: 0.06),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: pos, radius: radius));
      canvas.drawCircle(pos, radius, paint);
    }
  }

  void _drawGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..strokeWidth = 1;

    const spacing = 42.0;
    final offsetY = (progress * spacing) % spacing;

    for (double y = -spacing + offsetY; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  void _drawScanLine(Canvas canvas, Size size) {
    final y = size.height * progress;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          accent.withValues(alpha: 0.12),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, y - 40, size.width, 80));
    canvas.drawRect(Rect.fromLTWH(0, y - 40, size.width, 80), paint);
  }

  void _drawRing(Canvas canvas, Offset center) {
    final pulse = 0.85 + math.sin(progress * math.pi * 2) * 0.08;
    final radius = 120.0 * pulse;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = accent.withValues(alpha: 0.25);
    canvas.drawCircle(center, radius, paint);

    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.06);
    canvas.drawCircle(center, radius * 0.72, inner);
  }

  @override
  bool shouldRepaint(covariant _ArenaPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.accent != accent;
  }
}

/// Cartão inferior com vidro fosco e borda luminosa.
class LoginGlassSheet extends StatelessWidget {
  final Widget child;
  final Color accentColor;

  const LoginGlassSheet({
    super.key,
    required this.child,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(28),
        topRight: Radius.circular(28),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF141418).withValues(alpha: 0.92),
                const Color(0xFF0A0A0C).withValues(alpha: 0.98),
              ],
            ),
            border: Border(
              top: BorderSide(color: accentColor.withValues(alpha: 0.35)),
              left: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
              right: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
