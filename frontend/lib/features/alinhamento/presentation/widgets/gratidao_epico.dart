import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/gratidao.dart';
import '../alinhamento_theme.dart';

// Peças do "Céu da Gratidão" 🌌: cada gratidão é uma estrela.

const kCorGratidao = Color(0xFFF472B6);
const _kOuro = Color(0xFFFBBF24);
const _kNoite = Color(0xFF0B0A1A);
const _dois = math.pi * 2;

Color corStatusGratidao(String s) {
  if (s.contains('🔥')) return const Color(0xFFFB923C);
  if (s.contains('🟢')) return const Color(0xFF34D399);
  if (s.contains('🟡')) return const Color(0xFFFBBF24);
  if (s.contains('🔴')) return const Color(0xFFF87171);
  return kAlnTextSec;
}

double _brilho(String s) {
  if (s.contains('🔥')) return 1;
  if (s.contains('🟢')) return 0.8;
  if (s.contains('🟡')) return 0.5;
  if (s.contains('🔴')) return 0.28;
  return 0.65;
}

bool _apagando(Gratidao g) => g.stats.status.contains('🟡') || g.stats.status.contains('🔴');

String _num(double? v) =>
    v == null ? '—' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1).replaceAll('.', ','));

/// Uma foto diferente a cada dia (null se o álbum está vazio).
String? fotoDoDia(List<String> urls) {
  if (urls.isEmpty) return null;
  final h = DateTime.now();
  return urls[DateTime.utc(h.year, h.month, h.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay % urls.length];
}

/// Foto do dia em círculo; sem foto (ou se falhar), mostra [reserva].
Widget _miniatura(Gratidao g, double lado, Widget reserva) {
  final url = fotoDoDia([for (final f in g.fotos) f.url]);
  if (url == null) return reserva;
  return ClipOval(
    child: Image.network(
      url,
      width: lado,
      height: lado,
      fit: BoxFit.cover,
      cacheWidth: 200,
      errorBuilder: (_, _, _) => Center(child: reserva),
    ),
  );
}

DateTime _soDia(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _mais(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Dias seguidos agradecendo: a atual (vale até ontem) e a maior de todas.
({int atual, int maior}) sequenciaGratidao(Set<DateTime> dias) {
  final set = {for (final d in dias) _soDia(d)};
  var maior = 0;
  for (final d in set) {
    if (set.contains(_mais(d, -1))) continue; // não é o começo de uma sequência
    var n = 1;
    while (set.contains(_mais(d, n))) {
      n++;
    }
    maior = math.max(maior, n);
  }
  var cursor = _soDia(DateTime.now());
  if (!set.contains(cursor)) cursor = _mais(cursor, -1);
  var atual = 0;
  while (set.contains(cursor)) {
    atual++;
    cursor = _mais(cursor, -1);
  }
  return (atual: atual, maior: maior);
}

// ───────────────────────── O Céu ─────────────────────────

class _Estrela {
  final Gratidao g;
  final Offset centro;
  final double raio;
  final bool acesa;
  const _Estrela(this.g, this.centro, this.raio, this.acesa);
}

/// Espiral de ângulo áureo, ordenada por id: cada estrela mantém seu lugar no céu.
List<_Estrela> _posicionar(List<Gratidao> itens, Set<String> hoje, Size area) {
  final lista = [...itens]..sort((a, b) => a.id.compareTo(b.id));
  final n = lista.length;
  if (n == 0) return const [];
  final escala = n <= 10 ? 1.0 : math.sqrt(10 / n).clamp(0.55, 1.0);
  final centro = area.center(Offset.zero);
  final rx = math.max(0.0, area.width / 2 - 40);
  final ry = math.max(0.0, area.height / 2 - 40);
  return [
    for (var i = 0; i < n; i++)
      _Estrela(
        lista[i],
        n == 1
            ? centro
            : centro +
                  Offset(
                    math.cos(i * 2.399963 - math.pi / 2) * math.sqrt((i + 0.5) / n) * rx,
                    math.sin(i * 2.399963 - math.pi / 2) * math.sqrt((i + 0.5) / n) * ry,
                  ),
        (18 + math.min(lista[i].stats.total, 30) / 30 * 12) * escala,
        hoje.contains(lista[i].id),
      ),
  ];
}

class CeuGratidao extends StatefulWidget {
  final List<Gratidao> itens;
  final Set<String> hoje;
  final int sequencia;
  final void Function(Gratidao g, bool marcar) onMarcar;
  final void Function(Gratidao g) onAbrir;
  final VoidCallback onTri;
  const CeuGratidao({
    super.key,
    required this.itens,
    required this.hoje,
    required this.sequencia,
    required this.onMarcar,
    required this.onAbrir,
    required this.onTri,
  });

  @override
  State<CeuGratidao> createState() => _CeuGratidaoState();
}

class _CeuGratidaoState extends State<CeuGratidao> with TickerProviderStateMixin {
  late final AnimationController _ceu = AnimationController(vsync: this, duration: const Duration(seconds: 12));
  late final AnimationController _explosao = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  Set<String> _explodindo = const {};
  bool _parado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _parado = MediaQuery.disableAnimationsOf(context);
    if (_parado) {
      _ceu.stop();
    } else if (!_ceu.isAnimating) {
      _ceu.repeat();
    }
  }

  @override
  void didUpdateWidget(CeuGratidao old) {
    super.didUpdateWidget(old);
    // Qualquer estrela recém-acesa (céu, faixa ou cartão) explode em luz.
    final novas = widget.hoje.difference(old.hoje);
    if (novas.isNotEmpty && !_parado) {
      _explodindo = novas;
      _explosao.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ceu.dispose();
    _explosao.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.itens.length;
    final acesas = widget.itens.where((g) => widget.hoje.contains(g.id)).length;
    final completo = total > 0 && acesas >= total;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _kNoite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: (completo ? _kOuro : kCorGratidao).withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(color: (completo ? _kOuro : kAlnPrimary).withValues(alpha: 0.22), blurRadius: 36, spreadRadius: 1),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(painter: _FundoPainter(_ceu))),
          ),
          LayoutBuilder(
            builder: (context, c) {
              final largo = c.maxWidth >= 720;
              final texto = _texto(total, acesas, completo);
              if (largo) {
                return SizedBox(
                  height: 370,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 290,
                        child: Padding(padding: const EdgeInsets.fromLTRB(26, 24, 10, 24), child: Center(child: texto)),
                      ),
                      Expanded(child: _estrelas()),
                    ],
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 0), child: texto),
                  SizedBox(height: total > 12 ? 360 : 300, child: _estrelas()),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _texto(int total, int acesas, bool completo) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        completo ? 'CÉU COMPLETO ✨' : 'O CÉU DA GRATIDÃO',
        style: alnText(11.5, weight: FontWeight.w800, color: completo ? _kOuro : kCorGratidao, spacing: 2),
      ),
      const SizedBox(height: 8),
      ShaderMask(
        shaderCallback: (r) =>
            const LinearGradient(colors: [Colors.white, Color(0xFFFBCFE8), Color(0xFFC4B5FD)]).createShader(r),
        child: Text('Hoje sou grato por', style: alnText(30, weight: FontWeight.w900)),
      ),
      const SizedBox(height: 6),
      Text(
        total == 0
            ? 'Seu céu ainda está escuro. Conte ao Tri pelo que você é grato.'
            : completo
            ? 'Todas as estrelas acesas. Que dia bonito!'
            : 'Toque numa estrela para acendê-la. Segure para abrir.',
        style: alnText(12.5, color: const Color(0xFFCBD5E1)),
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (total > 0) _selo('✨ $acesas de $total acesas', _kOuro),
          if (widget.sequencia > 0)
            _selo('🔥 ${widget.sequencia} ${widget.sequencia == 1 ? 'dia' : 'dias'} seguidos', const Color(0xFFFB923C)),
        ],
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: kCorGratidao, foregroundColor: Colors.black),
        onPressed: widget.onTri,
        icon: const Icon(Icons.auto_awesome_rounded, size: 16),
        label: const Text('Contar ao Tri'),
      ),
    ],
  );

  Widget _selo(String texto, Color cor) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: cor.withValues(alpha: 0.45)),
    ),
    child: Text(texto, style: alnText(12, weight: FontWeight.w800)),
  );

  Widget _estrelas() => LayoutBuilder(
    builder: (context, c) {
      final area = c.biggest;
      if (widget.itens.isEmpty) return _primeiraEstrela();
      final estrelas = _posicionar(widget.itens, widget.hoje, area);
      return Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _EstrelasPainter(estrelas, _ceu, _explosao, _explodindo)),
            ),
          ),
          for (final e in estrelas) _alvo(e),
        ],
      );
    },
  );

  Widget _alvo(_Estrela e) {
    final lado = math.max(44.0, e.raio * 2);
    return Positioned(
      key: ValueKey(e.g.id),
      left: e.centro.dx - lado / 2,
      top: e.centro.dy - lado / 2,
      width: lado,
      height: lado,
      child: Tooltip(
        message: '${e.g.titulo}\n${e.g.stats.status} · ${e.g.stats.total}×',
        triggerMode: TooltipTriggerMode.manual,
        child: Semantics(
          button: true,
          selected: e.acesa,
          label: e.g.titulo,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onMarcar(e.g, !e.acesa),
              onLongPress: () => widget.onAbrir(e.g),
              onSecondaryTap: () => widget.onAbrir(e.g),
              child: Center(
                child: Opacity(
                  opacity: e.acesa ? 1 : 0.45 + _brilho(e.g.stats.status) * 0.55,
                  child: _miniatura(e.g, e.raio * 1.5, Text(e.g.icone ?? '🙏', style: TextStyle(fontSize: e.raio * 0.85))),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _primeiraEstrela() => Center(
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: widget.onTri,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(
              scale: _ceu.drive(_Pulso()),
              child: const Icon(Icons.star_rounded, size: 72, color: _kOuro),
            ),
            const SizedBox(height: 8),
            Text('Acenda sua primeira estrela', style: alnText(14, weight: FontWeight.w800)),
          ],
        ),
      ),
    ),
  );
}

class _Pulso extends Animatable<double> {
  @override
  double transform(double t) => 1 + 0.12 * math.sin(t * _dois * 6);
}

/// Aurora e poeira de estrelas. Todo movimento fecha o ciclo em múltiplos de 2π.
class _FundoPainter extends CustomPainter {
  final Animation<double> anim;
  _FundoPainter(this.anim) : super(repaint: anim);

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value * _dois;

    void aurora(double x, double y, double r, Color cor) {
      final c = Offset(size.width * x, size.height * y);
      final raio = size.longestSide * r;
      canvas.drawCircle(
        c,
        raio,
        Paint()..shader = RadialGradient(colors: [cor, cor.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: raio)),
      );
    }

    aurora(0.18 + 0.08 * math.sin(t), 0.05, 0.45, kCorGratidao.withValues(alpha: 0.26));
    aurora(0.85 + 0.07 * math.cos(t), 0.25 + 0.1 * math.sin(t), 0.5, kAlnPrimary.withValues(alpha: 0.28));
    aurora(0.55, 1.05 + 0.05 * math.sin(t * 2), 0.38, const Color(0xFF22D3EE).withValues(alpha: 0.14));

    final rnd = math.Random(7);
    final p = Paint();
    for (var i = 0; i < 110; i++) {
      final pos = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      final fase = rnd.nextDouble() * _dois;
      final vel = 2 + rnd.nextInt(5);
      final r = 0.4 + rnd.nextDouble() * 1.2;
      p.color = Colors.white.withValues(alpha: 0.15 + 0.55 * (0.5 + 0.5 * math.sin(t * vel + fase)));
      canvas.drawCircle(pos, r, p);
    }
  }

  @override
  bool shouldRepaint(_FundoPainter old) => false;
}

