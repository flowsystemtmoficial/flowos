/// Zona de Alinhamento: 8 horizontes + 11 módulos + fios de ouro (visão infinita → batalha diária),
/// Calendário Vital, Planner Financeiro e Gamificação. Backend: `alinhamento_zonahub_routes.js`.
library;

import '../../financeiro/data/categoria_financeira.dart';
import 'vida.dart' show Financas, Horizontes;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];
List<String> _strs(dynamic v) => [for (final e in (v as List?) ?? const []) e.toString()];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v as String);

class ModuloZona {
  final String chave;
  final String titulo;
  final String emoji;
  final int? horizonte;
  final String rota;
  final String destaque;
  final int? saude;
  const ModuloZona(this.chave, this.titulo, this.emoji, this.horizonte, this.rota, this.destaque, this.saude);

  factory ModuloZona.fromJson(Map<String, dynamic> j) => ModuloZona(
    (j['chave'] as String?) ?? '',
    (j['titulo'] as String?) ?? '',
    (j['emoji'] as String?) ?? '',
    _intN(j['horizonte']),
    (j['rota'] as String?) ?? '/alinhamento/hoje',
    (j['destaque'] as String?) ?? '',
    _intN(j['saude']),
  );
}

typedef EloFio = ({String chave, String label, String? valor, String rota});

/// Fio de ouro: da visão infinita à batalha de hoje, passando por ID, sonho, pilar, meta, plano e processo.
class FioDeOuro {
  final String metaId;
  final bool foco;
  final List<EloFio> elos;
  final int integridade;
  final List<String> quebrados;
  const FioDeOuro(this.metaId, this.foco, this.elos, this.integridade, this.quebrados);

  factory FioDeOuro.fromJson(Map<String, dynamic> j) => FioDeOuro(
    j['metaId'] as String,
    j['foco'] == true,
    [
      for (final e in _lista(j['elos']))
        (
          chave: (e['chave'] as String?) ?? '',
          label: (e['label'] as String?) ?? '',
          valor: e['valor'] as String?,
          rota: (e['rota'] as String?) ?? '/alinhamento/hoje',
        ),
    ],
    _int(j['integridade']),
    _strs(j['quebrados']),
  );
}

typedef NivelResumo = ({int xpTotal, int nivel, String statusAvatar, int xpNoNivel, int xpProximoNivel});

NivelResumo _nivel(Map<String, dynamic> g) => (
  xpTotal: _int(g['xpTotal']),
  nivel: _int(g['nivel']) == 0 ? 1 : _int(g['nivel']),
  statusAvatar: (g['statusAvatar'] as String?) ?? '🌱 Iniciante',
  xpNoNivel: _int(g['xpNoNivel']),
  xpProximoNivel: _int(g['xpProximoNivel']) == 0 ? 100 : _int(g['xpProximoNivel']),
);

class ZonaAlinhamento {
  final Horizontes horizontes;
  final List<ModuloZona> modulos;
  final List<FioDeOuro> fios;
  final NivelResumo gamificacao;
  const ZonaAlinhamento(this.horizontes, this.modulos, this.fios, this.gamificacao);

  factory ZonaAlinhamento.fromJson(Map<String, dynamic> j) => ZonaAlinhamento(
    Horizontes.fromJson(_map(j['horizontes'])),
    _lista(j['modulos']).map(ModuloZona.fromJson).toList(),
    _lista(j['fios']).map(FioDeOuro.fromJson).toList(),
    _nivel(_map(j['gamificacao'])),
  );
}

// ── Calendário Vital ──

class ItemCalendario {
  /// tarefa | evento | habito | meta | prazo | conta
  final String tipo;
  final String id;
  final String titulo;
  final bool vital;
  final bool top3;
  final String? horario;
  final bool feito;
  final bool atrasado;
  final double? valor;
  final String rota;
  const ItemCalendario(
    this.tipo,
    this.id,
    this.titulo,
    this.vital,
    this.top3,
    this.horario,
    this.feito,
    this.atrasado,
    this.valor,
    this.rota,
  );

  String get emoji => switch (tipo) {
    'evento' => '📅',
    'habito' => '🔁',
    'meta' => '',
    'prazo' => '',
    'conta' => '',
    _ => top3 ? '⭐' : (vital ? '⚔️' : '▫️'),
  };

  factory ItemCalendario.fromJson(Map<String, dynamic> j) => ItemCalendario(
    (j['tipo'] as String?) ?? 'tarefa',
    (j['id'] as String?) ?? '',
    (j['titulo'] as String?) ?? '',
    j['vital'] == true,
    j['top3'] == true,
    j['horario'] as String?,
    j['feito'] == true,
    j['atrasado'] == true,
    _dblN(j['valor']),
    (j['rota'] as String?) ?? '/alinhamento/hoje',
  );
}

