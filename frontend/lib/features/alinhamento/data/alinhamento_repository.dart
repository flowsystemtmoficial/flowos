import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/convex_client.dart';
import 'identidade.dart';
import 'pilar.dart';
import 'planner.dart';
import 'acao.dart';
import 'semana.dart';
import 'resultados.dart';
import 'trimestre.dart';
import 'semanas.dart';
import 'meses.dart';
import 'metas_planner.dart';
import 'execucao.dart';
import 'projeto.dart';
import 'tarefa_vital.dart';
import 'triforce.dart';
import 'vida.dart';
import 'zona.dart';
import 'valores.dart';
import 'yinyang.dart';
import 'idforca.dart';
import 'visoes_infinitas.dart';
import 'bem_estar.dart';
import 'sono_estrategico.dart';
import 'cardapio.dart';
import 'corridas.dart';
import 'dias.dart';
import 'forcas.dart';
import 'gratidao.dart';
import 'habval.dart';
import 'planos.dart';
import 'rotina.dart';
import 'significado.dart';
import 'visao.dart';
import 'zona_hub.dart';

/// Acesso às rotas `alinhamento:*` do backend (Convex-emulado).
class AlinhamentoRepository {
  final ConvexClient _client;
  AlinhamentoRepository(this._client);

  Future<VisionBoard> listVisoes() async {
    final res = Map<String, dynamic>.from(await _client.query('alinhamento:listVisoes', {}) as Map);
    final visoes = ((res['visoes'] as List?) ?? const [])
        .map((e) => Visao.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return VisionBoard(visoes, ResumoJornada.fromJson(Map<String, dynamic>.from(res['resumo'] as Map)));
  }

  /// Visão + itens próprios + execução compartilhada com o ID Pessoal (em paralelo).
  Future<VisaoDetalhe> getVisao(String id) async {
    final (visaoRes, execRes) = await (
      _client.query('alinhamento:getVisao', {'id': id}),
      _client.query('alinhamento:getVisaoExecucao', {'visionId': id}),
    ).wait;
    final res = Map<String, dynamic>.from(visaoRes as Map);
    return VisaoDetalhe(
      Visao.fromJson(Map<String, dynamic>.from(res['visao'] as Map)),
      ((res['itens'] as List?) ?? const [])
          .map((e) => ItemVisao.fromJson(Map<String, dynamic>.from(e as Map)))
          .whereType<ItemVisao>()
          .toList(),
      VisaoExecucao.fromJson(Map<String, dynamic>.from(execRes as Map)),
    );
  }

  Future<String> createVisao(Map<String, dynamic> data) async {
    final res = await _client.mutation('alinhamento:createVisao', data);
    return (res as Map)['_id'] as String;
  }

  /// Aceita campos parciais (ex.: só `ativa` ou só `dataConquista`).
  Future<void> updateVisao(String id, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:updateVisao', {...data, 'id': id});

  Future<void> removeVisao(String id) => _client.mutation('alinhamento:removeVisao', {'id': id});

  Future<void> addItem(String visionId, SecaoVisao secao, {String? texto, String? storageId, DateTime? data}) =>
      _client.mutation('alinhamento:addItem', {
        'visionId': visionId,
        'secao': secao.api,
        'texto': ?texto,
        'storageId': ?storageId,
        if (data != null) 'data': toApiDate(data),
      });

  /// Campos parciais: texto, concluido e/ou data.
  Future<void> updateItem(String id, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:updateItem', {...data, 'id': id});

  Future<void> removeItem(String id) => _client.mutation('alinhamento:removeItem', {'id': id});

  // ── ID Pessoal ──

  Future<ListaIdentidades> listIdentidades() async {
    final res = await _client.query('alinhamento:listIdentidades', {});
    return ListaIdentidades.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<IdentidadeDetalhe> getIdentidade(String id) async {
    final res = await _client.query('alinhamento:getIdentidade', {'id': id});
    return IdentidadeDetalhe.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<String> createIdentidade(Map<String, dynamic> data) async {
    final res = await _client.mutation('alinhamento:createIdentidade', data);
    return (res as Map)['_id'] as String;
  }

  Future<void> updateIdentidade(String id, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:updateIdentidade', {...data, 'id': id});

  Future<void> removeIdentidade(String id) => _client.mutation('alinhamento:removeIdentidade', {'id': id});

  /// [identityId] null desconecta a visão.
  Future<void> conectarVisao(String visionId, String? identityId) =>
      _client.mutation('alinhamento:conectarVisao', {'visionId': visionId, 'identityId': identityId});

  /// [tipo]: meta | conquista | habilidade | tarefa | item. Escopo: um ID Pessoal e/ou uma visão
  /// (criado só na visão, herda o ID ao qual ela está conectada).
  Future<void> addRegistro(
    String tipo,
    Map<String, dynamic> data, {
    String? identityId,
    String? visionId,
    String? pillarId,
  }) => _client.mutation('alinhamento:addRegistro', {
    ...data,
    'tipo': tipo,
    'identityId': ?identityId,
    'visionId': ?visionId,
    'pillarId': ?pillarId,
  });

  // ── Pilares da Vida Significativa ──

  Future<PilaresDados> listPilares() async {
    final res = await _client.query('alinhamento:listPilares', {});
    return PilaresDados.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Minutos disponíveis por dia em cada bloco de tempo.
  Future<void> salvarCapacidade({required int manha, required int tarde, required int noite}) =>
      _client.mutation('alinhamento:salvarCapacidade', {'manha': manha, 'tarde': tarde, 'noite': noite});

  Future<PilarDetalhe> getPilar(String id) async {
    final res = await _client.query('alinhamento:getPilar', {'id': id});
    return PilarDetalhe.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<String> createPilar(Map<String, dynamic> data) async {
    final res = await _client.mutation('alinhamento:createPilar', data);
    return (res as Map)['_id'] as String;
  }

  /// Campos parciais (ex.: só `porque`).
  Future<void> updatePilar(String id, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:updatePilar', {...data, 'id': id});

  Future<void> removePilar(String id) => _client.mutation('alinhamento:removePilar', {'id': id});

  /// [pillarId] null desconecta a visão do pilar.
  Future<void> conectarPilar(String visionId, String? pillarId) =>
      _client.mutation('alinhamento:conectarPilar', {'visionId': visionId, 'pillarId': pillarId});

  Future<void> addPilarItem(String pillarId, String texto) =>
      _client.mutation('alinhamento:addPilarItem', {'pillarId': pillarId, 'texto': texto});

  Future<void> updatePilarItem(String id, String texto) =>
      _client.mutation('alinhamento:updatePilarItem', {'id': id, 'texto': texto});

  Future<void> removePilarItem(String id) => _client.mutation('alinhamento:removePilarItem', {'id': id});

  Future<void> updateRegistro(String tipo, String id, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:updateRegistro', {...data, 'tipo': tipo, 'id': id});

  /// Vence (ou desfaz) a tarefa hoje: diária registra o check-in do dia; única marca feita hoje.
  /// [mini] registra a versão mínima do hábito; [minutos] sobrescreve o tempo padrão.
  /// Retorna a recompensa do hábito (4º estágio), se houver.
  Future<String?> marcarHoje(
    String taskId,
    bool feito, {
    bool mini = false,
    int? minutos,
    int? addMl,
    double? addQtd,
  }) async {
    final r = await _client.mutation('alinhamento:marcarHoje', {
      'taskId': taskId,
      'feito': feito,
      if (mini) 'modo': 'mini',
      'minutos': ?minutos,
      'addMl': ?addMl,
      'addQtd': ?addQtd,
    });
    return r is Map ? r['recompensa'] as String? : null;
  }

  // ── Bem-estar ──

  Future<BemEstar> bemEstar() async =>
      BemEstar.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:bemEstar', {}) as Map));

  Future<SonoEstrategico> sonoEstrategico(int dias) async => SonoEstrategico.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:sonoEstrategico', {'dias': dias}) as Map),
  );

  // ── Corridas ──

  Future<Corridas> listCorridas() async =>
      Corridas.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:listCorridas', {}) as Map));

  Future<void> salvarCorrida(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarCorrida', data);

  Future<void> excluirCorrida(String id) => _client.mutation('alinhamento:excluirCorrida', {'id': id});

  // ── Itens & Cardápio ──

  Future<Alimentos> listAlimentos() async =>
      Alimentos.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:listAlimentos', {}) as Map));

  Future<void> salvarAlimento(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarAlimento', data);

  Future<void> excluirAlimento(String id) => _client.mutation('alinhamento:excluirAlimento', {'id': id});

  Future<void> marcarFalta(String id, {required bool emFalta, String? qtdComprar}) =>
      _client.mutation('alinhamento:marcarFalta', {'id': id, 'emFalta': emFalta, 'qtdComprar': ?qtdComprar});

  Future<List<Refeicao>> listRefeicoes() async {
    final r = Map<String, dynamic>.from(await _client.query('alinhamento:listRefeicoes', {}) as Map);
    return [
      for (final x in (r['refeicoes'] as List?) ?? const []) Refeicao.fromJson(Map<String, dynamic>.from(x as Map)),
    ];
  }

  Future<void> salvarRefeicao(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarRefeicao', data);


  Future<String> criarRefeicaoTri(Map<String, dynamic> data) async {
    final resposta = await _client.mutation('alinhamento:salvarRefeicao', data);
    return (resposta as Map)['id'] as String;
  }

  Future<void> excluirRefeicao(String id) => _client.mutation('alinhamento:excluirRefeicao', {'id': id});

  Future<void> comprarRefeicao(String id) => _client.mutation('alinhamento:comprarRefeicao', {'id': id});

  Future<void> marcarRefeicaoDia(String refeicaoId, {String? dia, required bool marcado}) =>
      _client.mutation('alinhamento:marcarRefeicaoDia', {'refeicaoId': refeicaoId, 'dia': ?dia, 'marcado': marcado});

  // ── Diário de Gratidão ──

  Future<DiarioGratidao> listGratidao() async =>
      DiarioGratidao.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:listGratidao', {}) as Map));

  Future<GratidaoDetalhe> getGratidao(String id) async => GratidaoDetalhe.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:getGratidao', {'id': id}) as Map),
  );

  Future<void> salvarGratidao(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarGratidao', data);

  Future<void> excluirGratidao(String id) => _client.mutation('alinhamento:excluirGratidao', {'id': id});

  Future<void> adicionarFotoGratidao(String gratidaoId, String storageId) =>
      _client.mutation('alinhamento:adicionarFotoGratidao', {'gratidaoId': gratidaoId, 'storageId': storageId});

  Future<void> excluirFotoGratidao(String id) => _client.mutation('alinhamento:excluirFotoGratidao', {'id': id});

  Future<void> marcarGratidaoDia(String gratidaoId, {String? dia, required bool marcado, String? nota}) =>
      _client.mutation('alinhamento:marcarGratidaoDia', {
        'gratidaoId': gratidaoId,
        'dia': ?dia,
        'marcado': marcado,
        'nota': ?nota,
      });

  // ── Dias do Ciclo ──

  Future<DiaCiclo> getDia(String dia) async =>
      DiaCiclo.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:getDia', {'dia': dia}) as Map));

  Future<DiasCiclo> listDias({String? cicloId, String? de, String? ate}) async => DiasCiclo.fromJson(
    Map<String, dynamic>.from(
      await _client.query('alinhamento:listDias', {'cicloId': ?cicloId, 'de': ?de, 'ate': ?ate}) as Map,
    ),
  );

  Future<void> salvarDia(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarDia', data);

  Future<void> toggleMauHabitoDia(String habitoId, {required String dia, required bool resistido}) =>
      _client.mutation('alinhamento:toggleMauHabitoDia', {
        'habitoId': habitoId,
        'dia': dia,
        'resistido': resistido,
      });

  Future<void> salvarMetasDia(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarMetasDia', data);

  // ── Zona de Alinhamento (hub dos 8 horizontes) ──

  Future<ZonaAlinhamento> zonaAlinhamento() async => ZonaAlinhamento.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:zonaAlinhamento', {}) as Map),
  );

  Future<CalendarioVital> calendarioVital(String de, {int dias = 7}) async => CalendarioVital.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:calendarioVital', {'de': de, 'dias': dias}) as Map),
  );

  Future<PlannerFinanceiro> plannerFinanceiro({String? mes}) async => PlannerFinanceiro.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:plannerFinanceiro', {'mes': ?mes}) as Map),
  );

  Future<Gamificacao> gamificacao() async =>
      Gamificacao.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:gamificacao', {}) as Map));

  // ── Horizonte 2 · Planos de Ação ──

  Future<FocoAgora> focoAgora() async =>
      FocoAgora.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:focoAgora', {}) as Map));

  Future<ChecklistPlano> checklistPlano(String projectId) async => ChecklistPlano.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:checklistPlano', {'projectId': projectId}) as Map),
  );

  Future<List<FatorPerformance>> listFatores() async {
    final r = Map<String, dynamic>.from(await _client.query('alinhamento:listFatores', {}) as Map);
    return [
      for (final f in (r['fatores'] as List?) ?? const [])
        FatorPerformance.fromJson(Map<String, dynamic>.from(f as Map)),
    ];
  }

  Future<void> salvarFator(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarFator', data);

  Future<void> excluirFator(String id) => _client.mutation('alinhamento:excluirFator', {'id': id});

  Future<List<RegistroDiario>> listDiario({String? projectId}) async {
    final r = Map<String, dynamic>.from(
      await _client.query('alinhamento:listDiario', {'projectId': ?projectId}) as Map,
    );
    return [
      for (final x in (r['registros'] as List?) ?? const [])
        RegistroDiario.fromJson(Map<String, dynamic>.from(x as Map)),
    ];
  }

  Future<double> horasSugeridas({required String dia, String? projectId, String? taskId}) async {
    final r = Map<String, dynamic>.from(
      await _client.query('alinhamento:diarioContexto', {'dia': dia, 'projectId': ?projectId, 'taskId': ?taskId})
          as Map,
    );
    return ((r['horasSugeridas'] as num?) ?? 0).toDouble();
  }

  Future<DiarioSemana> diarioSemana() async =>
      DiarioSemana.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:diarioSemana', {}) as Map));

  Future<void> salvarDiario(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarDiario', data);

  Future<void> excluirDiario(String id) => _client.mutation('alinhamento:excluirDiario', {'id': id});

  // ── Horizonte 3 · Habilidades Valiosas ──

  Future<HabilidadesValiosas> habilidadesValiosas() async => HabilidadesValiosas.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:habilidadesValiosas', {}) as Map),
  );

  Future<AplicacaoHabilidade> aplicacaoHabilidade(String id) async => AplicacaoHabilidade.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:aplicacaoHabilidade', {'id': id}) as Map),
  );

  Future<HabilidadesNecessarias> habilidadesNecessarias(String projectId) async => HabilidadesNecessarias.fromJson(
    Map<String, dynamic>.from(
      await _client.query('alinhamento:habilidadesNecessarias', {'projectId': projectId}) as Map,
    ),
  );

  Future<void> salvarCampoAtuacao(String identityId, String campo) =>
      _client.mutation('alinhamento:salvarCampoAtuacao', {'identityId': identityId, 'campoAtuacao': campo});

  // ── Horizonte 5 · Rotinas de pré-performance (rituais) ──

  Future<List<Ritual>> listRituais() async {
    final res = Map<String, dynamic>.from(await _client.query('alinhamento:listRituais', {}) as Map);
    return [
      for (final r in (res['rituais'] as List?) ?? const []) Ritual.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  Future<RitualDetalhe> getRitual(String id) async => RitualDetalhe.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:getRitual', {'id': id}) as Map),
  );

  Future<void> salvarRitual(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarRitual', data);

  Future<void> excluirRitual(String id) => _client.mutation('alinhamento:excluirRitual', {'id': id});

  Future<void> registrarRitual({required String ritualId, String? taskId, required bool pronta, String? nota}) =>
      _client.mutation('alinhamento:registrarRitual', {
        'ritualId': ritualId,
        'taskId': ?taskId,
        'pronta': pronta,
        'nota': ?nota,
      });

  // ── Direcionamento: Ideias Governantes, valores, motivações, Dharma Code ──

  Future<Governantes> getGovernantes() async =>
      Governantes.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:getGovernantes', {}) as Map));

  Future<void> salvarGovernantes({String? visao, String? proposito, String? visaoInfinita}) => _client.mutation(
    'alinhamento:salvarGovernantes',
    {'visao': ?visao, 'proposito': ?proposito, 'visaoInfinita': ?visaoInfinita},
  );

  Future<void> salvarTraco(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarTraco', data);

  Future<void> removeTraco(String id) => _client.mutation('alinhamento:removeTraco', {'id': id});

  Future<YinYang> yinYang() async =>
      YinYang.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:yinYang', {}) as Map));

  Future<String> salvarValor(Map<String, dynamic> data) async {
    final res = await _client.mutation('alinhamento:salvarValor', data);
    return (res as Map)['_id'] as String;
  }

  Future<void> removeValor(String id) => _client.mutation('alinhamento:removeValor', {'id': id});

  Future<void> reordenarValores(List<String> ids, {String? categoria}) =>
      _client.mutation('alinhamento:reordenarValores', {'ids': ids, 'categoria': ?categoria});

  Future<void> linkValor(String valorId, RefValor tipo, String refId, {bool ligado = true}) => _client.mutation(
    'alinhamento:linkValor',
    {'valorId': valorId, 'refTipo': tipo.api, 'refId': refId, 'ligado': ligado},
  );

  Future<void> salvarMotivacao(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarMotivacao', data);

  Future<void> removeMotivacao(String id) => _client.mutation('alinhamento:removeMotivacao', {'id': id});

  Future<void> salvarDharma(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarDharma', data);

  Future<void> removeDharma(String id) => _client.mutation('alinhamento:removeDharma', {'id': id});

  Future<PreviaImportacao> previewImportacao(String texto) async => PreviaImportacao.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:previewImportacao', {'texto': texto}) as Map),
  );

  Future<Map<String, dynamic>> importarValores(String texto) async =>
      Map<String, dynamic>.from(await _client.mutation('alinhamento:importarValores', {'texto': texto}) as Map);

  // ── Horizonte 6 · Os 3 Pilares da Vida Significativa ──

  Future<SemanaIdeal> getSemanaIdeal() async =>
      SemanaIdeal.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:getSemanaIdeal', {}) as Map));

  Future<PilarSignificado> pilarSignificado(String pillarId) async => PilarSignificado.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:pilarSignificado', {'pillarId': pillarId}) as Map),
  );

  Future<void> salvarSlotIdeal(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarSlotIdeal', data);

  Future<void> copiarDiaIdeal(int de, List<int> para) =>
      _client.mutation('alinhamento:copiarDiaIdeal', {'de': de, 'para': para});

  Future<void> salvarIdeais({String? diaIdeal, String? vidaIdeal}) =>
      _client.mutation('alinhamento:salvarIdeais', {'diaIdeal': ?diaIdeal, 'vidaIdeal': ?vidaIdeal});

  // ── As 3 Forças Internas (autonomia · competência · pertencimento) ──

  Future<TresForcas> tresForcas() async =>
      TresForcas.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:tresForcas', {}) as Map));

  Future<ContribuicoesDados> listContribuicoes() async => ContribuicoesDados.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:listContribuicoes', {}) as Map),
  );

  Future<void> salvarContribuicao(Map<String, dynamic> data) =>
      _client.mutation('alinhamento:salvarContribuicao', data);

  Future<void> removeContribuicao(String id) => _client.mutation('alinhamento:removeContribuicao', {'id': id});

  // ── Horizonte 7 · As 3 Visões Infinitas ──

  Future<VisoesInfinitasDados> visoesInfinitas() async => VisoesInfinitasDados.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:getVisoesInfinitas', {}) as Map),
  );

  /// Campos parciais: declaracao, intrinseca, contribuintes, beneficiarios, pilares {chave: sim|parcial|nao}, sentimento.
  Future<void> salvarVisaoInfinita(String id, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:salvarVisaoInfinita', {...data, 'id': id});

  /// [refTipo]: valor | identidade | pessoa
  Future<void> linkVisaoInfinita(String viId, String refTipo, String refId, {required bool ligado}) => _client.mutation(
    'alinhamento:linkVisaoInfinita',
    {'viId': viId, 'refTipo': refTipo, 'refId': refId, 'ligado': ligado},
  );

  Future<void> ligarSonhoVisaoInfinita(String sonhoId, String? viId) =>
      _client.mutation('alinhamento:ligarSonhoVisaoInfinita', {'sonhoId': sonhoId, 'viId': viId});

  // ── 5 Pilares da ID Pessoal Poderosa ──

  Future<IdPilares> getIdPilares(String identityId) async => IdPilares.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:getIdPilares', {'identityId': identityId}) as Map),
  );

  Future<Map<String, ForcaResumo>> forcaIds() async =>
      forcaIdsFromJson(await _client.query('alinhamento:forcaIds', {}));

  Future<List<PadraoId>> padroesHoje() async {
    final res = Map<String, dynamic>.from(await _client.query('alinhamento:padroesHoje', {}) as Map);
    return [
      for (final p in (res['padroes'] as List?) ?? const []) PadraoId.fromJson(Map<String, dynamic>.from(p as Map)),
    ];
  }

  Future<void> salvarAutoimagem(String identityId, String texto) =>
      _client.mutation('alinhamento:salvarAutoimagem', {'identityId': identityId, 'texto': texto});

  /// [refTipo]: valor | traco | motivacao
  Future<void> linkId(String identityId, String refTipo, String refId, {required bool ligado}) => _client.mutation(
    'alinhamento:linkId',
    {'identityId': identityId, 'refTipo': refTipo, 'refId': refId, 'ligado': ligado},
  );

  Future<void> avaliarReconhecimento(String itemId, int? nota) =>
      _client.mutation('alinhamento:avaliarReconhecimento', {'itemId': itemId, 'nota': nota});

  Future<void> salvarPadrao(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarPadrao', data);

  Future<void> removePadrao(String id) => _client.mutation('alinhamento:removePadrao', {'id': id});

  Future<void> marcarPadrao(String padraoId, bool? cumprido) =>
      _client.mutation('alinhamento:marcarPadrao', {'padraoId': padraoId, 'cumprido': cumprido});

  // ── Zona de Alinhamento (Crie → Siga → Revise → Reforço) ──

  Future<Zona> zona() async =>
      Zona.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:zona', {}) as Map));

  Future<RevisaoSemanaCtx> getRevisaoSemana({String? semana}) async => RevisaoSemanaCtx.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:getRevisaoSemana', {'semana': ?semana}) as Map),
  );

  Future<Map<String, dynamic>> salvarRevisaoSemana(Map<String, dynamic> data) async =>
      Map<String, dynamic>.from(await _client.mutation('alinhamento:salvarRevisaoSemana', data) as Map);

  Future<Map<String, dynamic>> statusFechamentoDia({String? dia}) async =>
      Map<String, dynamic>.from(await _client.query('alinhamento:statusFechamentoDia', {'dia': ?dia}) as Map);

  Future<FechamentoCtx> getFechamento({String? dia}) async =>
      FechamentoCtx.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:getFechamento', {'dia': ?dia}) as Map));

  Future<void> salvarFechamento(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarFechamento', data);

  Future<ReforcoCtx> getReforcoCiclo(String cicloId) async => ReforcoCtx.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:getReforcoCiclo', {'cicloId': cicloId}) as Map),
  );

  Future<Map<String, dynamic>> aplicarReforco(Map<String, dynamic> data) async =>
      Map<String, dynamic>.from(await _client.mutation('alinhamento:aplicarReforco', data) as Map);

  Future<List<InsightItem>> insights({int dias = 90}) async {
    final res = Map<String, dynamic>.from(await _client.query('alinhamento:insights', {'dias': dias}) as Map);
    return [
      for (final i in (res['itens'] as List?) ?? const []) InsightItem.fromJson(Map<String, dynamic>.from(i as Map)),
    ];
  }

  Future<RevisaoAnoCtx> getRevisaoAno({int? ano}) async => RevisaoAnoCtx.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:getRevisaoAno', {'ano': ?ano}) as Map),
  );

  Future<void> salvarRevisaoAno(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarRevisaoAno', data);

  // ── 5 Pilares da Vida Produtiva · 8 Horizontes · Ciclos · Pessoas · Octógono ──

  Future<Piramide> piramide() async =>
      Piramide.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:piramide', {}) as Map));

  Future<Horizontes> horizontes() async =>
      Horizontes.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:horizontes', {}) as Map));

  Future<Octogono> octogono() async =>
      Octogono.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:octogono', {}) as Map));

  Future<CheckinDia?> checkinHoje() async =>
      CheckinDia.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:checkinDia', {}) as Map)['atual']);

  /// Campos parciais: nivel, sonoHoras, exercicioMin, descanso, autocuidado.
  Future<void> salvarCheckinDia(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarCheckinDia', data);

  Future<void> salvarFinancas({double? rendaMensal, double? reservaAtual, int? reservaMetaMeses}) => _client.mutation(
    'alinhamento:salvarFinancas',
    {'rendaMensal': rendaMensal, 'reservaAtual': reservaAtual, 'reservaMetaMeses': reservaMetaMeses},
  );

  Future<String> criarEntrada({
    required String descricao,
    required double valor,
    String? categoria,
    String? subcategoria,
    DateTime? data,
    bool recebido = true,
    bool entrouNaConta = false,
    String? formaPagamento,
    String? lifestyleAtual,
    int? significado,
    String? contaId,
    String? contaNome,
    String recorrencia = 'unica',
    String? observacoes,
  }) async {
    final res = await _client.mutation('financeiro:createEntrada', {
      'descricao': descricao,
      'valor': valor,
      'categoria': ?categoria,
      'subcategoria': ?subcategoria,
      if (data != null) 'data': '${data.year}-${data.month.toString().padLeft(2, '0')}-${data.day.toString().padLeft(2, '0')}',
      'recebido': recebido,
      'entrouNaConta': entrouNaConta,
      'formaPagamento': ?formaPagamento,
      'lifestyleAtual': ?lifestyleAtual,
      'significado': ?significado,
      'contaId': ?contaId,
      'contaNome': ?contaNome,
      'recorrencia': recorrencia,
      'observacoes': ?observacoes,
    });
    return (res as Map)['_id'] as String;
  }

  Future<void> atualizarEntrada(String id, Map<String, dynamic> data) =>
      _client.mutation('financeiro:updateEntrada', {'id': id, ...data});

  Future<void> toggleEntrouNaConta(String id) =>
      _client.mutation('financeiro:toggleEntrouNaConta', {'id': id});

  Future<void> removerEntrada(String id) =>
      _client.mutation('financeiro:removeEntrada', {'id': id});

  Future<void> toggleSaiuDaConta(String id) =>
      _client.mutation('financeiro:toggleSaiuDaConta', {'id': id});

  Future<void> removerSaida(String id) =>
      _client.mutation('financeiro:removeSaida', {'id': id});

  // ── Investimentos ──

  Future<String> criarInvestimento(Map<String, dynamic> data) async {
    final res = await _client.mutation('financeiro:createInvestimento', data);
    return (res as Map)['_id'] as String;
  }

  Future<void> atualizarInvestimento(String id, Map<String, dynamic> data) =>
      _client.mutation('financeiro:updateInvestimento', {'id': id, ...data});

  Future<void> removerInvestimento(String id) =>
      _client.mutation('financeiro:deleteInvestimento', {'id': id});

  Future<void> toggleInvestidoNaConta(String id) =>
      _client.mutation('financeiro:toggleInvestidoNaConta', {'id': id});

  Future<void> toggleSaiuDaContaInvestimento(String id) =>
      _client.mutation('financeiro:toggleSaiuDaContaInvestimento', {'id': id});

  Future<PessoasDados> listPessoas() async =>
      PessoasDados.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:listPessoas', {}) as Map));

  Future<void> salvarPessoa(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarPessoa', data);

  Future<void> removePessoa(String id) => _client.mutation('alinhamento:removePessoa', {'id': id});

  Future<void> registrarMomento(Map<String, dynamic> data) => _client.mutation('alinhamento:registrarMomento', data);

  Future<void> removeMomento(String id) => _client.mutation('alinhamento:removeMomento', {'id': id});

  Future<List<Ciclo>> listCiclos() async {
    final res = Map<String, dynamic>.from(await _client.query('alinhamento:listCiclos', {}) as Map);
    return [for (final c in (res['ciclos'] as List?) ?? const []) Ciclo.fromJson(Map<String, dynamic>.from(c as Map))];
  }

  Future<CicloDetalhe> getCiclo(String id) async =>
      CicloDetalhe.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:getCiclo', {'id': id}) as Map));

  Future<String> createCiclo(Map<String, dynamic> data) async {
    final res = await _client.mutation('alinhamento:createCiclo', data);
    return (res as Map)['_id'] as String;
  }

  Future<void> updateCiclo(String id, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:updateCiclo', {...data, 'id': id});

  Future<void> removeCiclo(String id) => _client.mutation('alinhamento:removeCiclo', {'id': id});

  // Segundo Cérebro (app Cérebro: mesmas rotas cerebro:*, mesmo usuário).
  Future<NotasDados> listNotas({String? refTipo, String? refId}) async => NotasDados.fromJson(
    Map<String, dynamic>.from(await _client.query('cerebro:listNotas', {'refTipo': ?refTipo, 'refId': ?refId}) as Map),
  );

  Future<void> createNota(Map<String, dynamic> data) =>
      _client.mutation('cerebro:createNota', {'origem': 'triforce', ...data});

  Future<void> updateNota(String id, Map<String, dynamic> data) =>
      _client.mutation('cerebro:updateNota', {...data, 'id': id});

  Future<void> deleteNota(String id) => _client.mutation('cerebro:deleteNota', {'id': id});

  Future<BibliotecaCerebro> bibliotecaCerebro() async =>
      BibliotecaCerebro.fromJson(Map<String, dynamic>.from(await _client.query('cerebro:listLivros', {}) as Map));

  // ── Triforce: as 3 Forças ──

  Future<PainelTriforce> painelTriforce() async {
    final res = await _client.query('alinhamento:painelTriforce', {});
    return PainelTriforce.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<void> registrarEnergia(int nivel) => _client.mutation('alinhamento:registrarEnergia', {'nivel': nivel});

  Future<List<Parceiro>> listParceiros() async =>
      parceirosFromJson(await _client.query('alinhamento:listParceiros', {}));

  Future<void> salvarParceiro(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarParceiro', data);

  Future<void> removeParceiro(String id) => _client.mutation('alinhamento:removeParceiro', {'id': id});

  Future<void> marcarEnvioParceiro(String id) => _client.mutation('alinhamento:marcarEnvioParceiro', {'id': id});

  Future<ResumoParceiro> resumoParceiro() async {
    final res = Map<String, dynamic>.from(await _client.query('alinhamento:resumoParceiro', {}) as Map);
    return (assunto: (res['assunto'] as String?) ?? '', texto: (res['texto'] as String?) ?? '');
  }

  Future<List<ItemNao>> listNao() async => listaNaoFromJson(await _client.query('alinhamento:listNao', {}));

  Future<void> salvarNao(Map<String, dynamic> data) => _client.mutation('alinhamento:salvarNao', data);

  Future<void> removeNao(String id) => _client.mutation('alinhamento:removeNao', {'id': id});

  // ── Planejamento & Execução ──

  Future<PainelExecucao> painelExecucao() async {
    final res = await _client.query('alinhamento:painelExecucao', {});
    return PainelExecucao.fromJson(Map<String, dynamic>.from(res as Map));
  }

  // ── Tarefas Vitais ──

  Future<TarefasDados> listTarefas() async {
    final res = await _client.query('alinhamento:listTarefas', {});
    return TarefasDados.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Cria uma tarefa única e devolve o id.
  Future<String> criarTarefa(Map<String, dynamic> data) async {
    final res = await _client.mutation('alinhamento:addRegistro', {...data, 'tipo': 'tarefa'});
    return (res as Map)['_id'] as String;
  }

  Future<List<Cadastro>> listCadastros() async {
    final res = Map<String, dynamic>.from(await _client.query('alinhamento:listCadastros', {}) as Map);
    return [
      for (final e in (res['cadastros'] as List?) ?? const []) Cadastro.fromJson(Map<String, dynamic>.from(e as Map)),
    ].whereType<Cadastro>().toList();
  }

  Future<String> createCadastro(TipoCadastro tipo, Map<String, dynamic> data) async {
    final res = await _client.mutation('alinhamento:createCadastro', {...data, 'tipo': tipo.api});
    return (res as Map)['_id'] as String;
  }

  Future<void> updateCadastro(String id, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:updateCadastro', {...data, 'id': id});

  Future<void> removeCadastro(String id) => _client.mutation('alinhamento:removeCadastro', {'id': id});

  // ── Projetos / Planos de ação ──

  Future<ProjetosDados> listProjetos() async {
    final res = await _client.query('alinhamento:listProjetos', {});
    return ProjetosDados.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ProjetoDetalhe> getProjeto(String id) async {
    final res = await _client.query('alinhamento:getProjeto', {'id': id});
    return ProjetoDetalhe.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<String> createProjeto(Map<String, dynamic> data) async {
    final res = await _client.mutation('alinhamento:createProjeto', data);
    return (res as Map)['_id'] as String;
  }

  Future<void> updateProjeto(String id, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:updateProjeto', {...data, 'id': id});

  Future<void> removeProjeto(String id) => _client.mutation('alinhamento:removeProjeto', {'id': id});

  Future<void> addProjetoItem(String projectId, TipoItemProjeto tipo, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:addProjetoItem', {...data, 'projectId': projectId, 'tipo': tipo.api});

  Future<void> updateProjetoItem(String id, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:updateProjetoItem', {...data, 'id': id});

  Future<void> removeProjetoItem(String id) => _client.mutation('alinhamento:removeProjetoItem', {'id': id});

  /// Envia qualquer documento (PDF, imagem, planilha…) e devolve o storageId.
  Future<String> uploadArquivo(Uint8List bytes, String fileName) async {
    final postUrl = await _client.mutation('auth:generateUploadUrl', {});
    final ext = fileName.split('.').last.toLowerCase();
    final contentType = switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'txt' || 'md' => 'text/plain',
      'csv' => 'text/csv',
      'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      _ => 'application/octet-stream',
    };
    final response = await http.post(Uri.parse(postUrl as String), headers: {'Content-Type': contentType}, body: bytes);
    if (response.statusCode != 200) throw Exception('Erro ao enviar arquivo ao servidor.');
    return jsonDecode(response.body)['storageId'] as String;
  }

  Future<HabilidadesDados> listHabilidades() async {
    final res = await _client.query('alinhamento:listHabilidades', {});
    return HabilidadesDados.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<HabilidadeDetalhe> getHabilidade(String id) async {
    final res = await _client.query('alinhamento:getHabilidade', {'id': id});
    return HabilidadeDetalhe.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<void> addSkillItem(String skillId, TipoSkillItem tipo, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:addSkillItem', {...data, 'skillId': skillId, 'tipo': tipo.api});

  Future<void> updateSkillItem(String id, Map<String, dynamic> data) =>
      _client.mutation('alinhamento:updateSkillItem', {...data, 'id': id});

  Future<void> removeSkillItem(String id) => _client.mutation('alinhamento:removeSkillItem', {'id': id});

  Future<ConquistasDados> listConquistas() async {
    final res = await _client.query('alinhamento:listConquistas', {});
    return ConquistasDados.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<MetasDados> listMetas() async {
    final res = await _client.query('alinhamento:listMetas', {});
    return MetasDados.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<MetaDetalhe> getMeta(String id) async {
    final res = await _client.query('alinhamento:getMeta', {'id': id});
    return MetaDetalhe.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<HabitosDados> listHabitos() async {
    final res = await _client.query('alinhamento:listHabitos', {});
    return HabitosDados.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<RevisaoContexto> getRevisao(String identityId) async {
    final res = await _client.query('alinhamento:getRevisao', {'identityId': identityId});
    return RevisaoContexto.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Salva (ou atualiza) a revisão da semana. [criarBatalha] transforma o foco em batalha vital.
  Future<void> salvarRevisao(
    String identityId, {
    required String vitoria,
    required String desalinhamento,
    required String foco,
    required int? nota,
    bool criarBatalha = false,
    bool batalhaDiaria = false,
    String? ajuste,
    String? pillarFocoId,
    int? ansiedade,
    int? estresse,
    int? procrastinacao,
  }) => _client.mutation('alinhamento:salvarRevisao', {
    'ansiedade': ansiedade,
    'estresse': estresse,
    'procrastinacao': procrastinacao,
    'ajuste': ajuste,
    'pillarFocoId': pillarFocoId,
    'identityId': identityId,
    'vitoria': vitoria,
    'desalinhamento': desalinhamento,
    'foco': foco,
    'nota': nota,
    'criarBatalha': criarBatalha,
    'batalhaDiaria': batalhaDiaria,
  });

  Future<HojeDados> getHoje() async {
    final res = await _client.query('alinhamento:getHoje', {});
    return HojeDados.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<void> removeRegistro(String tipo, String id) =>
      _client.mutation('alinhamento:removeRegistro', {'tipo': tipo, 'id': id});

  /// Envia a imagem para `/api/convex_upload` e devolve o storageId.
  Future<String> uploadImagem(Uint8List bytes, String fileName) async {
    final postUrl = await _client.mutation('auth:generateUploadUrl', {});
    final ext = fileName.split('.').last.toLowerCase();
    final contentType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
    final response = await http.post(Uri.parse(postUrl as String), headers: {'Content-Type': contentType}, body: bytes);
    if (response.statusCode != 200) {
      throw Exception('Erro ao enviar imagem ao servidor.');
    }
    return jsonDecode(response.body)['storageId'] as String;
  }
}

final alinhamentoRepositoryProvider = Provider<AlinhamentoRepository>((ref) {
  return AlinhamentoRepository(ref.watch(convexClientProvider));
});

final visionBoardProvider = FutureProvider.autoDispose<VisionBoard>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listVisoes();
});

final visaoProvider = FutureProvider.autoDispose.family<VisaoDetalhe, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).getVisao(id);
});

final identidadesProvider = FutureProvider.autoDispose<ListaIdentidades>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listIdentidades();
});

final identidadeProvider = FutureProvider.autoDispose.family<IdentidadeDetalhe, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).getIdentidade(id);
});

final hojeProvider = FutureProvider.autoDispose<HojeDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).getHoje();
});

final revisaoProvider = FutureProvider.autoDispose.family<RevisaoContexto, String>((ref, identityId) {
  return ref.watch(alinhamentoRepositoryProvider).getRevisao(identityId);
});

final pilaresProvider = FutureProvider.autoDispose<PilaresDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listPilares();
});

final pilarProvider = FutureProvider.autoDispose.family<PilarDetalhe, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).getPilar(id);
});

final habitosProvider = FutureProvider.autoDispose<HabitosDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listHabitos();
});

final metasProvider = FutureProvider.autoDispose<MetasDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listMetas();
});

final metaProvider = FutureProvider.autoDispose.family<MetaDetalhe, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).getMeta(id);
});

final conquistasProvider = FutureProvider.autoDispose<ConquistasDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listConquistas();
});

final habilidadesProvider = FutureProvider.autoDispose<HabilidadesDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listHabilidades();
});

final habilidadeProvider = FutureProvider.autoDispose.family<HabilidadeDetalhe, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).getHabilidade(id);
});

