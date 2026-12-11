/// Sistema Triforce — as 3 Forças (Alinhamento & Significado · Foco Seletivo · Motivação Autônoma),
/// os 3 inimigos (ansiedade, estresse, procrastinação), energia, tribo e Lista do Não.
/// Calculado em `alinhamento_triforce_routes.js`.
library;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
double? _dbl(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
DateTime? _date(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

class Forca {
  final String chave;
  final String titulo;
  final String emoji;
  final String combate;
  final int score;
  final String nivel;
  final List<String> detalhes;

  const Forca({
    required this.chave,
    required this.titulo,
    required this.emoji,
    required this.combate,
    required this.score,
    required this.nivel,
    required this.detalhes,
  });

  factory Forca.fromJson(Map<String, dynamic> j) => Forca(
    chave: (j['chave'] as String?) ?? '',
    titulo: (j['titulo'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '',
    combate: (j['combate'] as String?) ?? '',
    score: _int(j['score']),
    nivel: (j['nivel'] as String?) ?? '',
    detalhes: [for (final d in (j['detalhes'] as List?) ?? const []) d.toString()],
  );
}

/// Média semanal dos 3 inimigos (1 = baixo … 5 = alto), a partir das revisões.
class SemanaInimigos {
  final DateTime? semana;
  final double? ansiedade;
  final double? estresse;
  final double? procrastinacao;
  final double? nota;
  const SemanaInimigos(this.semana, this.ansiedade, this.estresse, this.procrastinacao, this.nota);

  factory SemanaInimigos.fromJson(Map<String, dynamic> j) => SemanaInimigos(
    _date(j['semana']),
    _dbl(j['ansiedade']),
    _dbl(j['estresse']),
    _dbl(j['procrastinacao']),
    _dbl(j['nota']),
  );
}

class TarefaTravada {
  final String id;
  final String titulo;
  final int adiamentos;
  final String? trava;
  final String? primeiroPasso;
  final String? sugestao;
  final String? linkCerebro;
  const TarefaTravada(
    this.id,
    this.titulo,
    this.adiamentos,
    this.trava,
    this.primeiroPasso,
    this.sugestao, {
    this.linkCerebro,
  });

  factory TarefaTravada.fromJson(Map<String, dynamic> j) => TarefaTravada(
    j['_id'] as String,
    (j['titulo'] as String?) ?? '',
    _int(j['adiamentos']),
    j['trava'] as String?,
    j['primeiroPasso'] as String?,
    j['sugestao'] as String?,
    linkCerebro: j['linkCerebro'] as String?,
  );
}

class SugestaoEnergia {
  final String alvo;
  final String mensagem;
  final List<({String id, String titulo})> tarefas;
  const SugestaoEnergia(this.alvo, this.mensagem, this.tarefas);

  static SugestaoEnergia? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = _map(v);
    return SugestaoEnergia((j['alvo'] as String?) ?? 'media', (j['mensagem'] as String?) ?? '', [
      for (final t in _lista(j['tarefas'])) (id: t['_id'] as String, titulo: (t['titulo'] as String?) ?? ''),
    ]);
  }
}

class TedTempo {
  final int capacidadeMin;
  final int cargaHojeMin;
  final int executadoHojeMin;
  final String status;
  final String rotulo;
  const TedTempo({
    required this.capacidadeMin,
    required this.cargaHojeMin,
    required this.executadoHojeMin,
    required this.status,
    required this.rotulo,
  });

  factory TedTempo.fromJson(Map<String, dynamic> j) => TedTempo(
    capacidadeMin: _int(j['capacidadeMin']),
    cargaHojeMin: _int(j['cargaHojeMin']),
    executadoHojeMin: _int(j['executadoHojeMin']),
    status: (j['status'] as String?) ?? 'normal',
    rotulo: (j['rotulo'] as String?) ?? '',
  );
}

class TedEnergia {
  final int? nivel;
  final String rotulo;
  const TedEnergia({required this.nivel, required this.rotulo});

  factory TedEnergia.fromJson(Map<String, dynamic> j) => TedEnergia(
    nivel: j['nivel'] == null ? null : _int(j['nivel']),
    rotulo: (j['rotulo'] as String?) ?? '',
  );
}

class TedDinheiro {
  final int? score;
  final int? comprometimentoPct;
  final int contasAtrasadas;
  final String? alerta;
  const TedDinheiro({
    required this.score,
    required this.comprometimentoPct,
    required this.contasAtrasadas,
    required this.alerta,
  });

  factory TedDinheiro.fromJson(Map<String, dynamic> j) => TedDinheiro(
    score: j['score'] == null ? null : _int(j['score']),
    comprometimentoPct: j['comprometimentoPct'] == null ? null : _int(j['comprometimentoPct']),
    contasAtrasadas: _int(j['atrasadas']),
    alerta: j['alerta'] as String?,
  );
}

class TedResumo {
  final TedTempo tempo;
  final TedEnergia energia;
  final TedDinheiro dinheiro;
  const TedResumo({required this.tempo, required this.energia, required this.dinheiro});

  factory TedResumo.fromJson(Map<String, dynamic> j) => TedResumo(
    tempo: TedTempo.fromJson(_map(j['tempo'])),
    energia: TedEnergia.fromJson(_map(j['energia'])),
    dinheiro: TedDinheiro.fromJson(_map(j['dinheiro'])),
  );
}

class PainelTriforce {
  final int triforce;
  final List<Forca> forcas;
  final String fraca;
  final String conselho;
  final SemanaInimigos? inimigosAtual;
  final Map<String, double?> tendencia;
  final List<SemanaInimigos> historico;
  final int? energiaHoje;
  final SugestaoEnergia? sugestaoEnergia;
  final List<TarefaTravada> travadas;
  final Map<String, String> sugestoesTrava;
  final TedResumo? ted;

  const PainelTriforce({
    required this.triforce,
    required this.forcas,
    required this.fraca,
    required this.conselho,
    required this.inimigosAtual,
    required this.tendencia,
    required this.historico,
    required this.energiaHoje,
    required this.sugestaoEnergia,
    required this.travadas,
    required this.sugestoesTrava,
    this.ted,
  });

  Forca? forca(String chave) {
    for (final f in forcas) {
      if (f.chave == chave) return f;
    }
    return null;
  }

  factory PainelTriforce.fromJson(Map<String, dynamic> j) {
    final ini = _map(j['inimigos']);
    final tend = _map(ini['tendencia']);
    return PainelTriforce(
      triforce: _int(j['triforce']),
      forcas: _lista(j['forcas']).map(Forca.fromJson).toList(),
      fraca: (j['fraca'] as String?) ?? '',
      conselho: (j['conselho'] as String?) ?? '',
      inimigosAtual: ini['atual'] is Map ? SemanaInimigos.fromJson(_map(ini['atual'])) : null,
      tendencia: {for (final e in tend.entries) e.key: _dbl(e.value)},
      historico: _lista(ini['historico']).map(SemanaInimigos.fromJson).toList(),
      energiaHoje: j['energiaHoje'] == null ? null : _int(j['energiaHoje']),
      sugestaoEnergia: SugestaoEnergia.fromJson(j['sugestaoEnergia']),
      travadas: _lista(j['travadas']).map(TarefaTravada.fromJson).toList(),
      sugestoesTrava: {for (final e in _map(j['sugestoesTrava']).entries) e.key: e.value.toString()},
      ted: j['ted'] is Map ? TedResumo.fromJson(_map(j['ted'])) : null,
    );
  }
}

/// O que trava uma tarefa adiada (anti-procrastinação).
enum TravaTarefa {
  clareza('clareza', 'Falta clareza', '🌫️'),
  tamanho('tamanho', 'É grande demais', '🏔️'),
  medo('medo', 'Medo / perfeccionismo', '😰'),
  energia('energia', 'Sem energia', '🪫'),
  capacidade('capacidade', 'Não me sinto capaz', '🧠'),
  outro('outro', 'Outro motivo', '❓');

  final String api;
  final String label;
  final String emoji;
  const TravaTarefa(this.api, this.label, this.emoji);

  static TravaTarefa? fromApi(String? v) {
    for (final t in values) {
      if (t.api == v) return t;
    }
    return null;
  }
}

/// Sugestão anti-procrastinação para cada causa de trava.
const kSugestaoTrava = {
  TravaTarefa.clareza: 'Escreva o resultado esperado e um primeiro passo concreto de 5 minutos.',
  TravaTarefa.tamanho: 'Quebre em tarefas de até 30 minutos — crie as partes dentro da batalha.',
  TravaTarefa.medo: 'Faça a versão feia em 5 minutos. Rascunho primeiro, perfeição depois.',
  TravaTarefa.energia: 'Mova para o seu bloco de maior energia ou faça só o primeiro passo agora.',
  TravaTarefa.capacidade:
      'Falta de competência é a raiz: ligue a tarefa a uma habilidade e estude 25 minutos antes de começar.',
  TravaTarefa.outro: 'Pergunte: qual é a menor ação que move isso hoje?',
};

/// Energia que a tarefa exige.
enum EnergiaTarefa {
  alta('alta', 'Alta energia', '⚡'),
  media('media', 'Média energia', '🔋'),
  baixa('baixa', 'Baixa energia', '🪫');

  final String api;
  final String label;
  final String emoji;
  const EnergiaTarefa(this.api, this.label, this.emoji);

  static EnergiaTarefa? fromApi(String? v) {
    for (final e in values) {
      if (e.api == v) return e;
    }
    return null;
  }
}

class Parceiro {
  final String id;
  final String nome;
  final String? email;
  final String? papel;
  final bool ativo;
  final DateTime? ultimoEnvio;
  const Parceiro(this.id, this.nome, this.email, this.papel, this.ativo, this.ultimoEnvio);

  factory Parceiro.fromJson(Map<String, dynamic> j) => Parceiro(
    j['_id'] as String,
    (j['nome'] as String?) ?? '',
    j['email'] as String?,
    j['papel'] as String?,
    j['ativo'] != false,
    _date(j['ultimoEnvio']),
  );
}

class ItemNao {
  final String id;
  final String texto;
  final String? motivo;
  final DateTime? revisitarEm;
  const ItemNao(this.id, this.texto, this.motivo, this.revisitarEm);

  factory ItemNao.fromJson(Map<String, dynamic> j) =>
      ItemNao(j['_id'] as String, (j['texto'] as String?) ?? '', j['motivo'] as String?, _date(j['revisitarEm']));
}

typedef ResumoParceiro = ({String assunto, String texto});

List<Parceiro> parceirosFromJson(dynamic res) => _lista(_map(res)['parceiros']).map(Parceiro.fromJson).toList();
List<ItemNao> listaNaoFromJson(dynamic res) => _lista(_map(res)['itens']).map(ItemNao.fromJson).toList();

// ── 🌟 Lei da Atração & Declarações de Poder (Triforce) ──

class DeclaracaoItem {
  final String id;
  final String titulo;
  final String tipo;
  final String texto;
  final int nivelDesejo;
  final String? ultimaRecitacao;
  final bool recitadoHoje;
  final int streakDias;
  final bool ativo;
  final int ordem;

  const DeclaracaoItem({
    required this.id,
    required this.titulo,
    required this.tipo,
    required this.texto,
    required this.nivelDesejo,
    this.ultimaRecitacao,
    required this.recitadoHoje,
    required this.streakDias,
    required this.ativo,
    required this.ordem,
  });

  factory DeclaracaoItem.fromJson(Map<String, dynamic> j) => DeclaracaoItem(
    id: (j['id'] ?? j['_id'] ?? '') as String,
    titulo: (j['titulo'] as String?) ?? 'Declaração',
    tipo: (j['tipo'] as String?) ?? 'declaracao',
    texto: (j['texto'] as String?) ?? '',
    nivelDesejo: (j['nivelDesejo'] as num?)?.toInt() ?? 3,
    ultimaRecitacao: j['ultimaRecitacao'] as String?,
    recitadoHoje: j['recitadoHoje'] == true,
    streakDias: (j['streakDias'] as num?)?.toInt() ?? 0,
    ativo: j['ativo'] != false,
    ordem: (j['ordem'] as num?)?.toInt() ?? 0,
  );
}

class LeiAtracaoComparativoItem {
  final String rotulo;
  final String emoji;
  final String definicao;
  final String exemplo;
  final String vozInterna;
  final String efeito;

  const LeiAtracaoComparativoItem({
    required this.rotulo,
    required this.emoji,
    required this.definicao,
    required this.exemplo,
    required this.vozInterna,
    required this.efeito,
  });

  factory LeiAtracaoComparativoItem.fromJson(Map<String, dynamic> j) => LeiAtracaoComparativoItem(
    rotulo: (j['rotulo'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '',
    definicao: (j['definicao'] as String?) ?? '',
    exemplo: (j['exemplo'] as String?) ?? '',
    vozInterna: (j['vozInterna'] as String?) ?? '',
    efeito: (j['efeito'] as String?) ?? '',
  );
}

class LeiAtracaoNivelRiqueza {
  final int nivel;
  final String rotulo;
  final String emoji;
  final String postura;
  final String significado;
  final String explicacao;
  final String? badge;
  final bool allIn;

  const LeiAtracaoNivelRiqueza({
    required this.nivel,
    required this.rotulo,
    required this.emoji,
    required this.postura,
    required this.significado,
    required this.explicacao,
    this.badge,
    required this.allIn,
  });

  factory LeiAtracaoNivelRiqueza.fromJson(Map<String, dynamic> j) => LeiAtracaoNivelRiqueza(
    nivel: (j['nivel'] as num?)?.toInt() ?? 1,
    rotulo: (j['rotulo'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '',
    postura: (j['postura'] as String?) ?? '',
    significado: (j['significado'] as String?) ?? '',
    explicacao: (j['explicacao'] as String?) ?? '',
    badge: j['badge'] as String?,
    allIn: j['allIn'] == true,
  );
}

class PassoManifestacao {
  final String sigla;
  final String nome;
  final String seta;
  final String icone;

  const PassoManifestacao({
    required this.sigla,
    required this.nome,
    required this.seta,
    required this.icone,
  });

  factory PassoManifestacao.fromJson(Map<String, dynamic> j) => PassoManifestacao(
    sigla: (j['sigla'] as String?) ?? '',
    nome: (j['nome'] as String?) ?? '',
    seta: (j['seta'] as String?) ?? '',
    icone: (j['icone'] as String?) ?? '',
  );
}

class ProcessoManifestacao {
  final String formula;
  final String titulo;
  final String lema;
  final String modeloFinanceiro;
  final List<PassoManifestacao> passos;

  const ProcessoManifestacao({
    required this.formula,
    required this.titulo,
    required this.lema,
    required this.modeloFinanceiro,
    required this.passos,
  });

  factory ProcessoManifestacao.fromJson(Map<String, dynamic> j) => ProcessoManifestacao(
    formula: (j['formula'] as String?) ?? 'P-S-A = R',
    titulo: (j['titulo'] as String?) ?? 'O Processo de Manifestação: P-S-A = R 🧠',
    lema: (j['lema'] as String?) ?? 'Mude como pensa, que teu resultado com certeza será diferente.',
    modeloFinanceiro: (j['modeloFinanceiro'] as String?) ?? '',
    passos: [
      for (final p in (j['passos'] as List?) ?? const [])
        PassoManifestacao.fromJson(_map(p)),
    ],
  );
}

class CategoriaDinheiro {
  final String tipo;
  final String titulo;
  final String emoji;
  final String potencial;
  final String regra;
  final String acao;
  final String cor;

  const CategoriaDinheiro({
    required this.tipo,
    required this.titulo,
    required this.emoji,
    required this.potencial,
    required this.regra,
    required this.acao,
    required this.cor,
  });

  factory CategoriaDinheiro.fromJson(Map<String, dynamic> j) => CategoriaDinheiro(
    tipo: (j['tipo'] as String?) ?? '',
    titulo: (j['titulo'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '',
    potencial: (j['potencial'] as String?) ?? '',
    regra: (j['regra'] as String?) ?? '',
    acao: (j['acao'] as String?) ?? '',
    cor: (j['cor'] as String?) ?? '#8B5CF6',
  );
}

class ManifestoLiberdade {
  final String titulo;
  final String textoPrincipal;
  final String pactoTempoVida;
  final String focoFiltro;
  final String exercitoSoldados;
  final List<CategoriaDinheiro> categoriasDinheiro;

  const ManifestoLiberdade({
    required this.titulo,
    required this.textoPrincipal,
    required this.pactoTempoVida,
    required this.focoFiltro,
    required this.exercitoSoldados,
    required this.categoriasDinheiro,
  });

  factory ManifestoLiberdade.fromJson(Map<String, dynamic> j) => ManifestoLiberdade(
    titulo: (j['titulo'] as String?) ?? 'Manifesto da Liberdade Financeira',
    textoPrincipal: (j['textoPrincipal'] as String?) ?? '',
    pactoTempoVida: (j['pactoTempoVida'] as String?) ?? '',
    focoFiltro: (j['focoFiltro'] as String?) ?? '',
    exercitoSoldados: (j['exercitoSoldados'] as String?) ?? '',
    categoriasDinheiro: [
      for (final c in (j['categoriasDinheiro'] as List?) ?? const [])
        CategoriaDinheiro.fromJson(_map(c)),
    ],
  );
}

class LeiAtracaoDados {
  final String hoje;
  final int totalRecitadasHoje;
  final int totalDeclaracoes;
  final int maiorStreak;
  final String citacaoMagna;
  final LeiAtracaoComparativoItem afirmacao;
  final LeiAtracaoComparativoItem declaracao;
  final List<LeiAtracaoNivelRiqueza> niveisRiqueza;
  final List<DeclaracaoItem> declaracoes;
  final ProcessoManifestacao processoManifestacao;
  final ManifestoLiberdade manifestoLiberdade;
  final ModeloDinheiroDados? modeloDinheiro;

  const LeiAtracaoDados({
    required this.hoje,
    required this.totalRecitadasHoje,
    required this.totalDeclaracoes,
    required this.maiorStreak,
    required this.citacaoMagna,
    required this.afirmacao,
    required this.declaracao,
    required this.niveisRiqueza,
    required this.declaracoes,
    required this.processoManifestacao,
    required this.manifestoLiberdade,
    this.modeloDinheiro,
  });

  factory LeiAtracaoDados.fromJson(Map<String, dynamic> j) {
    final comp = _map(j['comparativo']);
    return LeiAtracaoDados(
      hoje: (j['hoje'] as String?) ?? '',
      totalRecitadasHoje: (j['totalRecitadasHoje'] as num?)?.toInt() ?? 0,
      totalDeclaracoes: (j['totalDeclaracoes'] as num?)?.toInt() ?? 0,
      maiorStreak: (j['maiorStreak'] as num?)?.toInt() ?? 0,
      citacaoMagna: (j['citacaoMagna'] as String?) ??
          'A definição de comprometer-se é: dedicar-se incondicionalmente. A palavra-chave é: incondicionalmente.',
      afirmacao: LeiAtracaoComparativoItem.fromJson(_map(comp['afirmacao'])),
      declaracao: LeiAtracaoComparativoItem.fromJson(_map(comp['declaracao'])),
      niveisRiqueza: [
        for (final n in (j['niveisRiqueza'] as List?) ?? const [])
          LeiAtracaoNivelRiqueza.fromJson(_map(n)),
      ],
      declaracoes: [
        for (final d in (j['declaracoes'] as List?) ?? const [])
          DeclaracaoItem.fromJson(_map(d)),
      ],
      processoManifestacao: ProcessoManifestacao.fromJson(_map(j['processoManifestacao'])),
      manifestoLiberdade: ManifestoLiberdade.fromJson(_map(j['manifestoLiberdade'])),
      modeloDinheiro: j['modeloDinheiro'] != null
          ? ModeloDinheiroDados.fromJson(_map(j['modeloDinheiro']))
          : null,
    );
  }
}

// ── Modelo de Dinheiro / Framework de Liberdade (@gurisonhador) ──

class ModeloDinheiroRegraDeTres {
  final String label;
  final String pct;

  const ModeloDinheiroRegraDeTres({required this.label, required this.pct});

  factory ModeloDinheiroRegraDeTres.fromJson(Map<String, dynamic> j) => ModeloDinheiroRegraDeTres(
    label: (j['label'] as String?) ?? '',
    pct: (j['pct'] as String?) ?? '',
  );
}

class ModeloDinheiroExemplo {
  final double custoAnual;
  final double lifestyleMensal;
  final double patrimonioLiquido;
  final String texto;

  const ModeloDinheiroExemplo({
    required this.custoAnual,
    required this.lifestyleMensal,
    required this.patrimonioLiquido,
    required this.texto,
  });

  factory ModeloDinheiroExemplo.fromJson(Map<String, dynamic> j) => ModeloDinheiroExemplo(
    custoAnual: (j['custoAnual'] as num?)?.toDouble() ?? 0.0,
    lifestyleMensal: (j['lifestyleMensal'] as num?)?.toDouble() ?? 0.0,
    patrimonioLiquido: (j['patrimonioLiquido'] as num?)?.toDouble() ?? 0.0,
    texto: (j['texto'] as String?) ?? '',
  );
}

class ModeloDinheiroFormula {
  final String formulaTexto;
  final List<ModeloDinheiroRegraDeTres> regraDeTres;
  final ModeloDinheiroExemplo exemplo;

  const ModeloDinheiroFormula({
    required this.formulaTexto,
    required this.regraDeTres,
    required this.exemplo,
  });

  factory ModeloDinheiroFormula.fromJson(Map<String, dynamic> j) => ModeloDinheiroFormula(
    formulaTexto: (j['formulaTexto'] as String?) ?? '',
    regraDeTres: [
      for (final r in (j['regraDeTres'] as List?) ?? const [])
        ModeloDinheiroRegraDeTres.fromJson(_map(r)),
    ],
    exemplo: ModeloDinheiroExemplo.fromJson(_map(j['exemploImagem'])),
  );
}

class DoisSistemasItem {
  final String id;
  final String titulo;
  final String emoji;
  final String badge;
  final String tipo;
  final String subtitulo;
  final String descricao;
  final String meta;
  final String cor;

  const DoisSistemasItem({
    required this.id,
    required this.titulo,
    required this.emoji,
    required this.badge,
    required this.tipo,
    required this.subtitulo,
    required this.descricao,
    required this.meta,
    required this.cor,
  });

  factory DoisSistemasItem.fromJson(Map<String, dynamic> j) => DoisSistemasItem(
    id: (j['id'] as String?) ?? '',
    titulo: (j['titulo'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '',
    badge: (j['badge'] as String?) ?? '',
    tipo: (j['tipo'] as String?) ?? '',
    subtitulo: (j['subtitulo'] as String?) ?? '',
    descricao: (j['descricao'] as String?) ?? '',
    meta: (j['meta'] as String?) ?? '',
    cor: (j['cor'] as String?) ?? '#10B981',
  );
}

class QuatroPilaresItem {
  final int numero;
  final String nome;
  final String emoji;
  final String conceito;
  final String descricao;
  final String focoAcao;
  final String cor;

  const QuatroPilaresItem({
    required this.numero,
    required this.nome,
    required this.emoji,
    required this.conceito,
    required this.descricao,
    required this.focoAcao,
    required this.cor,
  });

  factory QuatroPilaresItem.fromJson(Map<String, dynamic> j) => QuatroPilaresItem(
    numero: (j['numero'] as num?)?.toInt() ?? 0,
    nome: (j['nome'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '',
    conceito: (j['conceito'] as String?) ?? '',
    descricao: (j['descricao'] as String?) ?? '',
    focoAcao: (j['focoAcao'] as String?) ?? '',
    cor: (j['cor'] as String?) ?? '#F5C542',
  );
}

class ModeloDinheiroDados {
  final String titulo;
  final String autor;
  final String perguntaCentral;
  final double lifestyleIdealMensal;
  final bool automaticoFinanceiro;
  final double taxaLiberdadePct;
  final double custoVidaAnual;
  final double patrimonioAlvo;
  final double patrimonioAtual;
  final double progressoPct;
  final double faltamParaLiberdade;
  final double rendaPassivaMensalAtual;
  final double coberturaLifestylePct;
  final double totalContas;
  final double totalInvestidoContas;
  final double totalAportes;
  final ModeloDinheiroFormula resumoFormula;
  final List<DoisSistemasItem> doisSistemas;
  final List<QuatroPilaresItem> quatroPilares;

  const ModeloDinheiroDados({
    required this.titulo,
    required this.autor,
    required this.perguntaCentral,
    required this.lifestyleIdealMensal,
    this.automaticoFinanceiro = true,
    required this.taxaLiberdadePct,
    required this.custoVidaAnual,
    required this.patrimonioAlvo,
    required this.patrimonioAtual,
    required this.progressoPct,
    required this.faltamParaLiberdade,
    required this.rendaPassivaMensalAtual,
    required this.coberturaLifestylePct,
    required this.totalContas,
    required this.totalInvestidoContas,
    required this.totalAportes,
    required this.resumoFormula,
    required this.doisSistemas,
    required this.quatroPilares,
  });

  factory ModeloDinheiroDados.fromJson(Map<String, dynamic> j) => ModeloDinheiroDados(
    titulo: (j['titulo'] as String?) ?? 'Modelo de Dinheiro',
    autor: (j['autor'] as String?) ?? '@gurisonhador',
    perguntaCentral: (j['perguntaCentral'] as String?) ?? 'Qual é o valor da minha liberdade?',
    lifestyleIdealMensal: (j['lifestyleIdealMensal'] as num?)?.toDouble() ?? 10000.0,
    automaticoFinanceiro: j['automaticoFinanceiro'] != false,
    taxaLiberdadePct: (j['taxaLiberdadePct'] as num?)?.toDouble() ?? 13.0,
    custoVidaAnual: (j['custoVidaAnual'] as num?)?.toDouble() ?? 120000.0,
    patrimonioAlvo: (j['patrimonioAlvo'] as num?)?.toDouble() ?? 923000.0,
    patrimonioAtual: (j['patrimonioAtual'] as num?)?.toDouble() ?? 0.0,
    progressoPct: (j['progressoPct'] as num?)?.toDouble() ?? 0.0,
    faltamParaLiberdade: (j['faltamParaLiberdade'] as num?)?.toDouble() ?? 0.0,
    rendaPassivaMensalAtual: (j['rendaPassivaMensalAtual'] as num?)?.toDouble() ?? 0.0,
    coberturaLifestylePct: (j['coberturaLifestylePct'] as num?)?.toDouble() ?? 0.0,
    totalContas: (j['totalContas'] as num?)?.toDouble() ?? 0.0,
    totalInvestidoContas: (j['totalInvestidoContas'] as num?)?.toDouble() ?? 0.0,
    totalAportes: (j['totalAportes'] as num?)?.toDouble() ?? 0.0,
    resumoFormula: ModeloDinheiroFormula.fromJson(_map(j['resumoFormula'])),
    doisSistemas: [
      for (final s in (j['doisSistemas'] as List?) ?? const [])
        DoisSistemasItem.fromJson(_map(s)),
    ],
    quatroPilares: [
      for (final p in (j['quatroPilares'] as List?) ?? const [])
        QuatroPilaresItem.fromJson(_map(p)),
    ],
  );
}

// ── Framework de Decisão Financeira (@gurisonhador) ──

class PontoCurvaProjecao {
  final int ano;
  final double jurosCompostos;
  final double inflacao;
  final double diferencaReal;

  const PontoCurvaProjecao({
    required this.ano,
    required this.jurosCompostos,
    required this.inflacao,
    required this.diferencaReal,
  });

  factory PontoCurvaProjecao.fromJson(Map<String, dynamic> j) => PontoCurvaProjecao(
    ano: (j['ano'] as num?)?.toInt() ?? 0,
    jurosCompostos: (j['jurosCompostos'] as num?)?.toDouble() ?? 0.0,
    inflacao: (j['inflacao'] as num?)?.toDouble() ?? 0.0,
    diferencaReal: (j['diferencaReal'] as num?)?.toDouble() ?? 0.0,
  );
}

class ResumoInflacaoDados {
  final String titulo;
  final String lema;
  final String observacao;
  final double taxaJurosUtilizada;
  final double taxaInflacaoMedia;
  final List<PontoCurvaProjecao> curvaProjecao;

  const ResumoInflacaoDados({
    required this.titulo,
    required this.lema,
    required this.observacao,
    required this.taxaJurosUtilizada,
    required this.taxaInflacaoMedia,
    required this.curvaProjecao,
  });

  factory ResumoInflacaoDados.fromJson(Map<String, dynamic> j) => ResumoInflacaoDados(
    titulo: (j['titulo'] as String?) ?? 'Efeito dos Juros Compostos vs. Inflação',
    lema: (j['lema'] as String?) ?? 'Seu dinheiro deve superar a inflação',
    observacao: (j['observacao'] as String?) ?? 'A inflação não cresce exponencialmente',
    taxaJurosUtilizada: (j['taxaJurosUtilizada'] as num?)?.toDouble() ?? 13.0,
    taxaInflacaoMedia: (j['taxaInflacaoMedia'] as num?)?.toDouble() ?? 4.5,
    curvaProjecao: [
      for (final p in (j['curvaProjecao'] as List?) ?? const [])
        PontoCurvaProjecao.fromJson(_map(p)),
    ],
  );
}

class RegraLongoPrazoDados {
  final String texto;
  final double taxaPoupancaPct;
  final double valorEconomiaPorReal;

  const RegraLongoPrazoDados({
    required this.texto,
    required this.taxaPoupancaPct,
    required this.valorEconomiaPorReal,
  });

  factory RegraLongoPrazoDados.fromJson(Map<String, dynamic> j) => RegraLongoPrazoDados(
    texto: (j['texto'] as String?) ?? 'Pensar em longo prazo: A cada 1 real economize R\$ 0,30',
    taxaPoupancaPct: (j['taxaPoupancaPct'] as num?)?.toDouble() ?? 30.0,
    valorEconomiaPorReal: (j['valorEconomiaPorReal'] as num?)?.toDouble() ?? 0.30,
  );
}

class CategoriaDecisaoItem {
  final String id;
  final String nome;
  final String rotulo;
  final String emoji;
  final String cor;
  final String descricao;
  final String impactoTempo;
  final String regra;

  const CategoriaDecisaoItem({
    required this.id,
    required this.nome,
    required this.rotulo,
    required this.emoji,
    required this.cor,
    required this.descricao,
    required this.impactoTempo,
    required this.regra,
  });

  factory CategoriaDecisaoItem.fromJson(Map<String, dynamic> j) => CategoriaDecisaoItem(
    id: (j['id'] as String?) ?? '',
    nome: (j['nome'] as String?) ?? '',
    rotulo: (j['rotulo'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '',
    cor: (j['cor'] as String?) ?? '#10B981',
    descricao: (j['descricao'] as String?) ?? '',
    impactoTempo: (j['impactoTempo'] as String?) ?? '',
    regra: (j['regra'] as String?) ?? '',
  );
}

class CombinacaoDeOuroItem {
  final String tipo;
  final String tag;
  final String titulo;
  final String emoji;
  final String cor;
  final String descricao;
  final String exemplo;

  const CombinacaoDeOuroItem({
    required this.tipo,
    required this.tag,
    required this.titulo,
    required this.emoji,
    required this.cor,
    required this.descricao,
    required this.exemplo,
  });

  factory CombinacaoDeOuroItem.fromJson(Map<String, dynamic> j) => CombinacaoDeOuroItem(
    tipo: (j['tipo'] as String?) ?? '',
    tag: (j['tag'] as String?) ?? '',
    titulo: (j['titulo'] as String?) ?? '',
    emoji: (j['emoji'] as String?) ?? '',
    cor: (j['cor'] as String?) ?? '#06B6D4',
    descricao: (j['descricao'] as String?) ?? '',
    exemplo: (j['exemplo'] as String?) ?? '',
  );
}

class DecisaoFinanceiraDados {
  final String titulo;
  final String autor;
  final String emoji;
  final RegraLongoPrazoDados regraLongoPrazo;
  final String citacaoMagna;
  final ResumoInflacaoDados resumoInflacao;
  final List<CategoriaDecisaoItem> categorias;
  final List<CombinacaoDeOuroItem> combinacoesDeOuro;

  const DecisaoFinanceiraDados({
    required this.titulo,
    required this.autor,
    required this.emoji,
    required this.regraLongoPrazo,
    required this.citacaoMagna,
    required this.resumoInflacao,
    required this.categorias,
    required this.combinacoesDeOuro,
  });

  factory DecisaoFinanceiraDados.fromJson(Map<String, dynamic> j) => DecisaoFinanceiraDados(
    titulo: (j['titulo'] as String?) ?? 'Framework de Decisão Financeira',
    autor: (j['autor'] as String?) ?? '@gurisonhador',
    emoji: (j['emoji'] as String?) ?? '🧠💰',
    regraLongoPrazo: RegraLongoPrazoDados.fromJson(_map(j['regraLongoPrazo'])),
    citacaoMagna: (j['citacaoMagna'] as String?) ??
        'Para lidar com R\$ 1 milhão você precisa aprender a gerenciar R\$ 1',
    resumoInflacao: ResumoInflacaoDados.fromJson(_map(j['resumoInflacao'])),
    categorias: [
      for (final c in (j['categorias'] as List?) ?? const [])
        CategoriaDecisaoItem.fromJson(_map(c)),
    ],
    combinacoesDeOuro: [
      for (final cb in (j['combinacoesDeOuro'] as List?) ?? const [])
        CombinacaoDeOuroItem.fromJson(_map(cb)),
    ],
  );
}

class ProjecaoItem {
  final String prazo;
  final int anos;
  final double jurosCompostos;
  final double inflacao;

  const ProjecaoItem({
    required this.prazo,
    required this.anos,
    required this.jurosCompostos,
    required this.inflacao,
  });

  factory ProjecaoItem.fromJson(Map<String, dynamic> j) => ProjecaoItem(
    prazo: (j['prazo'] as String?) ?? '',
    anos: (j['anos'] as num?)?.toInt() ?? 0,
    jurosCompostos: (j['jurosCompostos'] as num?)?.toDouble() ?? 0.0,
    inflacao: (j['inflacao'] as num?)?.toDouble() ?? 0.0,
  );
}

class ResultadoSimulacaoCompra {
  final double valorCompra;
  final double economiaRecomendada;
  final String regra;
  final List<ProjecaoItem> projecoes;

  const ResultadoSimulacaoCompra({
    required this.valorCompra,
    required this.economiaRecomendada,
    required this.regra,
    required this.projecoes,
  });

  factory ResultadoSimulacaoCompra.fromJson(Map<String, dynamic> j) => ResultadoSimulacaoCompra(
    valorCompra: (j['valorCompra'] as num?)?.toDouble() ?? 0.0,
    economiaRecomendada: (j['economiaRecomendada'] as num?)?.toDouble() ?? 0.0,
    regra: (j['regra'] as String?) ?? 'A cada 1 real economize R\$ 0,30',
    projecoes: [
      for (final p in (j['projecoes'] as List?) ?? const [])
        ProjecaoItem.fromJson(_map(p)),
    ],
  );
}