class DiaCalendario {
  final DateTime dia;
  final bool hoje;
  final List<ItemCalendario> itens;
  final int vitais;
  const DiaCalendario(this.dia, this.hoje, this.itens, this.vitais);

  factory DiaCalendario.fromJson(Map<String, dynamic> j) => DiaCalendario(
    _date(j['dia']) ?? DateTime.now(),
    j['hoje'] == true,
    _lista(j['itens']).map(ItemCalendario.fromJson).toList(),
    _int(j['vitais']),
  );
}

class CalendarioVital {
  final DateTime de;
  final List<DiaCalendario> dias;
  const CalendarioVital(this.de, this.dias);

  factory CalendarioVital.fromJson(Map<String, dynamic> j) =>
      CalendarioVital(_date(j['de']) ?? DateTime.now(), _lista(j['dias']).map(DiaCalendario.fromJson).toList());
}

// ── Planner Financeiro ──

typedef DinheiroPlano = ({String id, String titulo, String? icone, double? orcamento, double? investido});

typedef EntradaItem = ({
  String id,
  String descricao,
  String categoria,
  String? categoriaId,
  String? subcategoria,
  String? subcategoriaId,
  String tipo,
  double valor,
  DateTime? data,
  bool recebido,
  bool entrouNaConta,
  String formaPagamento,
  String lifestyleAtual,
  String? planejamentoId,
  String? planejamentoTipo,
  String? planejamentoTitulo,
  int significado,
  String? docsStorageId,
  String? docsNome,
  String? contaId,
  String? contaNome,
  String recorrencia,
  String? observacoes,
});

class ResumoEntradas {
  final double totalMes;
  final double totalRecebido;
  final double totalPrevisto;
  final double saldoPrevisto;
  final double saldoRealizado;
  final List<EntradaItem> itens;

  const ResumoEntradas({
    required this.totalMes,
    required this.totalRecebido,
    required this.totalPrevisto,
    required this.saldoPrevisto,
    required this.saldoRealizado,
    required this.itens,
  });

  factory ResumoEntradas.fromJson(Map<String, dynamic>? j) {
    if (j == null) {
      return const ResumoEntradas(
        totalMes: 0,
        totalRecebido: 0,
        totalPrevisto: 0,
        saldoPrevisto: 0,
        saldoRealizado: 0,
        itens: [],
      );
    }
    return ResumoEntradas(
      totalMes: _dblN(j['totalMes']) ?? 0,
      totalRecebido: _dblN(j['totalRecebido']) ?? 0,
      totalPrevisto: _dblN(j['totalPrevisto']) ?? 0,
      saldoPrevisto: _dblN(j['saldoPrevisto']) ?? 0,
      saldoRealizado: _dblN(j['saldoRealizado']) ?? 0,
      itens: [
        for (final x in _lista(j['itens']))
          (
            id: (x['_id'] ?? x['id']) as String? ?? '',
            descricao: (x['descricao'] as String?) ?? '',
            categoria: (x['categoria'] as String?) ?? 'Outros',
            categoriaId: x['categoriaId'] as String?,
            subcategoria: x['subcategoria'] as String?,
            subcategoriaId: x['subcategoriaId'] as String?,
            tipo: (x['tipo'] as String?) ?? 'fixo',
            valor: _dblN(x['valor']) ?? 0,
            data: _date(x['data']),
            recebido: x['recebido'] == true,
            entrouNaConta: x['entrouNaConta'] == true || (x['entrou_na_conta'] == true),
            formaPagamento: (x['formaPagamento'] ?? x['forma_pagamento']) as String? ?? 'pix',
            lifestyleAtual: (x['lifestyleAtual'] ?? x['lifestyle_atual']) as String? ?? 'estrategico',
            planejamentoId: (x['planejamentoId'] ?? x['planejamento_id']) as String?,
            planejamentoTipo: (x['planejamentoTipo'] ?? x['planejamento_tipo']) as String?,
            planejamentoTitulo: (x['planejamentoTitulo'] ?? x['planejamento_titulo']) as String?,
            significado: (x['significado'] as int?) ?? 8,
            docsStorageId: (x['docsStorageId'] ?? x['docs_storage_id']) as String?,
            docsNome: (x['docsNome'] ?? x['docs_nome']) as String?,
            contaId: (x['contaId'] ?? x['conta_id']) as String?,
            contaNome: (x['contaNome'] ?? x['conta_nome']) as String?,
            recorrencia: (x['recorrencia'] as String?) ?? 'unica',
            observacoes: x['observacoes'] as String?,
          ),
      ],
    );
  }
}

