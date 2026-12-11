/// Os 3 Níveis do Aprendizado: Conceitos Essenciais → Prática Deliberada → Maestria.
/// Backend: `cerebro_aprendizado_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double _dbl(dynamic v) => v == null ? 0 : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

/// (api, rótulo, emoji, frase, cor ARGB)
const kNiveisAprendizado = [
  ('vazio', 'Sem referências', '🌫️', 'Ainda nada acumulado.', 0xFF6B7280),
  ('conceitos', 'Conceitos Essenciais', '📋', 'Acumule referências.', 0xFF14B8A6),
  ('pratica', 'Prática Deliberada', '⏰', 'Coloque em prática.', 0xFFEAB308),
  ('maestria', 'Maestria', '🧙', 'Internalize.', 0xFFF97316),
];

(String, String, String, String, int) nivelInfo(String api) =>
    kNiveisAprendizado.firstWhere((n) => n.$1 == api, orElse: () => kNiveisAprendizado.first);

const kTiposAlvo = {'topico': ('Tópico', '🏷️'), 'semente': ('Estudo', '🌱'), 'habilidade': ('Habilidade', '🧠')};

class CriterioMaestria {
  final String chave;
  final String label;
  final bool ok;
  final String detalhe;
  const CriterioMaestria(this.chave, this.label, this.ok, this.detalhe);

  factory CriterioMaestria.fromJson(Map<String, dynamic> j) => CriterioMaestria(
    (j['chave'] as String?) ?? '',
    (j['label'] as String?) ?? '',
    j['ok'] == true,
    (j['detalhe'] as String?) ?? '',
  );
}

class SessaoPratica {
  final String id;
  final DateTime? dia;
  final int minutos;
  final String? pratiquei;
  final String? feedback;
  final String? ajuste;
  final int? dificuldade;
  const SessaoPratica(this.id, this.dia, this.minutos, this.pratiquei, this.feedback, this.ajuste, this.dificuldade);

  factory SessaoPratica.fromJson(Map<String, dynamic> j) => SessaoPratica(
    j['_id'] as String,
    _date(j['dia']),
    _int(j['minutos']),
    j['pratiquei'] as String?,
    j['feedback'] as String?,
    j['ajuste'] as String?,
    _intN(j['dificuldade']),
  );
}

class AlvoAprendizado {
  final String tipo;
  final String id;
  final String nome;
  final String? icone;
  final String nivel;
  final bool manual;
  final int referencias;
  final int praticas;
  final int minutosPratica;
  final double horas;
  final int metaHoras;
  final List<CriterioMaestria> criterios;
  final int cumpridos;
  final String? proximo;
  final String? explicacao;
  final String? aplicado;
  final String? ensinei;
  final List<SessaoPratica> sessoes;

  const AlvoAprendizado({
    required this.tipo,
    required this.id,
    required this.nome,
    this.icone,
    required this.nivel,
    this.manual = false,
    this.referencias = 0,
    this.praticas = 0,
    this.minutosPratica = 0,
    this.horas = 0,
    this.metaHoras = 20,
    this.criterios = const [],
    this.cumpridos = 0,
    this.proximo,
    this.explicacao,
    this.aplicado,
    this.ensinei,
    this.sessoes = const [],
  });

  factory AlvoAprendizado.fromJson(Map<String, dynamic> j) => AlvoAprendizado(
    tipo: (j['tipo'] as String?) ?? 'topico',
    id: (j['id'] as String?) ?? '',
    nome: (j['nome'] as String?) ?? '',
    icone: j['icone'] as String?,
    nivel: (j['nivel'] as String?) ?? 'vazio',
    manual: j['manual'] == true,
    referencias: _int(j['referencias']),
    praticas: _int(j['praticas']),
    minutosPratica: _int(j['minutosPratica']),
    horas: _dbl(j['horas']),
    metaHoras: _intN(j['metaHoras']) ?? 20,
    criterios: _lista(j['criterios']).map(CriterioMaestria.fromJson).toList(),
    cumpridos: _int(j['cumpridos']),
    proximo: j['proximo'] as String?,
    explicacao: j['explicacao'] as String?,
    aplicado: j['aplicado'] as String?,
    ensinei: j['ensinei'] as String?,
    sessoes: _lista(j['sessoes']).map(SessaoPratica.fromJson).toList(),
  );
}

class PainelAprendizado {
  final Map<String, Map<String, int>> niveis;
  final List<AlvoAprendizado> alvos;
  final List<String> sugestoes;
  final int revisoesHoje;
  final int minutosSemana;
  final List<({String id, String tipo, String alvoId, String? nome, DateTime? dia, int minutos, String? pratiquei})>
  recentes;

  const PainelAprendizado(
    this.niveis,
    this.alvos,
    this.sugestoes,
    this.revisoesHoje,
    this.minutosSemana,
    this.recentes,
  );

  factory PainelAprendizado.fromJson(Map<String, dynamic> j) => PainelAprendizado(
    {
      for (final e in _map(j['niveis']).entries) e.key: {for (final x in _map(e.value).entries) x.key: _int(x.value)},
    },
    _lista(j['alvos']).map(AlvoAprendizado.fromJson).toList(),
    _strs(j['sugestoes']),
    _int(j['revisoesHoje']),
    _int(j['minutosSemana']),
    [
      for (final p in _lista(j['praticasRecentes']))
        (
          id: p['_id'] as String,
          tipo: (p['alvoTipo'] as String?) ?? '',
          alvoId: (p['alvoId'] as String?) ?? '',
          nome: p['alvoNome'] as String?,
          dia: _date(p['dia']),
          minutos: _int(p['minutos']),
          pratiquei: p['pratiquei'] as String?,
        ),
    ],
  );
}

class ItemRevisao {
  final String id;
  final String tipo;
  final String texto;
  final String? contexto;
  final String? cor;
  final int etapa;
  const ItemRevisao(this.id, this.tipo, this.texto, this.contexto, this.cor, this.etapa);

  factory ItemRevisao.fromJson(Map<String, dynamic> j) => ItemRevisao(
    j['_id'] as String,
    (j['itemTipo'] as String?) ?? 'destaque',
    (j['texto'] as String?) ?? '',
    j['contexto'] as String?,
    j['cor'] as String?,
    _int(j['etapa']),
  );
}
