/// Horizonte 5 · Hábitos & Rotina: modelo Fogg, os 4 estágios do hábito, os 6 elementos da simplicidade
/// e as rotinas de pré-performance (rituais mentais). Backend: `alinhamento_ritual_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v as String);

/// Os 6 elementos da simplicidade (1 = muito simples … 5 = muito difícil).
enum ElementoSimplicidade {
  tempo('tempo', 'Tempo', '⏰', 'Quanto tempo leva', 'Use a versão mini: 2–5 minutos já contam.'),
  dinheiro(
    'dinheiro',
    'Dinheiro',
    '💰',
    'O custo de agir',
    'Troque por uma alternativa gratuita ou prepare o recurso com antecedência.',
  ),
  fisico(
    'fisico',
    'Esforço físico',
    '💪🏻',
    'Quanto trabalho exige',
    'Reduza a intensidade: comece pela parte mais leve.',
  ),
  cognitivo(
    'cognitivo',
    'Esforço cognitivo',
    '🧠',
    'Quanta energia mental consome',
    'Deixe o primeiro passo decidido e mova para o seu bloco de maior energia.',
  ),
  social(
    'social',
    'Aprovação social',
    '👥',
    'O quanto é aceito pelos outros',
    'Ache uma tribo que já faz isso ou pratique em um ambiente neutro.',
  ),
  rotina(
    'rotina',
    'Ajuste na rotina',
    '🗓',
    'Quanto se encaixa na rotina atual',
    'Ancore em um gatilho que já existe: "Depois de ___, eu vou ___".',
  );

  final String api;
  final String label;
  final String emoji;
  final String pergunta;
  final String dica;
  const ElementoSimplicidade(this.api, this.label, this.emoji, this.pergunta, this.dica);
}

/// Índice de simplicidade 0–100 (100 = agir é mais fácil do que pensar). Null sem avaliação.
int? indiceSimplicidade(Map<String, int> s) {
  if (s.isEmpty) return null;
  final media = s.values.reduce((a, b) => a + b) / s.length;
  return ((5 - media) / 4 * 100).round();
}

/// Elemento mais pesado (nota ≥ 4), se houver.
ElementoSimplicidade? elementoMaisPesado(Map<String, int> s) {
  ElementoSimplicidade? pior;
  var nota = 3;
  for (final e in ElementoSimplicidade.values) {
    final n = s[e.api] ?? 0;
    if (n > nota) {
      nota = n;
      pior = e;
    }
  }
  return pior;
}

/// Diagnóstico do hábito pelo modelo Fogg (Comportamento = Motivação + Habilidade + Gatilho).
List<String> diagnosticoHabito({
  required String? gatilho,
  required String? recompensa,
  required int? motivacao,
  required Map<String, int> simplicidade,
  required int? qualidadePct,
  required int? versaoMini,
}) {
  final out = <String>[];
  final falhando = qualidadePct != null && qualidadePct < 70;
  if ((gatilho ?? '').isEmpty) {
    out.add('🔔 Sem gatilho: defina "Depois de ___, eu vou ___" para ativar o comportamento.');
  }
  final indice = indiceSimplicidade(simplicidade);
  if ((motivacao ?? 5) <= 2 && indice != null && indice < 50) {
    out.add('⚖️ Motivação baixa + hábito difícil: o comportamento não acontece. Simplifique ou use a versão mini.');
  }
  final pior = elementoMaisPesado(simplicidade);
  if (pior != null && (falhando || qualidadePct == null)) {
    out.add('${pior.emoji} ${pior.label} está pesado: ${pior.dica}');
  }
  if (falhando && (versaoMini ?? 0) == 0) {
    out.add('🪶 Consistência > quantidade: crie uma versão mini (5 min todos os dias vencem 1h uma vez por semana).');
  }
  if ((recompensa ?? '').isEmpty) {
    out.add('🎁 Sem recompensa: o que te satisfaz logo depois? É o que o cérebro lembra.');
  }
  return out;
}