typedef InvestimentoItem = ({
  String id,
  String descricao,
  String categoria,
  String? categoriaId,
  String subcategoria,
  String? subcategoriaId,
  String tipo,
  double valor,
  DateTime? data,
  DateTime? dataVencimento,
  bool investidoNaConta,
  bool saiuDaConta,
  String formaPagamento,
  String lifestyleAtual,
  String? instituicao,
  String? planejamentoId,
  String? planejamentoTipo,
  String? planejamentoTitulo,
  int significado,
  String recorrencia,
  String? docsStorageId,
  String? docsNome,
  String? observacoes,
});

class ResumoInvestimentos {
  final double totalMes;
  final double totalInvestidoNaConta;
  final double totalSaiuDaConta;
  final double totalPendente;
  final List<({String subcategoria, double total})> porSubcategoria;
  final List<({String instituicao, double total})> porInstituicao;
  final List<InvestimentoItem> itens;

  const ResumoInvestimentos({
    required this.totalMes,
    required this.totalInvestidoNaConta,
    required this.totalSaiuDaConta,
    required this.totalPendente,
    required this.porSubcategoria,
    required this.porInstituicao,
    required this.itens,
  });

  factory ResumoInvestimentos.fromJson(Map<String, dynamic>? j) {
    if (j == null) {
      return const ResumoInvestimentos(
        totalMes: 0,
        totalInvestidoNaConta: 0,
        totalSaiuDaConta: 0,
        totalPendente: 0,
        porSubcategoria: [],
        porInstituicao: [],
        itens: [],
      );
    }
    return ResumoInvestimentos(
      totalMes: _dblN(j['totalMes']) ?? 0,
      totalInvestidoNaConta: _dblN(j['totalInvestidoNaConta']) ?? 0,
      totalSaiuDaConta: _dblN(j['totalSaiuDaConta']) ?? 0,
      totalPendente: _dblN(j['totalPendente']) ?? 0,
      porSubcategoria: [
        for (final s in _lista(j['porSubcategoria']))
          (
            subcategoria: (s['subcategoria'] as String?) ?? 'Outros',
            total: _dblN(s['total']) ?? 0,
          ),
      ],
      porInstituicao: [
        for (final i in _lista(j['porInstituicao']))
          (
            instituicao: (i['instituicao'] as String?) ?? 'Não informada',
            total: _dblN(i['total']) ?? 0,
          ),
      ],
      itens: [
        for (final x in _lista(j['itens']))
          (
            id: (x['_id'] ?? x['id']) as String? ?? '',
            descricao: (x['descricao'] as String?) ?? '',
            categoria: (x['categoria'] as String?) ?? 'Investimentos',
            categoriaId: (x['categoriaId'] ?? x['categoria_id']) as String?,
            subcategoria: (x['subcategoria'] as String?) ?? 'Meta',
            subcategoriaId: (x['subcategoriaId'] ?? x['subcategoria_id']) as String?,
            tipo: (x['tipo'] as String?) ?? 'investimento',
            valor: _dblN(x['valor']) ?? 0,
            data: _date(x['data']),
            dataVencimento: _date(x['dataVencimento'] ?? x['data_vencimento']),
            investidoNaConta: x['investidoNaConta'] == true || x['investido_na_conta'] == true,
            saiuDaConta: x['saiuDaConta'] == true || x['saiu_da_conta'] == true,
            formaPagamento: (x['formaPagamento'] ?? x['forma_pagamento']) as String? ?? 'pix',
            lifestyleAtual: (x['lifestyleAtual'] ?? x['lifestyle_atual']) as String? ?? 'estrategico',
            instituicao: x['instituicao'] as String?,
            planejamentoId: (x['planejamentoId'] ?? x['planejamento_id']) as String?,
            planejamentoTipo: (x['planejamentoTipo'] ?? x['planejamento_tipo']) as String?,
            planejamentoTitulo: (x['planejamentoTitulo'] ?? x['planejamento_titulo']) as String?,
            significado: (x['significado'] as int?) ?? 10,
            recorrencia: (x['recorrencia'] as String?) ?? 'mensal',
            docsStorageId: (x['docsStorageId'] ?? x['docs_storage_id']) as String?,
            docsNome: (x['docsNome'] ?? x['docs_nome']) as String?,
            observacoes: x['observacoes'] as String?,
          ),
      ],
    );
  }
}

typedef SaidaItemResumo = ({
  String id,
  String descricao,
  String categoria,
  String? subcategoria,
  double? valor,
  DateTime? dia,
  String? status,
  String formaPagamento,
  bool saiuDaConta,
  bool parcelado,
  int? totalParcelas,
  int parcelasPagas,
  int significado,
});

