/// Modelos do Financeiro APP (saídas). Os campos derivados (parcelas pagas,
/// total a pagar, status etc.) vêm calculados do backend (`financeiro_routes.js`).
library;

double _toDouble(dynamic v) => v == null ? 0 : (v as num).toDouble();
double? _toDoubleOrNull(dynamic v) => v == null ? null : (v as num).toDouble();
int? _toIntOrNull(dynamic v) => v == null ? null : (v as num).toInt();
DateTime? _parseDate(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

String toApiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

enum Recorrencia {
  unica('unica', 'Única', 'vez'),
  diaria('diaria', 'Diária', 'dia'),
  semanal('semanal', 'Semanal', 'semana'),
  mensal('mensal', 'Mensal', 'mês'),
  anual('anual', 'Anual', 'ano');

  final String api;
  final String label;
  final String unidade;
  const Recorrencia(this.api, this.label, this.unidade);

  static Recorrencia fromApi(String? v) =>
      Recorrencia.values.firstWhere((r) => r.api == v, orElse: () => Recorrencia.mensal);

  String unidadePlural(int n) {
    if (n == 1) return unidade;
    return switch (this) {
      Recorrencia.mensal => 'meses',
      Recorrencia.diaria => 'dias',
      Recorrencia.semanal => 'semanas',
      Recorrencia.anual => 'anos',
      Recorrencia.unica => 'vezes',
    };
  }

  /// Descrição humana de recorrência + frequência (itens 8 e 9).
  String descrever(int frequencia) {
    if (this == Recorrencia.unica) return 'Pagamento único';
    if (frequencia <= 1) return label;
    if (this == Recorrencia.mensal) {
      switch (frequencia) {
        case 2:
          return 'Bimestral';
        case 3:
          return 'Trimestral';
        case 6:
          return 'Semestral';
      }
    }
    return 'A cada $frequencia ${unidadePlural(frequencia)}';
  }
}

enum StatusPagamento {
  pago('pago', 'Pago'),
  pendente('pendente', 'Pendente'),
  venceHoje('vence_hoje', 'Vence hoje'),
  atrasado('atrasado', 'Atrasado'),
  quitado('quitado', 'Quitado');

  final String api;
  final String label;
  const StatusPagamento(this.api, this.label);

  static StatusPagamento fromApi(String? v) =>
      StatusPagamento.values.firstWhere((s) => s.api == v, orElse: () => StatusPagamento.pendente);
}

enum ProgressoParcelamento {
  naoIniciado('nao_iniciado', 'Não iniciado'),
  emAndamento('em_andamento', 'Em andamento'),
  retaFinal('reta_final', 'Reta final'),
  quitado('quitado', 'Quitado');

  final String api;
  final String label;
  const ProgressoParcelamento(this.api, this.label);

  static ProgressoParcelamento? fromApi(String? v) {
    if (v == null) return null;
    return ProgressoParcelamento.values.firstWhere((p) => p.api == v, orElse: () => ProgressoParcelamento.emAndamento);
  }
}

class Saida {
  final String id;
  final String descricao;
  final String categoria;
  final String? categoriaId;
  final String? subcategoria;
  final String? subcategoriaId;
  final bool valorVariavel; // item 3
  final double valorMensal; // item 12
  final bool valorEstimado; // item 13 (status do valor)
  final Recorrencia recorrencia; // item 8
  final int frequencia; // item 9
  final bool parcelado;
  final int? totalParcelas; // item 14
  final int parcelasPagasIniciais;
  final int? parcelasPagas; // item 15
  final int? parcelasRestantes;
  final double? parcelasPagasPct; // item 18
  final ProgressoParcelamento? progresso; // item 19
  final double? valorTotal; // item 17
  final double totalAPagar; // item 16
  final double totalPago;
  final DateTime dataVencimento; // item 6
  final DateTime? proximoVencimento; // item 10
  final DateTime? ultimoPagamento; // item 7
  final bool pagoEsteMes; // item 2
  final StatusPagamento status; // item 11
  final int? diasParaVencimento;
  final bool venceEsteMes;
  final double? custoAnual;
  final bool inclusoCartao; // item 20
  final String? cartaoNome;
  final String? boletoStorageId; // item 5
  final String? boletoNome;
  final String? observacoes;
  final bool quitado;
  final String gastoInvestimento;
  final String formaPagamento;
  final bool saiuDaConta;
  final String lifestyleAtual;
  final String? planejamentoId;
  final String? planejamentoTipo;
  final String? planejamentoTitulo;
  final int significado;
  final double? valorParcela;
  final String? docsStorageId;
  final String? docsNome;

  const Saida({
    required this.id,
    required this.descricao,
    required this.categoria,
    this.categoriaId,
    this.subcategoria,
    this.subcategoriaId,
    required this.valorVariavel,
    required this.valorMensal,
    required this.valorEstimado,
    required this.recorrencia,
    required this.frequencia,
    required this.parcelado,
    required this.totalParcelas,
    required this.parcelasPagasIniciais,
    required this.parcelasPagas,
    required this.parcelasRestantes,
    required this.parcelasPagasPct,
    required this.progresso,
    required this.valorTotal,
    required this.totalAPagar,
    required this.totalPago,
    required this.dataVencimento,
    required this.proximoVencimento,
    required this.ultimoPagamento,
    required this.pagoEsteMes,
    required this.status,
    required this.diasParaVencimento,
    required this.venceEsteMes,
    required this.custoAnual,
    required this.inclusoCartao,
    required this.cartaoNome,
    required this.boletoStorageId,
    required this.boletoNome,
    required this.observacoes,
    required this.quitado,
    this.gastoInvestimento = 'gasto',
    this.formaPagamento = 'pix',
    this.saiuDaConta = false,
    this.lifestyleAtual = 'essencial',
    this.planejamentoId,
    this.planejamentoTipo,
    this.planejamentoTitulo,
    this.significado = 8,
    this.valorParcela,
    this.docsStorageId,
    this.docsNome,
  });

  factory Saida.fromJson(Map<String, dynamic> j) => Saida(
        id: j['_id'] as String,
        descricao: (j['descricao'] ?? '') as String,
        categoria: (j['categoria'] ?? 'Outros') as String,
        categoriaId: j['categoriaId'] as String? ?? j['categoria_id'] as String?,
        subcategoria: j['subcategoria'] as String?,
        subcategoriaId: j['subcategoriaId'] as String? ?? j['subcategoria_id'] as String?,
        valorVariavel: j['tipoValor'] == 'variavel',
        valorMensal: _toDouble(j['valorMensal']),
        valorEstimado: j['valorStatus'] == 'estimado',
        recorrencia: Recorrencia.fromApi(j['recorrencia'] as String?),
        frequencia: _toIntOrNull(j['frequencia']) ?? 1,
        parcelado: j['parcelado'] == true,
        totalParcelas: _toIntOrNull(j['totalParcelas']),
        parcelasPagasIniciais: _toIntOrNull(j['parcelasPagasIniciais']) ?? 0,
        parcelasPagas: _toIntOrNull(j['parcelasPagas']),
        parcelasRestantes: _toIntOrNull(j['parcelasRestantes']),
        parcelasPagasPct: _toDoubleOrNull(j['parcelasPagasPct']),
        progresso: ProgressoParcelamento.fromApi(j['progressoStatus'] as String?),
        valorTotal: _toDoubleOrNull(j['valorTotal']),
        totalAPagar: _toDouble(j['totalAPagar']),
        totalPago: _toDouble(j['totalPago']),
        dataVencimento: _parseDate(j['dataVencimento']) ?? DateTime.now(),
        proximoVencimento: _parseDate(j['proximoVencimento']),
        ultimoPagamento: _parseDate(j['ultimoPagamento']),
        pagoEsteMes: j['pagoEsteMes'] == true,
        status: StatusPagamento.fromApi(j['statusPagamento'] as String?),
        diasParaVencimento: _toIntOrNull(j['diasParaVencimento']),
        venceEsteMes: j['venceEsteMes'] == true,
        custoAnual: _toDoubleOrNull(j['custoAnual']),
        inclusoCartao: j['inclusoCartao'] == true,
        cartaoNome: j['cartaoNome'] as String?,
        boletoStorageId: (j['boletoStorageId'] ?? j['docsStorageId'] ?? j['docs_storage_id']) as String?,
        boletoNome: (j['boletoNome'] ?? j['docsNome'] ?? j['docs_nome']) as String?,
        observacoes: j['observacoes'] as String?,
        quitado: j['quitado'] == true,
        gastoInvestimento: (j['gastoInvestimento'] ?? j['gasto_investimento']) as String? ?? 'gasto',
        formaPagamento: (j['formaPagamento'] ?? j['forma_pagamento']) as String? ?? 'pix',
        saiuDaConta: j['saiuDaConta'] == true || j['saiu_da_conta'] == true,
        lifestyleAtual: (j['lifestyleAtual'] ?? j['lifestyle_atual']) as String? ?? 'essencial',
        planejamentoId: (j['planejamentoId'] ?? j['planejamento_id']) as String?,
        planejamentoTipo: (j['planejamentoTipo'] ?? j['planejamento_tipo']) as String?,
        planejamentoTitulo: (j['planejamentoTitulo'] ?? j['planejamento_titulo']) as String?,
        significado: (j['significado'] as int?) ?? 8,
        valorParcela: _toDoubleOrNull(j['valorParcela'] ?? j['valor_parcela']),
        docsStorageId: (j['docsStorageId'] ?? j['docs_storage_id'] ?? j['boletoStorageId']) as String?,
        docsNome: (j['docsNome'] ?? j['docs_nome'] ?? j['boletoNome']) as String?,
      );

  bool get temBoleto => boletoStorageId != null && boletoStorageId!.isNotEmpty;
}

class CategoriaTotal {
  final String categoria;
  final double total;
  const CategoriaTotal(this.categoria, this.total);
}

class ResumoSaidas {
  final double compromissoMensal;
  final double pagoNoMes;
  final int pagamentosNoMes;
  final double aPagarNoMes;
  final int contasAPagarNoMes;
  final double atrasadoTotal;
  final int atrasadas;
  final double dividaParcelada;
  final int parcelamentosAtivos;
  final double noCartaoMes;
  final List<CategoriaTotal> porCategoria;
  final String widgetOwner;
  final String widgetKey;

  const ResumoSaidas({
    required this.compromissoMensal,
    required this.pagoNoMes,
    required this.pagamentosNoMes,
    required this.aPagarNoMes,
    required this.contasAPagarNoMes,
    required this.atrasadoTotal,
    required this.atrasadas,
    required this.dividaParcelada,
    required this.parcelamentosAtivos,
    required this.noCartaoMes,
    required this.porCategoria,
    this.widgetOwner = '',
    this.widgetKey = '',
  });

  factory ResumoSaidas.fromJson(Map<String, dynamic> j) => ResumoSaidas(
        compromissoMensal: _toDouble(j['compromissoMensal']),
        pagoNoMes: _toDouble(j['pagoNoMes']),
        pagamentosNoMes: _toIntOrNull(j['pagamentosNoMes']) ?? 0,
        aPagarNoMes: _toDouble(j['aPagarNoMes']),
        contasAPagarNoMes: _toIntOrNull(j['contasAPagarNoMes']) ?? 0,
        atrasadoTotal: _toDouble(j['atrasadoTotal']),
        atrasadas: _toIntOrNull(j['atrasadas']) ?? 0,
        dividaParcelada: _toDouble(j['dividaParcelada']),
        parcelamentosAtivos: _toIntOrNull(j['parcelamentosAtivos']) ?? 0,
        noCartaoMes: _toDouble(j['noCartaoMes']),
        porCategoria: ((j['porCategoria'] as List?) ?? const [])
            .map((e) => CategoriaTotal(e['categoria'] as String, _toDouble(e['total'])))
            .toList(),
        widgetOwner: (j['widgetOwner'] as String?) ?? '',
        widgetKey: (j['widgetKey'] as String?) ?? '',
      );
}

class SaidasPayload {
  final List<Saida> saidas;
  final ResumoSaidas resumo;
  const SaidasPayload(this.saidas, this.resumo);
}

class Pagamento {
  final String id;
  final double valor;
  final DateTime pagoEm;
  final DateTime competencia;
  final int? parcelaNumero;
  final String? observacao;

  const Pagamento({
    required this.id,
    required this.valor,
    required this.pagoEm,
    required this.competencia,
    required this.parcelaNumero,
    required this.observacao,
  });

  factory Pagamento.fromJson(Map<String, dynamic> j) => Pagamento(
        id: j['_id'] as String,
        valor: _toDouble(j['valor']),
        pagoEm: _parseDate(j['pagoEm']) ?? DateTime.now(),
        competencia: _parseDate(j['competencia']) ?? DateTime.now(),
        parcelaNumero: _toIntOrNull(j['parcelaNumero']),
        observacao: j['observacao'] as String?,
      );
}

class EventoHistorico {
  final String id;
  final String tipo;
  final String titulo;
  final String? detalhe;
  final double? valor;
  final DateTime criadoEm;

  const EventoHistorico({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.detalhe,
    required this.valor,
    required this.criadoEm,
  });

  factory EventoHistorico.fromJson(Map<String, dynamic> j) => EventoHistorico(
        id: j['_id'] as String,
        tipo: (j['tipo'] ?? '') as String,
        titulo: (j['titulo'] ?? '') as String,
        detalhe: j['detalhe'] as String?,
        valor: _toDoubleOrNull(j['valor']),
        criadoEm: j['createdAt'] is num
            ? DateTime.fromMillisecondsSinceEpoch((j['createdAt'] as num).toInt())
            : (DateTime.tryParse('${j['createdAt']}') ?? DateTime.now()),
      );
}

class SaidaDetalhe {
  final Saida saida;
  final List<Pagamento> pagamentos;
  final List<EventoHistorico> historico;
  const SaidaDetalhe(this.saida, this.pagamentos, this.historico);
}

/// Categorias sugeridas no formulário (o usuário pode digitar outras).
const kCategoriasSugeridas = <String>[
  'Moradia',
  'Contas de consumo',
  'Internet & Telefone',
  'Transporte',
  'Alimentação',
  'Saúde',
  'Educação',
  'Assinaturas',
  'Cartão de crédito',
  'Empréstimos & Financiamentos',
  'Impostos & Taxas',
  'Seguros',
  'Lazer',
  'Pessoal',
  'Fornecedores',
  'Outros',
];
