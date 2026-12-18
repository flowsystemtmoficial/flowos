import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../alinhamento_theme.dart';

/// Paleta noturna do Santuário do Sono.
const kSonoFundo = Color(0xFF070716);
const kSonoCard = Color(0xCC11112B);
const kSonoBorda = Color(0x4D4F46A5);
const kSonoIndigo = Color(0xFF818CF8);
const kSonoVioleta = Color(0xFFA78BFA);
const kSonoLua = Color(0xFFE0E7FF);
const kSonoVerde = Color(0xFF34D399);
const kSonoAzul = Color(0xFF60A5FA);
const kSonoLaranja = Color(0xFFFB923C);
const kSonoVermelho = Color(0xFFF87171);

String sonoN(double? v) => v == null ? '—' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1));
String sonoDdmm(DateTime? d) =>
    d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
String sonoApi(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Horas → "7h30".
String sonoHm(double h) {
  final neg = h < 0;
  final min = (h.abs() * 60).round();
  return '${neg ? '-' : ''}${min ~/ 60}h${(min % 60).toString().padLeft(2, '0')}';
}

/// Cor da noite segundo a distância para a meta.
Color corNoite(double horas, double meta) {
  if (horas >= meta - 0.5 && horas <= meta + 1.5) return kSonoVerde;
  if (horas > meta + 1.5) return kSonoVioleta;
  if (horas >= meta - 1.5) return kSonoAzul;
  if (horas >= meta - 3) return kSonoLaranja;
  return kSonoVermelho;
}

/// Cartão "vidro escuro" com título, subtítulo e emoji.
class SonoCard extends StatelessWidget {
  final String titulo;
  final String? sub;
  final Widget child;
  final Widget? trailing;
  const SonoCard({super.key, required this.titulo, this.sub, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xE6161640), kSonoCard],
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: kSonoBorda),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(titulo, style: alnText(14.5, weight: FontWeight.w800))),
            if (trailing != null) trailing!,
          ],
        ),
        if (sub != null) Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(sub!, style: alnText(11.5, color: kAlnTextSec)),
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

/// Pequena legenda colorida (bolinha + texto).
class SonoLegenda extends StatelessWidget {
  final Color cor;
  final String texto;
  const SonoLegenda({super.key, required this.cor, required this.texto});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(color: cor, shape: BoxShape.circle)),
      const SizedBox(width: 5),
      Text(texto, style: alnText(10.5, color: kAlnTextSec)),
    ],
  );
}

/// Céu estrelado com brilho suave pulsando (fundo da tela).
class SonoCeu extends StatefulWidget {
  const SonoCeu({super.key});

  @override
  State<SonoCeu> createState() => _SonoCeuState();
}

class _SonoCeuState extends State<SonoCeu> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat();
  late final List<_Estrela> _estrelas = () {
    final r = math.Random(42);
    return [
      for (var i = 0; i < 90; i++)
        _Estrela(r.nextDouble(), r.nextDouble(), 0.6 + r.nextDouble() * 1.4, r.nextDouble() * math.pi * 2),
    ];
  }();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(painter: _CeuPainter(_estrelas, _c.value), size: Size.infinite),
      ),
    ),
  );
}

class _Estrela {
  final double x, y, r, fase;
  const _Estrela(this.x, this.y, this.r, this.fase);
}

class _CeuPainter extends CustomPainter {
  final List<_Estrela> estrelas;
  final double t;
  _CeuPainter(this.estrelas, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    // Nebulosas: dois halos radiais.
    void halo(Offset c, double raio, Color cor) {
      canvas.drawCircle(
        c,
        raio,
        Paint()..shader = RadialGradient(colors: [cor, Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: raio)),
      );
    }

    halo(Offset(size.width * 0.85, size.height * 0.08), size.width * 0.7, const Color(0x3340309A));
    halo(Offset(size.width * 0.05, size.height * 0.55), size.width * 0.6, const Color(0x222A3FA8));

    final p = Paint();
    for (final e in estrelas) {
      final brilho = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * math.pi * 2 + e.fase));
      p.color = Colors.white.withValues(alpha: brilho * 0.8);
      canvas.drawCircle(Offset(e.x * size.width, e.y * size.height), e.r, p);
    }
  }

  @override
  bool shouldRepaint(covariant _CeuPainter old) => old.t != t;
}
