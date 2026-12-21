import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/convex_client.dart';
import 'acervo.dart';
import 'aprendizado.dart';
import 'caderno.dart';
import 'camadas.dart';
import 'conhecimento.dart';
import 'comunidade.dart';
import 'curso.dart';
import 'hierarquia.dart';
import 'livro.dart';
import 'pclr.dart';
import 'zona.dart';

/// Acesso às rotas `cerebro:*` do backend (Convex-emulado).
class CerebroRepository {
  final ConvexClient _client;
  CerebroRepository(this._client);

  Future<BibliotecaPayload> listLivros() async {
    final res = Map<String, dynamic>.from(await _client.query('cerebro:listLivros', {}) as Map);
    final livros = ((res['livros'] as List?) ?? const [])
        .map((e) => Livro.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return BibliotecaPayload(
      livros,
      ResumoBiblioteca.fromJson(Map<String, dynamic>.from(res['resumo'] as Map)),
      SugestoesBiblioteca.fromJson(Map<String, dynamic>.from((res['sugestoes'] as Map?) ?? const {})),
    );
  }

  Future<Livro> getLivro(String id) async {
    final res = await _client.query('cerebro:getLivro', {'id': id});
    return Livro.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<String> createLivro(Map<String, dynamic> data) async {
    final res = await _client.mutation('cerebro:createLivro', data);
    return (res as Map)['_id'] as String;
  }

  Future<void> updateLivro(String id, Map<String, dynamic> data) =>
      _client.mutation('cerebro:updateLivro', {...data, 'id': id});

  Future<void> updateProgresso(String id, int paginasLidas) =>
      _client.mutation('cerebro:updateProgresso', {'id': id, 'paginasLidas': paginasLidas});

  Future<void> toggleFavorito(String id) => _client.mutation('cerebro:toggleFavorito', {'id': id});

  Future<void> deleteLivro(String id) => _client.mutation('cerebro:deleteLivro', {'id': id});

  /// Envia um arquivo (PDF, EPUB, imagem...) para `/api/convex_upload` e devolve o storageId.
  Future<String> uploadArquivo(Uint8List bytes, String fileName) async {
    final postUrl = await _client.mutation('auth:generateUploadUrl', {});
    final response = await http.post(
      Uri.parse(postUrl as String),
      headers: {'Content-Type': mimeFromFileName(fileName)},
      body: bytes,
    );
    if (response.statusCode != 200) {
      throw Exception('Erro ao enviar arquivo ao servidor.');
    }
    return jsonDecode(response.body)['storageId'] as String;
  }

  // ── As 5 Camadas: estudos autorais, ideias de aplicação e mensuração ──

  Future<PainelCamadas> camadas() async =>
      PainelCamadas.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:camadas', {}) as Map));

  Future<EstudosPayload> listEstudos() async =>
      EstudosPayload.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:listEstudos', {}) as Map));

  /// [id] vazio = novo estudo (só as opções).
  Future<EstudoDetalhe> getEstudo(String id) async => EstudoDetalhe.fromJson(
    Map<String, dynamic>.from(await _client.query('cerebro:getEstudo', id.isEmpty ? {} : {'id': id}) as Map),
  );

  Future<String> salvarEstudo(Map<String, dynamic> data) async =>
      (await _client.mutation('cerebro:salvarEstudo', data) as Map)['id'] as String;

  Future<void> excluirEstudo(String id) => _client.mutation('cerebro:excluirEstudo', {'id': id});

  Future<IdeiasPayload> ideiasAplicacao() async =>
      IdeiasPayload.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:ideiasAplicacao', {}) as Map));

  Future<void> salvarIdeia(Map<String, dynamic> data) => _client.mutation('cerebro:salvarIdeia', data);

  /// Mede a ideia e devolve um resumo do resultado para mostrar ao usuário.
  Future<String> medirIdeia(Map<String, dynamic> data) async {
    final r = Map<String, dynamic>.from(await _client.mutation('cerebro:medirIdeia', data) as Map);
    final res = r['resultado'] is Map ? Map<String, dynamic>.from(r['resultado'] as Map) : null;
    if (res == null) return '📊 Medição registrada (informe o valor antes para comparar).';
    final v = res['variacao'];
    final txt = switch (res['status']) {
      'melhorou' => '📈 Melhorou',
      'piorou' => '📉 Piorou — ajuste e teste de novo',
      _ => '➖ Neutro',
    };
    final sinal = v != null && (v as num) > 0 ? '+' : '';
    final variacao = v == null ? '' : ' ($sinal$v%)';
    final validada = r['status'] == 'validado' ? ' · ideia validada ✅' : '';
    return '$txt$variacao$validada';
  }

  // ── Hierarquia do Aprendizado (conceitos ⊂ tópicos ⊂ skills) ──

  Future<Hierarquia> hierarquia() async =>
      Hierarquia.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:hierarquia', {}) as Map));

  /// [chave] = `todos`, `soltos` ou `t:NOME_DO_TOPICO`.
  Future<ConceitosPayload> listConceitos(String chave) async {
    final args = chave == 'soltos'
        ? {'soltos': true}
        : chave.startsWith('t:')
        ? {'topico': chave.substring(2)}
        : <String, dynamic>{};
    return ConceitosPayload.fromJson(
      Map<String, dynamic>.from(await _client.query('cerebro:listConceitos', args) as Map),
    );
  }

  Future<ArvoreSkill> arvoreSkill(String skillId) async => ArvoreSkill.fromJson(
    Map<String, dynamic>.from(await _client.query('cerebro:arvoreSkill', {'skillId': skillId}) as Map),
  );

  Future<void> salvarConceito(Map<String, dynamic> data) => _client.mutation('cerebro:salvarConceito', data);

  Future<void> excluirConceito(String id) => _client.mutation('cerebro:excluirConceito', {'id': id});

  Future<int> conceitosDeDestaques(String sementeId, {String? topico}) async =>
      ((await _client.mutation('cerebro:conceitosDeDestaques', {'sementeId': sementeId, 'topico': ?topico})
                  as Map)['criados']
              as num?)
          ?.toInt() ??
      0;

  Future<int> importarConceitosHabilidades() async =>
      ((await _client.mutation('cerebro:importarConceitosHabilidades', {}) as Map)['criados'] as num?)?.toInt() ?? 0;

  // ── Os 3 Níveis do Aprendizado ──

  Future<PainelAprendizado> aprendizado() async =>
      PainelAprendizado.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:aprendizado', {}) as Map));

  /// [chave] = `tipo|id`.
  Future<AlvoAprendizado> nivelAlvo(String chave) async {
    final i = chave.indexOf('|');
    return AlvoAprendizado.fromJson(
      Map<String, dynamic>.from(
        await _client.query('cerebro:nivelAlvo', {'tipo': chave.substring(0, i), 'id': chave.substring(i + 1)}) as Map,
      ),
    );
  }

  Future<void> salvarPratica(Map<String, dynamic> data) => _client.mutation('cerebro:salvarPratica', data);

  Future<void> excluirPratica(String id) => _client.mutation('cerebro:excluirPratica', {'id': id});

  Future<void> salvarMaestria(Map<String, dynamic> data) => _client.mutation('cerebro:salvarMaestria', data);

  Future<({List<ItemRevisao> itens, int total})> revisoesHoje() async {
    final r = Map<String, dynamic>.from(await _client.query('cerebro:revisoesHoje', {}) as Map);
    return (
      itens: [
        for (final x in (r['itens'] as List?) ?? const []) ItemRevisao.fromJson(Map<String, dynamic>.from(x as Map)),
      ],
      total: ((r['total'] as num?) ?? 0).toInt(),
    );
  }

  Future<void> responderRevisao(String id, bool lembrei) =>
      _client.mutation('cerebro:responderRevisao', {'id': id, 'lembrei': lembrei});

  // ── Frases · Insights · Sementes ──

  Future<FrasesPayload> listFrases() async =>
      FrasesPayload.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:listFrases', {}) as Map));

  Future<void> salvarFrase(Map<String, dynamic> data) => _client.mutation('cerebro:salvarFrase', data);

  Future<void> excluirFrase(String id) => _client.mutation('cerebro:excluirFrase', {'id': id});

  Future<int> importarFrases() async =>
      ((await _client.mutation('cerebro:importarFrases', {}) as Map)['importadas'] as num?)?.toInt() ?? 0;

  Future<InsightsPayload> listInsights() async =>
      InsightsPayload.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:listInsights', {}) as Map));

  Future<void> salvarInsight(Map<String, dynamic> data) => _client.mutation('cerebro:salvarInsight', data);

  Future<void> excluirInsight(String id) => _client.mutation('cerebro:excluirInsight', {'id': id});

  Future<List<SementeResumo>> listSementes() async {
    final r = Map<String, dynamic>.from(await _client.query('cerebro:listSementes', {}) as Map);
    return [
      for (final s in (r['sementes'] as List?) ?? const []) SementeResumo.fromJson(Map<String, dynamic>.from(s as Map)),
    ];
  }

  Future<SementeDetalhe> getSemente(String id) async =>
      SementeDetalhe.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:getSemente', {'id': id}) as Map));

  Future<String> salvarSemente(Map<String, dynamic> data) async =>
      (await _client.mutation('cerebro:salvarSemente', data) as Map)['id'] as String;

  Future<void> moverSemente(String id, int direcao) =>
      _client.mutation('cerebro:moverSemente', {'id': id, 'direcao': direcao});

  Future<void> excluirSemente(String id) => _client.mutation('cerebro:excluirSemente', {'id': id});

  // ── Pesquisas · Tópicos · Fontes de inspiração ──

  Future<PesquisasPayload> listPesquisas() async =>
      PesquisasPayload.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:listPesquisas', {}) as Map));

  Future<void> salvarPesquisa(Map<String, dynamic> data) => _client.mutation('cerebro:salvarPesquisa', data);

  Future<void> excluirPesquisa(String id) => _client.mutation('cerebro:excluirPesquisa', {'id': id});

  Future<TopicosPayload> listTopicos() async =>
      TopicosPayload.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:listTopicos', {}) as Map));

  /// [chave] = `id:UUID` ou `nome:TEXTO`.
  Future<TopicoDetalhe> getTopico(String chave) async {
    final args = chave.startsWith('id:') ? {'id': chave.substring(3)} : {'nome': chave.substring(5)};
    return TopicoDetalhe.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:getTopico', args) as Map));
  }

  Future<String> salvarTopico(Map<String, dynamic> data) async =>
      (await _client.mutation('cerebro:salvarTopico', data) as Map)['id'] as String;

  Future<void> excluirTopico(String id) => _client.mutation('cerebro:excluirTopico', {'id': id});

  Future<FontesPayload> listFontes() async =>
      FontesPayload.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:listFontes', {}) as Map));

  Future<void> salvarFonte(Map<String, dynamic> data) => _client.mutation('cerebro:salvarFonte', data);

  Future<void> revisarFonte(String id, {int? inspiracao}) =>
      _client.mutation('cerebro:revisarFonte', {'id': id, 'inspiracao': ?inspiracao});

  Future<void> excluirFonte(String id) => _client.mutation('cerebro:excluirFonte', {'id': id});

  Future<YoutubeVideosPayload> videosFonte(String fonteId) async =>
      YoutubeVideosPayload.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:videosFonte', {'fonteId': fonteId}) as Map));

  /// Busca na API do YouTube. Com [channelId] (UC...) restringe a busca a esse canal.
  Future<YoutubeSearchPayload> buscarYoutube(String q, {String? pageToken, String? channelId}) async =>
      YoutubeSearchPayload.fromJson(
        Map<String, dynamic>.from(
          await _client.query('cerebro:buscarYoutube', {'q': q, 'pageToken': ?pageToken, 'channelId': ?channelId}) as Map,
        ),
      );

  /// Guarda o vídeo na fonte [fonteId] (canal do YouTube) ou, sem ela, em "Vídeos avulsos". Devolve o id da fonte.
  Future<String> salvarVideoAvulso(YoutubeSearchResult v, {String? fonteId}) async {
    final r = Map<String, dynamic>.from(
      await _client.mutation('cerebro:salvarVideoAvulso', {
            'fonteId': ?fonteId,
            'videoId': v.videoId,
            'titulo': v.titulo,
            'thumbnail': v.thumbnail,
            'publishedAt': v.publishedAt?.toUtc().toIso8601String(),
          })
          as Map,
    );
    return r['fonteId'] as String;
  }

  /// Cadastra o canal do vídeo como fonte do YouTube. Devolve o id da fonte.
  Future<String> adicionarCanalComoFonte(YoutubeSearchResult v) async {
    final r = Map<String, dynamic>.from(
      await _client.mutation('cerebro:salvarFonte', {
            'nome': v.canalNome.isEmpty ? 'Canal do YouTube' : v.canalNome,
            'redeSocial': 'youtube',
            'link': 'https://www.youtube.com/channel/${v.canalId}',
          })
          as Map,
    );
    return r['id'] as String;
  }

  Future<Map<String, dynamic>> sincronizarYoutubeFonte(String fonteId, {bool resetChannel = false}) async =>
      Map<String, dynamic>.from(
        await _client.mutation('cerebro:sincronizarYoutubeFonte', {'fonteId': fonteId, 'resetChannel': resetChannel}, idempotent: true) as Map,
      );

  Future<void> marcarVideoVisto({
    String? id,
    String? fonteId,
    bool visto = true,
    bool todos = false,
    bool? ignorado,
  }) =>
      _client.mutation('cerebro:marcarVideoVisto', {
        'id': ?id,
        'fonteId': ?fonteId,
        'visto': visto,
        'todos': todos,
        'ignorado': ?ignorado,
      });

  Future<void> marcarNotaAplicada(String id, bool aplicada) =>
      _client.mutation('cerebro:marcarNotaAplicada', {'id': id, 'aplicada': aplicada}, idempotent: true);

  Future<void> salvarNotasVideo(String id, String notas, {List<String>? prints}) =>
      _client.mutation('cerebro:salvarNotasVideo', {'id': id, 'notas': notas, 'prints': ?prints}, idempotent: true);

  // ── Cursos ──

  Future<CursosPayload> listCursos() async =>
      CursosPayload.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:listCursos', {}) as Map));

  Future<({Curso curso, OpcoesCurso opcoes})> getCurso(String id) async {
    final r = Map<String, dynamic>.from(await _client.query('cerebro:getCurso', {'id': id}) as Map);
    return (
      curso: Curso.fromJson(Map<String, dynamic>.from(r['curso'] as Map)),
      opcoes: OpcoesCurso.fromJson(Map<String, dynamic>.from((r['opcoes'] as Map?) ?? const {})),
    );
  }

  Future<Curso> salvarCurso(Map<String, dynamic> data) async =>
      Curso.fromJson(Map<String, dynamic>.from(await _client.mutation('cerebro:salvarCurso', data) as Map));

  Future<void> registrarAula(String id, {int delta = 1}) =>
      _client.mutation('cerebro:registrarAula', {'id': id, 'delta': delta});

  Future<void> excluirCurso(String id) => _client.mutation('cerebro:excluirCurso', {'id': id});

  Future<void> criarTarefaCurso(String id, String titulo, {bool vital = false}) =>
      _client.mutation('cerebro:criarTarefaCurso', {'id': id, 'titulo': titulo, 'vital': vital});

  // ── Comunidades ──

  Future<ComunidadesPayload> listComunidades() async =>
      ComunidadesPayload.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:listComunidades', {}) as Map));

  Future<ComunidadeDetalhe> getComunidade(String id) async =>
      ComunidadeDetalhe.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:getComunidade', {'id': id}) as Map));

  Future<void> salvarComunidade(Map<String, dynamic> data) => _client.mutation('cerebro:salvarComunidade', data);

  Future<void> excluirComunidade(String id) => _client.mutation('cerebro:excluirComunidade', {'id': id});

  Future<String?> arquivoUrl(String storageId) async {
    final url = await _client.query('files:getUrl', {'storageId': storageId});
    return url as String?;
  }

  // ── Cadernos de notas (escrita à mão) ──

  Future<List<CadernoResumo>> listCadernos() async {
    final res = Map<String, dynamic>.from(await _client.query('cerebro:listCadernos', {}) as Map);
    return [
      for (final c in (res['cadernos'] as List?) ?? const []) CadernoResumo.fromJson(Map<String, dynamic>.from(c as Map)),
    ];
  }

  Future<Caderno> getCaderno(String id) async =>
      Caderno.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:getCaderno', {'id': id}) as Map));

  Future<String> salvarCaderno(Map<String, dynamic> data) async =>
      (await _client.mutation('cerebro:salvarCaderno', data) as Map)['id'] as String;

  Future<void> excluirCaderno(String id) => _client.mutation('cerebro:excluirCaderno', {'id': id});

  /// Sem [id] cria uma página nova no fim; com [id] atualiza fundo e/ou traços.
  Future<String> salvarPagina({
    required String cadernoId,
    String? id,
    FundoPagina? fundo,
    List<Traco>? tracos,
  }) async {
    final res = await _client.mutation('cerebro:salvarPagina', {
      'cadernoId': cadernoId,
      'id': ?id,
      if (fundo != null) 'fundo': fundo.api,
      if (tracos != null) 'tracos': [for (final t in tracos) t.toJson()],
    });
    return (res as Map)['id'] as String;
  }

  Future<void> excluirPagina(String cadernoId, String id) =>
      _client.mutation('cerebro:excluirPagina', {'cadernoId': cadernoId, 'id': id});
}

/// O backend usa o subtipo do Content-Type como extensão do arquivo salvo,
/// então só mandamos tipos cujo subtipo é uma extensão válida.
String mimeFromFileName(String fileName) {
  final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
  return switch (ext) {
    'pdf' => 'application/pdf',
    'epub' => 'application/epub',
    'png' => 'image/png',
    'webp' => 'image/webp',
    'jpg' || 'jpeg' => 'image/jpeg',
    'txt' => 'text/plain',
    'md' => 'text/markdown',
    'docx' => 'application/docx',
    'doc' => 'application/doc',
    _ => 'application/${ext.isEmpty ? 'bin' : ext}',
  };
}

final cerebroRepositoryProvider = Provider<CerebroRepository>((ref) {
  return CerebroRepository(ref.watch(convexClientProvider));
});

final bibliotecaProvider = FutureProvider.autoDispose<BibliotecaPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).listLivros();
});

