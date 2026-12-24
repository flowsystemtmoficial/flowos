import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';

/// Funil de Vendas do Triforce: funis por infra, estratégias prontas e as contas do funil.
/// Servidor: `servidor/src/business/sales-funnels.js`.

const kFunilStatus = <String, String>{'rascunho': 'Rascunho', 'rodando': 'Rodando', 'encerrado': 'Encerrado'};

double? _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

class FunilItem {
  String t;
  bool ok;
  FunilItem(this.t, [this.ok = false]);
}

class FunilEtapa {
  String id;
  String nome;

  /// O que se conta nesta etapa ("inscritos", "compras").
  String medida;

  /// Conversão esperada (%) a partir da etapa anterior.
  double? taxa;
  double? real;

  /// Etapa da venda: é dela que a meta reversa parte.
  bool venda;

  /// Etapa que capta o contato: base do custo por lead.
  bool lead;

  /// Quantidade fixa, que não depende do volume ("3 cases").
  double? fixa;

  /// Quando a etapa acontece, em dias a partir do dia D.
  int dias;
  List<FunilItem> checklist;
  String link;
  String notas;

  /// A tarefa desta etapa já foi gerada.
  bool tarefa;

  FunilEtapa({
    String? id,
    required this.nome,
    this.medida = '',
    this.taxa,
    this.real,
    this.venda = false,
    this.lead = false,
    this.fixa,
    this.dias = 0,
    List<FunilItem>? checklist,
    this.link = '',
    this.notas = '',
    this.tarefa = false,
  })  : id = id ?? novoIdEtapa(),
        checklist = checklist ?? [];

  factory FunilEtapa.fromJson(Map<String, dynamic> j) => FunilEtapa(
        id: '${j['id'] ?? ''}',
        nome: '${j['nome'] ?? ''}',
        medida: '${j['medida'] ?? ''}',
        taxa: _num(j['taxa']),
        real: _num(j['real']),
        venda: j['venda'] == true,
        lead: j['lead'] == true,
        fixa: _num(j['fixa']),
        dias: _num(j['dias'])?.toInt() ?? 0,
        checklist: [
          for (final c in (j['checklist'] as List? ?? const [])) FunilItem('${(c as Map)['t'] ?? ''}', c['ok'] == true),
        ],
        link: '${j['link'] ?? ''}',
        notas: '${j['notas'] ?? ''}',
        tarefa: j['tarefa'] == true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome.trim().isEmpty ? 'Etapa' : nome,
        'medida': medida,
        'taxa': taxa,
        'real': real,
        'venda': venda,
        'lead': lead,
        'fixa': fixa,
        'dias': dias,
        'checklist': [
          for (final c in checklist)
            if (c.t.trim().isNotEmpty) {'t': c.t, 'ok': c.ok},
        ],
        'link': link,
        'notas': notas,
        'tarefa': tarefa,
      };

  /// Cópia para um novo ciclo: mesma estrutura, sem números, marcas nem tarefas.
  FunilEtapa zerada() => FunilEtapa(
        nome: nome,
        medida: medida,
        taxa: taxa,
        venda: venda,
        lead: lead,
        fixa: fixa,
        dias: dias,
        checklist: [for (final c in checklist) FunilItem(c.t)],
        link: link,
        notas: notas,
      );
}

int _seq = 0;
String novoIdEtapa() => 'e${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_seq++}';

class Funil {
  String id;

  /// `funil` ou `modelo` (estratégia própria).
  String kind;

  /// Chave da infra ou vazio.
  String infra;
  String nome;
  String estrategia;
  String descricao;
  String status;

  /// Dia D (`aaaa-mm-dd`) ou vazio.
  String dataD;
  double vendas;
  double ticket;
  double investimento;
  double investimentoReal;
  String proximoId;
  String funcionou;
  String mudar;
  List<FunilEtapa> etapas;

  Funil({
    this.id = '',
    this.kind = 'funil',
    this.infra = '',
    required this.nome,
    this.estrategia = 'custom',
    this.descricao = '',
    this.status = 'rascunho',
    this.dataD = '',
    this.vendas = 0,
    this.ticket = 0,
    this.investimento = 0,
    this.investimentoReal = 0,
    this.proximoId = '',
    this.funcionou = '',
    this.mudar = '',
    List<FunilEtapa>? etapas,
  }) : etapas = etapas ?? [];

  bool get modelo => kind == 'modelo';