/// Halos, raios, a constelação de hoje e as explosões.
class _EstrelasPainter extends CustomPainter {
  final List<_Estrela> estrelas;
  final Animation<double> anim;
  final Animation<double> explosao;
  final Set<String> explodindo;
  _EstrelasPainter(this.estrelas, this.anim, this.explosao, this.explodindo)
    : super(repaint: Listenable.merge([anim, explosao]));

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value * _dois;
    final centro = size.center(Offset.zero);

    // Constelação de hoje: liga as acesas dando a volta no céu.
    final acesas = estrelas.where((e) => e.acesa).toList()
      ..sort((a, b) => (a.centro - centro).direction.compareTo((b.centro - centro).direction));
    if (acesas.length > 1) {
      final path = Path()..moveTo(acesas.first.centro.dx, acesas.first.centro.dy);
      for (final e in acesas.skip(1)) {
        path.lineTo(e.centro.dx, e.centro.dy);
      }
      if (acesas.length > 2) path.close();
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = _kOuro.withValues(alpha: 0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = _kOuro.withValues(alpha: 0.55 + 0.2 * math.sin(t * 3)),
      );
    }

    for (final (i, e) in estrelas.indexed) {
      final cor = e.acesa ? _kOuro : corStatusGratidao(e.g.stats.status);
      final brilho = e.acesa ? 1.0 : _brilho(e.g.stats.status);
      final pulso = 0.5 + 0.5 * math.sin(t * 4 + i * 1.7);
      final halo = e.raio * (1.6 + 0.35 * pulso * brilho);

      canvas.drawCircle(
        e.centro,
        halo,
        Paint()
          ..shader = RadialGradient(
            colors: [cor.withValues(alpha: 0.55 * brilho), cor.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: e.centro, radius: halo)),
      );
      canvas.drawCircle(e.centro, e.raio * 0.82, Paint()..color = _kNoite.withValues(alpha: 0.75));
      canvas.drawCircle(
        e.centro,
        e.raio * 0.82,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = e.acesa ? 2 : 1.2
          ..color = cor.withValues(alpha: 0.35 + 0.65 * brilho),
      );

      if (e.acesa) {
        final raios = Paint()
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round
          ..color = _kOuro.withValues(alpha: 0.8);
        for (var k = 0; k < 4; k++) {
          final dir = Offset.fromDirection(k * math.pi / 2);
          canvas.drawLine(e.centro + dir * e.raio, e.centro + dir * (e.raio * 1.35 + 6 * pulso), raios);
        }
      }

      if (explosao.isAnimating && explodindo.contains(e.g.id)) {
        final v = Curves.easeOutCubic.transform(explosao.value);
        final some = 1 - explosao.value;
        canvas.drawCircle(
          e.centro,
          e.raio + v * 46,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 * some
            ..color = _kOuro.withValues(alpha: some),
        );
        final faisca = Paint();
        for (var k = 0; k < 14; k++) {
          faisca.color = (k.isEven ? _kOuro : kCorGratidao).withValues(alpha: some);
          final d = e.raio + v * (40 + (k % 3) * 18);
          canvas.drawCircle(e.centro + Offset.fromDirection(k * _dois / 14, d), 2.8 * some + 0.6, faisca);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_EstrelasPainter old) => true;
}

// ───────────────────────── Reacender ─────────────────────────

/// Gratidões que estão se apagando (🟡/🔴) e ainda não foram acesas hoje.
class FaixaReacender extends StatelessWidget {
  final List<Gratidao> itens;
  final Set<String> hoje;
  final void Function(Gratidao g) onAcender;
  final void Function(Gratidao g) onAbrir;
  const FaixaReacender({super.key, required this.itens, required this.hoje, required this.onAcender, required this.onAbrir});

  @override
  Widget build(BuildContext context) {
    final fracas = itens.where((g) => _apagando(g) && !hoje.contains(g.id)).toList()
      ..sort((a, b) => (b.stats.diasDesde ?? 0).compareTo(a.stats.diasDesde ?? 0));
    if (fracas.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🕯 Reacender', style: alnText(15, weight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text('Estrelas que estão perdendo o brilho.', style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 10),
          ScrollConfiguration(
            // No desktop/web, permite arrastar a faixa com o mouse.
            behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final g in fracas)
                    Padding(padding: const EdgeInsets.only(right: 10), child: _vela(g)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _vela(Gratidao g) {
    final cor = corStatusGratidao(g.stats.status);
    return Material(
      color: cor.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cor.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onAbrir(g),
        child: SizedBox(
          width: 172,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(g.icone ?? '🙏', style: const TextStyle(fontSize: 24)),
                const SizedBox(height: 6),
                Text(g.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(13.5, weight: FontWeight.w800)),
                Text('há ${g.stats.diasDesde ?? 0} dias sem lembrar', style: alnText(11, color: cor)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: cor),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => onAcender(g),
                  icon: Icon(Icons.local_fire_department_rounded, size: 15, color: cor),
                  label: const Text('Acender'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Cartões ─────────────────────────

class EstrelaCard extends StatelessWidget {
  final Gratidao g;
  final bool marcada;
  final ValueChanged<bool> onMarcar;
  final VoidCallback onAbrir;
  const EstrelaCard({super.key, required this.g, required this.marcada, required this.onMarcar, required this.onAbrir});

  @override
  Widget build(BuildContext context) {
    final corStatus = corStatusGratidao(g.stats.status);
    final cor = marcada ? _kOuro : corStatus;
    final brilho = marcada ? 1.0 : _brilho(g.stats.status);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [cor.withValues(alpha: marcada ? 0.18 : 0.07), kAlnSurface],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: marcada ? _kOuro.withValues(alpha: 0.8) : kAlnBorder),
        boxShadow: marcada ? [BoxShadow(color: _kOuro.withValues(alpha: 0.18), blurRadius: 18)] : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onAbrir,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 8, 12),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [cor.withValues(alpha: 0.55 * brilho), cor.withValues(alpha: 0.04)]),
                    border: Border.all(color: cor.withValues(alpha: 0.3 + 0.6 * brilho)),
                  ),
                  child: _miniatura(g, 48, Text(g.icone ?? '🙏', style: const TextStyle(fontSize: 24))),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(g.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(14.5, weight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        children: [
                          Text(g.stats.status, style: alnText(11.5, color: corStatus, weight: FontWeight.w800)),
                          Text(
                            '${g.stats.total}× · ${_num(g.stats.frequenciaSemanal)}×/sem',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                          if (g.categoria != null && g.categoria!.isNotEmpty)
                            Text('#${g.categoria}', style: alnText(11.5, color: kAlnPrimary)),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: marcada ? 'Apagar de hoje' : 'Acender hoje',
                  onPressed: () => onMarcar(!marcada),
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (filho, a) => ScaleTransition(scale: a, child: filho),
                    child: Icon(
                      marcada ? Icons.star_rounded : Icons.star_outline_rounded,
                      key: ValueKey(marcada),
                      size: 30,
                      color: marcada ? _kOuro : kAlnTextSec,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Rastro de luz ─────────────────────────

/// As últimas 16 semanas: cada dia agradecido é um ponto aceso.
class RastroDeLuz extends StatelessWidget {
  final Set<DateTime> dias;
  const RastroDeLuz({super.key, required this.dias});

  static const _semanas = 16;

  @override
  Widget build(BuildContext context) {
    final set = {for (final d in dias) _soDia(d)};
    final s = sequenciaGratidao(set);
    final hoje = _soDia(DateTime.now());
    final inicio = _mais(hoje, -(hoje.weekday - 1) - 7 * (_semanas - 1)); // segunda-feira

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🌠 Rastro de luz', style: alnText(15, weight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(
            'Sequência atual: ${s.atual} · maior: ${s.maior} · últimas $_semanas semanas',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, c) {
              final celula = math.min(c.maxWidth / _semanas, 24.0);
              return Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var w = 0; w < _semanas; w++)
                      Column(
                        children: [
                          for (var d = 0; d < 7; d++) _ponto(_mais(inicio, w * 7 + d), hoje, set, celula),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _ponto(DateTime dia, DateTime hoje, Set<DateTime> set, double celula) {
    if (dia.isAfter(hoje)) return SizedBox.square(dimension: celula);
    final aceso = set.contains(dia);
    return SizedBox.square(
      dimension: celula,
      child: Tooltip(
        message: '${dataLonga(dia)}${aceso ? ' · 🙏' : ''}',
        child: Padding(
          padding: EdgeInsets.all(celula * 0.14),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: aceso ? kCorGratidao : Colors.white.withValues(alpha: 0.06),
              border: dia == hoje ? Border.all(color: Colors.white, width: 1.5) : null,
              boxShadow: aceso ? [BoxShadow(color: kCorGratidao.withValues(alpha: 0.6), blurRadius: 7)] : null,
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Fotos ─────────────────────────

/// Escolhe várias fotos, envia uma a uma e liga à gratidão.
Future<void> adicionarFotosGratidao(BuildContext context, WidgetRef ref, String gratidaoId) async {
  final repo = ref.read(alinhamentoRepositoryProvider);
  final aviso = ScaffoldMessenger.of(context);
  void avisar(String t) => aviso.showSnackBar(SnackBar(content: Text(t)));
  try {
    final fotos = await ImagePicker().pickMultiImage(maxWidth: 1600, imageQuality: 85);
    if (fotos.isEmpty) return;
    avisar(fotos.length == 1 ? 'Enviando a foto…' : 'Enviando ${fotos.length} fotos…');
    var falhas = 0;
    Object? erro;
    for (final f in fotos) {
      try {
        final storageId = await repo.uploadImagem(await f.readAsBytes(), f.name);
        await repo.adicionarFotoGratidao(gratidaoId, storageId);
      } catch (e) {
        falhas++;
        erro = e;
      }
    }
    aviso.hideCurrentSnackBar();
    if (falhas > 0) avisar('Falha em $falhas de ${fotos.length}: $erro');
  } catch (e) {
    avisar('Não foi possível adicionar as fotos: $e');
  }
}

/// Check-in Matinal: cada gratidão é um cartão com a foto do dia; tocar marca.
class GratidaoDiaCartoes extends ConsumerStatefulWidget {
  final String dia;
  final List<({String id, String titulo, String? icone, bool marcado, List<String> fotos})> gratidoes;
  final VoidCallback onMudou;
  final VoidCallback onNova;
  const GratidaoDiaCartoes({
    super.key,
    required this.dia,
    required this.gratidoes,
    required this.onMudou,
    required this.onNova,
  });

  @override
  ConsumerState<GratidaoDiaCartoes> createState() => _GratidaoDiaCartoesState();
}

class _GratidaoDiaCartoesState extends ConsumerState<GratidaoDiaCartoes> {
  String? _enviando;

  Future<void> _marcar(String id, bool marcado) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).marcarGratidaoDia(id, dia: widget.dia, marcado: marcado);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    if (mounted) widget.onMudou();
  }

  Future<void> _fotos(String id) async {
    setState(() => _enviando = id);
    await adicionarFotosGratidao(context, ref, id);
    if (!mounted) return;
    setState(() => _enviando = null);
    widget.onMudou();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LayoutBuilder(
        builder: (context, c) {
          final colunas = c.maxWidth >= 520 ? 3 : 2;
          final largura = (c.maxWidth - 10 * (colunas - 1)) / colunas;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final g in widget.gratidoes)
                SizedBox(key: ValueKey(g.id), width: largura, height: largura * 1.1, child: _cartao(g)),
            ],
          );
        },
      ),
      const SizedBox(height: 10),
      ActionChip(
        avatar: const Icon(Icons.auto_awesome_rounded, size: 14),
        label: const Text('Nova gratidão (Tri)'),
        onPressed: widget.onNova,
      ),
    ],
  );

  Widget _cartao(({String id, String titulo, String? icone, bool marcado, List<String> fotos}) g) {
    final foto = fotoDoDia(g.fotos);
    final emoji = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kCorGratidao.withValues(alpha: 0.35), kAlnPrimary.withValues(alpha: 0.30), _kNoite],
        ),
      ),
      child: Center(child: Text(g.icone ?? '🙏', style: const TextStyle(fontSize: 44))),
    );
    return Semantics(
      button: true,
      selected: g.marcado,
      label: g.titulo,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: _kNoite,
          borderRadius: BorderRadius.circular(18),
          boxShadow: g.marcado ? [BoxShadow(color: _kOuro.withValues(alpha: 0.45), blurRadius: 18)] : null,
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: g.marcado ? _kOuro : kAlnBorder, width: g.marcado ? 2.5 : 1),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            foto == null
                ? emoji
                : Image.network(foto, fit: BoxFit.cover, cacheWidth: 600, errorBuilder: (_, _, _) => emoji),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xE6000000)],
                ),
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 9,
              child: Text(g.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(13.5, weight: FontWeight.w800)),
            ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: () => _marcar(g.id, !g.marcado)),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IgnorePointer(
                child: CircleAvatar(
                  radius: 13,
                  backgroundColor: g.marcado ? _kOuro : Colors.black45,
                  child: Icon(
                    g.marcado ? Icons.check_rounded : Icons.circle_outlined,
                    size: 17,
                    color: g.marcado ? Colors.black : Colors.white,
                  ),
                ),
              ),
            ),
            if (g.fotos.isEmpty)
              Positioned(
                top: 2,
                left: 2,
                child: _enviando == g.id
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : IconButton(
                        tooltip: 'Adicionar fotos',
                        onPressed: _enviando == null ? () => _fotos(g.id) : null,
                        icon: const Icon(Icons.add_a_photo_rounded, size: 20, color: Colors.white),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Álbum de uma gratidão: adicionar, ver em tela cheia e excluir.
class AlbumGratidao extends ConsumerStatefulWidget {
  final Gratidao g;
  final VoidCallback onMudou;
  const AlbumGratidao({super.key, required this.g, required this.onMudou});

  @override
  ConsumerState<AlbumGratidao> createState() => _AlbumGratidaoState();
}

class _AlbumGratidaoState extends ConsumerState<AlbumGratidao> {
  bool _enviando = false;

  Future<void> _adicionar() async {
    setState(() => _enviando = true);
    await adicionarFotosGratidao(context, ref, widget.g.id);
    if (!mounted) return;
    setState(() => _enviando = false);
    widget.onMudou();
  }

  Future<void> _abrir(({String id, String url}) foto) async {
    final excluir = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  maxScale: 5,
                  child: Image.network(
                    foto.url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(Icons.broken_image_rounded, color: kAlnTextSec, size: 48),
                  ),
                ),
              ),
              Positioned(top: 8, left: 8, child: IconButton.filledTonal(
                tooltip: 'Fechar',
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded),
              )),
              Positioned(top: 8, right: 8, child: IconButton.filledTonal(
                tooltip: 'Excluir foto',
                onPressed: () async {
                  final sim = await showDialog<bool>(
                    context: ctx,
                    builder: (c) => AlertDialog(
                      title: const Text('Excluir esta foto?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
                        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Excluir')),
                      ],
                    ),
                  );
                  if (sim == true && ctx.mounted) Navigator.pop(ctx, true);
                },
                icon: const Icon(Icons.delete_outline_rounded),
              )),
            ],
          ),
        ),
      ),
    );
    if (excluir != true || !mounted) return;
    try {
      await ref.read(alinhamentoRepositoryProvider).excluirFotoGratidao(foto.id);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    if (mounted) widget.onMudou();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('📸 Álbum', style: alnText(15, weight: FontWeight.w800)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final f in widget.g.fotos)
            ClipRRect(
              key: ValueKey(f.id),
              borderRadius: BorderRadius.circular(14),
              child: GestureDetector(
                onTap: () => _abrir(f),
                child: Image.network(
                  f.url,
                  width: 112,
                  height: 112,
                  fit: BoxFit.cover,
                  cacheWidth: 300,
                  errorBuilder: (_, _, _) => const SizedBox.square(
                    dimension: 112,
                    child: Icon(Icons.broken_image_rounded, color: kAlnTextSec),
                  ),
                ),
              ),
            ),
          Material(
            color: kCorGratidao.withValues(alpha: 0.08),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: kCorGratidao.withValues(alpha: 0.45)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _enviando ? null : _adicionar,
              child: SizedBox.square(
                dimension: 112,
                child: _enviando
                    ? const Center(child: CircularProgressIndicator(color: kCorGratidao))
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.add_a_photo_rounded, color: kCorGratidao),
                          const SizedBox(height: 6),
                          Text('Adicionar', style: alnText(12, weight: FontWeight.w700)),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