final projetosProvider = FutureProvider.autoDispose<ProjetosDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listProjetos();
});

final projetoProvider = FutureProvider.autoDispose.family<ProjetoDetalhe, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).getProjeto(id);
});

final tarefasVitaisProvider = FutureProvider.autoDispose<TarefasDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listTarefas();
});

final cadastrosProvider = FutureProvider.autoDispose<List<Cadastro>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listCadastros();
});

final painelExecucaoProvider = FutureProvider.autoDispose<PainelExecucao>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).painelExecucao();
});

final triforceProvider = FutureProvider.autoDispose<PainelTriforce>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).painelTriforce();
});

final parceirosProvider = FutureProvider.autoDispose<List<Parceiro>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listParceiros();
});

final listaNaoProvider = FutureProvider.autoDispose<List<ItemNao>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listNao();
});

final piramideProvider = FutureProvider.autoDispose<Piramide>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).piramide();
});

final horizontesProvider = FutureProvider.autoDispose<Horizontes>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).horizontes();
});

final octogonoProvider = FutureProvider.autoDispose<Octogono>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).octogono();
});

final checkinHojeProvider = FutureProvider.autoDispose<CheckinDia?>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).checkinHoje();
});

final pessoasProvider = FutureProvider.autoDispose<PessoasDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listPessoas();
});