  factory Funil.fromJson(Map<String, dynamic> j) => Funil(
        id: '${j['id'] ?? ''}',
        kind: '${j['kind'] ?? 'funil'}',
        infra: '${j['infra'] ?? ''}',
        nome: '${j['nome'] ?? ''}',
        estrategia: '${j['estrategia'] ?? 'custom'}',
        descricao: '${j['descricao'] ?? ''}',
        status: kFunilStatus.containsKey(j['status']) ? '${j['status']}' : 'rascunho',
        dataD: '${j['dataD'] ?? ''}',
        vendas: _num(j['vendas']) ?? 0,
        ticket: _num(j['ticket']) ?? 0,
        investimento: _num(j['investimento']) ?? 0,
        investimentoReal: _num(j['investimentoReal']) ?? 0,
        proximoId: '${j['proximoId'] ?? ''}',
        funcionou: '${j['funcionou'] ?? ''}',
        mudar: '${j['mudar'] ?? ''}',
        etapas: [
          for (final e in (j['etapas'] as List? ?? const [])) FunilEtapa.fromJson(Map<String, dynamic>.from(e as Map)),
        ],
      );

  Map<String, dynamic> toJson() => {
        if (id.isNotEmpty) 'id': id,
        'kind': kind,
        'infra': infra,
        'nome': nome.trim().isEmpty ? 'Funil sem nome' : nome,
        'estrategia': estrategia,
        'descricao': descricao,
        'status': status,
        'dataD': dataD,
        'vendas': vendas,
        'ticket': ticket,
        'investimento': investimento,
        'investimentoReal': investimentoReal,
        'proximoId': proximoId,
        'funcionou': funcionou,
        'mudar': mudar,
        'etapas': [for (final e in etapas) e.toJson()],
      };

  /// Novo funil (ou modelo) a partir deste, sem os números do ciclo.
  Funil copia({required String nome, String kind = 'funil', String? infra}) => Funil(
        kind: kind,
        infra: kind == 'modelo' ? '' : infra ?? this.infra,
        nome: nome,
        estrategia: estrategia,
        descricao: descricao,
        vendas: vendas,
        ticket: ticket,
        investimento: investimento,
        etapas: [for (final e in etapas) e.zerada()],
      );

  // ── Contas ──

  int get indiceVenda {
    final i = etapas.indexWhere((e) => e.venda);
    if (i >= 0) return i;
    final ultima = etapas.lastIndexWhere((e) => e.fixa == null);
    return ultima >= 0 ? ultima : etapas.length - 1;
  }

  /// Meta reversa: parte das [vendas] desejadas e sobe dividindo pela taxa de cada etapa.
  List<double?> metas() {
    final r = List<double?>.filled(etapas.length, null);
    final s = indiceVenda;
    if (s >= 0 && vendas > 0) {
      var v = vendas;
      r[s] = v;
      for (var i = s; i > 0; i--) {
        final taxa = etapas[i].taxa ?? 100;
        v = v / ((taxa <= 0 ? 100 : taxa) / 100);
        r[i - 1] = v.ceilToDouble();
      }
      v = vendas;
      for (var i = s + 1; i < etapas.length; i++) {
        v = v * (etapas[i].taxa ?? 100) / 100;
        r[i] = v.ceilToDouble();
      }
    }
    for (var i = 0; i < etapas.length; i++) {
      if (etapas[i].fixa != null) r[i] = etapas[i].fixa;
    }
    return r;
  }

  double? conversaoReal(int i) {
    if (i <= 0 || etapas[i].fixa != null) return null;
    final antes = etapas[i - 1].real, agora = etapas[i].real;
    if (antes == null || agora == null || antes <= 0) return null;
    return agora / antes * 100;
  }

  /// Etapa cuja conversão real está mais longe (para baixo) da esperada.
  int? get gargalo {
    int? pior;
    var menor = 1.0;
    for (var i = 1; i < etapas.length; i++) {
      final real = conversaoReal(i);
      final taxa = etapas[i].taxa;
      if (real == null || taxa == null || taxa <= 0) continue;
      if (real / taxa < menor) {
        menor = real / taxa;
        pior = i;
      }
    }
    return pior;
  }

  double get receitaMeta => vendas * ticket;
  double get vendasReais => indiceVenda < 0 ? 0 : etapas[indiceVenda].real ?? 0;
  double get receitaReal => vendasReais * ticket;

