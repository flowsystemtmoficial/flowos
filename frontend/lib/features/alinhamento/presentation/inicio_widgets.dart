import 'package:flutter/material.dart';

import 'alinhamento_theme.dart';

const kInicioLilas = Color(0xFFC4B5FD);
const kInicioVerde = Color(0xFF34D399);
const kInicioCiano = Color(0xFF22D3EE);

/// Visão pronta dos passos da trilha ("Comece aqui").
class InicioTrilhaData {
  final List<Map> passos;
  const InicioTrilhaData(this.passos);

  int get total => passos.length;
  int get feitos => passos.where((p) => p['ok'] == true).length;
  Map? get proximo => passos.where((p) => p['ok'] != true).firstOrNull;
  int get indiceAtual => proximo == null ? -1 : passos.indexOf(proximo!);
  double get fracao => total == 0 ? 0 : feitos / total;
  int get patenteIndice => InicioPatente.indiceDe(fracao);
  InicioPatente get patente => InicioPatente.todas[patenteIndice];
  InicioPatente? get proximaPatente =>
      patenteIndice + 1 < InicioPatente.todas.length
      ? InicioPatente.todas[patenteIndice + 1]
      : null;

  /// Etapas que faltam para a próxima patente.
  int get faltamParaProxima {
    final n = proximaPatente;
    if (n == null || total == 0) return 0;
    return ((n.minimo * total).ceil() - feitos).clamp(1, total);
  }
}

class InicioPatente {
  final String nome;
  final double minimo;
  final IconData icone;
  const InicioPatente(this.nome, this.minimo, this.icone);

  static const todas = [
    InicioPatente('Iniciado', 0, Icons.flag_rounded),
    InicioPatente('Aprendiz', .2, Icons.auto_stories_rounded),
    InicioPatente('Estrategista', .45, Icons.explore_rounded),
    InicioPatente('Comandante', .7, Icons.shield_moon_rounded),
    InicioPatente('Lenda', 1, Icons.workspace_premium_rounded),
  ];

  static int indiceDe(double f) {
    var i = 0;
    for (var k = 0; k < todas.length; k++) {
      if (f >= todas[k].minimo) i = k;
    }
    return i;
  }
}

/// Entrada suave: fade + subida, com atraso escalonado.
class InicioReveal extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const InicioReveal({super.key, required this.child, this.delayMs = 0});

  @override
  Widget build(BuildContext context) {
    final total = 600 + delayMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delayMs / total, 1, curve: Curves.easeOutCubic),
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 26 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

/// Valor 0→1→0 em loop, para brilhos e pulsos.
class InicioPulse extends StatefulWidget {
  final Duration duration;
  final Widget Function(BuildContext context, double t) builder;
  const InicioPulse({
    super.key,
    this.duration = const Duration(milliseconds: 2200),
    required this.builder,
  });

  @override
  State<InicioPulse> createState() => _InicioPulseState();
}

class _InicioPulseState extends State<InicioPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) =>
        widget.builder(context, Curves.easeInOut.transform(_c.value)),
  );
}

/// Card de vidro padrão da tela.
class InicioGlass extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color? glow;
  final VoidCallback? onTap;
  const InicioGlass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.radius = 22,
    this.glow,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Container(
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: .06),
            (glow ?? kAlnPrimary).withValues(alpha: .04),
          ],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: .1)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class InicioSecaoTitulo extends StatelessWidget {
  final String eyebrow;
  final String titulo;
  final Widget? trailing;
  const InicioSecaoTitulo({
    super.key,
    required this.eyebrow,
    required this.titulo,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow,
              style: alnText(10, color: kInicioLilas, spacing: 2),
            ),
            const SizedBox(height: 6),
            Text(titulo, style: alnText(19, weight: FontWeight.w800)),
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

class InicioChip extends StatelessWidget {
  final String texto;
  final Color cor;
  final IconData? icone;
  const InicioChip(this.texto, {super.key, this.cor = kInicioLilas, this.icone});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: cor.withValues(alpha: .3)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icone != null) ...[
          Icon(icone, size: 12, color: cor),
          const SizedBox(width: 5),
        ],
        Text(
          texto,
          style: alnText(10, weight: FontWeight.w700, color: cor, spacing: 1),
        ),
      ],
    ),
  );
}

/// Símbolo do Triforce (três triângulos).
class InicioTriforce extends StatelessWidget {
  final double size;
  final Color cor;
  const InicioTriforce({super.key, this.size = 48, this.cor = kAlnGold});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size * .87), painter: _TriforcePainter(cor));
}

class _TriforcePainter extends CustomPainter {
  final Color cor;
  _TriforcePainter(this.cor);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [cor, cor.withValues(alpha: .55)],
      ).createShader(Offset.zero & s);
    final glow = Paint()
      ..color = cor.withValues(alpha: .45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    final top = Path()
      ..moveTo(w / 2, 0)
      ..lineTo(w * .75, h / 2)
      ..lineTo(w * .25, h / 2)
      ..close();
    final left = Path()
      ..moveTo(w * .25, h / 2)
      ..lineTo(w / 2, h)
      ..lineTo(0, h)
      ..close();
    final right = Path()
      ..moveTo(w * .75, h / 2)
      ..lineTo(w, h)
      ..lineTo(w / 2, h)
      ..close();
    for (final p in [top, left, right]) {
      canvas.drawPath(p, glow);
      canvas.drawPath(p, fill);
    }
  }

  @override
  bool shouldRepaint(_TriforcePainter old) => old.cor != cor;
}