/// Modelo completo do Relatório & Fechamento Financeiro Mensal e Anual (estilo Notion DB)
class RelatorioFinanceiro {
  final String tipo;
  final bool positivo;
  final String data;
  final String dataFormatada;
  final double orcamentoMes;
  final double renda;
  final double investimentosMes;
  final double orcamentoUsado;
  final int orcamentoUsadoPct;
  final double totalSaidas;
  final double balancoMensal;
  final String conta;
  final double contasFixas;
  final String? cartao1Nome;
  final double cartao1Valor;
  final String? cartao2Nome;
  final double cartao2Valor;
  final double outrasSaidas;
  final double saidasCredito;
  final double custoDiario;
  final double ganhoDiario;
  final int ano;
  final bool esteAno;
  final String mesNumero;
  final bool esteMes;
  final int trimestre;
  final bool esteTrimestre;
  final double rendaAnual;
  final double rendaMediaAnual;
  final double saidasAno;
  final double mediaAnualSaidas;
  final double balancoAnual;
  final double investimentosAno;

  const RelatorioFinanceiro({
    this.tipo = 'Mensal',
    this.positivo = true,
    this.data = '',
    this.dataFormatada = '',
    this.orcamentoMes = 7000.0,
    this.renda = 0.0,
    this.investimentosMes = 0.0,
    this.orcamentoUsado = 0.0,
    this.orcamentoUsadoPct = 0,
    this.totalSaidas = 0.0,
    this.balancoMensal = 0.0,
    this.conta = 'Principal',
    this.contasFixas = 0.0,
    this.cartao1Nome,
    this.cartao1Valor = 0.0,
    this.cartao2Nome,
    this.cartao2Valor = 0.0,
    this.outrasSaidas = 0.0,
    this.saidasCredito = 0.0,
    this.custoDiario = 0.0,
    this.ganhoDiario = 0.0,
    this.ano = 2025,
    this.esteAno = true,
    this.mesNumero = '01',
    this.esteMes = true,
    this.trimestre = 1,
    this.esteTrimestre = true,
    this.rendaAnual = 0.0,
    this.rendaMediaAnual = 0.0,
    this.saidasAno = 0.0,
    this.mediaAnualSaidas = 0.0,
    this.balancoAnual = 0.0,
    this.investimentosAno = 0.0,
  });

  factory RelatorioFinanceiro.fromJson(Map<String, dynamic> j) {
    return RelatorioFinanceiro(
      tipo: (j['tipo'] as String?) ?? 'Mensal',
      positivo: j['positivo'] == true,
      data: (j['data'] as String?) ?? '',
      dataFormatada: (j['dataFormatada'] as String?) ?? '',
      orcamentoMes: _dblN(j['orcamentoMes']) ?? 7000.0,
      renda: _dblN(j['renda']) ?? 0.0,
      investimentosMes: _dblN(j['investimentosMes']) ?? 0.0,
      orcamentoUsado: _dblN(j['orcamentoUsado']) ?? 0.0,
      orcamentoUsadoPct: (j['orcamentoUsadoPct'] is int ? j['orcamentoUsadoPct'] as int : int.tryParse('${j['orcamentoUsadoPct']}')) ?? 0,
      totalSaidas: _dblN(j['totalSaidas']) ?? 0.0,
      balancoMensal: _dblN(j['balancoMensal']) ?? 0.0,
      conta: (j['conta'] as String?) ?? 'Principal',
      contasFixas: _dblN(j['contasFixas']) ?? 0.0,
      cartao1Nome: j['cartao1Nome'] as String?,
      cartao1Valor: _dblN(j['cartao1Valor']) ?? 0.0,
      cartao2Nome: j['cartao2Nome'] as String?,
      cartao2Valor: _dblN(j['cartao2Valor']) ?? 0.0,
      outrasSaidas: _dblN(j['outrasSaidas']) ?? 0.0,
      saidasCredito: _dblN(j['saidasCredito']) ?? 0.0,
      custoDiario: _dblN(j['custoDiario']) ?? 0.0,
      ganhoDiario: _dblN(j['ganhoDiario']) ?? 0.0,
      ano: (j['ano'] is int ? j['ano'] as int : int.tryParse('${j['ano']}')) ?? DateTime.now().year,
      esteAno: j['esteAno'] == true,
      mesNumero: (j['mesNumero'] as String?) ?? '',
      esteMes: j['esteMes'] == true,
      trimestre: (j['trimestre'] is int ? j['trimestre'] as int : int.tryParse('${j['trimestre']}')) ?? 1,
      esteTrimestre: j['esteTrimestre'] == true,
      rendaAnual: _dblN(j['rendaAnual']) ?? 0.0,
      rendaMediaAnual: _dblN(j['rendaMediaAnual']) ?? 0.0,
      saidasAno: _dblN(j['saidasAno']) ?? 0.0,
      mediaAnualSaidas: _dblN(j['mediaAnualSaidas']) ?? 0.0,
      balancoAnual: _dblN(j['balancoAnual']) ?? 0.0,
      investimentosAno: _dblN(j['investimentosAno']) ?? 0.0,
    );
  }
}