final ciclosProvider = FutureProvider.autoDispose<List<Ciclo>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listCiclos();
});

final cicloProvider = FutureProvider.autoDispose.family<CicloDetalhe, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).getCiclo(id);
});

/// Notas do Segundo Cérebro: todas (null) ou de uma referência "tipo:id".
final notasProvider = FutureProvider.autoDispose.family<NotasDados, String?>((ref, chave) {
  final partes = chave?.split(':');
  return ref
      .watch(alinhamentoRepositoryProvider)
      .listNotas(refTipo: partes?.first, refId: partes == null || partes.length < 2 ? null : partes[1]);
});

final bibliotecaProvider = FutureProvider.autoDispose<BibliotecaCerebro>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).bibliotecaCerebro();
});

final zonaProvider = FutureProvider.autoDispose<Zona>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).zona();
});

final revisaoSemanaProvider = FutureProvider.autoDispose<RevisaoSemanaCtx>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).getRevisaoSemana();
});

final fechamentoProvider = FutureProvider.autoDispose<FechamentoCtx>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).getFechamento();
});

final reforcoProvider = FutureProvider.autoDispose.family<ReforcoCtx, String>((ref, cicloId) {
  return ref.watch(alinhamentoRepositoryProvider).getReforcoCiclo(cicloId);
});

