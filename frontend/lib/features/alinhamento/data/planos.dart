/// Horizonte 2 · Planos de Ação: foco AGORA por pilar, checklist do plano, noção de esforço do deadline,
/// Diário de Performance e Gráfico de Mensuração de Performance. Backend: `alinhamento_planos_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v as String);

typedef PlanoRef = ({String id, String titulo, String? icone, bool foco, String? porQueAgora});

class FocoAgora {
  final List<({String id, String titulo, String? icone, List<PlanoRef> planos})> pilares;
  final List<({String id, String titulo, String? icone})> semPilar;
  final List<String> alertas;
  const FocoAgora(this.pilares, this.semPilar, this.alertas);

  factory FocoAgora.fromJson(Map<String, dynamic> j) => FocoAgora(
    [
      for (final p in _lista(j['pilares']))
        (
          id: p['_id'] as String,
          titulo: (p['titulo'] as String?) ?? '',
          icone: p['icone'] as String?,
          planos: [
            for (final x in _lista(p['planos']))
              (
                id: x['_id'] as String,
                titulo: (x['titulo'] as String?) ?? '',
                icone: x['icone'] as String?,
                foco: x['foco'] == true,
                porQueAgora: x['porQueAgora'] as String?,
              ),
          ],
        ),
    ],
    [
      for (final s in _lista(j['semPilar']))
        (id: s['_id'] as String, titulo: (s['titulo'] as String?) ?? '', icone: s['icone'] as String?),
    ],
    _strs(j['alertas']),
  );
}

class ChecklistPlano {
  final List<({String chave, String label, bool ok, String dica})> itens;
  final int completude;
  final int? diasRestantes;
  final int? semanas;
  final int tarefasAbertas;
  final int? ritmoSemana;
  final double? horasEstimadas;
  final double horasFeitas;
  final double? orcamento;
  final double? investido;
  final String mensagem;

  const ChecklistPlano({
    required this.itens,
    required this.completude,
    required this.diasRestantes,
    required this.semanas,
    required this.tarefasAbertas,
    required this.ritmoSemana,
    required this.horasEstimadas,
    required this.horasFeitas,
    required this.orcamento,
    required this.investido,
    required this.mensagem,
  });

  factory ChecklistPlano.fromJson(Map<String, dynamic> j) {
    final e = _map(j['esforco']);
    return ChecklistPlano(
      itens: [
        for (final i in _lista(j['itens']))
          (
            chave: (i['chave'] as String?) ?? '',
            label: (i['label'] as String?) ?? '',
            ok: i['ok'] == true,
            dica: (i['dica'] as String?) ?? '',
          ),
      ],
      completude: _int(j['completude']),
      diasRestantes: _intN(e['diasRestantes']),
      semanas: _intN(e['semanas']),
      tarefasAbertas: _int(e['tarefasAbertas']),
      ritmoSemana: _intN(e['ritmoSemana']),
      horasEstimadas: _dblN(e['horasEstimadas']),
      horasFeitas: _dblN(e['horasFeitas']) ?? 0,
      orcamento: _dblN(e['orcamento']),
      investido: _dblN(e['investido']),
      mensagem: (e['mensagem'] as String?) ?? '',
    );
  }
}

/// Quadrantes do Gráfico de Mensuração de Performance.
enum Quadrante {
  interno('interno', 'Controle interno', '🧠', 'Dentro de você: o que você controla diretamente.'),
  externo('externo', 'Controle externo', '🌍', 'Interpessoal ou do ambiente: você influencia.'),
  naoControlo('nao_controlo', 'Não controlo', '🍃', 'Fora do seu controle: solte — não avalie.');

  final String api;
  final String label;
  final String emoji;
  final String descricao;
  const Quadrante(this.api, this.label, this.emoji, this.descricao);

  bool get controlavel => this != Quadrante.naoControlo;

  static Quadrante fromApi(String? v) => values.firstWhere((q) => q.api == v, orElse: () => Quadrante.interno);
}