final livroProvider = FutureProvider.autoDispose.family<Livro, String>((ref, id) {
  return ref.watch(cerebroRepositoryProvider).getLivro(id);
});

final cadernosProvider = FutureProvider.autoDispose<List<CadernoResumo>>((ref) {
  return ref.watch(cerebroRepositoryProvider).listCadernos();
});

final cursosProvider = FutureProvider.autoDispose<CursosPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).listCursos();
});

final comunidadesProvider = FutureProvider.autoDispose<ComunidadesPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).listComunidades();
});

final comunidadeProvider = FutureProvider.autoDispose.family<ComunidadeDetalhe, String>((ref, id) {
  return ref.watch(cerebroRepositoryProvider).getComunidade(id);
});

final cursoProvider = FutureProvider.autoDispose.family<({Curso curso, OpcoesCurso opcoes}), String>((ref, id) {
  return ref.watch(cerebroRepositoryProvider).getCurso(id);
});

final pesquisasProvider = FutureProvider.autoDispose<PesquisasPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).listPesquisas();
});

final topicosProvider = FutureProvider.autoDispose<TopicosPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).listTopicos();
});

/// Tópico por `id:UUID` ou `nome:TEXTO`.
final topicoProvider = FutureProvider.autoDispose.family<TopicoDetalhe, String>((ref, chave) {
  return ref.watch(cerebroRepositoryProvider).getTopico(chave);
});