final insightsProvider = FutureProvider.autoDispose.family<List<InsightItem>, int>((ref, dias) {
  return ref.watch(alinhamentoRepositoryProvider).insights(dias: dias);
});

final revisaoAnoProvider = FutureProvider.autoDispose.family<RevisaoAnoCtx, int?>((ref, ano) {
  return ref.watch(alinhamentoRepositoryProvider).getRevisaoAno(ano: ano);
});

final governantesProvider = FutureProvider.autoDispose<Governantes>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).getGovernantes();
});

final yinYangProvider = FutureProvider.autoDispose<YinYang>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).yinYang();
});

final idPilaresProvider = FutureProvider.autoDispose.family<IdPilares, String>((ref, identityId) {
  return ref.watch(alinhamentoRepositoryProvider).getIdPilares(identityId);
});

final forcaIdsProvider = FutureProvider.autoDispose<Map<String, ForcaResumo>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).forcaIds();
});

final padroesHojeProvider = FutureProvider.autoDispose<List<PadraoId>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).padroesHoje();
});

final visoesInfinitasProvider = FutureProvider.autoDispose<VisoesInfinitasDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).visoesInfinitas();
});

final tresForcasProvider = FutureProvider.autoDispose<TresForcas>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).tresForcas();
});

final contribuicoesProvider = FutureProvider.autoDispose<ContribuicoesDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listContribuicoes();
});

final semanaIdealProvider = FutureProvider.autoDispose<SemanaIdeal>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).getSemanaIdeal();
});

final pilarSignificadoProvider = FutureProvider.autoDispose.family<PilarSignificado, String>((ref, pillarId) {
  return ref.watch(alinhamentoRepositoryProvider).pilarSignificado(pillarId);
});

final rituaisProvider = FutureProvider.autoDispose<List<Ritual>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listRituais();
});

final ritualProvider = FutureProvider.autoDispose.family<RitualDetalhe, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).getRitual(id);
});

final habilidadesValiosasProvider = FutureProvider.autoDispose<HabilidadesValiosas>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).habilidadesValiosas();
});

final aplicacaoHabilidadeProvider = FutureProvider.autoDispose.family<AplicacaoHabilidade, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).aplicacaoHabilidade(id);
});

final habilidadesNecessariasProvider = FutureProvider.autoDispose.family<HabilidadesNecessarias, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).habilidadesNecessarias(id);
});

final focoAgoraProvider = FutureProvider.autoDispose<FocoAgora>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).focoAgora();
});

final checklistPlanoProvider = FutureProvider.autoDispose.family<ChecklistPlano, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).checklistPlano(id);
});

final fatoresProvider = FutureProvider.autoDispose<List<FatorPerformance>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listFatores();
});

/// Diário de Performance (null = todos os projetos).
final diarioProvider = FutureProvider.autoDispose.family<List<RegistroDiario>, String?>((ref, projectId) {
  return ref.watch(alinhamentoRepositoryProvider).listDiario(projectId: projectId);
});

final diarioSemanaProvider = FutureProvider.autoDispose<DiarioSemana>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).diarioSemana();
});

final zonaAlinhamentoProvider = FutureProvider.autoDispose<ZonaAlinhamento>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).zonaAlinhamento();
});

/// Calendário Vital de uma semana (chave = segunda-feira, YYYY-MM-DD).
final calendarioVitalProvider = FutureProvider.autoDispose.family<CalendarioVital, String>((ref, de) {
  return ref.watch(alinhamentoRepositoryProvider).calendarioVital(de);
});

/// Mês ativo do Planner Financeiro (formato YYYY-MM).
final mesSelecionadoPlannerProvider = StateProvider<String>((ref) {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}';
});

final plannerFinanceiroProvider = FutureProvider.autoDispose<PlannerFinanceiro>((ref) {
  final mes = ref.watch(mesSelecionadoPlannerProvider);
  return ref.watch(alinhamentoRepositoryProvider).plannerFinanceiro(mes: mes);
});

final gamificacaoProvider = FutureProvider.autoDispose<Gamificacao>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).gamificacao();
});