/// Item de Planejamento Financeiro / Desejos & Metas (Notion DB - 21 propriedades)
class PlanejamentoItem {
  final String id;
  final String desejoPrincipal;
  final String tipo;
  final String prioridade;
  final DateTime? expectativa;
  final String? janelaOportunidade;
  final double valor;
  final double totalEconomizado;
  final double economias;
  final double investimento;
  final int totalParcelas;
  final int significado;
  final String? objetivo;
  final String? opcoes;
  final String? observacoes;
  final String? url;
  final String? link;
  final bool concluido;
  final double progresso;
  final int mesesRestantes;
  final double reservaMensalNecessaria;
  final double valorDaParcela;
  final String infoEconomias;
  final double falta;

  const PlanejamentoItem({
    required this.id,
    required this.desejoPrincipal,
    this.tipo = 'compra',
    this.prioridade = 'media',
    this.expectativa,
    this.janelaOportunidade,
    this.valor = 0.0,
    this.totalEconomizado = 0.0,
    this.economias = 0.0,
    this.investimento = 0.0,
    this.totalParcelas = 1,
    this.significado = 8,
    this.objetivo,
    this.opcoes,
    this.observacoes,
    this.url,
    this.link,
    this.concluido = false,
    this.progresso = 0.0,
    this.mesesRestantes = 0,
    this.reservaMensalNecessaria = 0.0,
    this.valorDaParcela = 0.0,
    this.infoEconomias = '',
    this.falta = 0.0,
  });

  factory PlanejamentoItem.fromJson(Map<String, dynamic> j) {
    final v = _dblN(j['valor']) ?? 0.0;
    final te = _dblN(j['totalEconomizado'] ?? j['economias']) ?? 0.0;
    final inv = _dblN(j['investimento']) ?? 0.0;
    final parc = (j['totalParcelas'] is int ? j['totalParcelas'] as int : int.tryParse('${j['totalParcelas']}')) ?? 1;
    final sig = (j['significado'] is int ? j['significado'] as int : int.tryParse('${j['significado']}')) ?? 8;
    final mRest = (j['mesesRestantes'] is int ? j['mesesRestantes'] as int : int.tryParse('${j['mesesRestantes']}')) ?? 0;

    return PlanejamentoItem(
      id: (j['id'] ?? j['_id'] ?? '') as String,
      desejoPrincipal: (j['desejoPrincipal'] as String?) ?? '',
      tipo: (j['tipo'] as String?) ?? 'compra',
      prioridade: (j['prioridade'] as String?) ?? 'media',
      expectativa: _date(j['expectativa']),
      janelaOportunidade: j['janelaOportunidade'] as String?,
      valor: v,
      totalEconomizado: te,
      economias: te,
      investimento: inv,
      totalParcelas: parc,
      significado: sig,
      objetivo: j['objetivo'] as String?,
      opcoes: j['opcoes'] as String?,
      observacoes: j['observacoes'] as String?,
      url: j['url'] as String?,
      link: j['link'] as String?,
      concluido: j['concluido'] == true,
      progresso: _dblN(j['progresso']) ?? (v > 0 ? ((te + inv) / v * 100).clamp(0, 100) : 0),
      mesesRestantes: mRest,
      reservaMensalNecessaria: _dblN(j['reservaMensalNecessaria']) ?? 0.0,
      valorDaParcela: _dblN(j['valorDaParcela']) ?? (parc > 0 ? v / parc : v),
      infoEconomias: (j['infoEconomias'] as String?) ?? '',
      falta: _dblN(j['falta']) ?? (v > (te + inv) ? v - (te + inv) : 0),
    );
  }
}

class ResumoPlanejamentos {
  final double totalPlanejado;
  final double totalEconomizado;
  final double totalInvestido;
  final double totalGuardado;
  final double totalFalta;
  final double totalReservaMensalNecessaria;
  final int totalItens;
  final int totalAtivos;
  final int totalConcluidos;
  final List<PlanejamentoItem> itens;
  final List<PlanejamentoItem> ativos;
  final List<PlanejamentoItem> concluidos;

  const ResumoPlanejamentos({
    this.totalPlanejado = 0.0,
    this.totalEconomizado = 0.0,
    this.totalInvestido = 0.0,
    this.totalGuardado = 0.0,
    this.totalFalta = 0.0,
    this.totalReservaMensalNecessaria = 0.0,
    this.totalItens = 0,
    this.totalAtivos = 0,
    this.totalConcluidos = 0,
    this.itens = const [],
    this.ativos = const [],
    this.concluidos = const [],
  });

  factory ResumoPlanejamentos.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumo']);
    final listItens = [
      for (final item in _lista(j['itens']))
        PlanejamentoItem.fromJson(_map(item))
    ];