final fontesProvider = FutureProvider.autoDispose<FontesPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).listFontes();
});

final frasesProvider = FutureProvider.autoDispose<FrasesPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).listFrases();
});

final insightsProvider = FutureProvider.autoDispose<InsightsPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).listInsights();
});

final sementesProvider = FutureProvider.autoDispose<List<SementeResumo>>((ref) {
  return ref.watch(cerebroRepositoryProvider).listSementes();
});

final sementeProvider = FutureProvider.autoDispose.family<SementeDetalhe, String>((ref, id) {
  return ref.watch(cerebroRepositoryProvider).getSemente(id);
});

final aprendizadoProvider = FutureProvider.autoDispose<PainelAprendizado>((ref) {
  return ref.watch(cerebroRepositoryProvider).aprendizado();
});

/// Nível de um alvo por `tipo|id`.
final nivelAlvoProvider = FutureProvider.autoDispose.family<AlvoAprendizado, String>((ref, chave) {
  return ref.watch(cerebroRepositoryProvider).nivelAlvo(chave);
});

final revisoesProvider = FutureProvider.autoDispose<({List<ItemRevisao> itens, int total})>((ref) {
  return ref.watch(cerebroRepositoryProvider).revisoesHoje();
});

final hierarquiaProvider = FutureProvider.autoDispose<Hierarquia>((ref) {
  return ref.watch(cerebroRepositoryProvider).hierarquia();
});

