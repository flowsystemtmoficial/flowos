import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'alinhamento_theme.dart';
import 'inicio_widgets.dart';

/// Banner de abertura: aurora animada, saudação, KPIs e anel de patente.
class InicioHero extends StatelessWidget {
  final InicioTrilhaData? trilha;
  final int? semanaFeitos;
  final int? semanaTotal;
  const InicioHero({
    super.key,
    required this.trilha,
    required this.semanaFeitos,
    required this.semanaTotal,
  });

  String get _saudacao {
    final h = DateTime.now().hour;
    final s = h < 12
        ? 'BOM DIA'
        : h < 18
        ? 'BOA TARDE'
        : 'BOA NOITE';
    final d = DateFormat('EEEE, d MMM', 'pt_BR').format(DateTime.now());
    return '$s  ·  ${d.toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: Colors.white.withValues(alpha: .12)),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0D0C1D), Color(0xFF1B1536)],
      ),
      boxShadow: [
        BoxShadow(
          color: kAlnPrimary.withValues(alpha: .18),
          blurRadius: 60,
          offset: const Offset(0, 24),
        ),
      ],
    ),
    child: Stack(
      children: [
        const Positioned.fill(child: _Aurora()),
        LayoutBuilder(
          builder: (context, c) {
            final compacto = c.maxWidth < 860;
            final texto = _texto(context);
            final painel = _PatentePainel(trilha: trilha);
            return Padding(
              padding: EdgeInsets.all(compacto ? 24 : 44),
              child: compacto
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [texto, const SizedBox(height: 32), painel],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(flex: 6, child: texto),
                        const SizedBox(width: 48),
                        Expanded(flex: 4, child: painel),
                      ],
                    ),
            );
          },
        ),
      ],
    ),
  );

  Widget _texto(BuildContext context) {
    final t = trilha;
    final semana = semanaTotal == null || semanaTotal == 0
        ? '—'
        : '${((semanaFeitos ?? 0) * 100 / semanaTotal!).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InicioPulse(
              builder: (_, v) => Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kInicioVerde,
                  boxShadow: [
                    BoxShadow(
                      color: kInicioVerde.withValues(alpha: .3 + .5 * v),
                      blurRadius: 6 + 8 * v,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                _saudacao,
                style: alnText(10, color: kInicioLilas, spacing: 2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Você entrou\npara '),
              TextSpan(
                text: 'construir.',
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  foreground: Paint()
                    ..shader = const LinearGradient(
                      colors: [kInicioLilas, kInicioCiano],
                    ).createShader(const Rect.fromLTWH(0, 0, 260, 60)),
                ),
              ),
            ],
          ),
          style: alnText(
            46,
            weight: FontWeight.w400,
          ).copyWith(height: 1.08, letterSpacing: -1.6),
        ),
        const SizedBox(height: 18),
        Text(
          'Seu comando central: a próxima missão, o mapa da jornada e o campo de batalha da semana — tudo num só lugar.',
          style: alnText(13, color: const Color(0xFFB5B1C5)).copyWith(height: 1.7),
        ),
        const SizedBox(height: 26),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _Botao(
              rotulo: 'Explorar o Triforce',
              icone: Icons.play_arrow_rounded,
              primario: true,
              onTap: () => context.go('/alinhamento/comece?ver=1'),
            ),
            _Botao(
              rotulo: 'Ir para meu plano',
              icone: Icons.arrow_forward_rounded,
              onTap: () => context.go('/alinhamento/acao'),
            ),
          ],
        ),
        const SizedBox(height: 30),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _Kpi(
              icone: t?.patente.icone ?? Icons.flag_rounded,
              rotulo: 'PATENTE',
              valor: t?.patente.nome ?? '—',
              cor: kAlnGold,
            ),
            _Kpi(
              icone: Icons.route_rounded,
              rotulo: 'TRILHA',
              valor: t == null ? '—' : '${t.feitos}/${t.total}',
              cor: kInicioLilas,
            ),
            _Kpi(
              icone: Icons.bolt_rounded,
              rotulo: 'SEMANA',
              valor: semana,
              cor: kInicioVerde,
            ),
          ],
        ),
      ],
    );
  }
}

class _Botao extends StatelessWidget {
  final String rotulo;
  final IconData icone;
  final bool primario;
  final VoidCallback onTap;
  const _Botao({
    required this.rotulo,
    required this.icone,
    required this.onTap,
    this.primario = false,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    const pad = EdgeInsets.symmetric(horizontal: 22, vertical: 18);
    if (primario) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: const LinearGradient(
            colors: [Color(0xFF7C5CF0), Color(0xFF9F7AEA)],
          ),
          boxShadow: [
            BoxShadow(
              color: kAlnPrimary.withValues(alpha: .5),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: FilledButton.icon(
          onPressed: onTap,
          icon: Icon(icone, size: 18),
          label: Text(rotulo),
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            foregroundColor: Colors.white,
            padding: pad,
            shape: shape,
          ),
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icone, size: 16),
      label: Text(rotulo),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.white.withValues(alpha: .05),
        side: BorderSide(color: Colors.white.withValues(alpha: .2)),
        padding: pad,
        shape: shape,
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final IconData icone;
  final String rotulo, valor;
  final Color cor;
  const _Kpi({
    required this.icone,
    required this.rotulo,
    required this.valor,
    required this.cor,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 18, 10),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .05),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white.withValues(alpha: .09)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: cor.withValues(alpha: .15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icone, size: 18, color: cor),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rotulo, style: alnText(9, color: kAlnTextSec, spacing: 1.5)),
            const SizedBox(height: 2),
            Text(valor, style: alnText(15, weight: FontWeight.w800)),
          ],
        ),
      ],
    ),
  );
}