    return ResumoPlanejamentos(
      totalPlanejado: _dblN(r['totalPlanejado']) ?? 0.0,
      totalEconomizado: _dblN(r['totalEconomizado']) ?? 0.0,
      totalInvestido: _dblN(r['totalInvestido']) ?? 0.0,
      totalGuardado: _dblN(r['totalGuardado']) ?? 0.0,
      totalFalta: _dblN(r['totalFalta']) ?? 0.0,
      totalReservaMensalNecessaria: _dblN(r['totalReservaMensalNecessaria']) ?? 0.0,
      totalItens: (r['totalItens'] is int ? r['totalItens'] as int : int.tryParse('${r['totalItens']}')) ?? listItens.length,
      totalAtivos: (r['totalAtivos'] is int ? r['totalAtivos'] as int : int.tryParse('${r['totalAtivos']}')) ?? listItens.where((x) => !x.concluido).length,
      totalConcluidos: (r['totalConcluidos'] is int ? r['totalConcluidos'] as int : int.tryParse('${r['totalConcluidos']}')) ?? listItens.where((x) => x.concluido).length,
      itens: listItens,
      ativos: listItens.where((x) => !x.concluido).toList(),
      concluidos: listItens.where((x) => x.concluido).toList(),
    );
  }
}

/// Item de Conta Bancária (com as 9 propriedades do Notion DB)
class ContaBancariaItem {
  final String id;
  final String nome;
  final bool ativa;
  final double creditoDisponivel;
  final double entrada;
  final String infoConta;
  final double investidoNaConta;
  final double investimento;
  final double saldoDaConta;
  final double saidas;
  final String icone;
  final String cor;
  final String? instituicao;
  final String? tipoConta;
  final String? observacoes;

  const ContaBancariaItem({
    required this.id,
    required this.nome,
    this.ativa = true,
    this.creditoDisponivel = 0.0,
    this.entrada = 0.0,
    this.infoConta = '',
    this.investidoNaConta = 0.0,
    this.investimento = 0.0,
    this.saldoDaConta = 0.0,
    this.saidas = 0.0,
    this.icone = 'account_balance',
    this.cor = '#8B5CF6',
    this.instituicao,
    this.tipoConta,
    this.observacoes,
  });

  factory ContaBancariaItem.fromJson(Map<String, dynamic> j) {
    final saldo = _dblN(j['saldoDaConta'] ?? j['saldoAtual']) ?? 0.0;
    final credito = _dblN(j['creditoDisponivel']) ?? 0.0;
    final investido = _dblN(j['investidoNaConta']) ?? 0.0;
    final ent = _dblN(j['entrada']) ?? 0.0;
    final sai = _dblN(j['saidas']) ?? 0.0;
    final inv = _dblN(j['investimento']) ?? 0.0;

    return ContaBancariaItem(
      id: (j['id'] ?? j['_id'] ?? '') as String,
      nome: (j['nome'] as String?) ?? 'Conta',
      ativa: j['ativa'] != false,
      creditoDisponivel: credito,
      entrada: ent,
      infoConta: (j['infoConta'] as String?) ?? '',
      investidoNaConta: investido,
      investimento: inv,
      saldoDaConta: saldo,
      saidas: sai,
      icone: (j['icone'] as String?) ?? 'account_balance',
      cor: (j['cor'] as String?) ?? '#8B5CF6',
      instituicao: j['instituicao'] as String?,
      tipoConta: j['tipoConta'] as String?,
      observacoes: j['observacoes'] as String?,
    );
  }
}

class ResumoContasBancarias {
  final double totalSaldo;
  final double totalCreditoDisponivel;
  final double totalInvestido;
  final double totalEntradas;
  final double totalSaidas;
  final double totalPatrimonioLiquido;
  final int totalContas;
  final int totalAtivas;
  final List<ContaBancariaItem> itens;
  final List<ContaBancariaItem> ativas;

  const ResumoContasBancarias({
    this.totalSaldo = 0.0,
    this.totalCreditoDisponivel = 0.0,
    this.totalInvestido = 0.0,
    this.totalEntradas = 0.0,
    this.totalSaidas = 0.0,
    this.totalPatrimonioLiquido = 0.0,
    this.totalContas = 0,
    this.totalAtivas = 0,
    this.itens = const [],
    this.ativas = const [],
  });

  factory ResumoContasBancarias.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumo']);
    final listItens = [
      for (final item in _lista(j['itens']))
        ContaBancariaItem.fromJson(_map(item))
    ];

