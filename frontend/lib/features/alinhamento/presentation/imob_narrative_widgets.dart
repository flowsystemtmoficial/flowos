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
  final Color color;
  const ImobLiveDot([this.color = kImobGood, Key? key]) : super(key: key);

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
              decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color.withValues(alpha: 0.5 * (1 - _c.value))),
            ),
            Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color)),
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
class ImobChapter extends StatefulWidget {
  final int number;
  final String title, subtitle;
  final Color color;
  final Widget child;

  /// Cabeçalho clicável (seta) que abre e fecha o conteúdo.
  final bool collapsible;
  final bool initiallyExpanded;
  const ImobChapter({
    super.key,
    required this.number,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.child,
    this.collapsible = false,
    this.initiallyExpanded = false,
  });

  @override
  State<ImobChapter> createState() => _ImobChapterState();
}

class _ImobChapterState extends State<ImobChapter> {
  late bool _open = !widget.collapsible || widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final color = widget.color;
    final collapsible = widget.collapsible;
    Widget header = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      ImobGradientText(
        '${widget.number}'.padLeft(2, '0'),
        colors: [color, color.withValues(alpha: 0.15)],
        style: alnText(wide ? 64 : 48, weight: FontWeight.w900, spacing: -2).copyWith(height: 0.95),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.title, style: alnText(wide ? 28 : 22, weight: FontWeight.w900, spacing: -0.4)),
            const SizedBox(height: 4),
            Text(widget.subtitle, style: alnText(13, color: kAlnTextSec)),
          ]),
        ),
      ),
      if (collapsible)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: AnimatedRotation(
            turns: _open ? 0.25 : 0,
            duration: const Duration(milliseconds: 200),
            child: Icon(Icons.keyboard_arrow_right_rounded, size: 30, color: color),
          ),
        ),
    ]);
    if (collapsible) {
      header = InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _open = !_open),
        child: header,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: 1,
          margin: EdgeInsets.only(bottom: collapsible ? 24 : 36),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.7), color.withValues(alpha: 0)]),
          ),
        ),
        ImobReveal(child: header),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(padding: const EdgeInsets.only(top: 28), child: widget.child)
              : const SizedBox(width: double.infinity),
        ),
        SizedBox(height: _open ? 52 : (collapsible ? 20 : 52)),
      ]),
    );
  }
}

/// Valor em texto ("+400 mil", "R$ 292,3 bi", "426.260") cujo número conta de zero até o valor.
class ImobCountUp extends StatelessWidget {
  final String text;
  final TextStyle style;
  final List<Color>? gradient;
  const ImobCountUp(this.text, {super.key, required this.style, this.gradient});

  Widget _render(String s) => gradient == null ? Text(s, style: style) : ImobGradientText(s, style: style, colors: gradient!);

  @override
  Widget build(BuildContext context) {
    final m = RegExp(r'\d[\d.,]*\d|\d').firstMatch(text);
    if (m == null) return _render(text);
    final raw = m.group(0)!;
    var decimals = 0;
    var thousands = false;
    String clean;
    if (raw.contains(',')) {
      final i = raw.lastIndexOf(',');
      decimals = raw.length - i - 1;
      thousands = raw.contains('.');
      clean = '${raw.substring(0, i).replaceAll('.', '')}.${raw.substring(i + 1)}';
    } else if (raw.contains('.')) {
      final dots = '.'.allMatches(raw).length;
      final after = raw.length - raw.lastIndexOf('.') - 1;
      if (dots > 1 || after == 3) {
        thousands = true;
        clean = raw.replaceAll('.', '');
      } else {
        decimals = after;
        clean = raw;
      }
    } else {
      clean = raw;
    }
    final value = double.tryParse(clean);
    if (value == null) return _render(text);
    final prefix = text.substring(0, m.start), suffix = text.substring(m.end);

    String fmt(double v) {
      final fixed = v.toStringAsFixed(decimals);
      final parts = fixed.split('.');
      var intPart = parts[0];
      if (thousands) {
        final b = StringBuffer();
        for (var i = 0; i < intPart.length; i++) {
          if (i > 0 && (intPart.length - i) % 3 == 0) b.write('.');
          b.write(intPart[i]);
        }
        intPart = b.toString();
      }
      return decimals > 0 ? '$intPart,${parts[1]}' : intPart;
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 1500),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => _render('$prefix${fmt(v)}$suffix'),
    );
  }
}