/// Anel de progresso + patente atual.
class _PatentePainel extends StatelessWidget {
  final InicioTrilhaData? trilha;
  const _PatentePainel({required this.trilha});

  @override
  Widget build(BuildContext context) {
    final t = trilha;
    final fracao = t?.fracao ?? 0;
    final proxima = t?.proximaPatente;
    return InicioGlass(
      glow: kAlnGold,
      padding: const EdgeInsets.all(26),
      onTap: () => context.go('/alinhamento/gamificacao'),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'PATENTE DO ESTRATEGISTA',
                style: alnText(10, weight: FontWeight.w700, spacing: 2),
              ),
              const Spacer(),
              const Icon(Icons.north_east_rounded, size: 15, color: kAlnTextSec),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: 196,
            height: 196,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fracao),
              duration: const Duration(milliseconds: 1600),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => CustomPaint(
                painter: _RingPainter(v),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const InicioTriforce(size: 50),
                      const SizedBox(height: 10),
                      Text(
                        '${(v * 100).round()}%',
                        style: alnText(26, weight: FontWeight.w800),
                      ),
                      Text(
                        'DA JORNADA',
                        style: alnText(9, color: kAlnTextSec, spacing: 1.6),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(t?.patente.icone ?? Icons.flag_rounded, color: kAlnGold, size: 20),
              const SizedBox(width: 8),
              Text(
                t?.patente.nome ?? 'Carregando…',
                style: alnText(20, weight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < InicioPatente.todas.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: Container(
                    height: 5,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      color: i <= (t?.patenteIndice ?? -1)
                          ? kAlnGold
                          : Colors.white.withValues(alpha: .1),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(
            t == null
                ? ' '
                : proxima == null
                ? 'Patente máxima alcançada. Você é referência.'
                : 'Faltam ${t.faltamParaProxima} ${t.faltamParaProxima == 1 ? 'etapa' : 'etapas'} para ${proxima.nome}',
            textAlign: TextAlign.center,
            style: alnText(12, color: const Color(0xFFB5B1C5)),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progresso;
  _RingPainter(this.progresso);

  @override
  void paint(Canvas canvas, Size s) {
    const largura = 13.0;
    final centro = s.center(Offset.zero);
    final raio = s.width / 2 - largura;
    final rect = Rect.fromCircle(center: centro, radius: raio);

    canvas.drawCircle(
      centro,
      raio,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = largura
        ..color = Colors.white.withValues(alpha: .08),
    );

    // marcas das patentes
    for (final p in InicioPatente.todas.skip(1)) {
      final a = -math.pi / 2 + 2 * math.pi * p.minimo;
      final p1 = centro + Offset(math.cos(a), math.sin(a)) * (raio - largura * .9);
      final p2 = centro + Offset(math.cos(a), math.sin(a)) * (raio + largura * .9);
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = Colors.white.withValues(alpha: .25)
          ..strokeWidth = 1.5,
      );
    }

    if (progresso <= 0) return;
    final varredura = 2 * math.pi * progresso;
    final shader = SweepGradient(
      colors: const [kAlnPrimary, kInicioLilas, kInicioCiano, kAlnPrimary],
      stops: const [0, .45, .8, 1],
      transform: const GradientRotation(-math.pi / 2),
    ).createShader(rect);

    canvas.drawArc(
      rect,
      -math.pi / 2,
      varredura,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = largura + 4
        ..strokeCap = StrokeCap.round
        ..shader = shader
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12)
        ..color = Colors.white.withValues(alpha: .5),
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      varredura,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = largura
        ..strokeCap = StrokeCap.round
        ..shader = shader,
    );

    final fim = -math.pi / 2 + varredura;
    final ponta = centro + Offset(math.cos(fim), math.sin(fim)) * raio;
    canvas.drawCircle(ponta, 4.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progresso != progresso;
}

/// Fundo vivo: manchas de luz que flutuam + grade sutil.
class _Aurora extends StatefulWidget {
  const _Aurora();

  @override
  State<_Aurora> createState() => _AuroraState();
}

class _AuroraState extends State<_Aurora> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final a = _c.value * 2 * math.pi;
          return Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _GridPainter()),
              _blob(
                Alignment(-.9 + .3 * math.sin(a), -.8 + .2 * math.cos(a)),
                kAlnPrimary,
                .35,
              ),
              _blob(
                Alignment(.95 + .1 * math.cos(a), .7 + .3 * math.sin(a)),
                kInicioCiano,
                .18,
              ),
              _blob(
                Alignment(.2 + .4 * math.sin(a * 2), -1.1),
                kAlnGold,
                .10,
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _blob(Alignment al, Color cor, double alpha) => Align(
    alignment: al,
    child: Container(
      width: 460,
      height: 460,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [cor.withValues(alpha: alpha), cor.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: .035)
      ..strokeWidth = 1;
    for (double x = 0; x < s.width; x += 44) {
      canvas.drawLine(Offset(x, 0), Offset(x, s.height), p);
    }
    for (double y = 0; y < s.height; y += 44) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}
