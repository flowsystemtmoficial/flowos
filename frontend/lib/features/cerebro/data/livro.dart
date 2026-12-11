// Modelos da Biblioteca do Segundo Cérebro (espelham `cerebro_routes.js`).

enum StatusLeitura {
  queroLer('quero_ler', 'Quero ler'),
  lendo('lendo', 'Lendo'),
  pausado('pausado', 'Pausado'),
  lido('lido', 'Lido'),
  abandonado('abandonado', 'Abandonado');

  const StatusLeitura(this.api, this.label);
  final String api;
  final String label;

  static StatusLeitura fromApi(String? value) =>
      StatusLeitura.values.firstWhere((s) => s.api == value, orElse: () => StatusLeitura.queroLer);
}

DateTime? parseApiDate(dynamic value) {
  if (value == null) return null;
  if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  final s = value.toString();
  if (s.isEmpty) return null;
  // 'YYYY-MM-DD' (DATE) — parse local, sem conversão de fuso.
  if (s.length == 10) {
    final p = s.split('-').map(int.parse).toList();
    return DateTime(p[0], p[1], p[2]);
  }
  return DateTime.tryParse(s)?.toLocal();
}

String toApiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

List<String> _stringList(dynamic value) =>
    ((value as List?) ?? const []).map((e) => e.toString()).toList();

int? _intOrNull(dynamic value) => value == null ? null : (value as num).toInt();

class Frase {
  final String texto;
  final int? pagina;

  const Frase({required this.texto, this.pagina});

  factory Frase.fromJson(Map<String, dynamic> json) =>
      Frase(texto: (json['texto'] ?? '').toString(), pagina: _intOrNull(json['pagina']));

  Map<String, dynamic> toJson() => {'texto': texto, 'pagina': pagina};
}

class ArquivoLivro {
  final String storageId;
  final String nome;
  final String? mime;
  final int? tamanho;

  const ArquivoLivro({required this.storageId, required this.nome, this.mime, this.tamanho});

  factory ArquivoLivro.fromJson(Map<String, dynamic> json) => ArquivoLivro(
        storageId: json['storageId'].toString(),
        nome: (json['nome'] ?? json['storageId']).toString(),
        mime: json['mime'] as String?,
        tamanho: _intOrNull(json['tamanho']),
      );

  Map<String, dynamic> toJson() => {'storageId': storageId, 'nome': nome, 'mime': mime, 'tamanho': tamanho};
}

class Livro {
  final String id;
  final String titulo;
  final String? autor;
  final String? camadaAprendizado;
  final StatusLeitura status;
  final bool favorito;
  final DateTime? dataInicio;
  final DateTime? dataTermino;
  final int paginasLidas;
  final int? totalPaginas;
  final List<String> habilidades;
  final int? nota;
  final int? anoLeitura;
  final String? fonteInspiracao;
  final List<Frase> frases;
  final List<String> topicos;
  final List<ArquivoLivro> arquivos;
  final String? link;
  final String? conta;
  final String? capaUrl;

  // Derivados pelo backend
  final int progresso;
  final bool lido;
  final int? paginasRestantes;
  final int? diasLeitura;
  final DateTime? ultimaEdicao;

  const Livro({
    required this.id,
    required this.titulo,
    this.autor,
    this.camadaAprendizado,
    required this.status,
    required this.favorito,
    this.dataInicio,
    this.dataTermino,
    required this.paginasLidas,
    this.totalPaginas,
    required this.habilidades,
    this.nota,
    this.anoLeitura,
    this.fonteInspiracao,
    required this.frases,
    required this.topicos,
    required this.arquivos,
    this.link,
    this.conta,
    this.capaUrl,
    required this.progresso,
    required this.lido,
    this.paginasRestantes,
    this.diasLeitura,
    this.ultimaEdicao,
  });

