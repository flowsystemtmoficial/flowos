/// Os 5 Pilares da Vida Produtiva (pirâmide), 8 Horizontes, Ciclos de 12 semanas, Pessoas
/// (tempo de qualidade), check-in do dia, finanças (app Financeiro), Segundo Cérebro (app Cérebro)
/// e Octógono da motivação. Calculado em `alinhamento_vida_routes.js`.
library;

import 'identidade.dart' show Meta;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) {
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v);
  if (v is num) return DateTime.fromMillisecondsSinceEpoch(v.toInt());
  return null;
}

// ── Pirâmide ──

typedef PilarNivel = ({String id, String titulo, String? icone, int equilibrio, bool definido});

class NivelPiramide {
  final int nivel;
  final String chave;
  final String titulo;
  final String emoji;
  final String foco;
  final int? score;
  final String status;
  final List<String> detalhes;
  final List<PilarNivel> pilares;

  const NivelPiramide({
    required this.nivel,
    required this.chave,
    required this.titulo,
    required this.emoji,
    required this.foco,
    required this.score,
    required this.status,
    required this.detalhes,
    required this.pilares,
  });

  factory NivelPiramide.fromJson(Map<String, dynamic> j) => NivelPiramide(
    nivel: _int(j['nivel']),
    chave: (j['chave'] as String?) ?? '',
    titulo: (j['titulo'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '',
    foco: (j['foco'] as String?) ?? '',
    score: _intN(j['score']),
    status: (j['status'] as String?) ?? '',
    detalhes: _strs(j['detalhes']),
    pilares: [
      for (final p in _lista(j['pilares']))
        (
          id: p['_id'] as String,
          titulo: (p['titulo'] as String?) ?? '',
          icone: p['icone'] as String?,
          equilibrio: _int(p['equilibrio']),
          definido: p['definido'] == true,
        ),
    ],
  );
}

/// Os 5 níveis (para seletores), na mesma ordem do backend.
const kNiveisPiramide = [
  (nivel: 1, titulo: 'Sobrevivência', emoji: '🥙'),
  (nivel: 2, titulo: 'Segurança', emoji: '🏠'),
  (nivel: 3, titulo: 'Tempo de Qualidade', emoji: '⏰'),
  (nivel: 4, titulo: 'Resultados', emoji: '🎯'),
  (nivel: 5, titulo: 'Alta Performance', emoji: '💪'),
];

class Financas {
  final bool integrado;
  final double? rendaMensal;
  final double? reservaAtual;
  final int reservaMetaMeses;
  final double? compromissoMensal;
  final int atrasadas;
  final double atrasadoTotal;
  final double? aPagarNoMes;
  final double? dividaParcelada;
  final double? mesesReserva;
  final int? comprometimentoPct;
  final int? score;
  final List<String> alertas;

  const Financas({
    required this.integrado,
    required this.rendaMensal,
    required this.reservaAtual,
    required this.reservaMetaMeses,
    required this.compromissoMensal,
    required this.atrasadas,
    required this.atrasadoTotal,
    required this.aPagarNoMes,
    required this.dividaParcelada,
    required this.mesesReserva,
    required this.comprometimentoPct,
    required this.score,
    required this.alertas,
  });

  factory Financas.fromJson(Map<String, dynamic> j) => Financas(
    integrado: j['integrado'] == true,
    rendaMensal: _dblN(j['rendaMensal']),
    reservaAtual: _dblN(j['reservaAtual']),
    reservaMetaMeses: _intN(j['reservaMetaMeses']) ?? 6,
    compromissoMensal: _dblN(j['compromissoMensal']),
    atrasadas: _int(j['atrasadas']),
    atrasadoTotal: _dblN(j['atrasadoTotal']) ?? 0,
    aPagarNoMes: _dblN(j['aPagarNoMes']),
    dividaParcelada: _dblN(j['dividaParcelada']),
    mesesReserva: _dblN(j['mesesReserva']),
    comprometimentoPct: _intN(j['comprometimentoPct']),
    score: _intN(j['score']),
    alertas: _strs(j['alertas']),
  );
}

class Saude {
  final double? sonoMedio;
  final int diasExercicio;
  final double? saudeMental;
  final int? score;
  const Saude(this.sonoMedio, this.diasExercicio, this.saudeMental, this.score);

  factory Saude.fromJson(Map<String, dynamic> j) =>
      Saude(_dblN(j['sonoMedio']), _int(j['diasExercicio']), _dblN(j['saudeMental']), _intN(j['score']));
}

class CheckinDia {
  final DateTime? dia;
  final int? nivel;
  final double? sonoHoras;
  final int? exercicioMin;
  final bool? descanso;
  final bool? autocuidado;
  const CheckinDia(this.dia, this.nivel, this.sonoHoras, this.exercicioMin, this.descanso, this.autocuidado);

  static CheckinDia? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = _map(v);
    return CheckinDia(
      _date(j['dia']),
      _intN(j['nivel']),
      _dblN(j['sonoHoras'] ?? j['sono_horas']),
      _intN(j['exercicioMin'] ?? j['exercicio_min']),
      j['descanso'] as bool?,
      j['autocuidado'] as bool?,
    );
  }
}

class Piramide {
  final List<NivelPiramide> niveis;
  final int nivelAtual;
  final String mensagem;
  final List<String> alertas;
  final Financas financas;
  final Saude saude;
  final int pessoasTotal;
  final int pessoasEmDia;
  final int minutosPessoasSemana;
  final CheckinDia? checkinHoje;