class FatorPerformance {
  final String id;
  final String nome;
  final Quadrante quadrante;

  /// trabalhar | domino (só fatores controláveis).
  final String? estado;
  const FatorPerformance(this.id, this.nome, this.quadrante, this.estado);

  bool get domino => estado == 'domino';

  factory FatorPerformance.fromJson(Map<String, dynamic> j) => FatorPerformance(
    j['_id'] as String,
    (j['nome'] as String?) ?? '',
    Quadrante.fromApi(j['quadrante'] as String?),
    j['estado'] as String?,
  );
}

/// Registro do Diário de Performance (quantitativo + qualitativo).
class RegistroDiario {
  final String id;
  final DateTime? dia;
  final String? projectId;
  final String? taskId;
  final String? titulo;
  final double? horas;
  final String? olhos;
  final String? visaoEntusiasmo;
  final String? realMotivo;
  final String? obstaculos;
  final Map<String, String> palavras;
  final String? nota;
  final String? projeto;
  final String? projetoIcone;
  final String? tarefa;

  const RegistroDiario({
    required this.id,
    this.dia,
    this.projectId,
    this.taskId,
    this.titulo,
    this.horas,
    this.olhos,
    this.visaoEntusiasmo,
    this.realMotivo,
    this.obstaculos,
    this.palavras = const {},
    this.nota,
    this.projeto,
    this.projetoIcone,
    this.tarefa,
  });

  factory RegistroDiario.fromJson(Map<String, dynamic> j) => RegistroDiario(
    id: j['_id'] as String,
    dia: _date(j['dia']),
    projectId: j['projectId'] as String?,
    taskId: j['taskId'] as String?,
    titulo: j['titulo'] as String?,
    horas: _dblN(j['horas']),
    olhos: j['olhos'] as String?,
    visaoEntusiasmo: j['visaoEntusiasmo'] as String?,
    realMotivo: j['realMotivo'] as String?,
    obstaculos: j['obstaculos'] as String?,
    palavras: {for (final e in _map(j['palavras']).entries) e.key: e.value.toString()},
    nota: j['nota'] as String?,
    projeto: j['projeto'] as String?,
    projetoIcone: j['projetoIcone'] as String?,
    tarefa: j['tarefa'] as String?,
  );
}

class DiarioSemana {
  final List<RegistroDiario> registros;
  final double horas;
  final List<String> naoControlo;
  final String? alerta;
  const DiarioSemana(this.registros, this.horas, this.naoControlo, this.alerta);

  factory DiarioSemana.fromJson(Map<String, dynamic> j) => DiarioSemana(
    _lista(j['registros']).map(RegistroDiario.fromJson).toList(),
    _dblN(j['horas']) ?? 0,
    _strs(j['naoControlo']),
    j['alerta'] as String?,
  );
}

/// As perguntas qualitativas do diário (palavras e imagens, não números).
const kPerguntasDiario = [
  ('olhos', '👀 Onde você pôs seus olhos?'),
  ('visaoEntusiasmo', '🔥 Quão sustentados estavam sua visão e seu entusiasmo?'),
  ('realMotivo', '🎯 Você manteve o controle do real motivo do seu desempenho?'),
  ('obstaculos', '🧱 Quais obstáculos ou contratempos afetaram seu esforço — e como?'),
];

/// Heurística: a avaliação fala só de resultados (e não do processo)?
bool falaSoDeResultados(String texto) {
  final t = texto.toLowerCase();
  if (t.trim().length < 12) return false;
  final resultado = RegExp(
    r'(resultado|vend|fatur|lucro|bati a meta|meta batida|ganhei|perdi|seguidores|views|visualiza|n[uú]mero|clientes? fechad)',
  );
  final processo = RegExp(
    r'(processo|h[aá]bito|execu|foco|energia|rotina|qualidade|compromisso|confian|presente|disciplina|aten[cç][aã]o|ritual|preparo|esfor[cç]o|mente)',
  );
  return resultado.hasMatch(t) && !processo.hasMatch(t);
}