  /// Data da etapa, ou null sem dia D.
  DateTime? dataDa(FunilEtapa e) {
    final d = DateTime.tryParse(dataD);
    return d == null ? null : DateTime(d.year, d.month, d.day + e.dias);
  }
}

/// Estratégia pronta: nome, explicação e as etapas de partida (editáveis em cada funil).
class FunilEstrategia {
  final String key;
  final String nome;
  final String descricao;
  final IconData icon;
  final Color cor;
  final List<FunilEtapa> Function() etapas;
  const FunilEstrategia(this.key, this.nome, this.descricao, this.icon, this.cor, this.etapas);
}

FunilEtapa _e(
  String nome,
  String medida, {
  double? taxa,
  int dias = 0,
  bool venda = false,
  bool lead = false,
  double? fixa,
  List<String> fazer = const [],
}) =>
    FunilEtapa(
      nome: nome,
      medida: medida,
      taxa: taxa,
      dias: dias,
      venda: venda,
      lead: lead,
      fixa: fixa,
      checklist: [for (final t in fazer) FunilItem(t)],
    );

/// As taxas são só ponto de partida para a meta reversa; o dono troca pelas dele.
final kFunilEstrategias = <FunilEstrategia>[
  FunilEstrategia('webinario', 'Webinário', 'Enche um grupo, entrega ao vivo, vende um low ticket e colhe cases.',
      Icons.live_tv_rounded, const Color(0xFF8B5CF6), () => [
            _e('Criativos', 'cliques', dias: -12, fazer: ['Escrever 3 ganchos', 'Gravar os vídeos', 'Subir os anúncios']),
            _e('LP de inscrição', 'inscritos', taxa: 25, dias: -14, lead: true, fazer: ['Promessa e data na primeira dobra', 'Formulário com WhatsApp', 'Testar no celular']),
            _e('Grupo de WhatsApp', 'entraram no grupo', taxa: 60, dias: -10, fazer: ['Mensagem de boas-vindas', 'Aquecimento diário', 'Lembretes de 24h e 1h antes']),
            _e('Ao vivo', 'assistiram', taxa: 35, fazer: ['Roteiro do conteúdo', 'Testar áudio e link', 'Gravar a transmissão']),
            _e('Pitch (low ticket)', 'compras', taxa: 5, venda: true, fazer: ['Oferta e bônus de quem está ao vivo', 'Checkout testado', 'Prazo da oferta']),
            _e('Selecionar 3 para cases', 'cases', fixa: 3, dias: 14, fazer: ['Escolher 3 compradores', 'Acompanhar de perto', 'Registrar antes e depois']),
          ]),
  FunilEstrategia('renovacao', 'Renovação', 'Mostra o resultado antes de o contrato vencer e pede indicação depois.',
      Icons.autorenew_rounded, const Color(0xFF10B981), () => [
            _e('Clientes a vencer', 'clientes', dias: -30, fazer: ['Listar quem vence no período', 'Marcar quem está em risco']),
            _e('Balanço de resultados', 'balanços enviados', taxa: 100, dias: -25, fazer: ['Juntar números do cliente', 'Enviar resumo de 1 página']),
            _e('Convite para conversa', 'responderam', taxa: 70, dias: -20, fazer: ['Mensagem pessoal com 2 horários']),
            _e('Conversa de renovação', 'conversas', taxa: 80, dias: -15, fazer: ['Ouvir o que faltou', 'Apresentar o próximo ciclo']),
            _e('Renovado', 'renovações', taxa: 75, dias: -7, venda: true, fazer: ['Bônus de fidelidade', 'Novo contrato']),
            _e('Pedir indicação', 'indicações', taxa: 30, dias: 7, fazer: ['Pedir 2 nomes', 'Agradecer quem indicou']),
          ]),
  FunilEstrategia('captacao', 'Captação de lead', 'Troca uma isca pelo contato e aquece até o lead ficar pronto.',
      Icons.person_add_alt_1_rounded, const Color(0xFF38BDF8), () => [
            _e('Criativos', 'cliques', dias: -7, fazer: ['3 ganchos sobre a dor', 'Subir os anúncios']),
            _e('LP com isca', 'leads', taxa: 30, dias: -10, lead: true, fazer: ['Criar a isca digital', 'Montar a página de captura']),
            _e('Obrigado + WhatsApp', 'no WhatsApp', taxa: 60, dias: -10, fazer: ['Entregar a isca', 'Chamar para o WhatsApp']),
            _e('Nutrição', 'responderam', taxa: 40, dias: 3, fazer: ['Sequência de 5 mensagens', 'Um caso real']),
            _e('Lead qualificado', 'qualificados', taxa: 30, dias: 7, venda: true, fazer: ['Definir o que é qualificado', 'Passar para a venda']),
          ]),
  FunilEstrategia('lowticket', 'Funil de low ticket', 'Oferta barata que paga o anúncio e leva à oferta principal.',
      Icons.shopping_cart_checkout_rounded, const Color(0xFFF59E0B), () => [
            _e('Criativos', 'cliques', dias: -7, fazer: ['Mostrar o produto em uso', 'Subir os anúncios']),
            _e('Página de vendas', 'visitas', taxa: 80, dias: -10, fazer: ['Promessa, prova e garantia', 'Medir carregamento no celular']),
            _e('Checkout', 'checkouts iniciados', taxa: 10, dias: -10, lead: true, fazer: ['Pix e cartão', 'Recuperar checkout abandonado']),
            _e('Compra', 'compras', taxa: 50, venda: true, fazer: ['Entrega automática', 'Mensagem de boas-vindas']),
            _e('Order bump / Upsell', 'adicionais', taxa: 25, fazer: ['Item que completa a compra']),
            _e('Oferta principal', 'vendas da principal', taxa: 5, dias: 14, fazer: ['Convite após o primeiro resultado']),
          ]),
  FunilEstrategia('prospeccao', 'Prospecção ativa', 'Você vai atrás: lista certa, abordagem, diagnóstico e proposta.',
      Icons.travel_explore_rounded, const Color(0xFFEC4899), () => [
            _e('Lista (ICP)', 'contatos', dias: -7, fazer: ['Definir o cliente ideal', 'Montar a lista (ex.: Google Maps)']),
            _e('Abordagem', 'abordados', taxa: 100, fazer: ['Mensagem curta sobre a dor', 'Ritmo diário']),
            _e('Resposta', 'responderam', taxa: 20, dias: 2, lead: true, fazer: ['Follow-up em 2 e 5 dias']),
            _e('Diagnóstico', 'reuniões', taxa: 40, dias: 5, fazer: ['Perguntas do diagnóstico', 'Anotar a dor nas palavras da pessoa']),
            _e('Proposta', 'propostas', taxa: 70, dias: 7, fazer: ['Enviar em até 24h']),
            _e('Fechamento', 'clientes', taxa: 25, dias: 14, venda: true, fazer: ['Tratar objeções', 'Assinar e iniciar']),
          ]),
  FunilEstrategia('aplicacao', 'Aplicação direta', 'O interessado se candidata; você só conversa com quem passa na triagem.',
      Icons.assignment_turned_in_rounded, const Color(0xFF14B8A6), () => [
            _e('Criativos', 'cliques', dias: -7, fazer: ['Dizer para quem é e para quem não é', 'Subir os anúncios']),
            _e('Página de aplicação', 'visitas', taxa: 85, dias: -10, fazer: ['Critérios e resultado esperado']),
            _e('Aplicação enviada', 'aplicações', taxa: 10, lead: true, fazer: ['Formulário com perguntas de corte']),
            _e('Triagem', 'aprovados', taxa: 40, dias: 2, fazer: ['Responder todos em 48h']),
            _e('Call', 'calls', taxa: 70, dias: 4, fazer: ['Confirmar no dia', 'Roteiro da call']),
            _e('Fechamento', 'clientes', taxa: 25, dias: 7, venda: true, fazer: ['Proposta e prazo']),
          ]),
];

FunilEstrategia? estrategiaPorKey(String key) {
  for (final e in kFunilEstrategias) {
    if (e.key == key) return e;
  }
  return null;
}

/// Funis e estratégias próprias do dono.
final funisProvider = FutureProvider.autoDispose<List<Funil>>((ref) async {
  final r = await ref.watch(convexClientProvider).query('alinhamento:listFunis', {});
  return [for (final f in r as List) Funil.fromJson(Map<String, dynamic>.from(f as Map))];
});

/// Grava e devolve o id (novo, quando o funil ainda não existia).
Future<String> salvarFunil(ConvexClient client, Funil f) async {
  final r = await client.mutation('alinhamento:saveFunil', f.toJson());
  return '${(r as Map)['id']}';
}
