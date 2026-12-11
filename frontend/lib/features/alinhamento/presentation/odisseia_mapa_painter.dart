import 'package:flutter/material.dart';

class OdisseiaMapaPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pontos = Paint()..color = Colors.white.withValues(alpha: 0.04);
    for (var x = 0.0; x < size.width; x += 9) {
      for (var y = 0.0; y < size.height; y += 9) {
        canvas.drawCircle(Offset(x, y), 0.7, pontos);
      }
    }
    final linha = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    void ramo(Offset origem, Offset destino, Color cor) {
      linha.color = cor;
      final meio = (origem.dx + destino.dx) / 2;
      canvas.drawPath(
        Path()
          ..moveTo(origem.dx, origem.dy)
          ..cubicTo(meio, origem.dy, meio, destino.dy, destino.dx, destino.dy),
        linha,
      );
    }

    const roxo = Color(0xFF8B16D6);
    ramo(const Offset(202, 230), const Offset(272, 128), roxo);
    for (var i = 0; i < 3; i++) {
      ramo(const Offset(510, 128), Offset(588, 70 + i * 56), roxo);
    }
    for (var i = 0; i < 5; i++) {
      ramo(
        Offset(202, 244 + i * 5),
        Offset(272, 233 + i * 49),
        const Color(0xFFD4AF00),
      );
    }
  }

  @override
  bool shouldRepaint(covariant OdisseiaMapaPainter oldDelegate) => false;
}
