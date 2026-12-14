import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'alinhamento_theme.dart';
import 'triforce_imobgrowth_niche_common.dart' show kImobAccent;

/// Peças visuais da "leitura narrativa" das telas do ImobGrowth (Mercado, Persona…):
/// hero com degradê, capítulos numerados e entrada animada.

const kImobGood = Color(0xFF34D399);
const kImobAi = Color(0xFFA78BFA);

/// Intervalo da atualização automática das telas narrativas.
const kImobAutoRefresh = Duration(seconds: 30);

/// Entra suavemente (fade + subida) quando aparece.
class ImobReveal extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const ImobReveal({super.key, required this.child, this.delayMs = 0});

  @override
  Widget build(BuildContext context) {
    final total = 700 + delayMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delayMs / total, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 22 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

/// Texto preenchido com degradê.
class ImobGradientText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final List<Color> colors;
  const ImobGradientText(this.text, {super.key, required this.style, required this.colors});

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(colors: colors).createShader(Rect.fromLTWH(0, 0, r.width, r.height)),
        child: Text(text, style: style.copyWith(color: Colors.white)),
      );
}

/// Ponto que pulsa: indica que a tela acompanha os dados ao vivo.
class ImobLiveDot extends StatefulWidget {
  const ImobLiveDot({super.key});

  @override
  State<ImobLiveDot> createState() => _ImobLiveDotState();
}

class _ImobLiveDotState extends State<ImobLiveDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 14,
        height: 14,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Stack(alignment: Alignment.center, children: [
            Container(
              width: 14 * _c.value,
              height: 14 * _c.value,
              decoration: BoxDecoration(shape: BoxShape.circle, color: kImobGood.withValues(alpha: 0.5 * (1 - _c.value))),
            ),
            Container(width: 6, height: 6, decoration: const BoxDecoration(shape: BoxShape.circle, color: kImobGood)),
          ]),
        ),
      );
}

/// Brilho de fundo do hero.
class ImobGlowPainter extends CustomPainter {
  const ImobGlowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset c, double r, Color color) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [color.withValues(alpha: 0.20), color.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    glow(Offset(size.width * 0.12, size.height * 0.1), size.shortestSide * 0.9, kImobAccent);
    glow(Offset(size.width * 0.92, size.height * 0.6), size.shortestSide * 0.8, kImobAi);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Anel de progresso com degradê (0 a 1).
class ImobRingPainter extends CustomPainter {
  final double value;
  const ImobRingPainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(8);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 8..color = kAlnBorder);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [kImobAccent, kImobAi, kImobGood],
        transform: GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, p);
  }

  @override
  bool shouldRepaint(covariant ImobRingPainter old) => old.value != value;
}

/// Capítulo numerado: linha em degradê, número grande, título e subtítulo.
class ImobChapter extends StatelessWidget {
  final int number;
  final String title, subtitle;
  final Color color;
  final Widget child;
  const ImobChapter({
    super.key,
    required this.number,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: 1,
          margin: const EdgeInsets.only(bottom: 36),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.7), color.withValues(alpha: 0)]),
          ),
        ),
        ImobReveal(
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            ImobGradientText(
              '$number'.padLeft(2, '0'),
              colors: [color, color.withValues(alpha: 0.15)],
              style: alnText(wide ? 64 : 48, weight: FontWeight.w900, spacing: -2).copyWith(height: 0.95),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: alnText(wide ? 28 : 22, weight: FontWeight.w900, spacing: -0.4)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: alnText(13, color: kAlnTextSec)),
                ]),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 28),
        child,
        const SizedBox(height: 52),
      ]),
    );
  }
}