/// Conceitos por `todos`, `soltos` ou `t:NOME_DO_TOPICO`.
final conceitosProvider = FutureProvider.autoDispose.family<ConceitosPayload, String>((ref, chave) {
  return ref.watch(cerebroRepositoryProvider).listConceitos(chave);
});

final arvoreSkillProvider = FutureProvider.autoDispose.family<ArvoreSkill, String>((ref, skillId) {
  return ref.watch(cerebroRepositoryProvider).arvoreSkill(skillId);
});

final camadasProvider = FutureProvider.autoDispose<PainelCamadas>((ref) {
  return ref.watch(cerebroRepositoryProvider).camadas();
});

final estudosProvider = FutureProvider.autoDispose<EstudosPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).listEstudos();
});

/// Estudo por id ('' = novo).
final estudoProvider = FutureProvider.autoDispose.family<EstudoDetalhe, String>((ref, id) {
  return ref.watch(cerebroRepositoryProvider).getEstudo(id);
});

final ideiasProvider = FutureProvider.autoDispose<IdeiasPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).ideiasAplicacao();
});

// ── Fluxograma PCLR · metas anuais · importação · vida acadêmica ──

extension CerebroPclrRepository on CerebroRepository {
  ConvexClient get _c => _client;

  Future<PainelPclr> pclr() async =>
      PainelPclr.fromJson(Map<String, dynamic>.from(await _c.query('cerebro:pclr', {}) as Map));