  const Piramide({
    required this.niveis,
    required this.nivelAtual,
    required this.mensagem,
    required this.alertas,
    required this.financas,
    required this.saude,
    required this.pessoasTotal,
    required this.pessoasEmDia,
    required this.minutosPessoasSemana,
    required this.checkinHoje,
  });

  factory Piramide.fromJson(Map<String, dynamic> j) {
    final p = _map(j['pessoas']);
    return Piramide(
      niveis: _lista(j['niveis']).map(NivelPiramide.fromJson).toList(),
      nivelAtual: _int(j['nivelAtual']),
      mensagem: (j['mensagem'] as String?) ?? '',
      alertas: _strs(j['alertas']),
      financas: Financas.fromJson(_map(j['financas'])),
      saude: Saude.fromJson(_map(j['saude'])),
      pessoasTotal: _int(p['total']),
      pessoasEmDia: _int(p['emDia']),
      minutosPessoasSemana: _int(p['minutosSemana']),
      checkinHoje: CheckinDia.fromJson(j['checkinHoje']),
    );
  }
}

// ── 8 Horizontes ──

class Horizonte {
  final int n;
  final String chave;
  final String titulo;
  final String prazo;
  final String emoji;
  final String pergunta;
  final String rota;
  final int total;
  final int saude;
  final String status;
  final List<String> itens;
  final String conexao;

  const Horizonte({
    required this.n,
    required this.chave,
    required this.titulo,
    required this.prazo,
    required this.emoji,
    required this.pergunta,
    required this.rota,
    required this.total,
    required this.saude,
    required this.status,
    required this.itens,
    required this.conexao,
  });

