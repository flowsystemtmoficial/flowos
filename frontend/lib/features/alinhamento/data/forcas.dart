/// As 3 Forças Internas do Ser Humano (Motivação Autônoma): 💪 autonomia · 🧠 competência · 👥 pertencimento.
/// Calculado em `alinhamento_forcas_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
DateTime? _date(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

typedef ComponenteForca = ({String titulo, String emoji, int max, int pontos, String detalhe});

class ForcaInterna {
  final String chave;
  final String titulo;
  final String emoji;
  final String descricao;
  final int score;
  final int sequencia;
  final List<ComponenteForca> componentes;

  /// Pilares da Vida Significativa ligados a esta força.
  final List<String> pilares;
  const ForcaInterna(
    this.chave,
    this.titulo,
    this.emoji,
    this.descricao,
    this.score,
    this.sequencia,
    this.componentes, [
    this.pilares = const [],
  ]);

  factory ForcaInterna.fromJson(Map<String, dynamic> j) => ForcaInterna(
    (j['chave'] as String?) ?? '',
    (j['titulo'] as String?) ?? '',
    (j['emoji'] as String?) ?? '',
    (j['descricao'] as String?) ?? '',
    _int(j['score']),
    _int(j['sequencia']),
    [
      for (final c in _lista(j['componentes']))
        (
          titulo: (c['titulo'] as String?) ?? '',
          emoji: (c['emoji'] as String?) ?? '',
          max: _int(c['max']),
          pontos: _int(c['pontos']),
          detalhe: (c['detalhe'] as String?) ?? '',
        ),
    ],
    [for (final p in _lista(j['pilares'])) '${p['icone'] ?? '🏛️'} ${p['titulo'] ?? ''}'],
  );
}

class TresForcas {
  final int score;
  final List<ForcaInterna> forcas;
  final String fraca;
  final String recomendacao;
  const TresForcas(this.score, this.forcas, this.fraca, this.recomendacao);

  ForcaInterna? forca(String chave) {
    for (final f in forcas) {
      if (f.chave == chave) return f;
    }
    return null;
  }

  factory TresForcas.fromJson(Map<String, dynamic> j) => TresForcas(
    _int(j['score']),
    _lista(j['forcas']).map(ForcaInterna.fromJson).toList(),
    (j['fraca'] as String?) ?? '',
    (j['recomendacao'] as String?) ?? '',
  );
}

enum TipoContribuicao {
  mentoria('mentoria', 'Mentoria', '🧑‍🏫'),
  conteudo('conteudo', 'Conteúdo', '📣'),
  apoio('apoio', 'Apoio', '🫂'),
  servico('servico', 'Serviço', '🤲'),
  conexao('conexao', 'Conexão', '🔗'),
  outro('outro', 'Outro', '✨');

  final String api;
  final String label;
  final String emoji;
  const TipoContribuicao(this.api, this.label, this.emoji);

  static TipoContribuicao fromApi(String? v) =>
      values.firstWhere((t) => t.api == v, orElse: () => TipoContribuicao.outro);
}

class Contribuicao {
  final String id;
  final DateTime? dia;
  final String descricao;
  final TipoContribuicao tipo;
  final String? tribo;
  final String? pessoaId;
  final String? pessoa;
  final String? pillarId;
  final String? pilar;
  const Contribuicao(
    this.id,
    this.dia,
    this.descricao,
    this.tipo,
    this.tribo,
    this.pessoaId,
    this.pessoa, [
    this.pillarId,
    this.pilar,
  ]);

  factory Contribuicao.fromJson(Map<String, dynamic> j) => Contribuicao(
    j['_id'] as String,
    _date(j['dia']),
    (j['descricao'] as String?) ?? '',
    TipoContribuicao.fromApi(j['tipo'] as String?),
    j['tribo'] as String?,
    j['pessoaId'] as String?,
    j['pessoa'] as String?,
    j['pillarId'] as String?,
    j['pilar'] as String?,
  );
}

class ContribuicoesDados {
  final List<Contribuicao> contribuicoes;
  final List<String> tribos;
  const ContribuicoesDados(this.contribuicoes, this.tribos);

  factory ContribuicoesDados.fromJson(Map<String, dynamic> j) => ContribuicoesDados(
    _lista(j['contribuicoes']).map(Contribuicao.fromJson).toList(),
    [for (final t in (j['tribos'] as List?) ?? const []) t.toString()],
  );
}
