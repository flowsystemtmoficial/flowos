/// Os 5 Pilares da ID Pessoal Poderosa: 👀 reconhecimento · ✨ princípios guia · 💎 padrões
/// inquestionáveis · 🧬 traços de caráter · 🧭 execução coerente → Força da ID.
/// Calculado em `alinhamento_idforca_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];

typedef PilarId = ({String chave, String titulo, String emoji, int score, String detalhe});

class ForcaId {
  final int score;
  final List<PilarId> pilares;
  final List<String> alertas;
  final String? fraco;
  const ForcaId(this.score, this.pilares, this.alertas, this.fraco);

  factory ForcaId.fromJson(Map<String, dynamic> j) => ForcaId(
    _int(j['score']),
    [
      for (final p in _lista(j['pilares']))
        (
          chave: (p['chave'] as String?) ?? '',
          titulo: (p['titulo'] as String?) ?? '',
          emoji: (p['emoji'] as String?) ?? '',
          score: _int(p['score']),
          detalhe: (p['detalhe'] as String?) ?? '',
        ),
    ],
    _strs(j['alertas']),
    j['fraco'] as String?,
  );
}

typedef DesejoReconhecimento = ({String id, String texto, int? notaSemana, double? media});
typedef EscolhaGlobal = ({String id, String titulo, String? emoji, bool ligado});
typedef ItemCrenca = ({String id, String texto, String? extra});

class PadraoId {
  final String id;
  final String texto;

  /// pensamento | acao
  final String? tipo;
  final String? habitId;
  final String? habitoTitulo;

  /// Ligado a hábito: cumprimento automático pelo check-in.
  final bool auto;

  /// true cumprido · false violado · null sem registro hoje
  final bool? hoje;
  final int cumpridos;
  final int violacoes;
  final int? cumprimento;
  final String? identidade;
  final String? identidadeIcone;

  const PadraoId({
    required this.id,
    required this.texto,
    required this.tipo,
    required this.habitId,
    required this.habitoTitulo,
    required this.auto,
    required this.hoje,
    required this.cumpridos,
    required this.violacoes,
    required this.cumprimento,
    this.identidade,
    this.identidadeIcone,
  });

  factory PadraoId.fromJson(Map<String, dynamic> j) => PadraoId(
    id: j['_id'] as String,
    texto: (j['texto'] as String?) ?? '',
    tipo: j['tipo'] as String?,
    habitId: j['habitId'] as String?,
    habitoTitulo: (j['habitoTitulo'] ?? j['habito_titulo']) as String?,
    auto: j['auto'] == true,
    hoje: j['hoje'] as bool?,
    cumpridos: _int(j['cumpridos']),
    violacoes: _int(j['violacoes']),
    cumprimento: _intN(j['cumprimento']),
    identidade: j['identidade'] as String?,
    identidadeIcone: j['identidadeIcone'] as String?,
  );
}

class IdPilares {
  final String? autoimagem;
  final ForcaId forca;
  final List<DesejoReconhecimento> reconhecimento;
  final List<EscolhaGlobal> valores;
  final List<EscolhaGlobal> motivacoes;
  final List<EscolhaGlobal> tracos;
  final List<ItemCrenca> crencasFortes;
  final List<ItemCrenca> crencasLimitantes;
  final List<ItemCrenca> modelosMentais;
  final List<PadraoId> padroes;
  final List<({String id, String titulo})> habitos;

  const IdPilares({
    required this.autoimagem,
    required this.forca,
    required this.reconhecimento,
    required this.valores,
    required this.motivacoes,
    required this.tracos,
    required this.crencasFortes,
    required this.crencasLimitantes,
    required this.modelosMentais,
    required this.padroes,
    required this.habitos,
  });

  factory IdPilares.fromJson(Map<String, dynamic> j) {
    List<ItemCrenca> itens(dynamic v) => [
      for (final i in _lista(v))
        (id: i['_id'] as String, texto: (i['texto'] as String?) ?? '', extra: i['extra'] as String?),
    ];
    List<EscolhaGlobal> escolhas(dynamic v, String campo) => [
      for (final e in _lista(v))
        (
          id: e['_id'] as String,
          titulo: (e[campo] as String?) ?? '',
          emoji: e['emoji'] as String?,
          ligado: e['ligado'] == true,
        ),
    ];
    return IdPilares(
      autoimagem: j['autoimagem'] as String?,
      forca: ForcaId.fromJson(_map(j['forca'])),
      reconhecimento: [
        for (final r in _lista(j['reconhecimento']))
          (
            id: r['_id'] as String,
            texto: (r['texto'] as String?) ?? '',
            notaSemana: _intN(r['notaSemana']),
            media: _dblN(r['media']),
          ),
      ],
      valores: escolhas(j['valores'], 'nome'),
      motivacoes: escolhas(j['motivacoes'], 'texto'),
      tracos: escolhas(j['tracos'], 'texto'),
      crencasFortes: itens(j['crencasFortes']),
      crencasLimitantes: itens(j['crencasLimitantes']),
      modelosMentais: itens(j['modelosMentais']),
      padroes: _lista(j['padroes']).map(PadraoId.fromJson).toList(),
      habitos: [for (final h in _lista(j['habitos'])) (id: h['_id'] as String, titulo: (h['titulo'] as String?) ?? '')],
    );
  }
}

/// Força de cada ID (lista de IDs).
typedef ForcaResumo = ({int score, List<({String emoji, int score})> pilares});

Map<String, ForcaResumo> forcaIdsFromJson(dynamic res) => {
  for (final i in _lista(_map(res)['ids']))
    i['_id'] as String: (
      score: _int(i['score']),
      pilares: [for (final p in _lista(i['pilares'])) (emoji: (p['emoji'] as String?) ?? '', score: _int(p['score']))],
    ),
};
