import 'dart:ui' show Color, Offset;

/// Tipos de ferramenta de escrita.
enum TipoTraco {
  caneta('caneta'),
  marca('marca'),
  borracha('borracha');

  final String api;
  const TipoTraco(this.api);

  static TipoTraco fromApi(String? v) =>
      TipoTraco.values.firstWhere((e) => e.api == v, orElse: () => TipoTraco.caneta);
}

/// Fundo da página.
enum FundoPagina {
  liso('liso', 'Liso'),
  pautado('pautado', 'Pautado'),
  quadriculado('quadriculado', 'Quadriculado'),
  pontilhado('pontilhado', 'Pontilhado');

  final String api;
  final String label;
  const FundoPagina(this.api, this.label);

  static FundoPagina fromApi(String? v) =>
      FundoPagina.values.firstWhere((e) => e.api == v, orElse: () => FundoPagina.pautado);
}

/// Um traço vetorial. Pontos normalizados pela LARGURA da página (x e y em 0..1+).
class Traco {
  final Color cor;
  final double largura; // em unidades de página (px de uma página de 1000 de largura)
  final TipoTraco tipo;
  final List<Offset> pontos;

  const Traco({required this.cor, required this.largura, required this.tipo, required this.pontos});

  Traco comPontos(List<Offset> p) => Traco(cor: cor, largura: largura, tipo: tipo, pontos: p);

  factory Traco.fromJson(Map<String, dynamic> j) {
    final p = (j['p'] as List?) ?? const [];
    final pontos = <Offset>[
      for (var i = 0; i + 1 < p.length; i += 2) Offset((p[i] as num).toDouble(), (p[i + 1] as num).toDouble()),
    ];
    final hex = ((j['c'] as String?) ?? '#F5F5F5').replaceFirst('#', '');
    return Traco(
      cor: Color(int.tryParse('FF$hex', radix: 16) ?? 0xFFF5F5F5),
      largura: ((j['w'] as num?) ?? 2).toDouble(),
      tipo: TipoTraco.fromApi(j['k'] as String?),
      pontos: pontos,
    );
  }

  Map<String, dynamic> toJson() {
    final rgb = (cor.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    double r(double v) => (v * 10000).roundToDouble() / 10000;
    return {
      'c': '#$rgb',
      'w': largura,
      'k': tipo.api,
      'p': [
        for (final o in pontos) ...[r(o.dx), r(o.dy)],
      ],
    };
  }
}

class PaginaCaderno {
  final String id;
  final int ordem;
  final FundoPagina fundo;
  final List<Traco> tracos;

  const PaginaCaderno({required this.id, required this.ordem, required this.fundo, required this.tracos});

  factory PaginaCaderno.fromJson(Map<String, dynamic> j) => PaginaCaderno(
    id: (j['_id'] ?? j['id']) as String,
    ordem: (j['ordem'] as num?)?.toInt() ?? 0,
    fundo: FundoPagina.fromApi(j['fundo'] as String?),
    tracos: [
      for (final t in (j['tracos'] as List?) ?? const []) Traco.fromJson(Map<String, dynamic>.from(t as Map)),
    ],
  );
}

Color _corDe(String? hex) {
  final h = (hex ?? '#8B7CF6').replaceFirst('#', '');
  return Color(int.tryParse('FF$h', radix: 16) ?? 0xFF8B7CF6);
}

class CadernoResumo {
  final String id;
  final String titulo;
  final Color cor;
  final int paginas;
  final DateTime? atualizadoEm;

  const CadernoResumo({
    required this.id,
    required this.titulo,
    required this.cor,
    required this.paginas,
    this.atualizadoEm,
  });

  factory CadernoResumo.fromJson(Map<String, dynamic> j) => CadernoResumo(
    id: (j['_id'] ?? j['id']) as String,
    titulo: (j['titulo'] as String?) ?? '',
    cor: _corDe(j['cor'] as String?),
    paginas: (j['paginas'] as num?)?.toInt() ?? 0,
    atualizadoEm: DateTime.tryParse((j['updatedAt'] ?? '').toString())?.toLocal(),
  );
}

class Caderno {
  final String id;
  final String titulo;
  final Color cor;
  final List<PaginaCaderno> paginas;

  const Caderno({required this.id, required this.titulo, required this.cor, required this.paginas});

  factory Caderno.fromJson(Map<String, dynamic> j) => Caderno(
    id: (j['_id'] ?? j['id']) as String,
    titulo: (j['titulo'] as String?) ?? '',
    cor: _corDe(j['cor'] as String?),
    paginas: [
      for (final p in (j['paginas'] as List?) ?? const []) PaginaCaderno.fromJson(Map<String, dynamic>.from(p as Map)),
    ],
  );
}
