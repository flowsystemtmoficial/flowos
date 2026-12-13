import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/caderno.dart';
import '../data/cerebro_repository.dart';
import 'cerebro_theme.dart';

/// Proporção A4 (altura / largura).
const _kProporcao = 1.4142;

/// Raio máximo (px lógicos) de um toque aceito no modo "ponta fina". Palma da mão passa disso.
/// Ajustável após teste real com a caneta universal no tablet.
const _kRaioMaxPonta = 28.0;

const _kPapel = Color(0xFFFBFAF6);
const _kCoresTinta = [
  Color(0xFF111827),
  Color(0xFF1D4ED8),
  Color(0xFFDC2626),
  Color(0xFF15803D),
  Color(0xFF7C3AED),
  Color(0xFFEA580C),
];
const _kCoresMarca = [Color(0xFFFACC15), Color(0xFF4ADE80), Color(0xFFF472B6), Color(0xFF38BDF8)];

class _Pag {
  final String id;
  FundoPagina fundo;
  List<Traco> tracos;
  final List<List<Traco>> desfazer = [];
  final List<List<Traco>> refazer = [];
  bool sujo = false;
  _Pag(PaginaCaderno p) : id = p.id, fundo = p.fundo, tracos = [...p.tracos];
}

/// Editor do caderno: escrita à mão com caneta/stylus, marca-texto e borracha.
class CadernoEditorScreen extends ConsumerStatefulWidget {
  final String id;
  const CadernoEditorScreen({super.key, required this.id});

  @override
  ConsumerState<CadernoEditorScreen> createState() => _CadernoEditorScreenState();
}

class _CadernoEditorScreenState extends ConsumerState<CadernoEditorScreen> {
  late final CerebroRepository _repo = ref.read(cerebroRepositoryProvider);
  final _scroll = ScrollController();
  final _versao = ValueNotifier<int>(0); // repinta traços salvos
  final _vivo = ValueNotifier<int>(0); // repinta traço em andamento

  String _titulo = 'Caderno';
  final List<_Pag> _pags = [];
  int _atual = 0;
  Object? _erro;
  bool _carregando = true;

  // Ferramentas
  TipoTraco _ferramenta = TipoTraco.caneta;
  Color _cor = _kCoresTinta.first;
  double _espessura = 3; // em unidades de página (1000 = largura)
  bool _desenhar = true; // false = mover/rolar a página
  bool _antiPalma = true;

  // Traço em andamento
  int? _ponteiro;
  List<Offset> _pontosVivos = [];
  List<Traco>? _antesBorracha;
  double _largPag = 1;

  // Salvamento
  Timer? _debounce;
  String _status = '';
  bool _salvando = false;