/// Um dia (YYYY-MM-DD) com campos e calculados.
final diaProvider = FutureProvider.autoDispose.family<DiaCiclo, String>((ref, dia) {
  return ref.watch(alinhamentoRepositoryProvider).getDia(dia);
});

/// Dias de um ciclo (null = ciclo atual).
final diasProvider = FutureProvider.autoDispose.family<DiasCiclo, String?>((ref, cicloId) {
  return ref.watch(alinhamentoRepositoryProvider).listDias(cicloId: cicloId);
});

/// Dias de um mês ('YYYY-MM').
final diasMesProvider = FutureProvider.autoDispose.family<DiasCiclo, String>((ref, mes) {
  final p = mes.split('-').map(int.parse).toList();
  final ultimo = DateTime(p[0], p[1] + 1, 0).day.toString().padLeft(2, '0');
  return ref.watch(alinhamentoRepositoryProvider).listDias(de: '$mes-01', ate: '$mes-$ultimo');
});

final gratidaoProvider = FutureProvider.autoDispose<DiarioGratidao>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listGratidao();
});

final gratidaoDetalheProvider = FutureProvider.autoDispose.family<GratidaoDetalhe, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).getGratidao(id);
});

final alimentosProvider = FutureProvider.autoDispose<Alimentos>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listAlimentos();
});

final refeicoesProvider = FutureProvider.autoDispose<List<Refeicao>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listRefeicoes();
});

final corridasProvider = FutureProvider.autoDispose<Corridas>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listCorridas();
});

final bemEstarProvider = FutureProvider.autoDispose<BemEstar>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).bemEstar();
});

/// Santuário do Sono: análise estratégica no período (30/90/180 dias).
final sonoEstrategicoProvider = FutureProvider.autoDispose.family<SonoEstrategico, int>((ref, dias) {
  return ref.watch(alinhamentoRepositoryProvider).sonoEstrategico(dias);
});

// ── Planner de Ação / Projetos ⚡ (OKR · 12 Semanas · SCRUM · PDCA · Gemba Kaizen) ──

extension AlinhamentoPlannerRepository on AlinhamentoRepository {
  Future<PainelPlanner> planner() async =>
      PainelPlanner.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:planner', {}) as Map));

  Future<PlanoAgil> planoAgil(String id) async =>
      PlanoAgil.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:planoAgil', {'id': id}) as Map));

  Future<KaizensPayload> listKaizens() async =>
      KaizensPayload.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:listKaizens', {}) as Map));

  Future<String> criarPlanoPoderoso(Map<String, dynamic> data) async =>
      ((await _client.mutation('alinhamento:criarPlanoPoderoso', data)) as Map)['_id'] as String;

  /// Mutations do planner por nome curto (ex.: 'checkinKR', 'moverTarefa', 'fecharSprint').
  Future<Map<String, dynamic>> plannerAcao(String nome, Map<String, dynamic> data) async {
    final r = await _client.mutation('alinhamento:$nome', data);
    return r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
  }
}

final plannerProvider = FutureProvider.autoDispose<PainelPlanner>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).planner();
});

final planoAgilProvider = FutureProvider.autoDispose.family<PlanoAgil, String>((ref, id) {
  return ref.watch(alinhamentoRepositoryProvider).planoAgil(id);
});

final kaizensProvider = FutureProvider.autoDispose<KaizensPayload>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listKaizens();
});

// ── Zona de Ação ⚔️ (priorização em camadas + 6 passos da execução diária) ──

extension AlinhamentoAcaoRepository on AlinhamentoRepository {
  Future<ZonaAcao> zonaAcao() async =>
      ZonaAcao.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:zonaAcao', {}) as Map));

  /// definirVital3 · blocarHorario · adiarBatalha · marcarPasso · salvarExecucaoDia
  Future<void> acaoDia(String nome, Map<String, dynamic> data) => _client.mutation('alinhamento:$nome', data);
}

final zonaAcaoProvider = FutureProvider.autoDispose<ZonaAcao>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).zonaAcao();
});

/// Sequência de check-ins matinais (dias seguidos, recorde e últimos 7 dias).
class CheckinStreak {
  final int atual;
  final int melhor;
  final bool feitoHoje;
  final int total;
  final List<({String dia, bool feito, bool pulou})> ultimos7;

  /// Dias dos últimos 30 em que o check-in foi pulado e não feito depois.
  final int pulos30;
  final List<({String dia, String motivo, int vezes})> pulosRecentes;
  const CheckinStreak({
    required this.atual,
    required this.melhor,
    required this.feitoHoje,
    required this.total,
    required this.ultimos7,
    this.pulos30 = 0,
    this.pulosRecentes = const [],
  });

  factory CheckinStreak.fromJson(Map<String, dynamic> j) => CheckinStreak(
    atual: (j['atual'] as num?)?.toInt() ?? 0,
    melhor: (j['melhor'] as num?)?.toInt() ?? 0,
    feitoHoje: j['feitoHoje'] == true,
    total: (j['total'] as num?)?.toInt() ?? 0,
    ultimos7: [
      for (final e in (j['ultimos7'] as List? ?? const []))
        (dia: '${(e as Map)['dia']}', feito: e['feito'] == true, pulou: e['pulou'] == true),
    ],
    pulos30: (j['pulos30'] as num?)?.toInt() ?? 0,
    pulosRecentes: [
      for (final e in (j['pulosRecentes'] as List? ?? const []))
        (
          dia: '${(e as Map)['dia']}',
          motivo: '${e['motivo'] ?? ''}',
          vezes: (e['vezes'] as num?)?.toInt() ?? 1,
        ),
    ],
  );
}

final checkinStreakProvider = FutureProvider.autoDispose<CheckinStreak>((ref) async {
  final client = ref.watch(alinhamentoRepositoryProvider);
  return client.checkinStreak();
});

/// Hora (local) a partir da qual o Fechamento do Dia de hoje abre.
const kFechamentoHoraLiberacao = 20;

/// O fechamento de HOJE já pode ser feito? (dias passados sempre podem)
bool fechamentoLiberado([DateTime? agora]) =>
    (agora ?? DateTime.now()).hour >= kFechamentoHoraLiberacao;

/// Status do fechamento de um dia: se o dia anterior está pendente e a sequência de noites fechadas.
class FechamentoStatus {
  final String dia;
  final bool fechado;
  final String diaAnterior;
  final bool diaAnteriorFechado;
  final int sequencia;
  final int melhorSequencia;
  final List<({String dia, bool fechado})> ultimos7;
  const FechamentoStatus({
    required this.dia,
    required this.fechado,
    required this.diaAnterior,
    required this.diaAnteriorFechado,
    required this.sequencia,
    required this.melhorSequencia,
    required this.ultimos7,
  });

  factory FechamentoStatus.fromJson(Map<String, dynamic> j) => FechamentoStatus(
    dia: '${j['dia'] ?? ''}',
    fechado: j['fechado'] == true,
    diaAnterior: '${j['diaAnterior'] ?? ''}',
    diaAnteriorFechado: j['diaAnteriorFechado'] != false,
    sequencia: (j['sequencia'] as num?)?.toInt() ?? 0,
    melhorSequencia: (j['melhorSequencia'] as num?)?.toInt() ?? 0,
    ultimos7: [
      for (final e in (j['ultimos7'] as List? ?? const []))
        (dia: '${(e as Map)['dia']}', fechado: e['fechado'] == true),
    ],
  );
}

final fechamentoStatusProvider = FutureProvider.autoDispose.family<FechamentoStatus, String?>((ref, dia) async {
  final repo = ref.watch(alinhamentoRepositoryProvider);
  return FechamentoStatus.fromJson(await repo.statusFechamentoDia(dia: dia));
});

/// Dia (YYYY-MM-DD) anterior que ainda não foi fechado, ou null se está tudo em dia.
/// Em caso de erro de rede não bloqueia o usuário (retorna null).
final fechamentoPendenteProvider = FutureProvider.autoDispose<String?>((ref) async {
  try {
    final s = await ref.watch(fechamentoStatusProvider(null).future);
    return s.diaAnteriorFechado ? null : s.diaAnterior;
  } catch (_) {
    return null;
  }
});

/// Check-ins e pulos de uma semana (7 dias a partir de `inicio`), para a revisão semanal.
final checkinSemanaProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, inicio) async {
  final repo = ref.watch(alinhamentoRepositoryProvider);
  return repo.checkinSemana(inicio);
});

extension CheckinStreakRepository on AlinhamentoRepository {
  Future<Map<String, dynamic>> checkinSemana(String inicio) async =>
      Map<String, dynamic>.from(await _client.query('alinhamento:checkinSemana', {'inicio': inicio}) as Map);

  Future<void> registrarPuloCheckin(String motivo) =>
      _client.mutation('alinhamento:registrarPuloCheckin', {'motivo': motivo});

  Future<CheckinStreak> checkinStreak() async =>
      CheckinStreak.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:checkinStreak', {}) as Map));
}

/// Indica se o Check-in Matinal do dia atual já foi preenchido.
final checkinMatinalFeitoProvider = Provider.autoDispose<bool>((ref) {
  final asyncZ = ref.watch(zonaAcaoProvider);
  return asyncZ.maybeWhen(
    data: (z) => z.checkinMatinalFeito,
    orElse: () => false,
  );
});

// ── Planejamento Semanal com Camadas de Priorização 🎯 ──

extension AlinhamentoSemanaRepository on AlinhamentoRepository {
  /// semana: '' (atual), 'proxima' ou uma data da semana.
  Future<PlanejamentoSemanal> planejamentoSemanal(String semana) async => PlanejamentoSemanal.fromJson(
    Map<String, dynamic>.from(
      await _client.query('alinhamento:planejamentoSemanal', {if (semana.isNotEmpty) 'inicio': semana}) as Map,
    ),
  );
}

final planejamentoSemanalProvider = FutureProvider.autoDispose.family<PlanejamentoSemanal, String>((ref, semana) {
  return ref.watch(alinhamentoRepositoryProvider).planejamentoSemanal(semana);
});

// ── Ciclos de Revisão & Ciclo de Resultados 🎯 ──

extension AlinhamentoResultadosRepository on AlinhamentoRepository {
  Future<CiclosResultados> ciclosResultados() async => CiclosResultados.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:ciclosResultados', {}) as Map),
  );

  /// mes: '' (atual) ou 'YYYY-MM-01'.
  Future<RevisaoMensal> revisaoMes(String mes) async => RevisaoMensal(
    Map<String, dynamic>.from(await _client.query('alinhamento:revisaoMes', {if (mes.isNotEmpty) 'mes': mes}) as Map),
  );

  Future<List<Refinamento>> refinamentos() async {
    final r = Map<String, dynamic>.from(await _client.query('alinhamento:refinamentos', {}) as Map);
    return ((r['refinamentos'] as List?) ?? const [])
        .map((e) => Refinamento.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}

final ciclosResultadosProvider = FutureProvider.autoDispose<CiclosResultados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).ciclosResultados();
});

final revisaoMesProvider = FutureProvider.autoDispose.family<RevisaoMensal, String>((ref, mes) {
  return ref.watch(alinhamentoRepositoryProvider).revisaoMes(mes);
});

final refinamentosProvider = FutureProvider.autoDispose<List<Refinamento>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).refinamentos();
});

// ── Planejamento Trimestral (12 semanas) 📅 ──

extension AlinhamentoTrimestreRepository on AlinhamentoRepository {
  /// cicloId: '' = ciclo ativo.
  Future<PlanejamentoTrimestral> planejamentoTrimestral(String cicloId) async => PlanejamentoTrimestral.fromJson(
    Map<String, dynamic>.from(
      await _client.query('alinhamento:planejamentoTrimestral', {if (cicloId.isNotEmpty) 'cicloId': cicloId}) as Map,
    ),
  );
}

