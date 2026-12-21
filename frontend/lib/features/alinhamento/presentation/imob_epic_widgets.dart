import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'alinhamento_theme.dart';
import 'imob_ai_io_dialogs.dart' show kImobAiColor;
import 'triforce_imobgrowth_niche_common.dart' show ImobEmptyHint;

/// Peças visuais das telas "épicas" do ImobGrowth (Marca, Mecanismo / Oferta): entrada animada,
/// texto em degradê, capítulos numerados, brilho que pulsa e anel de progresso.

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

/// Valor que oscila suavemente entre 0 e 1 (brilho).
class ImobPulse extends StatefulWidget {
  final Widget Function(BuildContext context, double t) builder;
  const ImobPulse({super.key, required this.builder});

  @override
  State<ImobPulse> createState() => _ImobPulseState();
}

class _ImobPulseState extends State<ImobPulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: _c, builder: (context, _) => widget.builder(context, Curves.easeInOut.transform(_c.value)));
}

/// Dois brilhos suaves no fundo do herói.
class ImobGlowPainter extends CustomPainter {
  final Color a, b;
  const ImobGlowPainter(this.a, this.b);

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

    glow(Offset(size.width * 0.10, size.height * 0.1), size.shortestSide * 0.9, a);
    glow(Offset(size.width * 0.92, size.height * 0.65), size.shortestSide * 0.8, b);
  }

  @override
  bool shouldRepaint(covariant ImobGlowPainter old) => old.a != a || old.b != b;
}

/// Anel de progresso com degradê.
class ImobRingPainter extends CustomPainter {
  final double value;
  final List<Color> colors;
  const ImobRingPainter(this.value, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(8);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 8..color = kAlnBorder);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: colors,
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, p);
  }

  @override
  bool shouldRepaint(covariant ImobRingPainter old) => old.value != value;
}

/// Anel animado com "x/y" e um rótulo no centro.
class ImobProgressRing extends StatelessWidget {
  final int filled, total;
  final String caption;
  final List<Color> colors;
  const ImobProgressRing({super.key, required this.filled, required this.total, required this.caption, required this.colors});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 132,
        height: 132,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: total == 0 ? 0 : filled / total),
          duration: const Duration(milliseconds: 1400),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => Stack(alignment: Alignment.center, children: [
            SizedBox.expand(child: CustomPaint(painter: ImobRingPainter(v, colors))),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$filled/$total', style: alnText(28, weight: FontWeight.w900)),
              Text(caption, style: alnText(10.5, color: kAlnTextSec)),
            ]),
          ]),
        ),
      );
}

Widget imobLabel(String text, Color color) =>
    Text(text.toUpperCase(), style: alnText(10.5, weight: FontWeight.w900, color: color, spacing: 1.2));

BoxDecoration imobPanel(Color color, {double fill = 0.06, double border = 0.35}) => BoxDecoration(
      color: color.withValues(alpha: fill),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: color.withValues(alpha: border)),
    );

/// Cartão com título e pares rótulo/texto; pares vazios somem.
Widget imobFieldsCard(Color color, String title, List<(String, String)> fields) => Container(
      padding: const EdgeInsets.all(14),
      decoration: imobPanel(color),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: alnText(14.5, weight: FontWeight.w800)),
        for (final (label, text) in fields)
          if (text.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            if (label.isNotEmpty) imobLabel(label, color),
            Text(text.trim(), style: alnText(12.5, color: kAlnTextSec).copyWith(height: 1.45)),
          ],
      ]),
    );

/// Grade que reparte a largura em colunas de pelo menos [min] pixels, com entrada escalonada.
Widget imobGrid(List<Widget> items, {double min = 300, double gap = 12}) => LayoutBuilder(builder: (context, c) {
      final cols = (c.maxWidth / min).floor().clamp(1, 4);
      final w = (c.maxWidth - (cols - 1) * gap) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (var i = 0; i < items.length; i++) SizedBox(width: w, child: ImobReveal(delayMs: 70 * (i % 6), child: items[i])),
      ]);
    });

/// Capítulo numerado com título grande, subtítulo e botão de editar.
class ImobChapter extends StatefulWidget {
  final int number;
  final String title, subtitle;
  final Color color;
  final VoidCallback? onEdit;
  final String editLabel;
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
    required this.onEdit,
    required this.child,
    this.editLabel = 'Editar',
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
    final titles = Expanded(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: alnText(wide ? 28 : 22, weight: FontWeight.w900, spacing: -0.4)),
          const SizedBox(height: 4),
          Text(widget.subtitle, style: alnText(13, color: kAlnTextSec)),
        ]),
      ),
    );
    final number = ImobGradientText(
      '${widget.number}'.padLeft(2, '0'),
      colors: [color, color.withValues(alpha: 0.15)],
      style: alnText(wide ? 64 : 48, weight: FontWeight.w900, spacing: -2).copyWith(height: 0.95),
    );
    Widget left = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [number, const SizedBox(width: 16), titles]);
    if (collapsible) {
      left = InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _open = !_open),
        child: left,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: 1,
          margin: EdgeInsets.only(bottom: collapsible ? 24 : 32),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.7), color.withValues(alpha: 0)]),
          ),
        ),
        ImobReveal(
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: left),
            if (widget.onEdit != null)
              TextButton.icon(
                onPressed: widget.onEdit,
                icon: Icon(Icons.edit_outlined, size: 15, color: color),
                label: Text(widget.editLabel, style: alnText(12, weight: FontWeight.w700, color: color)),
              ),
            if (collapsible)
              IconButton(
                tooltip: _open ? 'Recolher' : 'Expandir',
                onPressed: () => setState(() => _open = !_open),
                icon: AnimatedRotation(
                  turns: _open ? 0.25 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(Icons.keyboard_arrow_right_rounded, size: 30, color: color),
                ),
              ),
          ]),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(padding: const EdgeInsets.only(top: 26), child: widget.child)
              : const SizedBox(width: double.infinity),
        ),
        SizedBox(height: _open ? 48 : (collapsible ? 20 : 48)),
      ]),
    );
  }
}

/// Dica de capítulo vazio, com o ícone da IA.
class ImobChapterHint extends StatelessWidget {
  final String text;
  const ImobChapterHint(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Row(children: [
        const Icon(Icons.auto_awesome_rounded, size: 15, color: kImobAiColor),
        const SizedBox(width: 8),
        Expanded(child: ImobEmptyHint('$text Gere com a IA ou use "Editar".')),
      ]);
}