  Future<MetasAnuaisPayload> metasAnuais() async =>
      MetasAnuaisPayload.fromJson(Map<String, dynamic>.from(await _c.query('cerebro:metasAnuais', {}) as Map));

  Future<EstudosDaMeta> estudosDaMeta(String metaId) async => EstudosDaMeta.fromJson(
    Map<String, dynamic>.from(await _c.query('cerebro:estudosDaMeta', {'metaId': metaId}) as Map),
  );

  /// tipo: livro | curso | pesquisa | estudo; metaId null desvincula.
  Future<void> vincularMeta(String tipo, String id, String? metaId) =>
      _c.mutation('cerebro:vincularMeta', {'tipo': tipo, 'id': id, 'metaId': metaId});

  /// fonte: kindle | readwise | notion. Devolve o resumo da importação.
  Future<Map<String, dynamic>> importar(String fonte, String conteudo, {String? nome, String? formato}) async {
    final rota = switch (fonte) {
      'kindle' => 'cerebro:importarKindle',
      'readwise' => 'cerebro:importarReadwise',
      _ => 'cerebro:importarNotion',
    };
    return Map<String, dynamic>.from(
      await _c.mutation(rota, {'conteudo': conteudo, 'nome': ?nome, 'formato': ?formato}) as Map,
    );
  }