final planejamentoTrimestralProvider = FutureProvider.autoDispose.family<PlanejamentoTrimestral, String>((
  ref,
  cicloId,
) {
  return ref.watch(alinhamentoRepositoryProvider).planejamentoTrimestral(cicloId);
});

// ── Semanas 🗓 (banco de revisão semanal) ──

extension AlinhamentoSemanasRepository on AlinhamentoRepository {
  Future<SemanasPayload> listSemanas({String? mes}) async => SemanasPayload.fromJson(
    Map<String, dynamic>.from(await _client.query('alinhamento:listSemanas', {'mes': ?mes}) as Map),
  );

  Future<SemanaRegistro> getSemanaRegistro(String inicio) async => SemanaRegistro(
    Map<String, dynamic>.from(
      await _client.query('alinhamento:getSemanaRegistro', {if (inicio.isNotEmpty) 'inicio': inicio}) as Map,
    ),
  );
}

final semanasProvider = FutureProvider.autoDispose<SemanasPayload>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listSemanas();
});

/// Semanas que tocam um mês ('YYYY-MM').
final semanasMesProvider = FutureProvider.autoDispose.family<SemanasPayload, String>((ref, mes) {
  return ref.watch(alinhamentoRepositoryProvider).listSemanas(mes: mes);
});

final semanaRegistroProvider = FutureProvider.autoDispose.family<SemanaRegistro, String>((ref, inicio) {
  return ref.watch(alinhamentoRepositoryProvider).getSemanaRegistro(inicio);
});

// ── Meses 📅 e Trimestres 🎯 (bancos de revisão com KPIs) ──

extension AlinhamentoMesesRepository on AlinhamentoRepository {
  Future<List<MesRegistro>> listMeses(int ano) async {
    final r = Map<String, dynamic>.from(await _client.query('alinhamento:listMeses', {'ano': ano}) as Map);
    return ((r['meses'] as List?) ?? const []).map((e) => MesRegistro(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<MesRegistro> getMes(String mes) async => MesRegistro(
    Map<String, dynamic>.from(await _client.query('alinhamento:getMes', {if (mes.isNotEmpty) 'mes': mes}) as Map),
  );

  Future<TrimestreRevisao> getTrimestreRevisao(String cicloId) async => TrimestreRevisao(
    Map<String, dynamic>.from(
      await _client.query('alinhamento:getTrimestreRevisao', {if (cicloId.isNotEmpty) 'cicloId': cicloId}) as Map,
    ),
  );
}

final mesesProvider = FutureProvider.autoDispose.family<List<MesRegistro>, int>((ref, ano) {
  return ref.watch(alinhamentoRepositoryProvider).listMeses(ano);
});

final mesProvider = FutureProvider.autoDispose.family<MesRegistro, String>((ref, mes) {
  return ref.watch(alinhamentoRepositoryProvider).getMes(mes);
});

final trimestreRevisaoProvider = FutureProvider.autoDispose.family<TrimestreRevisao, String>((ref, cicloId) {
  return ref.watch(alinhamentoRepositoryProvider).getTrimestreRevisao(cicloId);
});

// ── Anos 🧭 (banco de revisão anual) ──

extension AlinhamentoAnosRepository on AlinhamentoRepository {
  Future<List<AnoRegistro>> listAnos() async {
    final r = Map<String, dynamic>.from(await _client.query('alinhamento:listAnos', {}) as Map);
    return ((r['anos'] as List?) ?? const []).map((e) => AnoRegistro(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<AnoRegistro> getAno(int ano) async =>
      AnoRegistro(Map<String, dynamic>.from(await _client.query('alinhamento:getAno', {'ano': ano}) as Map));
}

final anosProvider = FutureProvider.autoDispose<List<AnoRegistro>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listAnos();
});

final anoProvider = FutureProvider.autoDispose.family<AnoRegistro, int>((ref, ano) {
  return ref.watch(alinhamentoRepositoryProvider).getAno(ano);
});

// ── Planner de Metas 🎯 ──

extension AlinhamentoMetasPlannerRepository on AlinhamentoRepository {
  Future<PlannerMetas> plannerMetas(int? ano) async => PlannerMetas(
    Map<String, dynamic>.from(
      await _client.query('alinhamento:plannerMetas', {
        'ano': ?ano,
        if (ano != null) 'anoExplicito': true,
      }) as Map,
    ),
  );

  Future<List<MetaPlanner>> metasHoje() async {
    final r = Map<String, dynamic>.from(await _client.query('alinhamento:metasHoje', {}) as Map);
    return ((r['metas'] as List?) ?? const []).map((e) => MetaPlanner(Map<String, dynamic>.from(e as Map))).toList();
  }
}

final plannerMetasProvider = FutureProvider.autoDispose.family<PlannerMetas, int?>((ref, ano) {
  return ref.watch(alinhamentoRepositoryProvider).plannerMetas(ano);
});

final metasHojeProvider = FutureProvider.autoDispose<List<MetaPlanner>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).metasHoje();
});

// ── Mapa de Decomposição de Metas por Pilar 🎯 ──

extension AlinhamentoMapaRepository on AlinhamentoRepository {
  Future<Map<String, dynamic>> mapaDecomposicao() async =>
      Map<String, dynamic>.from(await _client.query('alinhamento:mapaDecomposicao', {}) as Map);
}

final mapaDecomposicaoProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).mapaDecomposicao();
});

// ── Tipos de meta (processo · consistência · resultado · jornada) ──

extension AlinhamentoTiposMetaRepository on AlinhamentoRepository {
  Future<Map<String, dynamic>> opcoesTiposMeta() async =>
      Map<String, dynamic>.from(await _client.query('alinhamento:opcoesTiposMeta', {}) as Map);
}

final opcoesTiposMetaProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).opcoesTiposMeta();
});

// ── Zona de Revisão de Ciclos 🔁 ──

extension AlinhamentoZonaRevisaoRepository on AlinhamentoRepository {
  Future<Map<String, dynamic>> zonaRevisao() async =>
      Map<String, dynamic>.from(await _client.query('alinhamento:zonaRevisao', {}) as Map);
}

final zonaRevisaoProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).zonaRevisao();
});

// ── 🚀 Comece aqui (onboarding guiado) ──

extension AlinhamentoComeceRepository on AlinhamentoRepository {
  Future<Map<String, dynamic>> comeceAqui() async =>
      Map<String, dynamic>.from(await _client.query('alinhamento:comeceAqui', {}) as Map);
}

final comeceAquiProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final r = await ref.watch(alinhamentoRepositoryProvider).comeceAqui();
  if (r['concluido'] == true) ref.invalidate(comeceConcluidoProvider);
  return r;
});

/// Só diz se o onboarding terminou (consulta leve, mantida em cache para a barra de navegação).
final comeceConcluidoProvider = FutureProvider<bool>((ref) async {
  final r = await ref.watch(alinhamentoRepositoryProvider)._client.query('alinhamento:comeceStatus', {});
  return (r as Map)['concluido'] == true;
});

// ── 🤖 Tri: assistente flutuante (cria ID, meta anual, hábito e tarefa vital) ──

extension AlinhamentoAssistenteRepository on AlinhamentoRepository {
  Future<Map<String, dynamic>> assistenteOpcoes() async =>
      Map<String, dynamic>.from(await _client.query('alinhamento:assistenteOpcoes', {}) as Map);

  /// addRegistro que devolve o id do registro criado.
  Future<String?> addRegistroComId(String tipo, Map<String, dynamic> data, {String? identityId}) async {
    final r = await _client.mutation('alinhamento:addRegistro', {...data, 'tipo': tipo, 'identityId': ?identityId});
    return r is Map ? (r['_id'] ?? r['id']) as String? : null;
  }
}

// ── ⚙️ Configurações + 🔔 Lembretes ──

extension AlinhamentoConfigRepository on AlinhamentoRepository {
  Future<Map<String, dynamic>> configuracoes() async =>
      Map<String, dynamic>.from(await _client.query('alinhamento:configuracoes', {}) as Map);

  Future<void> salvarConfiguracoes(Map<String, dynamic> valores) =>
      _client.mutation('alinhamento:salvarConfiguracoes', {'valores': valores});

  Future<void> restaurarConfiguracoes() => _client.mutation('alinhamento:restaurarConfiguracoes', {});

  Future<void> testarLembreteEmail() => _client.mutation('alinhamento:testarLembreteEmail', {});

  Future<List<Map<String, dynamic>>> lembretes() async {
    final r = await _client.query('alinhamento:lembretes', {});
    return r is List ? r.map((e) => Map<String, dynamic>.from(e as Map)).toList() : const [];
  }

  Future<void> marcarLembreteVisto({String? chave, List<String>? chaves}) =>
      _client.mutation('alinhamento:marcarLembreteVisto', {'chave': ?chave, 'chaves': ?chaves});
}

final configuracoesProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).configuracoes();
});

final lembretesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).lembretes();
});

// ── 🔔 Web Push ──
extension AlinhamentoPushRepository on AlinhamentoRepository {
  /// Chave pública VAPID; nula enquanto o servidor não tiver o push configurado.
  Future<String?> pushChave() async {
    final res = await _client.query('alinhamento:pushChave', {}) as Map;
    return res['chave'] as String?;
  }

  Future<void> pushInscrever(Map<String, dynamic> subscription) =>
      _client.mutation('alinhamento:pushInscrever', {'subscription': subscription});

  Future<void> pushRemover(String endpoint) =>
      _client.mutation('alinhamento:pushRemover', {'endpoint': endpoint});
}

// ── 👤 Perfil (foto no chat do Tri) ──

extension AlinhamentoPerfilRepository on AlinhamentoRepository {
  Future<Map<String, dynamic>> perfil() async =>
      Map<String, dynamic>.from(await _client.query('alinhamento:perfil', {}) as Map);

  Future<void> salvarFotoPerfil(String? storageId) =>
      _client.mutation('alinhamento:salvarFotoPerfil', {'storageId': storageId});
}

/// Mantido em cache: o chat do Tri mostra a foto em todas as mensagens do usuário.
final perfilProvider = FutureProvider<Map<String, dynamic>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).perfil();
});

// ── 📲 Telegram (saídas financeiras pelo bot) ──

extension AlinhamentoTelegramRepository on AlinhamentoRepository {
  Future<Map<String, dynamic>> telegramStatus() async =>
      Map<String, dynamic>.from(await _client.query('alinhamento:telegramStatus', {}) as Map);

  Future<Map<String, dynamic>> telegramConectar() async =>
      Map<String, dynamic>.from(await _client.mutation('alinhamento:telegramConectar', {}) as Map);

  Future<void> telegramDesconectar() => _client.mutation('alinhamento:telegramDesconectar', {});
}

final telegramStatusProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).telegramStatus();
});

// ── 🎯 Planejamento Financeiro / Desejos & Metas (Notion DB) ──

extension AlinhamentoPlanejamentoRepository on AlinhamentoRepository {
  Future<Map<String, dynamic>> listPlanejamentos() async =>
      Map<String, dynamic>.from(await _client.query('financeiro:listPlanejamentos', {}) as Map);

  Future<void> savePlanejamento(Map<String, dynamic> data) =>
      _client.mutation('financeiro:savePlanejamento', data);

  Future<void> deletePlanejamento(String id) =>
      _client.mutation('financeiro:deletePlanejamento', {'id': id});

  Future<void> togglePlanejamentoConcluido(String id) =>
      _client.mutation('financeiro:togglePlanejamentoConcluido', {'id': id});

  Future<void> adicionarAportePlanejamento(String id, double valor) =>
      _client.mutation('financeiro:adicionarAportePlanejamento', {'id': id, 'valor': valor});
}

