import 'package:flutter/material.dart';

const _rosa = Color(0xFFE11D48);
const _azul = Color(0xFF0284C7);
const _verde = Color(0xFF009688);

class OdisseiaTrimestrePainter extends CustomPainter {
  final bool estrategia;
  const OdisseiaTrimestrePainter({required this.estrategia});

  @override
  void paint(Canvas canvas, Size size) {
    final pontos = Paint()..color = Colors.white.withValues(alpha: 0.04);
    for (var x = 0.0; x < size.width; x += 9) {
      for (var y = 0.0; y < size.height; y += 9) {
        canvas.drawCircle(Offset(x, y), 0.7, pontos);
      }
    }
    final tinta = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    void ramo(Offset origem, Offset destino, Color cor) {
      tinta.color = cor;
      final meio = (origem.dx + destino.dx) / 2;
      canvas.drawPath(
        Path()
          ..moveTo(origem.dx, origem.dy)
          ..cubicTo(meio, origem.dy, meio, destino.dy, destino.dx, destino.dy),
        tinta,
      );
    }

    ramo(const Offset(168, 273), const Offset(230, 34), _rosa);
    ramo(const Offset(168, 273), const Offset(230, 292), _rosa);
    if (estrategia) {
      for (var i = 0; i < 3; i++) {
        ramo(const Offset(365, 34), Offset(430, 16 + i * 32), _rosa);
      }
    }
    for (var mes = 0; mes < 3; mes++) {
      final y = 132.0 + mes * 160;
      ramo(const Offset(365, 292), Offset(430, y), _azul);
      for (var semana = 0; semana < (mes == 2 ? 5 : 4); semana++) {
        ramo(
          Offset(520, y),
          Offset(620, 84.0 + mes * 160 + semana * 32),
          _verde,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant OdisseiaTrimestrePainter oldDelegate) =>
      oldDelegate.estrategia != estrategia;
}
