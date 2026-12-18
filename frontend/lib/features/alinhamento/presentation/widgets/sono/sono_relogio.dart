import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../data/sono_estrategico.dart';
import '../../alinhamento_theme.dart';
import 'sono_ui.dart';

/// Relógio de 24h: cada noite é um arco "dormi → acordei". Arcos sobrepostos = rotina regular.
class SonoRelogio extends StatelessWidget {
  final List<NoiteEstrategica> serie;
  final String? dormirMedio;
  final String? acordarMedio;
  const SonoRelogio({super.key, required this.serie, required this.dormirMedio, required this.acordarMedio});

  @override
  Widget build(BuildContext context) {
    final arcos = <(int, int)>[
      for (final n in serie.reversed.take(30))
        if (minutosDeHora(n.dormi) != null && minutosDeHora(n.acordei) != null)
          (minutosDeHora(n.dormi)!, minutosDeHora(n.acordei)!),
    ];
    if (arcos.isEmpty) {
      return Text(
        'Registre a hora de dormir e acordar nos dias para ver o relógio do sono.',
        style: alnText(12.5, color: kAlnTextSec),
      );
    }
    final dm = minutosDeHora(dormirMedio);
    final am = minutosDeHora(acordarMedio);
    return Column(
      children: [
        Center(
          child: SizedBox(
            width: 240,
            height: 240,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(size: const Size(240, 240), painter: _RelogioPainter(arcos, dm, am)),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${arcos.length}', style: alnText(30, weight: FontWeight.w900, color: kSonoLua)),
                    Text('noites sobrepostas', style: alnText(10.5, color: kAlnTextSec)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          children: const [
            SonoLegenda(cor: kSonoIndigo, texto: 'cada noite'),
            SonoLegenda(cor: Color(0xFFFBBF24), texto: 'média (dorme → acorda)'),
          ],
        ),
      ],
    );
  }
}

class _RelogioPainter extends CustomPainter {
  final List<(int, int)> arcos;
  final int? dormirMedio;
  final int? acordarMedio;
  _RelogioPainter(this.arcos, this.dormirMedio, this.acordarMedio);

  // 00:00 no topo, sentido horário.
  double _ang(int min) => (min % 1440) / 1440 * math.pi * 2 - math.pi / 2;
  double _sweep(int de, int ate) => (((ate - de) % 1440 + 1440) % 1440) / 1440 * math.pi * 2;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 22;
    final rect = Rect.fromCircle(center: c, radius: r);

    // Faixa do dia/noite: metade escura (18h–06h) mais densa.
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 26..color = const Color(0x14FFFFFF));
    canvas.drawArc(
      rect,
      _ang(18 * 60),
      _sweep(18 * 60, 6 * 60),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26
        ..color = const Color(0x2A4338CA),
    );

    // Marcas das horas.
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var h = 0; h < 24; h++) {
      final a = _ang(h * 60);
      final grande = h % 6 == 0;
      final p1 = c + Offset(math.cos(a), math.sin(a)) * (r + 15);
      final p2 = c + Offset(math.cos(a), math.sin(a)) * (r + (grande ? 21 : 18));
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = (grande ? Colors.white70 : Colors.white24)
          ..strokeWidth = grande ? 1.6 : 1,
      );
      if (grande) {
        tp.text = TextSpan(text: '${h.toString().padLeft(2, '0')}h', style: alnText(10, color: kAlnTextSec));
        tp.layout();
        final pos = c + Offset(math.cos(a), math.sin(a)) * (r - 28);
        tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
      }
    }

    // Arcos das noites (translúcidos: sobreposição acende).
    final paintNoite = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 14
      ..color = kSonoIndigo.withValues(alpha: 0.2);
    for (final (de, ate) in arcos) {
      canvas.drawArc(rect, _ang(de), _sweep(de, ate), false, paintNoite);
    }

    // Arco médio em dourado, por cima.
    if (dormirMedio != null && acordarMedio != null) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r + 9),
        _ang(dormirMedio!),
        _sweep(dormirMedio!, acordarMedio!),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3.5
          ..color = const Color(0xFFFBBF24),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RelogioPainter old) =>
      old.arcos != arcos || old.dormirMedio != dormirMedio || old.acordarMedio != acordarMedio;
}