    return ResumoContasBancarias(
      totalSaldo: _dblN(r['totalSaldo']) ?? 0.0,
      totalCreditoDisponivel: _dblN(r['totalCreditoDisponivel']) ?? 0.0,
      totalInvestido: _dblN(r['totalInvestido']) ?? 0.0,
      totalEntradas: _dblN(r['totalEntradas']) ?? 0.0,
      totalSaidas: _dblN(r['totalSaidas']) ?? 0.0,
      totalPatrimonioLiquido: _dblN(r['totalPatrimonioLiquido']) ?? 0.0,
      totalContas: (r['totalContas'] is int ? r['totalContas'] as int : int.tryParse('${r['totalContas']}')) ?? listItens.length,
      totalAtivas: (r['totalAtivas'] is int ? r['totalAtivas'] as int : int.tryParse('${r['totalAtivas']}')) ?? listItens.where((x) => x.ativa).length,
      itens: listItens,
      ativas: listItens.where((x) => x.ativa).toList(),
    );
  }
}

class PlannerFinanceiro {
  final String? mesReferencia;
  final Financas financas;
  final double? pagoNoMes;
  final double? aPagarNoMes;
  final double? compromissoMensal;
  final List<({String categoria, double total})> porCategoria;
  final List<CategoriaFinanceira> categorias;
  final List<SaidaItemResumo> proximas;
  final List<DinheiroPlano> projetos;
  final List<DinheiroPlano> metas;
  final double orcado;
  final double investido;
  final List<String> alertas;
  final ResumoEntradas entradas;
  final ResumoInvestimentos investimentos;
  final RelatorioFinanceiro relatorio;
  final ResumoPlanejamentos planejamentos;
  final ResumoContasBancarias contas;

  const PlannerFinanceiro({
    this.mesReferencia,
    required this.financas,
    required this.pagoNoMes,
    required this.aPagarNoMes,
    required this.compromissoMensal,
    required this.porCategoria,
    this.categorias = const [],
    required this.proximas,
    required this.projetos,
    required this.metas,
    required this.orcado,
    required this.investido,
    required this.alertas,
    required this.entradas,
    this.investimentos = const ResumoInvestimentos(
      totalMes: 0,
      totalInvestidoNaConta: 0,
      totalSaiuDaConta: 0,
      totalPendente: 0,
      porSubcategoria: [],
      porInstituicao: [],
      itens: [],
    ),
    this.relatorio = const RelatorioFinanceiro(),
    this.planejamentos = const ResumoPlanejamentos(),
    this.contas = const ResumoContasBancarias(),
  });

  factory PlannerFinanceiro.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumoMes']);
    final p = _map(j['planos']);
    List<DinheiroPlano> refs(dynamic v) => [
      for (final x in _lista(v))
        (
          id: x['_id'] as String,
          titulo: (x['titulo'] as String?) ?? '',
          icone: x['icone'] as String?,
          orcamento: _dblN(x['orcamento']),
          investido: _dblN(x['investido']),
        ),
    ];
    final catMap = <String, double>{};
    for (final c in _lista(r['porCategoria'])) {
      final nome = (c['categoria'] as String?) ?? 'Outros';
      final total = _dblN(c['total']) ?? 0.0;
      catMap[nome] = total;
    }

    final proximasRaw = _lista(j['proximas']);
    for (final s in proximasRaw) {
      final v = _dblN(s['valor']) ?? 0.0;
      if (v > 0) {
        String? cat = s['categoria'] as String?;
        if (cat == null || cat.isEmpty) {
          final desc = ((s['descricao'] as String?) ?? '').toLowerCase();
          if (desc.contains('remedio') || desc.contains('remédio') || desc.contains('farmacia') || desc.contains('farmácia') || desc.contains('saude') || desc.contains('saúde')) {
            cat = 'Saúde';
          }
        }
        if (cat != null && cat.isNotEmpty) {
          final atual = catMap[cat] ?? 0.0;
          if (atual <= 0.0) {
            catMap[cat] = v;
          }
        }
      }
    }

    final porCategoriaFinal = catMap.entries
        .where((e) => e.value > 0)
        .map((e) => (categoria: e.key, total: e.value))
        .toList()
      ..sort((a, b) => b.total.compareTo(a.total));

    final pago = _dblN(r['pagoNoMes']) ?? 0.0;
    final aPagar = _dblN(r['aPagarNoMes']) ?? 0.0;
    double compromisso = _dblN(r['compromissoMensal']) ?? 0.0;
    final totalReal = pago + aPagar;
    if (totalReal > compromisso) {
      compromisso = totalReal;
    }
    final somaCategorias = porCategoriaFinal.fold<double>(0.0, (acc, c) => acc + c.total);
    if (somaCategorias > compromisso) {
      compromisso = somaCategorias;
    }

    final catsRaw = _lista(j['categorias']);
    final catsList = catsRaw.map((c) => CategoriaFinanceira.fromJson(c)).toList();

