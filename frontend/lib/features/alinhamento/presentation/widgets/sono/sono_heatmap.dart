import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../data/sono_estrategico.dart';
import '../../alinhamento_theme.dart';
import 'sono_ui.dart';

/// Calendário de calor: colunas = semanas, linhas = dias (seg→dom). Toque abre o dia.
class SonoHeatmap extends StatelessWidget {
  final List<DiaHeat> dias;
  final double meta;
  const SonoHeatmap({super.key, required this.dias, required this.meta});

  @override
  Widget build(BuildContext context) {
    final validos = dias.where((d) => d.dia != null).toList();
    if (validos.isEmpty) return Text('Sem dias no período.', style: alnText(12.5, color: kAlnTextSec));
    final primeiro = validos.first.dia!;
    final offset = primeiro.weekday - 1; // 0 = segunda
    final colunas = ((validos.length + offset) / 7).ceil();
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 3.0;
        final cel = ((c.maxWidth - 18 - gap * (colunas - 1)) / colunas).clamp(8.0, 22.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      for (final l in const ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'])
                        SizedBox(
                          width: 16,
                          height: cel + gap,
                          child: Text(l, style: alnText(8.5, color: kAlnTextSec)),
                        ),
                    ],
                  ),
                  for (var col = 0; col < colunas; col++)
                    Padding(
                      padding: EdgeInsets.only(right: col == colunas - 1 ? 0 : gap),
                      child: Column(
                        children: [
                          for (var lin = 0; lin < 7; lin++) _celula(context, col * 7 + lin - offset, validos, cel, gap),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                SonoLegenda(cor: kSonoVerde, texto: 'na meta'),
                SonoLegenda(cor: kSonoAzul, texto: 'curto'),
                SonoLegenda(cor: kSonoLaranja, texto: 'baixo'),
                SonoLegenda(cor: kSonoVermelho, texto: 'privação'),
                SonoLegenda(cor: kSonoVioleta, texto: 'excesso'),
                SonoLegenda(cor: Color(0x22FFFFFF), texto: 'sem registro'),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _celula(BuildContext context, int i, List<DiaHeat> l, double cel, double gap) {
    final box = SizedBox(width: cel, height: cel + gap);
    if (i < 0 || i >= l.length) return box;
    final d = l[i];
    final h = d.horas;
    final cor = h == null ? const Color(0x22FFFFFF) : corNoite(h, meta);
    return Tooltip(
      message: '${sonoDdmm(d.dia)} · ${h == null ? 'sem registro' : sonoHm(h)}',
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: d.dia == null ? null : () => context.push('/alinhamento/dias/${sonoApi(d.dia!)}'),
        child: Container(
          width: cel,
          height: cel,
          margin: EdgeInsets.only(bottom: gap),
          decoration: BoxDecoration(
            color: h == null ? cor : cor.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}

/// Dispersão: hora de dormir (x) × hora de acordar (y). Um "cluster" apertado = rotina consistente.
class SonoDispersao extends StatelessWidget {
  final List<NoiteEstrategica> serie;
  final double meta;
  final String? dormirMedio;
  final String? acordarMedio;
  const SonoDispersao({
    super.key,
    required this.serie,
    required this.meta,
    required this.dormirMedio,
    required this.acordarMedio,
  });

  @override
  Widget build(BuildContext context) {
    final pts = <_Pt>[
      for (final n in serie)
        if (minutosDeHora(n.dormi) != null && minutosDeHora(n.acordei) != null)
          _Pt(_xDormir(minutosDeHora(n.dormi)!), _yAcordar(minutosDeHora(n.acordei)!), corNoite(n.horas, meta)),
    ];
    if (pts.length < 2) {
      return Text('Precisa de pelo menos 2 noites com horários registrados.', style: alnText(12.5, color: kAlnTextSec));
    }
    final dm = minutosDeHora(dormirMedio);
    final am = minutosDeHora(acordarMedio);
    return SizedBox(
      height: 200,
      child: CustomPaint(
        size: Size.infinite,
        painter: _DispersaoPainter(
          pts,
          dm == null ? null : _xDormir(dm),
          am == null ? null : _yAcordar(am),
        ),
      ),
    );
  }
}

// Eixo X: dormir entre 20h e 04h (minutos desde 20:00). Eixo Y: acordar entre 04h e 12h (minutos desde 04:00).
double _xDormir(int m) => (((m - 20 * 60) % 1440) + 1440) % 1440 / (8 * 60);
double _yAcordar(int m) => ((m - 4 * 60) / (8 * 60));

class _Pt {
  final double x, y;
  final Color cor;
  const _Pt(this.x, this.y, this.cor);
}

class _DispersaoPainter extends CustomPainter {
  final List<_Pt> pts;
  final double? mx, my;
  _DispersaoPainter(this.pts, this.mx, this.my);

  @override
  void paint(Canvas canvas, Size size) {
    const pl = 34.0, pb = 22.0, pt = 6.0, pr = 8.0;
    final area = Rect.fromLTRB(pl, pt, size.width - pr, size.height - pb);
    final grade = Paint()..color = const Color(0x1FFFFFFF)..strokeWidth = 1;
    final tp = TextPainter(textDirection: TextDirection.ltr);
    void rot(String t, Offset o, {bool centroX = true}) {
      tp.text = TextSpan(text: t, style: alnText(9.5, color: kAlnTextSec));
      tp.layout();
      tp.paint(canvas, centroX ? o - Offset(tp.width / 2, 0) : o - Offset(tp.width, tp.height / 2));
    }

    for (var i = 0; i <= 4; i++) {
      final f = i / 4;
      final x = area.left + area.width * f;
      final y = area.bottom - area.height * f;
      canvas.drawLine(Offset(x, area.top), Offset(x, area.bottom), grade);
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), grade);
      rot('${(20 + i * 2) % 24}h', Offset(x, area.bottom + 5));
      rot('${4 + i * 2}h', Offset(area.left - 5, y), centroX: false);
    }

    Offset pos(double x, double y) => Offset(area.left + area.width * x.clamp(0, 1), area.bottom - area.height * y.clamp(0, 1));
    for (final p in pts) {
      canvas.drawCircle(pos(p.x, p.y), 9, Paint()..color = p.cor.withValues(alpha: 0.14));
      canvas.drawCircle(pos(p.x, p.y), 4, Paint()..color = p.cor.withValues(alpha: 0.9));
    }
    if (mx != null && my != null) {
      final o = pos(mx!, my!);
      final ouro = Paint()
        ..color = const Color(0xFFFBBF24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(o, 10, ouro);
      canvas.drawLine(o + const Offset(-14, 0), o + const Offset(14, 0), ouro);
      canvas.drawLine(o + const Offset(0, -14), o + const Offset(0, 14), ouro);
    }
  }

  @override
  bool shouldRepaint(covariant _DispersaoPainter old) => old.pts != pts || old.mx != mx || old.my != my;
}
