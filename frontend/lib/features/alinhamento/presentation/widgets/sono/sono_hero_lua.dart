import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../data/sono_estrategico.dart';
import '../../alinhamento_theme.dart';
import 'sono_ui.dart';

/// Hero: lua com anel de progresso (Sleep Score), faixa de KPIs e status da dívida de sono.
class SonoHeroLua extends StatelessWidget {
  final SonoEstrategico s;
  const SonoHeroLua({super.key, required this.s});

  Color get _cor {
    final v = s.score;
    if (v == null) return kAlnTextSec;
    if (v >= 85) return kSonoVerde;
    if (v >= 70) return kSonoIndigo;
    if (v >= 50) return kSonoLaranja;
    return kSonoVermelho;
  }

  @override
  Widget build(BuildContext context) {
    final divida = s.dividaSemana;
    final frase = s.score == null
        ? 'Registre suas noites para acender a lua.'
        : divida > 0.4
        ? 'Dívida de ${sonoHm(divida)} nos últimos 7 dias'
        : divida < -0.4
        ? 'Crédito de ${sonoHm(-divida)} nos últimos 7 dias'
        : 'Semana em equilíbrio com a meta';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kSonoBorda),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xCC1B1B52), Color(0xCC0C0C26)],
        ),
      ),
      child: Column(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: (s.score ?? 0) / 100),
            duration: const Duration(milliseconds: 1400),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => SizedBox(
              width: 210,
              height: 210,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(size: const Size(210, 210), painter: _LuaPainter(progresso: v, cor: _cor)),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.score == null ? '—' : '${(v * 100).round()}',
                        style: alnText(54, weight: FontWeight.w900, spacing: -2, color: const Color(0xFF14143A)),
                      ),
                      Text(
                        'SLEEP SCORE',
                        style: alnText(10.5, weight: FontWeight.w800, spacing: 1.6, color: const Color(0xFF3B3B7A)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(s.scoreRotulo, style: alnText(20, weight: FontWeight.w900, color: _cor, spacing: -0.4)),
          const SizedBox(height: 2),
          Text(frase, style: alnText(12.5, color: kAlnTextSec), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _Kpi('🌙', 'Média 7 dias', s.media7 == null ? '—' : '${sonoN(s.media7)}h', sub: 'meta ${sonoN(s.metaHoras)}h', cor: kSonoIndigo),
              _Kpi('📅', 'Média ${s.periodo}d', s.mediaPeriodo == null ? '—' : '${sonoN(s.mediaPeriodo)}h'),
              _Kpi('🎯', 'Na meta', s.pctNaMeta == null ? '—' : '${s.pctNaMeta}%', cor: s.pctNaMeta == null ? null : corNoite((s.pctNaMeta! / 100) * s.metaHoras, s.metaHoras)),
              _Kpi('🔁', 'Ciclos', sonoN(s.ciclosMedio), sub: '90 min'),
              _Kpi('⏰', 'Regularidade', s.regularidadeMin == null ? '—' : '±${s.regularidadeMin}m', cor: _corReg(s.regularidadeMin)),
              _Kpi('🛏️', 'Dorme', s.horaDormirMedia ?? '—'),
              _Kpi('☀️', 'Acorda', s.horaAcordarMedia ?? '—'),
            ],
          ),
        ],
      ),
    );
  }

  Color? _corReg(int? m) => m == null ? null : (m <= 30 ? kSonoVerde : (m <= 60 ? kSonoLaranja : kSonoVermelho));
}

class _Kpi extends StatelessWidget {
  final String emoji, label, valor;
  final String? sub;
  final Color? cor;
  const _Kpi(this.emoji, this.label, this.valor, {this.sub, this.cor});

  @override
  Widget build(BuildContext context) => Container(
    width: 100,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
    decoration: BoxDecoration(
      color: const Color(0x33000000),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: kSonoBorda),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$emoji $label', style: alnText(10, color: kAlnTextSec), maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        Text(valor, style: alnText(17, weight: FontWeight.w900, color: cor ?? Colors.white)),
        if (sub != null) Text(sub!, style: alnText(9.5, color: kAlnTextSec)),
      ],
    ),
  );
}

class _LuaPainter extends CustomPainter {
  final double progresso;
  final Color cor;
  _LuaPainter({required this.progresso, required this.cor});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final raioAnel = size.width / 2 - 8;
    final raioLua = raioAnel - 16;

    // Halo atrás da lua.
    canvas.drawCircle(
      c,
      raioAnel + 6,
      Paint()
        ..shader = RadialGradient(colors: [cor.withValues(alpha: 0.35), Colors.transparent])
            .createShader(Rect.fromCircle(center: c, radius: raioAnel + 6)),
    );

    // Trilha + progresso do anel.
    final trilha = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = const Color(0x33FFFFFF);
    canvas.drawCircle(c, raioAnel, trilha);
    final rect = Rect.fromCircle(center: c, radius: raioAnel);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progresso.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 8
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: math.pi * 1.5,
          colors: [cor.withValues(alpha: 0.4), cor],
          transform: const GradientRotation(0),
        ).createShader(rect),
    );

    // Lua.
    final luaRect = Rect.fromCircle(center: c, radius: raioLua);
    canvas.drawCircle(
      c,
      raioLua,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.4, -0.5),
          radius: 1.0,
          colors: [Color(0xFFF5F7FF), kSonoLua, Color(0xFFA5ADE8)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(luaRect),
    );

    // Crateras.
    final crat = Paint()..color = const Color(0x22404A9A);
    for (final k in const [
      [-0.35, -0.3, 0.16],
      [0.3, -0.05, 0.11],
      [-0.1, 0.4, 0.14],
      [0.4, 0.45, 0.07],
      [-0.5, 0.2, 0.07],
    ]) {
      canvas.drawCircle(c + Offset(k[0] * raioLua, k[1] * raioLua), k[2] * raioLua, crat);
    }
  }

  @override
  bool shouldRepaint(covariant _LuaPainter old) => old.progresso != progresso || old.cor != cor;
}
