/// Modelos do Alinhamento APP (vision board). O tempo de jornada e o status
/// vêm calculados do backend (`alinhamento_routes.js`).
library;

import 'identidade.dart' show VisaoExecucao;

DateTime? _parseDate(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
int? _toIntOrNull(dynamic v) => v == null ? null : (v as num).toInt();

String toApiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

enum TipoVisao {
  idPessoal('id_pessoal', 'Identidade', 'Quem eu quero ser'),
  pilar('pilar', 'Estilo de Vida', 'Como quero viver no dia a dia'),
  grandeSonho('grande_sonho', 'Grandes Sonhos', 'O que eu quero viver e conquistar');

  final String api;
  final String label;
  final String descricao;
  const TipoVisao(this.api, this.label, this.descricao);

  static TipoVisao fromApi(String? v) =>
      TipoVisao.values.firstWhere((t) => t.api == v, orElse: () => TipoVisao.idPessoal);
}

enum StatusJornada {
  emJornada('em_jornada', 'Em jornada'),
  retaFinal('reta_final', 'Reta final'),
  atrasada('atrasada', 'Prazo vencido'),
  semPrazo('sem_prazo', 'Sem prazo'),
  pausada('pausada', 'Pausada'),
  conquistada('conquistada', 'Conquistada');

  final String api;
  final String label;
  const StatusJornada(this.api, this.label);

  static StatusJornada fromApi(String? v) =>
      StatusJornada.values.firstWhere((s) => s.api == v, orElse: () => StatusJornada.emJornada);
}

class Visao {
  final String id;
  final String titulo;
  final String? descricaoVivida;
  final TipoVisao tipo;
  final String? pilar;

  /// Pilar da Vida Significativa ao qual a visão está conectada.
  final String? pillarId;
  final String? pilarTitulo;
  final String? pilarIcone;

  // ID Pessoal conectado.
  final String? identityId;
  final String? identidadeTitulo;
  final String? identidadeIcone;

  // Grande sonho: prioridade, categoria, objetivo essencial e progresso pelas metas.
  final PrioridadeSonho? prioridade;
  final String? categoria;
  final String? objetivoEssencial;

  /// Pertencimento: para quem este sonho importa.
  final String? paraQuem;

  /// Como este sonho serve à Visão Infinita.
  final String? contribuicaoInfinita;

  /// Qual das 3 Visões Infinitas este sonho serve.
  final String? visaoInfinitaId;
  final SonhoStats? sonho;

  /// Grande sonho ao qual esta visão (vision board) serve.
  final String? dreamId;
  final String? sonhoTitulo;
  final String? icone;
  final String? capaStorageId;
  final String? capaUrl;
  final List<String> galeriaStorageIds;
  final List<String> imagensUrls;
  final bool ativa;
  final DateTime dataInsight;
  final DateTime? dataAlvo;
  final DateTime? dataConquista;

  // Derivados (backend)
  final bool conquistada;
  final int tempoJornadaDias;
  final int? diasParaAlvo;
  final int? progressoPct;
  final StatusJornada statusJornada;

  const Visao({
    required this.id,
    required this.titulo,
    required this.descricaoVivida,
    required this.tipo,
    required this.pilar,
    required this.pillarId,
    required this.pilarTitulo,
    required this.pilarIcone,
    this.identityId,
    this.identidadeTitulo,
    this.identidadeIcone,
    this.prioridade,
    this.categoria,
    this.objetivoEssencial,
    this.paraQuem,
    this.contribuicaoInfinita,
    this.visaoInfinitaId,
    this.sonho,
    this.dreamId,
    this.sonhoTitulo,
    required this.icone,
    required this.capaStorageId,
    required this.capaUrl,
    this.galeriaStorageIds = const [],
    this.imagensUrls = const [],
    required this.ativa,
    required this.dataInsight,
    required this.dataAlvo,
    required this.dataConquista,
    required this.conquistada,
    required this.tempoJornadaDias,
    required this.diasParaAlvo,
    required this.progressoPct,
    required this.statusJornada,
  });

  factory Visao.fromJson(Map<String, dynamic> j) => Visao(
    id: j['_id'] as String,
    titulo: (j['titulo'] as String?) ?? '',
    descricaoVivida: j['descricaoVivida'] as String?,
    tipo: TipoVisao.fromApi(j['tipo'] as String?),
    pilar: j['pilar'] as String?,
    pillarId: j['pillarId'] as String?,
    pilarTitulo: j['pilarTitulo'] as String?,
    pilarIcone: j['pilarIcone'] as String?,
    identityId: j['identityId'] as String?,
    identidadeTitulo: j['identidadeTitulo'] as String?,
    identidadeIcone: j['identidadeIcone'] as String?,
    prioridade: PrioridadeSonho.fromApi(j['prioridade'] as String?),
    categoria: j['categoria'] as String?,
    objetivoEssencial: j['objetivoEssencial'] as String?,
    paraQuem: j['paraQuem'] as String?,
    contribuicaoInfinita: j['contribuicaoInfinita'] as String?,
    visaoInfinitaId: j['visaoInfinitaId'] as String?,
    sonho: j['sonho'] is Map ? SonhoStats.fromJson(Map<String, dynamic>.from(j['sonho'] as Map)) : null,
    dreamId: j['dreamId'] as String?,
    sonhoTitulo: j['sonhoTitulo'] as String?,
    icone: j['icone'] as String?,
    capaStorageId: j['capaStorageId'] as String?,
    capaUrl: j['capaUrl'] as String?,
    galeriaStorageIds: (j['galeriaStorageIds'] as List?)?.map((e) => e.toString()).toList() ??
        (j['galeria_storage_ids'] as List?)?.map((e) => e.toString()).toList() ??
        const [],
    imagensUrls: (j['imagensUrls'] as List?)?.map((e) => e.toString()).toList() ??
        (j['capaUrl'] != null && j['capaUrl'].toString().isNotEmpty ? [j['capaUrl'].toString()] : const []),
    ativa: j['ativa'] != false,
    dataInsight: _parseDate(j['dataInsight']) ?? DateTime.now(),
    dataAlvo: _parseDate(j['dataAlvo']),
    dataConquista: _parseDate(j['dataConquista']),
    conquistada: j['conquistada'] == true,
    tempoJornadaDias: _toIntOrNull(j['tempoJornadaDias']) ?? 0,
    diasParaAlvo: _toIntOrNull(j['diasParaAlvo']),
    progressoPct: _toIntOrNull(j['progressoPct']),
    statusJornada: StatusJornada.fromApi(j['statusJornada'] as String?),
  );
}

enum PrioridadeSonho {
  alta('alta', 'Alta', '🔴'),
  media('media', 'Média', '🟡'),
  baixa('baixa', 'Baixa', '🟢');

  final String api;
  final String label;
  final String emoji;
  const PrioridadeSonho(this.api, this.label, this.emoji);

  static PrioridadeSonho? fromApi(String? v) {
    for (final p in PrioridadeSonho.values) {
      if (p.api == v) return p;
    }
    return null;
  }
}

/// Categorias sugeridas para grandes sonhos (o campo aceita qualquer texto).
const kCategoriasSonho = [
  'Pessoal',
  'Profissional',
  'Financeiro',
  'Saúde',
  'Família',
  'Viagem',
  'Conquista material',
  'Contribuição',
];

/// Progresso de um grande sonho pelas metas ligadas a ele.
class SonhoStats {
  final int totalMetas;
  final int metasAtingidas;
  final int? mediaMetas;
  final int progresso;
  final String status;
  const SonhoStats(this.totalMetas, this.metasAtingidas, this.mediaMetas, this.progresso, this.status);

  factory SonhoStats.fromJson(Map<String, dynamic> j) => SonhoStats(
    _toIntOrNull(j['totalMetas']) ?? 0,
    _toIntOrNull(j['metasAtingidas']) ?? 0,
    _toIntOrNull(j['mediaMetas']),
    _toIntOrNull(j['progresso']) ?? 0,
    (j['status'] as String?) ?? '',
  );
}

class ResumoJornada {
  final int total;
  final int ativas;
  final int conquistas;
  final int atrasadas;
  final Map<TipoVisao, int> porTipo;
  final int? tempoMedioConquistaDias;
  final int jornadaMaisLongaDias;

  const ResumoJornada({
    required this.total,
    required this.ativas,
    required this.conquistas,
    required this.atrasadas,
    required this.porTipo,
    required this.tempoMedioConquistaDias,
    required this.jornadaMaisLongaDias,
  });

  factory ResumoJornada.fromJson(Map<String, dynamic> j) {
    final porTipoRaw = Map<String, dynamic>.from((j['porTipo'] as Map?) ?? const {});
    return ResumoJornada(
      total: _toIntOrNull(j['total']) ?? 0,
      ativas: _toIntOrNull(j['ativas']) ?? 0,
      conquistas: _toIntOrNull(j['conquistas']) ?? 0,
      atrasadas: _toIntOrNull(j['atrasadas']) ?? 0,
      porTipo: {for (final t in TipoVisao.values) t: _toIntOrNull(porTipoRaw[t.api]) ?? 0},
      tempoMedioConquistaDias: _toIntOrNull(j['tempoMedioConquistaDias']),
      jornadaMaisLongaDias: _toIntOrNull(j['jornadaMaisLongaDias']) ?? 0,
    );
  }
}

class VisionBoard {
  final List<Visao> visoes;
  final ResumoJornada resumo;
  const VisionBoard(this.visoes, this.resumo);
}

/// Como a seção mostra seus itens na página da visão.
enum EstiloSecao { bullets, checklist, galeria }

/// Seções próprias da página da visão (o "porquê"). Jornada, Processos, Resultados e
/// Skills são registros compartilhados com o ID Pessoal — ver [VisaoExecucao].
enum SecaoVisao {
  inspiracao(
    'inspiracao',
    'Inspirações',
    '✨',
    'Quem me inspira a ser melhor e a nunca desistir?',
    EstiloSecao.bullets,
    'Nova inspiração',
  ),
  desafio(
    'desafio',
    'Desafios a Vencer',
    '⚔️',
    'O que eu preciso superar para elevar meu nível?',
    EstiloSecao.checklist,
    'Novo desafio',
  ),
  galeria(
    'galeria',
    'Galeria da Jornada',
    '📸',
    'Imagens que representam essa visão.',
    EstiloSecao.galeria,
    'Adicionar uma imagem',
  );

  final String api;
  final String titulo;
  final String emoji;
  final String pergunta;
  final EstiloSecao estilo;
  final String placeholder;
  const SecaoVisao(this.api, this.titulo, this.emoji, this.pergunta, this.estilo, this.placeholder);

  static SecaoVisao? fromApi(String? v) {
    for (final s in SecaoVisao.values) {
      if (s.api == v) return s;
    }
    return null;
  }
}

class ItemVisao {
  final String id;
  final SecaoVisao secao;
  final String? texto;
  final bool concluido;
  final DateTime? data;
  final String? url;

  const ItemVisao({
    required this.id,
    required this.secao,
    required this.texto,
    required this.concluido,
    required this.data,
    required this.url,
  });

  static ItemVisao? fromJson(Map<String, dynamic> j) {
    final secao = SecaoVisao.fromApi(j['secao'] as String?);
    if (secao == null) return null;
    return ItemVisao(
      id: j['_id'] as String,
      secao: secao,
      texto: j['texto'] as String?,
      concluido: j['concluido'] == true,
      data: _parseDate(j['data']),
      url: j['url'] as String?,
    );
  }
}

class VisaoDetalhe {
  final Visao visao;
  final List<ItemVisao> itens;
  final VisaoExecucao execucao;
  const VisaoDetalhe(this.visao, this.itens, this.execucao);

  List<ItemVisao> da(SecaoVisao secao) => itens.where((i) => i.secao == secao).toList();
}

/// Emojis sugeridos no seletor de ícone (qualquer emoji pode ser digitado).
const kIconesSugeridos = [
  '✍️',
  '📚',
  '💪',
  '🧘',
  '❤️',
  '👨‍👩‍👧',
  '💰',
  '🚀',
  '🏆',
  '🎯',
  '🌱',
  '🧠',
  '🎨',
  '🎵',
  '✈️',
  '🏠',
  '🙏',
  '⚡',
  '🌟',
  '🔥',
  '🏃',
  '🥗',
  '💼',
  '🤝',
  '📈',
  '🌍',
  '🎓',
  '🧭',
  '⛰️',
  '☀️',
];