  factory Horizonte.fromJson(Map<String, dynamic> j) => Horizonte(
    n: _int(j['n']),
    chave: (j['chave'] as String?) ?? '',
    titulo: (j['titulo'] as String?) ?? '',
    prazo: (j['prazo'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '',
    pergunta: (j['pergunta'] as String?) ?? '',
    rota: (j['rota'] as String?) ?? '/alinhamento/hoje',
    total: _int(j['total']),
    saude: _int(j['saude']),
    status: (j['status'] as String?) ?? '',
    itens: _strs(j['itens']),
    conexao: (j['conexao'] as String?) ?? '',
  );
}

class Horizontes {
  final List<Horizonte> lista;
  final int alinhamentoVertical;
  final String mensagem;
  const Horizontes(this.lista, this.alinhamentoVertical, this.mensagem);

  factory Horizontes.fromJson(Map<String, dynamic> j) => Horizontes(
    _lista(j['horizontes']).map(Horizonte.fromJson).toList(),
    _int(j['alinhamentoVertical']),
    (j['mensagem'] as String?) ?? '',
  );
}

// ── Octógono ──

class DriveMotivacao {
  final String chave;
  final int n;
  final String titulo;
  final String emoji;
  final String chapeu;
  final int score;
  final String dica;
  const DriveMotivacao(this.chave, this.n, this.titulo, this.emoji, this.chapeu, this.score, this.dica);

  factory DriveMotivacao.fromJson(Map<String, dynamic> j) => DriveMotivacao(
    (j['chave'] as String?) ?? '',
    _int(j['n']),
    (j['titulo'] as String?) ?? '',
    (j['emoji'] as String?) ?? '',
    (j['chapeu'] as String?) ?? '',
    _int(j['score']),
    (j['dica'] as String?) ?? '',
  );
}

class Octogono {
  final List<DriveMotivacao> drives;
  final int chapeuBranco;
  final int chapeuPreto;
  final String leitura;
  final int surpresas30d;
  const Octogono(this.drives, this.chapeuBranco, this.chapeuPreto, this.leitura, this.surpresas30d);

  factory Octogono.fromJson(Map<String, dynamic> j) => Octogono(
    _lista(j['drives']).map(DriveMotivacao.fromJson).toList(),
    _int(j['chapeuBranco']),
    _int(j['chapeuPreto']),
    (j['leitura'] as String?) ?? '',
    _int(j['surpresas30d']),
  );
}

// ── Pessoas ──

enum TipoMomento {
  presencial('presencial', 'Presencial', '🫂'),
  refeicao('refeicao', 'Refeição juntos', '🍽️'),
  atividade('atividade', 'Atividade juntos', '🎳'),
  ligacao('ligacao', 'Ligação / vídeo', '📞'),
  mensagem('mensagem', 'Mensagem', '💬');

  final String api;
  final String label;
  final String emoji;
  const TipoMomento(this.api, this.label, this.emoji);

  static TipoMomento? fromApi(String? v) {
    for (final t in values) {
      if (t.api == v) return t;
    }
    return null;
  }
}

class Momento {
  final String id;
  final DateTime? dia;
  final int? minutos;
  final TipoMomento? tipo;
  final String? descricao;
  const Momento(this.id, this.dia, this.minutos, this.tipo, this.descricao);

  factory Momento.fromJson(Map<String, dynamic> j) => Momento(
    j['_id'] as String,
    _date(j['dia']),
    _intN(j['minutos']),
    TipoMomento.fromApi(j['tipo'] as String?),
    j['descricao'] as String?,
  );
}

class Pessoa {
  final String id;
  final String nome;
  final String? relacao;
  final String? icone;
  final int? frequenciaDias;
  final String? notas;

  /// True Fan: acredita em você desde o início.
  final bool trueFan;
  final DateTime? ultimoMomento;
  final int? diasDesde;
  final bool? emDia;
  final DateTime? proximoContato;
  final int minutos30d;
  final int momentos30d;
  final List<Momento> recentes;

  const Pessoa({
    required this.id,
    required this.nome,
    required this.relacao,
    required this.icone,
    required this.frequenciaDias,
    required this.notas,
    this.trueFan = false,
    required this.ultimoMomento,
    required this.diasDesde,
    required this.emDia,
    required this.proximoContato,
    required this.minutos30d,
    required this.momentos30d,
    required this.recentes,
  });

  factory Pessoa.fromJson(Map<String, dynamic> j) => Pessoa(
    id: j['_id'] as String,
    nome: (j['nome'] as String?) ?? '',
    relacao: j['relacao'] as String?,
    icone: j['icone'] as String?,
    frequenciaDias: _intN(j['frequenciaDias']),
    notas: j['notas'] as String?,
    trueFan: j['trueFan'] == true,
    ultimoMomento: _date(j['ultimoMomento']),
    diasDesde: _intN(j['diasDesde']),
    emDia: j['emDia'] as bool?,
    proximoContato: _date(j['proximoContato']),
    minutos30d: _int(j['minutos30d']),
    momentos30d: _int(j['momentos30d']),
    recentes: _lista(j['recentes']).map(Momento.fromJson).toList(),
  );
}

class PessoasDados {
  final List<Pessoa> pessoas;
  final int minutosSemana;
  final int momentosSemana;
  const PessoasDados(this.pessoas, this.minutosSemana, this.momentosSemana);

  factory PessoasDados.fromJson(Map<String, dynamic> j) => PessoasDados(
    _lista(j['pessoas']).map(Pessoa.fromJson).toList(),
    _int(j['minutosSemana']),
    _int(j['momentosSemana']),
  );
}

// ── Ciclos de 12 semanas ──

class Ciclo {
  final String id;
  final String titulo;
  final DateTime inicio;
  final DateTime fim;
  final String? visao;
  final String status;
  final String? revisao;
  final String? aprendizados;
  final int? nota;
  final int semanaAtual;

  /// planejamento | execucao | revisao | encerrado
  final String fase;
  final int diasRestantes;
  final int? scoreMedio;
  final int semanasNoAlvo;

  const Ciclo({
    required this.id,
    required this.titulo,
    required this.inicio,
    required this.fim,
    required this.visao,
    required this.status,
    required this.revisao,
    required this.aprendizados,
    required this.nota,
    required this.semanaAtual,
    required this.fase,
    required this.diasRestantes,
    required this.scoreMedio,
    required this.semanasNoAlvo,
  });

  bool get ativo => status == 'ativo';

  factory Ciclo.fromJson(Map<String, dynamic> j) => Ciclo(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    inicio: _date(j['inicio']) ?? DateTime.now(),
    fim: _date(j['fim']) ?? DateTime.now(),
    visao: j['visao'] as String?,
    status: (j['status'] as String?) ?? 'ativo',
    revisao: j['revisao'] as String?,
    aprendizados: j['aprendizados'] as String?,
    nota: _intN(j['nota']),
    semanaAtual: _int(j['semanaAtual']),
    fase: (j['fase'] as String?) ?? 'execucao',
    diasRestantes: _int(j['diasRestantes']),
    scoreMedio: _intN(j['scoreMedio']),
    semanasNoAlvo: _int(j['semanasNoAlvo']),
  );
}

class SemanaCiclo {
  final int semana;
  final DateTime? inicio;
  final DateTime? fim;
  final bool futura;
  final bool atual;
  final int tarefasPlanejadas;
  final int tarefasFeitas;
  final int habitosEsperados;
  final int habitosCumpridos;
  final int? score;

  const SemanaCiclo({
    required this.semana,
    required this.inicio,
    required this.fim,
    required this.futura,
    required this.atual,
    required this.tarefasPlanejadas,
    required this.tarefasFeitas,
    required this.habitosEsperados,
    required this.habitosCumpridos,
    required this.score,
  });

  factory SemanaCiclo.fromJson(Map<String, dynamic> j) => SemanaCiclo(
    semana: _int(j['semana']),
    inicio: _date(j['inicio']),
    fim: _date(j['fim']),
    futura: j['futura'] == true,
    atual: j['atual'] == true,
    tarefasPlanejadas: _int(j['tarefasPlanejadas']),
    tarefasFeitas: _int(j['tarefasFeitas']),
    habitosEsperados: _int(j['habitosEsperados']),
    habitosCumpridos: _int(j['habitosCumpridos']),
    score: _intN(j['score']),
  );
}

typedef ProjetoCicloRef = ({String id, String titulo, String? icone, String status, bool foco});

class CicloDetalhe {
  final Ciclo ciclo;
  final List<SemanaCiclo> semanas;
  final List<Meta> metas;
  final List<ProjetoCicloRef> projetos;
  final List<ProjetoCicloRef> projetosDisponiveis;
  final int? progressoMetas;

  const CicloDetalhe(
    this.ciclo,
    this.semanas,
    this.metas,
    this.projetos,
    this.projetosDisponiveis,
    this.progressoMetas,
  );

  factory CicloDetalhe.fromJson(Map<String, dynamic> j) {
    List<ProjetoCicloRef> refs(dynamic v) => [
      for (final p in _lista(v))
        (
          id: p['_id'] as String,
          titulo: (p['titulo'] as String?) ?? '',
          icone: p['icone'] as String?,
          status: (p['status'] as String?) ?? '',
          foco: p['foco'] == true,
        ),
    ];
    return CicloDetalhe(
      Ciclo.fromJson(_map(j['ciclo'])),
      _lista(j['semanas']).map(SemanaCiclo.fromJson).toList(),
      _lista(j['metas']).map(Meta.fromJson).toList(),
      refs(j['projetos']),
      refs(j['projetosDisponiveis']),
      _intN(j['progressoMetas']),
    );
  }
}

// ── Segundo Cérebro (app Cérebro) ──

enum CategoriaPara {
  inbox('inbox', 'Caixa de entrada', '📥'),
  projeto('projeto', 'Projetos', '🚀'),
  area('area', 'Áreas', '🏛️'),
  recurso('recurso', 'Recursos', '📚'),
  arquivo('arquivo', 'Arquivo', '🗄️');

  final String api;
  final String label;
  final String emoji;
  const CategoriaPara(this.api, this.label, this.emoji);

  static CategoriaPara fromApi(String? v) => values.firstWhere((c) => c.api == v, orElse: () => CategoriaPara.inbox);
}

class NotaCerebro {
  final String id;
  final String? titulo;
  final String texto;
  final CategoriaPara para;
  final List<String> tags;
  final bool fixada;
  final String? refTipo;
  final String? refId;
  final String? refTitulo;
  final DateTime? atualizada;

  const NotaCerebro({
    required this.id,
    required this.titulo,
    required this.texto,
    required this.para,
    required this.tags,
    required this.fixada,
    required this.refTipo,
    required this.refId,
    required this.refTitulo,
    required this.atualizada,
  });

  factory NotaCerebro.fromJson(Map<String, dynamic> j) => NotaCerebro(
    id: j['_id'] as String,
    titulo: j['titulo'] as String?,
    texto: (j['texto'] as String?) ?? '',
    para: CategoriaPara.fromApi(j['para'] as String?),
    tags: _strs(j['tags']),
    fixada: j['fixada'] == true,
    refTipo: j['refTipo'] as String?,
    refId: j['refId'] as String?,
    refTitulo: j['refTitulo'] as String?,
    atualizada: _date(j['updatedAt']),
  );
}

class NotasDados {
  final List<NotaCerebro> notas;
  final List<String> tags;
  const NotasDados(this.notas, this.tags);

  factory NotasDados.fromJson(Map<String, dynamic> j) =>
      NotasDados(_lista(j['notas']).map(NotaCerebro.fromJson).toList(), _strs(j['tags']));
}

class LivroCerebro {
  final String id;
  final String titulo;
  final String? autor;
  final String status;
  final int progresso;
  const LivroCerebro(this.id, this.titulo, this.autor, this.status, this.progresso);

  factory LivroCerebro.fromJson(Map<String, dynamic> j) => LivroCerebro(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    j['autor'] as String?,
    (j['status'] as String?) ?? 'quero_ler',
    _int(j['progresso']),
  );
}

class BibliotecaCerebro {
  final List<LivroCerebro> livros;
  final int lendo;
  final int lidosNoAno;
  final int total;
  const BibliotecaCerebro(this.livros, this.lendo, this.lidosNoAno, this.total);

  factory BibliotecaCerebro.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumo']);
    return BibliotecaCerebro(
      _lista(j['livros']).map(LivroCerebro.fromJson).toList(),
      _int(r['lendo']),
      _int(r['lidosNoAno']),
      _int(r['total']),
    );
  }
}