// ── 🏦 Contas Bancárias (Notion DB) ──

extension AlinhamentoContasRepository on AlinhamentoRepository {
  Future<Map<String, dynamic>> listContas({String? mes}) async =>
      Map<String, dynamic>.from(await _client.query('financeiro:listContas', {'mes': ?mes}) as Map);

  Future<void> saveConta(Map<String, dynamic> data) =>
      _client.mutation('financeiro:saveConta', data);

  Future<void> deleteConta(String id) =>
      _client.mutation('financeiro:deleteConta', {'id': id});

  Future<void> toggleContaAtiva(String id) =>
      _client.mutation('financeiro:toggleContaAtiva', {'id': id});

  Future<void> ajustarSaldoConta(String id, double novoSaldo) =>
      _client.mutation('financeiro:ajustarSaldoConta', {'id': id, 'saldo': novoSaldo, 'saldoAtual': novoSaldo});
}

// ── 🌟 Lei da Atração & Declarações de Poder (Triforce) ──

extension AlinhamentoLeiAtracaoRepository on AlinhamentoRepository {
  Future<LeiAtracaoDados> leiAtracao() async =>
      LeiAtracaoDados.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:leiAtracaoDados', {}) as Map));

  Future<void> recitarDeclaracao(String id) =>
      _client.mutation('alinhamento:recitarDeclaracao', {'id': id});

  Future<void> salvarDeclaracao(Map<String, dynamic> data) =>
      _client.mutation('alinhamento:salvarDeclaracao', data);

  Future<void> removerDeclaracao(String id) =>
      _client.mutation('alinhamento:removerDeclaracao', {'id': id});
}

final leiAtracaoProvider = FutureProvider.autoDispose<LeiAtracaoDados>((ref) {
  ref.listen(plannerFinanceiroProvider, (_, next) {
    if (next.hasValue) ref.invalidateSelf();
  });
  return ref.watch(alinhamentoRepositoryProvider).leiAtracao();
});

// ── 💰 Modelo de Dinheiro / Framework de Liberdade (@gurisonhador) ──

extension AlinhamentoModeloDinheiroRepository on AlinhamentoRepository {
  Future<ModeloDinheiroDados> modeloDinheiro() async =>
      ModeloDinheiroDados.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:modeloDinheiro', {}) as Map));

  Future<ModeloDinheiroDados> salvarModeloDinheiro({
    required double lifestyleIdealMensal,
    double taxaLiberdadePct = 13.0,
  }) async =>
      ModeloDinheiroDados.fromJson(Map<String, dynamic>.from(await _client.mutation('alinhamento:salvarModeloDinheiro', {
        'lifestyleIdealMensal': lifestyleIdealMensal,
        'taxaLiberdadePct': taxaLiberdadePct,
      }) as Map));
}

final modeloDinheiroProvider = FutureProvider.autoDispose<ModeloDinheiroDados>((ref) {
  ref.listen(plannerFinanceiroProvider, (_, next) {
    if (next.hasValue) ref.invalidateSelf();
  });
  ref.listen(ativosCaixaProvider, (_, next) {
    if (next.hasValue) ref.invalidateSelf();
  });
  return ref.watch(alinhamentoRepositoryProvider).modeloDinheiro();
});

// ── 🧠💰 Framework de Decisão Financeira (@gurisonhador) ──

extension AlinhamentoDecisaoFinanceiraRepository on AlinhamentoRepository {
  Future<DecisaoFinanceiraDados> decisaoFinanceira() async =>
      DecisaoFinanceiraDados.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:decisaoFinanceira', {}) as Map));

  Future<ResultadoSimulacaoCompra> simularDecisaoCompra(double valor) async =>
      ResultadoSimulacaoCompra.fromJson(Map<String, dynamic>.from(await _client.mutation('alinhamento:simularDecisaoCompra', {
        'valor': valor,
      }) as Map));
}

final decisaoFinanceiraProvider = FutureProvider.autoDispose<DecisaoFinanceiraDados>((ref) {
  ref.listen(plannerFinanceiroProvider, (_, next) {
    if (next.hasValue) ref.invalidateSelf();
  });
  return ref.watch(alinhamentoRepositoryProvider).decisaoFinanceira();
});

// ── 📈 Ativos Geradores de Caixa (Investimentos) ────────────────────────────

class AtivoCaixaItem {
  final String id;
  final String nome;
  final String categoria;
  final double valorInvestido;
  final double rendaMensal;
  final double taxaAnualPct;
  final String? instituicao;
  final String? observacoes;
  final bool ativo;

  const AtivoCaixaItem({
    required this.id,
    required this.nome,
    required this.categoria,
    required this.valorInvestido,
    required this.rendaMensal,
    required this.taxaAnualPct,
    this.instituicao,
    this.observacoes,
    required this.ativo,
  });

  factory AtivoCaixaItem.fromJson(Map<String, dynamic> j) => AtivoCaixaItem(
    id: (j['id'] ?? '').toString(),
    nome: (j['nome'] ?? '').toString(),
    categoria: (j['categoria'] ?? 'fundos_imobiliarios').toString(),
    valorInvestido: (j['valorInvestido'] as num?)?.toDouble() ?? 0,
    rendaMensal: (j['rendaMensal'] as num?)?.toDouble() ?? 0,
    taxaAnualPct: (j['taxaAnualPct'] as num?)?.toDouble() ?? 0,
    instituicao: j['instituicao'] as String?,
    observacoes: j['observacoes'] as String?,
    ativo: j['ativo'] != false,
  );
}

class AtivosCaixaDados {
  final List<AtivoCaixaItem> ativos;
  final double totalInvestido;
  final double rendaMensalTotal;
  final double yieldAnualMedio;
  final int quantidade;

  const AtivosCaixaDados({
    required this.ativos,
    required this.totalInvestido,
    required this.rendaMensalTotal,
    required this.yieldAnualMedio,
    required this.quantidade,
  });

  factory AtivosCaixaDados.fromJson(Map<String, dynamic> j) {
    final resumo = Map<String, dynamic>.from((j['resumo'] as Map?) ?? {});
    final list = (j['ativos'] as List? ?? [])
        .map((e) => AtivoCaixaItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return AtivosCaixaDados(
      ativos: list,
      totalInvestido: (resumo['totalInvestido'] as num?)?.toDouble() ?? 0,
      rendaMensalTotal: (resumo['rendaMensalTotal'] as num?)?.toDouble() ?? 0,
      yieldAnualMedio: (resumo['yieldAnualMedio'] as num?)?.toDouble() ?? 0,
      quantidade: (resumo['quantidade'] as num?)?.toInt() ?? 0,
    );
  }
}

// ── 🚀 Rendimentos Ativos (Big Money R$ 100k+ / Good Money R$ 10k+) ─────────

class RendimentoAtivoItem {
  final String id;
  final String nome;
  final String faixa; // 'big_money' | 'good_money' | 'base'
  final double valorMensal;
  final double potencialMensal;
  final String categoria;
  final String? habilidadeChave;
  final String status; // 'ativo' | 'em_escala' | 'pausado'
  final String? observacoes;

  const RendimentoAtivoItem({
    required this.id,
    required this.nome,
    required this.faixa,
    required this.valorMensal,
    required this.potencialMensal,
    required this.categoria,
    this.habilidadeChave,
    required this.status,
    this.observacoes,
  });

  factory RendimentoAtivoItem.fromJson(Map<String, dynamic> j) => RendimentoAtivoItem(
    id: (j['id'] ?? '').toString(),
    nome: (j['nome'] ?? '').toString(),
    faixa: (j['faixa'] ?? 'good_money').toString(),
    valorMensal: (j['valorMensal'] as num?)?.toDouble() ?? 0,
    potencialMensal: (j['potencialMensal'] as num?)?.toDouble() ?? 0,
    categoria: (j['categoria'] ?? 'Serviço / Consultoria').toString(),
    habilidadeChave: j['habilidadeChave'] as String?,
    status: (j['status'] ?? 'ativo').toString(),
    observacoes: j['observacoes'] as String?,
  );
}

class RendimentosAtivosDados {
  final List<RendimentoAtivoItem> rendimentos;
  final double totalMensal;
  final double totalPotencial;
  final double totalBigMoney;
  final double totalGoodMoney;
  final int qtdBigMoney;
  final int qtdGoodMoney;

  const RendimentosAtivosDados({
    required this.rendimentos,
    required this.totalMensal,
    required this.totalPotencial,
    required this.totalBigMoney,
    required this.totalGoodMoney,
    required this.qtdBigMoney,
    required this.qtdGoodMoney,
  });

  factory RendimentosAtivosDados.fromJson(Map<String, dynamic> j) {
    final resumo = Map<String, dynamic>.from((j['resumo'] as Map?) ?? {});
    final list = (j['rendimentos'] as List? ?? [])
        .map((e) => RendimentoAtivoItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return RendimentosAtivosDados(
      rendimentos: list,
      totalMensal: (resumo['totalMensal'] as num?)?.toDouble() ?? 0,
      totalPotencial: (resumo['totalPotencial'] as num?)?.toDouble() ?? 0,
      totalBigMoney: (resumo['totalBigMoney'] as num?)?.toDouble() ?? 0,
      totalGoodMoney: (resumo['totalGoodMoney'] as num?)?.toDouble() ?? 0,
      qtdBigMoney: (resumo['qtdBigMoney'] as num?)?.toInt() ?? 0,
      qtdGoodMoney: (resumo['qtdGoodMoney'] as num?)?.toInt() ?? 0,
    );
  }
}

extension AlinhamentoAtivosRendimentosRepository on AlinhamentoRepository {
  Future<AtivosCaixaDados> listAtivosCaixa() async {
    try {
      return AtivosCaixaDados.fromJson(
        Map<String, dynamic>.from(await _client.query('financeiro:listAtivosCaixa', {}) as Map),
      );
    } catch (e) {
      if (e.toString().contains('404')) {
        return AtivosCaixaDados.fromJson(const {});
      }
      rethrow;
    }
  }

  Future<AtivoCaixaItem> saveAtivoCaixa(Map<String, dynamic> data) async =>
      AtivoCaixaItem.fromJson(Map<String, dynamic>.from(await _client.mutation('financeiro:saveAtivoCaixa', data) as Map));

  Future<void> deleteAtivoCaixa(String id) =>
      _client.mutation('financeiro:deleteAtivoCaixa', {'id': id});

  Future<void> toggleAtivoCaixa(String id) =>
      _client.mutation('financeiro:toggleAtivoCaixa', {'id': id});

  Future<RendimentosAtivosDados> listRendimentosAtivos() async {
    try {
      return RendimentosAtivosDados.fromJson(
        Map<String, dynamic>.from(await _client.query('financeiro:listRendimentosAtivos', {}) as Map),
      );
    } catch (e) {
      if (e.toString().contains('404')) {
        return RendimentosAtivosDados.fromJson(const {});
      }
      rethrow;
    }
  }

  Future<RendimentoAtivoItem> saveRendimentoAtivo(Map<String, dynamic> data) async =>
      RendimentoAtivoItem.fromJson(Map<String, dynamic>.from(await _client.mutation('financeiro:saveRendimentoAtivo', data) as Map));

  Future<void> deleteRendimentoAtivo(String id) =>
      _client.mutation('financeiro:deleteRendimentoAtivo', {'id': id});
}

final ativosCaixaProvider = FutureProvider.autoDispose<AtivosCaixaDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listAtivosCaixa();
});

final rendimentosAtivosProvider = FutureProvider.autoDispose<RendimentosAtivosDados>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listRendimentosAtivos();
});

// ── 📦 Produtos Vendidos (Negócio) ───────────────────────────────────────────