  Future<VidaAcademica> vidaAcademica() async =>
      VidaAcademica.fromJson(Map<String, dynamic>.from(await _c.query('cerebro:vidaAcademica', {}) as Map));

  Future<void> salvarDisciplina(Map<String, dynamic> data) => _c.mutation('cerebro:salvarDisciplina', data);

  Future<void> excluirDisciplina(String id) => _c.mutation('cerebro:excluirDisciplina', {'id': id});

  Future<void> salvarAvaliacao(Map<String, dynamic> data) => _c.mutation('cerebro:salvarAvaliacao', data);

  Future<void> excluirAvaliacao(String id) => _c.mutation('cerebro:excluirAvaliacao', {'id': id});

  Future<ZonaMaestria> zonaMaestria() async =>
      ZonaMaestria.fromJson(Map<String, dynamic>.from(await _c.query('cerebro:zonaMaestria', {}) as Map));

  Future<CerEmailsPayload> listEmails() async =>
      CerEmailsPayload.fromJson(Map<String, dynamic>.from(await _c.query('cerebro:listEmails', {}) as Map));

  Future<CerEmailConta> saveEmail(Map<String, dynamic> data) async =>
      CerEmailConta.fromJson(Map<String, dynamic>.from(await _c.mutation('cerebro:saveEmail', data) as Map));