  factory Livro.fromJson(Map<String, dynamic> json) => Livro(
        id: json['_id'].toString(),
        titulo: (json['titulo'] ?? '').toString(),
        autor: json['autor'] as String?,
        camadaAprendizado: json['camadaAprendizado'] as String?,
        status: StatusLeitura.fromApi(json['status'] as String?),
        favorito: json['favorito'] == true,
        dataInicio: parseApiDate(json['dataInicio']),
        dataTermino: parseApiDate(json['dataTermino']),
        paginasLidas: _intOrNull(json['paginasLidas']) ?? 0,
        totalPaginas: _intOrNull(json['totalPaginas']),
        habilidades: _stringList(json['habilidades']),
        nota: _intOrNull(json['nota']),
        anoLeitura: _intOrNull(json['anoLeitura']),
        fonteInspiracao: json['fonteInspiracao'] as String?,
        frases: ((json['frases'] as List?) ?? const [])
            .map((e) => Frase.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        topicos: _stringList(json['topicos']),
        arquivos: ((json['arquivos'] as List?) ?? const [])
            .map((e) => ArquivoLivro.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        link: json['link'] as String?,
        conta: json['conta'] as String?,
        capaUrl: json['capaUrl'] as String?,
        progresso: _intOrNull(json['progresso']) ?? 0,
        lido: json['lido'] == true,
        paginasRestantes: _intOrNull(json['paginasRestantes']),
        diasLeitura: _intOrNull(json['diasLeitura']),
        ultimaEdicao: parseApiDate(json['ultimaEdicao']),
      );
}

class ResumoBiblioteca {
  final int total;
  final int lidos;
  final int lendo;
  final int queroLer;
  final int favoritos;
  final int lidosNoAno;
  final int anoAtual;
  final int paginasLidas;
  final double? notaMedia;

  const ResumoBiblioteca({
    required this.total,
    required this.lidos,
    required this.lendo,
    required this.queroLer,
    required this.favoritos,
    required this.lidosNoAno,
    required this.anoAtual,
    required this.paginasLidas,
    this.notaMedia,
  });

  factory ResumoBiblioteca.fromJson(Map<String, dynamic> json) => ResumoBiblioteca(
        total: _intOrNull(json['total']) ?? 0,
        lidos: _intOrNull(json['lidos']) ?? 0,
        lendo: _intOrNull(json['lendo']) ?? 0,
        queroLer: _intOrNull(json['queroLer']) ?? 0,
        favoritos: _intOrNull(json['favoritos']) ?? 0,
        lidosNoAno: _intOrNull(json['lidosNoAno']) ?? 0,
        anoAtual: _intOrNull(json['anoAtual']) ?? DateTime.now().year,
        paginasLidas: _intOrNull(json['paginasLidas']) ?? 0,
        notaMedia: (json['notaMedia'] as num?)?.toDouble(),
      );
}

/// Valores já usados pelo usuário, para autocomplete nos formulários.
class SugestoesBiblioteca {
  final List<String> camadas;
  final List<String> habilidades;
  final List<String> topicos;
  final List<String> fontes;
  final List<String> autores;
  final List<String> contas;

  const SugestoesBiblioteca({
    this.camadas = const [],
    this.habilidades = const [],
    this.topicos = const [],
    this.fontes = const [],
    this.autores = const [],
    this.contas = const [],
  });

  factory SugestoesBiblioteca.fromJson(Map<String, dynamic> json) => SugestoesBiblioteca(
        camadas: _stringList(json['camadas']),
        habilidades: _stringList(json['habilidades']),
        topicos: _stringList(json['topicos']),
        fontes: _stringList(json['fontes']),
        autores: _stringList(json['autores']),
        contas: _stringList(json['contas']),
      );
}

class BibliotecaPayload {
  final List<Livro> livros;
  final ResumoBiblioteca resumo;
  final SugestoesBiblioteca sugestoes;

  const BibliotecaPayload(this.livros, this.resumo, this.sugestoes);
}
