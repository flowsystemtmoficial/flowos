/// Yin Yang da Vida Significativa: ⚪ preserve os princípios guia · ⚫ estimule o progresso.
/// Calculado em `alinhamento_yinyang_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];

class ItemLado {
  final String titulo;
  final String emoji;
  final int max;
  final int pontos;
  final String rota;
  const ItemLado(this.titulo, this.emoji, this.max, this.pontos, this.rota);

  factory ItemLado.fromJson(Map<String, dynamic> j) => ItemLado(
    (j['titulo'] as String?) ?? '',
    (j['emoji'] as String?) ?? '',
    _int(j['max']),
    _int(j['pontos']),
    (j['rota'] as String?) ?? '/alinhamento/planejar',
  );
}

class ComponenteProcesso {
  final String chave;
  final String titulo;
  final String emoji;
  final int max;
  final int pontos;
  final int pct;
  final String detalhe;
  final String dica;
  const ComponenteProcesso(
    this.chave,
    this.titulo,
    this.emoji,
    this.max,
    this.pontos,
    this.pct,
    this.detalhe,
    this.dica,
  );

  factory ComponenteProcesso.fromJson(Map<String, dynamic> j) => ComponenteProcesso(
    (j['chave'] as String?) ?? '',
    (j['titulo'] as String?) ?? '',
    (j['emoji'] as String?) ?? '',
    _int(j['max']),
    _int(j['pontos']),
    _int(j['pct']),
    (j['detalhe'] as String?) ?? '',
    (j['dica'] as String?) ?? '',
  );
}

class QualidadeProcessos {
  final int score;
  final List<ComponenteProcesso> componentes;
  final ({String titulo, String emoji, String dica})? pontoFraco;
  const QualidadeProcessos(this.score, this.componentes, this.pontoFraco);

  factory QualidadeProcessos.fromJson(Map<String, dynamic> j) {
    final f = j['pontoFraco'] is Map ? _map(j['pontoFraco']) : null;
    return QualidadeProcessos(
      _int(j['score']),
      _lista(j['componentes']).map(ComponenteProcesso.fromJson).toList(),
      f == null
          ? null
          : (
              titulo: (f['titulo'] as String?) ?? '',
              emoji: (f['emoji'] as String?) ?? '',
              dica: (f['dica'] as String?) ?? '',
            ),
    );
  }
}

class YinYang {
  final int yin;
  final int yang;
  final List<ItemLado> yinItens;
  final List<ItemLado> yangItens;
  final int? progressoComRaiz;
  final int? valoresVividos;

  /// comecando | equilibrio | yin | yang
  final String equilibrioChave;
  final String equilibrioTitulo;
  final String equilibrioTexto;
  final List<String> alertas;
  final QualidadeProcessos processos;
  final List<({String id, String titulo, int progresso, bool comValor})> metasAudaciosas;

  const YinYang({
    required this.yin,
    required this.yang,
    required this.yinItens,
    required this.yangItens,
    required this.progressoComRaiz,
    required this.valoresVividos,
    required this.equilibrioChave,
    required this.equilibrioTitulo,
    required this.equilibrioTexto,
    required this.alertas,
    required this.processos,
    required this.metasAudaciosas,
  });

  factory YinYang.fromJson(Map<String, dynamic> j) {
    final s = _map(j['sementes']);
    final e = _map(j['equilibrio']);
    return YinYang(
      yin: _int(j['yin']),
      yang: _int(j['yang']),
      yinItens: _lista(j['yinItens']).map(ItemLado.fromJson).toList(),
      yangItens: _lista(j['yangItens']).map(ItemLado.fromJson).toList(),
      progressoComRaiz: _intN(s['progressoComRaiz']),
      valoresVividos: _intN(s['valoresVividos']),
      equilibrioChave: (e['chave'] as String?) ?? 'comecando',
      equilibrioTitulo: (e['titulo'] as String?) ?? '',
      equilibrioTexto: (e['texto'] as String?) ?? '',
      alertas: _strs(j['alertas']),
      processos: QualidadeProcessos.fromJson(_map(j['processos'])),
      metasAudaciosas: [
        for (final m in _lista(j['metasAudaciosas']))
          (
            id: m['_id'] as String,
            titulo: (m['titulo'] as String?) ?? '',
            progresso: _int(m['progresso']),
            comValor: m['comValor'] == true,
          ),
      ],
    );
  }
}