  Future<void> deleteEmail(String id) => _c.mutation('cerebro:deleteEmail', {'id': id});

  Future<CerLinksPayload> listLinks() async =>
      CerLinksPayload.fromJson(Map<String, dynamic>.from(await _c.query('cerebro:listLinks', {}) as Map));

  Future<CerLinkItem> saveLink(Map<String, dynamic> data) async =>
      CerLinkItem.fromJson(Map<String, dynamic>.from(await _c.mutation('cerebro:saveLink', data) as Map));

  Future<CerLinkItem> toggleLinkFavorito(String id) async =>
      CerLinkItem.fromJson(Map<String, dynamic>.from(await _c.mutation('cerebro:toggleLinkFavorito', {'id': id}) as Map));

  Future<void> deleteLink(String id) => _c.mutation('cerebro:deleteLink', {'id': id});

  Future<List<Map<String, dynamic>>> listTodasAnotacoesFontes() async {
    try {
      final res = await _c.query('cerebro:listTodasAnotacoesFontes', {});
      final list = (res as Map?)?['anotacoes'] as List? ?? const [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      // Fallback caso o endpoint agregado ainda não esteja publicado na VPS:
      final fontesPayload = await listFontes();
      final ytFontes = fontesPayload.fontes.where((f) => f.redeSocial == 'youtube').toList();
      final results = await Future.wait(
        ytFontes.map((f) async {
          try {
            final vPayload = await videosFonte(f.id);
            return vPayload.videos
                .where((v) => (v.notas ?? '').trim().isNotEmpty || v.prints.isNotEmpty)
                .map((v) => <String, dynamic>{
                      'id': v.id,
                      'fonteId': f.id,
                      'fonteNome': f.nome,
                      'titulo': v.titulo,
                      'notas': v.notas ?? '',
                      'prints': v.prints.map((p) => {'url': p.url}).toList(),
                    })
                .toList();
          } catch (_) {
            return const <Map<String, dynamic>>[];
          }
        }),
      );
      return results.expand((e) => e).toList();
    }
  }
}

class CerEmailConta {
  final String id;
  final String endereco;
  final String? nomeRotulo;
  final String provedor;
  final String finalidade;
  final String status;
  final String? emailRecuperacao;
  final String? telefoneVinculado;
  final String? senha;
  final String? plataformas;
  final String? observacoes;
  final bool principal;
  final List<({String id, String nome})> comunidades;
  final List<({String id, String nome})> cursos;

  const CerEmailConta({
    required this.id,
    required this.endereco,
    this.nomeRotulo,
    required this.provedor,
    required this.finalidade,
    required this.status,
    this.emailRecuperacao,
    this.telefoneVinculado,
    this.senha,
    this.plataformas,
    this.observacoes,
    required this.principal,
    this.comunidades = const [],
    this.cursos = const [],
  });

  factory CerEmailConta.fromJson(Map<String, dynamic> j) => CerEmailConta(
    id: (j['id'] ?? '').toString(),
    endereco: (j['endereco'] ?? '').toString(),
    nomeRotulo: j['nomeRotulo'] as String?,
    provedor: (j['provedor'] ?? 'Gmail').toString(),
    finalidade: (j['finalidade'] ?? 'Pessoal').toString(),
    status: (j['status'] ?? 'ativo').toString(),
    emailRecuperacao: j['emailRecuperacao'] as String?,
    telefoneVinculado: j['telefoneVinculado'] as String?,
    senha: j['senha'] as String?,
    plataformas: j['plataformas'] as String?,
    observacoes: j['observacoes'] as String?,
    principal: j['principal'] == true,
    comunidades: [
      for (final c in (j['comunidades'] as List? ?? const []))
        (id: (c as Map)['id'].toString(), nome: (c['nome'] ?? '').toString()),
    ],
    cursos: [
      for (final c in (j['cursos'] as List? ?? const []))
        (id: (c as Map)['id'].toString(), nome: (c['titulo'] ?? '').toString()),
    ],
  );
}

class CerEmailsPayload {
  final List<CerEmailConta> emails;
  final int total;
  final int ativos;
  final int principais;