class BusinessProductItem {
  final String id;
  final String nome;
  final String categoria;
  final String modeloCobranca;
  final double preco;
  final double setupFee;
  final double custoEntrega;
  final String? publicoAlvo;
  final String? linkVendas;
  final String? entregaveis;
  final String status;
  final String? marketId;
  final String? marketName;
  final String? nicheId;
  final String? nicheName;
  final String? supplierId;
  final String? supplierName;
  final List<Map<String, dynamic>> supplierItems;

  const BusinessProductItem({
    required this.id,
    required this.nome,
    required this.categoria,
    required this.modeloCobranca,
    required this.preco,
    required this.setupFee,
    required this.custoEntrega,
    this.publicoAlvo,
    this.linkVendas,
    this.entregaveis,
    required this.status,
    this.marketId,
    this.marketName,
    this.nicheId,
    this.nicheName,
    this.supplierId,
    this.supplierName,
    this.supplierItems = const [],
  });

  factory BusinessProductItem.fromJson(Map<String, dynamic> j) => BusinessProductItem(
    id: (j['id'] ?? '').toString(),
    nome: (j['nome'] ?? '').toString(),
    categoria: (j['categoria'] ?? 'Chatbot / Automação').toString(),
    modeloCobranca: (j['modeloCobranca'] ?? 'recorrente').toString(),
    preco: (j['preco'] as num?)?.toDouble() ?? 0,
    setupFee: (j['setupFee'] as num?)?.toDouble() ?? 0,
    custoEntrega: (j['custoEntrega'] as num?)?.toDouble() ?? 0,
    publicoAlvo: j['publicoAlvo'] as String?,
    linkVendas: j['linkVendas'] as String?,
    entregaveis: j['entregaveis'] as String?,
    status: (j['status'] ?? 'ativo').toString(),
    marketId: j['marketId'] as String?,
    marketName: j['marketName'] as String?,
    nicheId: j['nicheId'] as String?,
    nicheName: j['nicheName'] as String?,
    supplierId: j['supplierId']?.toString(),
    supplierName: j['supplierName']?.toString(),
    supplierItems: (j['supplierItems'] is List)
        ? (j['supplierItems'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : const [],
  );
}

class BusinessProductsPayload {
  final List<BusinessProductItem> produtos;
  final int total;
  final int ativos;
  final double ticketMedio;
  final double setupMedio;

  const BusinessProductsPayload({
    required this.produtos,
    required this.total,
    required this.ativos,
    required this.ticketMedio,
    required this.setupMedio,
  });

  factory BusinessProductsPayload.fromJson(Map<String, dynamic> j) {
    final resumo = Map<String, dynamic>.from((j['resumo'] as Map?) ?? {});
    final list = (j['produtos'] as List? ?? [])
        .map((e) => BusinessProductItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return BusinessProductsPayload(
      produtos: list,
      total: (resumo['total'] as num?)?.toInt() ?? list.length,
      ativos: (resumo['ativos'] as num?)?.toInt() ?? 0,
      ticketMedio: (resumo['ticketMedio'] as num?)?.toDouble() ?? 0,
      setupMedio: (resumo['setupMedio'] as num?)?.toDouble() ?? 0,
    );
  }
}

extension AlinhamentoBusinessProductsRepository on AlinhamentoRepository {
  Future<BusinessProductsPayload> listBusinessProducts() async =>
      BusinessProductsPayload.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:listBusinessProducts', {}) as Map));

  Future<BusinessProductItem> saveBusinessProduct(Map<String, dynamic> data) async =>
      BusinessProductItem.fromJson(Map<String, dynamic>.from(await _client.mutation('alinhamento:saveBusinessProduct', data) as Map));

  Future<void> deleteBusinessProduct(String id) =>
      _client.mutation('alinhamento:deleteBusinessProduct', {'id': id});
}

final businessProductsProvider = FutureProvider.autoDispose<BusinessProductsPayload>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).listBusinessProducts();
});

// ── 📺 IPTV Revenda (Negócio) ───────────────────────────────────────────────

class IptvPainel {
  final String id;
  final String nome;
  final String? urlPainel;
  final String? usuarioRevenda;
  final int creditosDisponiveis;
  final double custoCredito;
  final String status;
  final String? observacoes;

  const IptvPainel({
    required this.id,
    required this.nome,
    this.urlPainel,
    this.usuarioRevenda,
    required this.creditosDisponiveis,
    required this.custoCredito,
    required this.status,
    this.observacoes,
  });

  factory IptvPainel.fromJson(Map<String, dynamic> j) => IptvPainel(
    id: (j['id'] ?? '').toString(),
    nome: (j['nome'] ?? '').toString(),
    urlPainel: j['urlPainel'] as String?,
    usuarioRevenda: j['usuarioRevenda'] as String?,
    creditosDisponiveis: (j['creditosDisponiveis'] as num?)?.toInt() ?? 0,
    custoCredito: (j['custoCredito'] as num?)?.toDouble() ?? 0,
    status: (j['status'] ?? 'ativo').toString(),
    observacoes: j['observacoes'] as String?,
  );
}

class IptvPlano {
  final String id;
  final String nome;
  final int duracaoMeses;
  final int telas;
  final double preco;
  final int custoCreditos;
  final double custoReais;
  final bool ativo;

  const IptvPlano({
    required this.id,
    required this.nome,
    required this.duracaoMeses,
    required this.telas,
    required this.preco,
    required this.custoCreditos,
    required this.custoReais,
    required this.ativo,
  });

  factory IptvPlano.fromJson(Map<String, dynamic> j) => IptvPlano(
    id: (j['id'] ?? '').toString(),
    nome: (j['nome'] ?? '').toString(),
    duracaoMeses: (j['duracaoMeses'] as num?)?.toInt() ?? 1,
    telas: (j['telas'] as num?)?.toInt() ?? 1,
    preco: (j['preco'] as num?)?.toDouble() ?? 0,
    custoCreditos: (j['custoCreditos'] as num?)?.toInt() ?? 1,
    custoReais: (j['custoReais'] as num?)?.toDouble() ?? 0,
    ativo: j['ativo'] != false,
  );
}

class IptvCliente {
  final String id;
  final String nome;
  final String? whatsapp;
  final String? usuarioPainel;
  final String? senhaPainel;
  final String appDispositivo;
  final String planoNome;
  final int telas;
  final double valorMensal;
  final int custoCreditos;
  final String? painelId;
  final String? painelNome;
  final String dataVencimento;
  final int diasParaVencer;
  final String status;
  final String? observacoes;

  const IptvCliente({
    required this.id,
    required this.nome,
    this.whatsapp,
    this.usuarioPainel,
    this.senhaPainel,
    required this.appDispositivo,
    required this.planoNome,
    required this.telas,
    required this.valorMensal,
    required this.custoCreditos,
    this.painelId,
    this.painelNome,
    required this.dataVencimento,
    required this.diasParaVencer,
    required this.status,
    this.observacoes,
  });

  factory IptvCliente.fromJson(Map<String, dynamic> j) => IptvCliente(
    id: (j['id'] ?? '').toString(),
    nome: (j['nome'] ?? '').toString(),
    whatsapp: j['whatsapp'] as String?,
    usuarioPainel: j['usuarioPainel'] as String?,
    senhaPainel: j['senhaPainel'] as String?,
    appDispositivo: (j['appDispositivo'] ?? 'IPTV Smarters').toString(),
    planoNome: (j['planoNome'] ?? 'Mensal').toString(),
    telas: (j['telas'] as num?)?.toInt() ?? 1,
    valorMensal: (j['valorMensal'] as num?)?.toDouble() ?? 0,
    custoCreditos: (j['custoCreditos'] as num?)?.toInt() ?? 1,
    painelId: j['painelId'] as String?,
    painelNome: j['painelNome'] as String?,
    dataVencimento: (j['dataVencimento'] ?? '').toString(),
    diasParaVencer: (j['diasParaVencer'] as num?)?.toInt() ?? 0,
    status: (j['status'] ?? 'ativo').toString(),
    observacoes: j['observacoes'] as String?,
  );
}

class IptvDashboardPayload {
  final List<IptvPainel> paineis;
  final List<IptvPlano> planos;
  final List<IptvCliente> clientes;
  final int totalClientes;
  final int ativos;
  final int vencendo7d;
  final int vencidos;
  final int testes;
  final double mrr;
  final double custoEstimado;
  final double lucroEstimado;
  final int totalCreditos;

  const IptvDashboardPayload({
    required this.paineis,
    required this.planos,
    required this.clientes,
    required this.totalClientes,
    required this.ativos,
    required this.vencendo7d,
    required this.vencidos,
    required this.testes,
    required this.mrr,
    required this.custoEstimado,
    required this.lucroEstimado,
    required this.totalCreditos,
  });

  factory IptvDashboardPayload.fromJson(Map<String, dynamic> j) {
    final r = Map<String, dynamic>.from((j['resumo'] as Map?) ?? {});
    return IptvDashboardPayload(
      paineis: (j['paineis'] as List? ?? []).map((e) => IptvPainel.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      planos: (j['planos'] as List? ?? []).map((e) => IptvPlano.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      clientes: (j['clientes'] as List? ?? []).map((e) => IptvCliente.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      totalClientes: (r['totalClientes'] as num?)?.toInt() ?? 0,
      ativos: (r['ativos'] as num?)?.toInt() ?? 0,
      vencendo7d: (r['vencendo7d'] as num?)?.toInt() ?? 0,
      vencidos: (r['vencidos'] as num?)?.toInt() ?? 0,
      testes: (r['testes'] as num?)?.toInt() ?? 0,
      mrr: (r['mrr'] as num?)?.toDouble() ?? 0,
      custoEstimado: (r['custoEstimado'] as num?)?.toDouble() ?? 0,
      lucroEstimado: (r['lucroEstimado'] as num?)?.toDouble() ?? 0,
      totalCreditos: (r['totalCreditos'] as num?)?.toInt() ?? 0,
    );
  }
}

extension AlinhamentoIptvRepository on AlinhamentoRepository {
  Future<IptvDashboardPayload> getIptvDashboard() async =>
      IptvDashboardPayload.fromJson(Map<String, dynamic>.from(await _client.query('alinhamento:getIptvDashboard', {}) as Map));

  Future<void> saveIptvPainel(Map<String, dynamic> data) => _client.mutation('alinhamento:saveIptvPainel', data);
  Future<void> ajustarCreditosIptvPainel(String id, int delta) =>
      _client.mutation('alinhamento:ajustarCreditosIptvPainel', {'id': id, 'delta': delta});
  Future<void> deleteIptvPainel(String id) => _client.mutation('alinhamento:deleteIptvPainel', {'id': id});

  Future<void> saveIptvPlano(Map<String, dynamic> data) => _client.mutation('alinhamento:saveIptvPlano', data);
  Future<void> deleteIptvPlano(String id) => _client.mutation('alinhamento:deleteIptvPlano', {'id': id});

  Future<void> saveIptvCliente(Map<String, dynamic> data) => _client.mutation('alinhamento:saveIptvCliente', data);
  Future<void> renovarIptvCliente(String id, {int meses = 1, bool descontarCreditos = true}) =>
      _client.mutation('alinhamento:renovarIptvCliente', {'id': id, 'meses': meses, 'descontarCreditos': descontarCreditos});
  Future<void> deleteIptvCliente(String id) => _client.mutation('alinhamento:deleteIptvCliente', {'id': id});
}

final iptvDashboardProvider = FutureProvider.autoDispose<IptvDashboardPayload>((ref) {
  return ref.watch(alinhamentoRepositoryProvider).getIptvDashboard();
});