class PassoRitual {
  final String texto;
  final int? segundos;
  const PassoRitual(this.texto, [this.segundos]);

  factory PassoRitual.fromJson(Map<String, dynamic> j) =>
      PassoRitual((j['texto'] as String?) ?? '', _intN(j['segundos']));

  Map<String, dynamic> toJson() => {'texto': texto, 'segundos': segundos};
}

/// Rotina de pré-performance: prepara a mente para executar no seu máximo potencial.
class Ritual {
  final String id;
  final String titulo;
  final String? icone;
  final String? destino;
  final String? mente;
  final String? sentimento;
  final String? gatilhos;
  final String? inspiracao;
  final String? inspiracaoLink;
  final String? pistas;
  final List<PassoRitual> passos;
  final bool ativo;
  final int execucoes;
  final int execucoes30;
  final int? prontaPct;
  final DateTime? ultima;
  final int ligadas;
  final String? alerta;

  const Ritual({
    required this.id,
    required this.titulo,
    this.icone,
    this.destino,
    this.mente,
    this.sentimento,
    this.gatilhos,
    this.inspiracao,
    this.inspiracaoLink,
    this.pistas,
    this.passos = const [],
    this.ativo = true,
    this.execucoes = 0,
    this.execucoes30 = 0,
    this.prontaPct,
    this.ultima,
    this.ligadas = 0,
    this.alerta,
  });

  factory Ritual.fromJson(Map<String, dynamic> j) => Ritual(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    icone: j['icone'] as String?,
    destino: j['destino'] as String?,
    mente: j['mente'] as String?,
    sentimento: j['sentimento'] as String?,
    gatilhos: j['gatilhos'] as String?,
    inspiracao: j['inspiracao'] as String?,
    inspiracaoLink: j['inspiracaoLink'] as String?,
    pistas: j['pistas'] as String?,
    passos: _lista(j['passos']).map(PassoRitual.fromJson).toList(),
    ativo: j['ativo'] != false,
    execucoes: _int(j['execucoes']),
    execucoes30: _int(j['execucoes30']),
    prontaPct: _intN(j['prontaPct']),
    ultima: _date(j['ultima']),
    ligadas: _int(j['ligadas']),
    alerta: j['alerta'] as String?,
  );
}

class RitualDetalhe {
  final Ritual ritual;
  final List<({String id, DateTime? dia, bool pronta, String? nota, String? tarefa})> historico;
  final List<({String id, String titulo, bool diaria})> ligadas;
  const RitualDetalhe(this.ritual, this.historico, this.ligadas);

  factory RitualDetalhe.fromJson(Map<String, dynamic> j) => RitualDetalhe(
    Ritual.fromJson(_map(j['ritual'])),
    [
      for (final h in _lista(j['historico']))
        (
          id: h['_id'] as String,
          dia: _date(h['dia']),
          pronta: h['pronta'] == true,
          nota: h['nota'] as String?,
          tarefa: h['tarefa'] as String?,
        ),
    ],
    [
      for (final t in _lista(j['ligadas']))
        (id: t['_id'] as String, titulo: (t['titulo'] as String?) ?? '', diaria: t['diaria'] == true),
    ],
  );
}

/// As 6 perguntas para criar uma rotina de pré-performance.
const kPerguntasRitual = [
  ('destino', '🧭 Para onde você quer que sua rotina te leve?'),
  ('mente', '🧠 Onde você quer que sua mente esteja na hora de performar seu máximo?'),
  ('sentimento', '🔥 Qual sentimento quer alimentar antes de executar essa tarefa vital?'),
  ('gatilhos', '🔔 Quais gatilhos facilitam a transição do planejamento para a performance?'),
  ('inspiracao', '🎵 O que te inspira toda vez que você executa? (música, vídeo, discurso, texto…)'),
  ('pistas', '🏆 Quando você performou no seu pico, o que fez para entrar naquele estado?'),
];