  _Pag? get _pag => _pags.isEmpty ? null : _pags[_atual];

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _salvarPendentes(); // melhor esforço; não usa setState
    _scroll.dispose();
    _versao.dispose();
    _vivo.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final c = await _repo.getCaderno(widget.id);
      if (!mounted) return;
      setState(() {
        _titulo = c.titulo;
        _pags
          ..clear()
          ..addAll(c.paginas.map(_Pag.new));
        _carregando = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e;
          _carregando = false;
        });
      }
    }
  }

  // ── Salvamento ──

  void _agendarSalvar() {
    _pag?.sujo = true;
    _debounce?.cancel();
    if (mounted) setState(() => _status = 'Alterações pendentes…');
    _debounce = Timer(const Duration(milliseconds: 1500), _salvarPendentes);
  }

  Future<void> _salvarPendentes() async {
    final sujas = _pags.where((p) => p.sujo).toList();
    if (sujas.isEmpty) return;
    if (mounted) setState(() => _salvando = true);
    try {
      for (final p in sujas) {
        p.sujo = false;
        await _repo.salvarPagina(cadernoId: widget.id, id: p.id, fundo: p.fundo, tracos: List.of(p.tracos));
      }
      if (mounted) {
        setState(() {
          _status = 'Salvo';
          _salvando = false;
        });
      }
    } catch (e) {
      for (final p in sujas) {
        p.sujo = true;
      }
      if (mounted) {
        setState(() {
          _status = 'Erro ao salvar';
          _salvando = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  // ── Entrada (ponteiros) ──

  bool _aceita(PointerDownEvent e) {
    if (!_desenhar || _ponteiro != null || _pag == null) return false;
    switch (e.kind) {
      case PointerDeviceKind.stylus:
      case PointerDeviceKind.invertedStylus:
      case PointerDeviceKind.mouse:
        return true;
      default:
        // A caneta universal é capacitiva e chega como toque: só rejeita contatos grandes (palma).
        return !_antiPalma || e.radiusMajor <= 0 || e.radiusMajor <= _kRaioMaxPonta;
    }
  }

  Offset _norm(Offset local) => Offset(local.dx / _largPag, local.dy / _largPag);

  void _down(PointerDownEvent e) {
    if (!_aceita(e)) return;
    _ponteiro = e.pointer;
    final p = _norm(e.localPosition);
    if (_efetiva(e.kind) == TipoTraco.borracha) {
      _antesBorracha = List.of(_pag!.tracos);
      _apagarEm(p);
    } else {
      _pontosVivos = [p];
      _vivo.value++;
    }
  }

  /// A ponta invertida da caneta (se existir) apaga.
  TipoTraco _efetiva(PointerDeviceKind k) => k == PointerDeviceKind.invertedStylus ? TipoTraco.borracha : _ferramenta;

  void _move(PointerMoveEvent e) {
    if (e.pointer != _ponteiro) return;
    final p = _norm(e.localPosition);
    if (_antesBorracha != null) {
      _apagarEm(p);
      return;
    }
    if (_pontosVivos.isNotEmpty && (p - _pontosVivos.last).distance * _largPag < 1.2) return;
    _pontosVivos.add(p);
    _vivo.value++;
  }

  void _up(PointerEvent e) {
    if (e.pointer != _ponteiro) return;
    _ponteiro = null;
    final pag = _pag;
    if (pag == null) return;
    if (_antesBorracha != null) {
      final antes = _antesBorracha!;
      _antesBorracha = null;
      if (antes.length != pag.tracos.length) {
        _empilhar(pag, antes);
        _agendarSalvar();
      }
      return;
    }
    if (_pontosVivos.isNotEmpty) {
      var pts = _pontosVivos;
      if (pts.length == 1) pts = [pts.first, pts.first + const Offset(0.0004, 0)]; // toque = ponto
      _empilhar(pag, List.of(pag.tracos));
      pag.tracos = [
        ...pag.tracos,
        Traco(cor: _cor, largura: _larguraEfetiva, tipo: _ferramenta, pontos: pts),
      ];
      _pontosVivos = [];
      _versao.value++;
      _vivo.value++;
      _agendarSalvar();
      setState(() {}); // atualiza estado dos botões desfazer/refazer
    }
  }

  double get _larguraEfetiva => _ferramenta == TipoTraco.marca ? _espessura * 4 : _espessura;

  void _empilhar(_Pag p, List<Traco> antes) {
    p.desfazer.add(antes);
    if (p.desfazer.length > 60) p.desfazer.removeAt(0);
    p.refazer.clear();
  }

  void _apagarEm(Offset p) {
    final pag = _pag!;
    final raio = 0.014 + _espessura * 0.0015; // em unidades de largura de página
    final antes = pag.tracos.length;
    pag.tracos = pag.tracos.where((t) => !_tocaTraco(t, p, raio + t.largura / 2000)).toList();
    if (pag.tracos.length != antes) {
      _versao.value++;
      setState(() {});
    }
  }

  bool _tocaTraco(Traco t, Offset p, double raio) {
    final pts = t.pontos;
    if (pts.length == 1) return (pts.first - p).distance <= raio;
    for (var i = 0; i < pts.length - 1; i++) {
      if (_distSegmento(p, pts[i], pts[i + 1]) <= raio) return true;
    }
    return false;
  }

  double _distSegmento(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (len2 == 0) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  void _desfazerAcao() {
    final p = _pag;
    if (p == null || p.desfazer.isEmpty) return;
    p.refazer.add(List.of(p.tracos));
    p.tracos = p.desfazer.removeLast();
    _versao.value++;
    _agendarSalvar();
    setState(() {});
  }

  void _refazerAcao() {
    final p = _pag;
    if (p == null || p.refazer.isEmpty) return;
    p.desfazer.add(List.of(p.tracos));
    p.tracos = p.refazer.removeLast();
    _versao.value++;
    _agendarSalvar();
    setState(() {});
  }

  // ── Páginas ──

  Future<void> _irPara(int i) async {
    if (i < 0 || i >= _pags.length || i == _atual) return;
    await _salvarPendentes();
    if (!mounted) return;
    setState(() => _atual = i);
    _versao.value++;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _novaPagina() async {
    await _salvarPendentes();
    try {
      final fundo = _pag?.fundo ?? FundoPagina.pautado;
      final id = await _repo.salvarPagina(cadernoId: widget.id, fundo: fundo);
      if (!mounted) return;
      setState(() {
        _pags.add(_Pag(PaginaCaderno(id: id, ordem: _pags.length, fundo: fundo, tracos: const [])));
        _atual = _pags.length - 1;
      });
      _versao.value++;
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _excluirPagina() async {
    if (_pags.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('O caderno precisa ter ao menos uma página.')));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir esta página?'),
        content: const Text('A escrita desta página será apagada. Não dá para desfazer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Excluir')),
        ],
      ),
    );
    if (ok != true) return;
    final p = _pag!;
    try {
      await _repo.excluirPagina(widget.id, p.id);
      if (!mounted) return;
      setState(() {
        _pags.removeAt(_atual);
        _atual = math.min(_atual, _pags.length - 1);
      });
      _versao.value++;
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _trocarFundo(FundoPagina f) {
    final p = _pag;
    if (p == null) return;
    p.fundo = f;
    _versao.value++;
    _agendarSalvar();
    setState(() {});
  }

  // ── UI ──

  @override
  Widget build(BuildContext context) {
    final pag = _pag;
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        title: Text(_titulo, style: const TextStyle(color: Colors.white), overflow: TextOverflow.ellipsis),
        actions: [
          if (_status.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Text(
                  _salvando ? 'Salvando…' : _status,
                  style: TextStyle(
                    fontSize: 12,
                    color: _status == 'Erro ao salvar' ? const Color(0xFFF87171) : kCerTextSec,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null || pag == null
          ? Center(child: Text('${_erro ?? 'Caderno sem páginas.'}', style: const TextStyle(color: kCerTextSec)))
          : Column(
              children: [
                _barraFerramentas(pag),
                Expanded(child: _areaPagina(pag)),
                _barraPaginas(),
              ],
            ),
    );
  }

  Widget _areaPagina(_Pag pag) {
    return LayoutBuilder(
      builder: (context, c) {
        final largura = math.min(c.maxWidth - 24, 900.0);
        _largPag = largura;
        final altura = largura * _kProporcao;
        return SingleChildScrollView(
          controller: _scroll,
          // Enquanto desenha, a página não rola; no modo "Mover" rola com o dedo/caneta.
          physics: _desenhar ? const NeverScrollableScrollPhysics() : const ClampingScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: SizedBox(
              width: largura,
              height: altura,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _down,
                onPointerMove: _move,
                onPointerUp: _up,
                onPointerCancel: _up,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _kPapel,
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 14)],
                  ),
                  child: ClipRect(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        RepaintBoundary(
                          child: CustomPaint(painter: _PainterSalvo(() => _pag, _versao, largura)),
                        ),
                        RepaintBoundary(
                          child: CustomPaint(
                            painter: _PainterVivo(
                              () => _pontosVivos,
                              () => Traco(cor: _cor, largura: _larguraEfetiva, tipo: _ferramenta, pontos: const []),
                              () => _ferramenta == TipoTraco.borracha,
                              _vivo,
                              largura,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _barraFerramentas(_Pag pag) {
    final cores = _ferramenta == TipoTraco.marca ? _kCoresMarca : _kCoresTinta;
    if (!cores.contains(_cor) && _ferramenta != TipoTraco.borracha) _cor = cores.first;
    Widget ferr(TipoTraco t, IconData icon, String tip) => IconButton(
      tooltip: tip,
      isSelected: _ferramenta == t && _desenhar,
      style: IconButton.styleFrom(
        backgroundColor: _ferramenta == t && _desenhar ? kCerPrimary.withValues(alpha: 0.25) : null,
      ),
      icon: Icon(icon, color: _ferramenta == t && _desenhar ? kCerPrimary : kCerTextSec),
      onPressed: () => setState(() {
        _ferramenta = t;
        _desenhar = true;
        if (t == TipoTraco.marca) _cor = _kCoresMarca.first;
        if (t == TipoTraco.caneta) _cor = _kCoresTinta.first;
      }),
    );
    return Container(
      color: kCerSurface,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ferr(TipoTraco.caneta, Icons.edit_rounded, 'Caneta'),
            ferr(TipoTraco.marca, Icons.border_color_rounded, 'Marca-texto'),
            ferr(TipoTraco.borracha, Icons.auto_fix_normal_rounded, 'Borracha (apaga o traço inteiro)'),
            IconButton(
              tooltip: _desenhar ? 'Mover a página (rolar)' : 'Voltar a desenhar',
              icon: Icon(_desenhar ? Icons.pan_tool_alt_outlined : Icons.draw_rounded, color: kCerTextSec),
              onPressed: () => setState(() => _desenhar = !_desenhar),
            ),
            const SizedBox(width: 6),
            if (_ferramenta != TipoTraco.borracha)
              for (final c in cores)
                GestureDetector(
                  onTap: () => setState(() => _cor = c),
                  child: Container(
                    width: 26,
                    height: 26,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(color: _cor == c ? Colors.white : kCerBorder, width: _cor == c ? 2.5 : 1),
                    ),
                  ),
                ),
            SizedBox(
              width: 150,
              child: Slider(
                min: 1,
                max: 14,
                value: _espessura,
                activeColor: kCerPrimary,
                onChanged: (v) => setState(() => _espessura = v),
              ),
            ),
            IconButton(
              tooltip: 'Desfazer',
              onPressed: pag.desfazer.isEmpty ? null : _desfazerAcao,
              icon: const Icon(Icons.undo_rounded),
              color: Colors.white,
            ),
            IconButton(
              tooltip: 'Refazer',
              onPressed: pag.refazer.isEmpty ? null : _refazerAcao,
              icon: const Icon(Icons.redo_rounded),
              color: Colors.white,
            ),
            PopupMenuButton<FundoPagina>(
              tooltip: 'Fundo da página',
              icon: const Icon(Icons.grid_on_rounded, color: kCerTextSec),
              onSelected: _trocarFundo,
              itemBuilder: (_) => [
                for (final f in FundoPagina.values)
                  CheckedPopupMenuItem(value: f, checked: pag.fundo == f, child: Text(f.label)),
              ],
            ),
            Tooltip(
              message: 'Ignorar contatos grandes (palma da mão) enquanto escreve',
              child: FilterChip(
                label: const Text('Anti-palma'),
                selected: _antiPalma,
                selectedColor: kCerPrimary.withValues(alpha: 0.3),
                onSelected: (v) => setState(() => _antiPalma = v),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _barraPaginas() {
    return Container(
      color: kCerSurface,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: 'Página anterior',
              onPressed: _atual > 0 ? () => _irPara(_atual - 1) : null,
              icon: const Icon(Icons.chevron_left_rounded),
              color: Colors.white,
            ),
            Text('Página ${_atual + 1} de ${_pags.length}', style: const TextStyle(color: Colors.white)),
            IconButton(
              tooltip: 'Próxima página',
              onPressed: _atual < _pags.length - 1 ? () => _irPara(_atual + 1) : null,
              icon: const Icon(Icons.chevron_right_rounded),
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            TextButton.icon(
              onPressed: _novaPagina,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nova página'),
            ),
            IconButton(
              tooltip: 'Excluir página',
              onPressed: _excluirPagina,
              icon: const Icon(Icons.delete_outline_rounded),
              color: kCerTextSec,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Pintura ──

Path _caminho(List<Offset> pts, double w) {
  final path = Path();
  if (pts.isEmpty) return path;
  final p0 = pts.first * w;
  path.moveTo(p0.dx, p0.dy);
  if (pts.length == 1) {
    path.lineTo(p0.dx + 0.01, p0.dy);
    return path;
  }
  // Curva quadrática pelos pontos médios: traço suave.
  for (var i = 1; i < pts.length - 1; i++) {
    final a = pts[i] * w;
    final b = pts[i + 1] * w;
    final m = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    path.quadraticBezierTo(a.dx, a.dy, m.dx, m.dy);
  }
  final last = pts.last * w;
  path.lineTo(last.dx, last.dy);
  return path;
}

Paint _pincel(Color cor, double larguraPag, double w, TipoTraco tipo) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = tipo == TipoTraco.marca ? StrokeCap.square : StrokeCap.round
  ..strokeWidth = math.max(0.8, larguraPag * w / 1000)
  ..color = tipo == TipoTraco.marca ? cor.withValues(alpha: 0.38) : cor
  ..isAntiAlias = true;

class _PainterSalvo extends CustomPainter {
  final _Pag? Function() pagina;
  final double largura;
  _PainterSalvo(this.pagina, Listenable repaint, this.largura) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final pag = pagina();
    if (pag == null) return;
    _fundo(canvas, size, pag.fundo, largura);
    // Marca-texto por baixo da tinta.
    for (final t in pag.tracos.where((t) => t.tipo == TipoTraco.marca)) {
      canvas.drawPath(_caminho(t.pontos, largura), _pincel(t.cor, t.largura, largura, t.tipo));
    }
    for (final t in pag.tracos.where((t) => t.tipo != TipoTraco.marca)) {
      canvas.drawPath(_caminho(t.pontos, largura), _pincel(t.cor, t.largura, largura, t.tipo));
    }
  }

  @override
  bool shouldRepaint(covariant _PainterSalvo old) => old.largura != largura;
}

class _PainterVivo extends CustomPainter {
  final List<Offset> Function() pontos;
  final Traco Function() molde;
  final bool Function() borracha;
  final double largura;
  _PainterVivo(this.pontos, this.molde, this.borracha, Listenable repaint, this.largura) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    if (borracha()) return;
    final pts = pontos();
    if (pts.isEmpty) return;
    final m = molde();
    canvas.drawPath(_caminho(pts, largura), _pincel(m.cor, m.largura, largura, m.tipo));
  }

  @override
  bool shouldRepaint(covariant _PainterVivo old) => old.largura != largura;
}

void _fundo(Canvas canvas, Size size, FundoPagina f, double w) {
  if (f == FundoPagina.liso) return;
  final linha = Paint()
    ..color = const Color(0xFF93C5FD).withValues(alpha: 0.55)
    ..strokeWidth = 0.8;
  final passo = w * 0.04;
  switch (f) {
    case FundoPagina.pautado:
      for (var y = passo * 2; y < size.height; y += passo) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), linha);
      }
      canvas.drawLine(
        Offset(w * 0.1, 0),
        Offset(w * 0.1, size.height),
        Paint()
          ..color = const Color(0xFFFCA5A5).withValues(alpha: 0.7)
          ..strokeWidth = 1,
      );
    case FundoPagina.quadriculado:
      for (var y = passo; y < size.height; y += passo) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), linha);
      }
      for (var x = passo; x < size.width; x += passo) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), linha);
      }
    case FundoPagina.pontilhado:
      final ponto = Paint()..color = const Color(0xFF94A3B8).withValues(alpha: 0.8);
      for (var y = passo; y < size.height; y += passo) {
        for (var x = passo; x < size.width; x += passo) {
          canvas.drawCircle(Offset(x, y), 1.1, ponto);
        }
      }
    case FundoPagina.liso:
      break;
  }
}