  const CerEmailsPayload({
    required this.emails,
    required this.total,
    required this.ativos,
    required this.principais,
  });

  factory CerEmailsPayload.fromJson(Map<String, dynamic> j) {
    final resumo = Map<String, dynamic>.from((j['resumo'] as Map?) ?? {});
    final list = (j['emails'] as List? ?? [])
        .map((e) => CerEmailConta.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return CerEmailsPayload(
      emails: list,
      total: (resumo['total'] as num?)?.toInt() ?? list.length,
      ativos: (resumo['ativos'] as num?)?.toInt() ?? 0,
      principais: (resumo['principais'] as num?)?.toInt() ?? 0,
    );
  }
}

final emailsCerProvider = FutureProvider.autoDispose<CerEmailsPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).listEmails();
});

class CerLinkItem {
  final String id;
  final String titulo;
  final String url;
  final String categoria;
  final String? descricao;
  final List<String> tags;
  final bool favorito;

  const CerLinkItem({
    required this.id,
    required this.titulo,
    required this.url,
    required this.categoria,
    this.descricao,
    this.tags = const [],
    required this.favorito,
  });

  factory CerLinkItem.fromJson(Map<String, dynamic> j) => CerLinkItem(
    id: (j['id'] ?? '').toString(),
    titulo: (j['titulo'] ?? '').toString(),
    url: (j['url'] ?? '').toString(),
    categoria: (j['categoria'] ?? 'Geral').toString(),
    descricao: j['descricao'] as String?,
    tags: (j['tags'] as List? ?? const []).map((e) => e.toString()).toList(),
    favorito: j['favorito'] == true,
  );
}

class CerLinksPayload {
  final List<CerLinkItem> links;
  final int total;
  final int favoritos;
  final int categorias;

  const CerLinksPayload({
    required this.links,
    required this.total,
    required this.favoritos,
    required this.categorias,
  });

  factory CerLinksPayload.fromJson(Map<String, dynamic> j) {
    final resumo = Map<String, dynamic>.from((j['resumo'] as Map?) ?? {});
    final list = (j['links'] as List? ?? [])
        .map((e) => CerLinkItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return CerLinksPayload(
      links: list,
      total: (resumo['total'] as num?)?.toInt() ?? list.length,
      favoritos: (resumo['favoritos'] as num?)?.toInt() ?? 0,
      categorias: (resumo['categorias'] as num?)?.toInt() ?? 0,
    );
  }
}

final linksCerProvider = FutureProvider.autoDispose<CerLinksPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).listLinks();
});

final todasAnotacoesFontesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(cerebroRepositoryProvider).listTodasAnotacoesFontes();
});

final pclrProvider = FutureProvider.autoDispose<PainelPclr>((ref) {
  return ref.watch(cerebroRepositoryProvider).pclr();
});

final metasAnuaisProvider = FutureProvider.autoDispose<MetasAnuaisPayload>((ref) {
  return ref.watch(cerebroRepositoryProvider).metasAnuais();
});

final estudosDaMetaProvider = FutureProvider.autoDispose.family<EstudosDaMeta, String>((ref, metaId) {
  return ref.watch(cerebroRepositoryProvider).estudosDaMeta(metaId);
});

final vidaAcademicaProvider = FutureProvider.autoDispose<VidaAcademica>((ref) {
  return ref.watch(cerebroRepositoryProvider).vidaAcademica();
});

/// Tela central: Zona de Maestria do aprendizado contínuo.
final zonaMaestriaProvider = FutureProvider.autoDispose<ZonaMaestria>((ref) {
  return ref.watch(cerebroRepositoryProvider).zonaMaestria();
});

final videosFonteProvider = FutureProvider.autoDispose.family<YoutubeVideosPayload, String>((ref, fonteId) {
  return ref.watch(cerebroRepositoryProvider).videosFonte(fonteId);
});