    return PlannerFinanceiro(
      mesReferencia: j['mesReferencia'] as String?,
      financas: Financas.fromJson(_map(j['financas'])),
      pagoNoMes: pago,
      aPagarNoMes: aPagar,
      compromissoMensal: compromisso,
      porCategoria: porCategoriaFinal,
      categorias: catsList,
      proximas: [
        for (final s in proximasRaw)
          (
            id: (s['_id'] as String?) ?? '',
            descricao: (s['descricao'] as String?) ?? '',
            categoria: (s['categoria'] as String?) ?? 'Outros',
            subcategoria: s['subcategoria'] as String?,
            valor: _dblN(s['valor']),
            dia: _date(s['dia']),
            status: s['status'] as String?,
            formaPagamento: (s['formaPagamento'] as String?) ?? 'pix',
            saiuDaConta: s['saiuDaConta'] == true,
            parcelado: s['parcelado'] == true,
            totalParcelas: s['totalParcelas'] is int ? s['totalParcelas'] as int : int.tryParse('${s['totalParcelas']}'),
            parcelasPagas: (s['parcelasPagas'] is int ? s['parcelasPagas'] as int : int.tryParse('${s['parcelasPagas']}')) ?? 0,
            significado: (s['significado'] is int ? s['significado'] as int : int.tryParse('${s['significado']}')) ?? 0,
          ),
      ],
      projetos: refs(p['projetos']),
      metas: refs(p['metas']),
      orcado: _dblN(p['orcado']) ?? 0,
      investido: _dblN(p['investido']) ?? 0,
      alertas: _strs(j['alertas']),
      entradas: ResumoEntradas.fromJson(_map(j['entradas'])),
      investimentos: ResumoInvestimentos.fromJson(_map(j['investimentos'])),
      relatorio: j['relatorio'] is Map
          ? RelatorioFinanceiro.fromJson(_map(j['relatorio']))
          : const RelatorioFinanceiro(),
      planejamentos: j['planejamentos'] is Map
          ? ResumoPlanejamentos.fromJson(_map(j['planejamentos']))
          : const ResumoPlanejamentos(),
      contas: j['contas'] is Map
          ? ResumoContasBancarias.fromJson(_map(j['contas']))
          : const ResumoContasBancarias(),
    );
  }
}

// ── Gamificação ──

class Gamificacao {
  final NivelResumo global;
  final int xpRestante;
  final ({int nivel, String titulo})? proximoAvatar;
  final List<({String titulo, int xp})> fontes;
  final List<({String id, String titulo, String? icone, NivelResumo nivel})> ids;
  final List<({String id, String titulo, int dias})> sequencias;
  final List<({String id, String titulo, String tipo, DateTime? data, int xp})> conquistas;
  final List<({String chave, String titulo, int feito, int alvo, int xp, bool completa})> missoes;
  final List<({int nivel, String titulo})> avatares;

  const Gamificacao({
    required this.global,
    required this.xpRestante,
    required this.proximoAvatar,
    required this.fontes,
    required this.ids,
    required this.sequencias,
    required this.conquistas,
    required this.missoes,
    required this.avatares,
  });

  factory Gamificacao.fromJson(Map<String, dynamic> j) {
    final g = _map(j['global']);
    final pa = g['proximoAvatar'] is Map ? _map(g['proximoAvatar']) : null;
    return Gamificacao(
      global: _nivel(g),
      xpRestante: _int(g['xpRestante']),
      proximoAvatar: pa == null ? null : (nivel: _int(pa['nivel']), titulo: (pa['titulo'] as String?) ?? ''),
      fontes: [for (final f in _lista(g['fontes'])) (titulo: (f['titulo'] as String?) ?? '', xp: _int(f['xp']))],
      ids: [
        for (final i in _lista(j['ids']))
          (
            id: i['_id'] as String,
            titulo: (i['titulo'] as String?) ?? '',
            icone: i['icone'] as String?,
            nivel: _nivel(i),
          ),
      ],
      sequencias: [
        for (final s in _lista(j['sequencias']))
          (id: s['_id'] as String, titulo: (s['titulo'] as String?) ?? '', dias: _int(s['dias'])),
      ],
      conquistas: [
        for (final c in _lista(j['conquistas']))
          (
            id: c['_id'] as String,
            titulo: (c['titulo'] as String?) ?? '',
            tipo: (c['tipo'] as String?) ?? 'conquista',
            data: _date(c['data']),
            xp: _int(c['xp']),
          ),
      ],
      missoes: [
        for (final m in _lista(j['missoes']))
          (
            chave: (m['chave'] as String?) ?? '',
            titulo: (m['titulo'] as String?) ?? '',
            feito: _int(m['feito']),
            alvo: _int(m['alvo']),
            xp: _int(m['xp']),
            completa: m['completa'] == true,
          ),
      ],
      avatares: [
        for (final a in _lista(j['avatares'])) (nivel: _int(a['nivel']), titulo: (a['titulo'] as String?) ?? ''),
      ],
    );
  }
}
