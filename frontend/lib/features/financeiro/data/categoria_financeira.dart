/// Modelos de Categoria e Subcategoria Financeira com métricas estratégicas,
/// autoconhecimento (Felicidade e Significado) e limites de orçamento.
library;

double _toDouble(dynamic v) => v == null ? 0.0 : (v as num).toDouble();
int _toInt(dynamic v) => v == null ? 0 : (v as num).toInt();

class SubcategoriaFinanceira {
  final String id;
  final String categoriaId;
  final String nome;
  final String tipo;
  final int felicidade;
  final int significado;
  final double orcamentoMensal;
  final double orcamentoMaximo;
  final double totalGasto;
  final double pctOrcamentoCategoria;
  final double pctGastoMensal;
  final String saude; // 'verde', 'amarelo', 'vermelho'
  final String statusOrcamento;
  final int ordem;
  final bool ativo;

  const SubcategoriaFinanceira({
    required this.id,
    required this.categoriaId,
    required this.nome,
    required this.tipo,
    required this.felicidade,
    required this.significado,
    required this.orcamentoMensal,
    required this.orcamentoMaximo,
    required this.totalGasto,
    required this.pctOrcamentoCategoria,
    required this.pctGastoMensal,
    required this.saude,
    required this.statusOrcamento,
    required this.ordem,
    required this.ativo,
  });

  factory SubcategoriaFinanceira.fromJson(Map<String, dynamic> j) {
    return SubcategoriaFinanceira(
      id: (j['_id'] ?? j['id'] ?? '') as String,
      categoriaId: (j['categoria_id'] ?? j['categoriaId'] ?? '') as String,
      nome: (j['nome'] ?? '') as String,
      tipo: (j['tipo'] ?? 'variavel') as String,
      felicidade: _toInt(j['felicidade']),
      significado: _toInt(j['significado']),
      orcamentoMensal: _toDouble(j['orcamentoMensal'] ?? j['orcamento_mensal']),
      orcamentoMaximo: _toDouble(j['orcamentoMaximo'] ?? j['orcamento_maximo']),
      totalGasto: _toDouble(j['totalGasto']),
      pctOrcamentoCategoria: _toDouble(j['pctOrcamentoCategoria']),
      pctGastoMensal: _toDouble(j['pctGastoMensal']),
      saude: (j['saude'] ?? 'verde') as String,
      statusOrcamento: (j['statusOrcamento'] ?? 'No Planejado') as String,
      ordem: _toInt(j['ordem']),
      ativo: j['ativo'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        '_id': id,
        'categoriaId': categoriaId,
        'nome': nome,
        'tipo': tipo,
        'felicidade': felicidade,
        'significado': significado,
        'orcamentoMensal': orcamentoMensal,
        'orcamentoMaximo': orcamentoMaximo,
        'ordem': ordem,
        'ativo': ativo,
      };
}

class CategoriaFinanceira {
  final String id;
  final String nome;
  final String icone;
  final String cor;
  final String tipo;
  final int felicidade;
  final int significado;
  final double orcamentoMensal;
  final double orcamentoMaximo;
  final double totalGasto;
  final double pctOrcamentoTotal;
  final double pctGastoMensal;
  final String saude; // 'verde', 'amarelo', 'vermelho'
  final String statusOrcamento;
  final int ordem;
  final bool ativo;
  final List<SubcategoriaFinanceira> subcategorias;

  const CategoriaFinanceira({
    required this.id,
    required this.nome,
    required this.icone,
    required this.cor,
    required this.tipo,
    required this.felicidade,
    required this.significado,
    required this.orcamentoMensal,
    required this.orcamentoMaximo,
    required this.totalGasto,
    required this.pctOrcamentoTotal,
    required this.pctGastoMensal,
    required this.saude,
    required this.statusOrcamento,
    required this.ordem,
    required this.ativo,
    required this.subcategorias,
  });

  factory CategoriaFinanceira.fromJson(Map<String, dynamic> j) {
    final subsRaw = j['subcategorias'];
    final subs = <SubcategoriaFinanceira>[];
    if (subsRaw is List) {
      for (final item in subsRaw) {
        if (item is Map) {
          subs.add(SubcategoriaFinanceira.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return CategoriaFinanceira(
      id: (j['_id'] ?? j['id'] ?? '') as String,
      nome: (j['nome'] ?? '') as String,
      icone: (j['icone'] ?? 'category') as String,
      cor: (j['cor'] ?? '#8B5CF6') as String,
      tipo: (j['tipo'] ?? 'variavel') as String,
      felicidade: _toInt(j['felicidade']),
      significado: _toInt(j['significado']),
      orcamentoMensal: _toDouble(j['orcamentoMensal'] ?? j['orcamento_mensal']),
      orcamentoMaximo: _toDouble(j['orcamentoMaximo'] ?? j['orcamento_maximo']),
      totalGasto: _toDouble(j['totalGasto']),
      pctOrcamentoTotal: _toDouble(j['pctOrcamentoTotal']),
      pctGastoMensal: _toDouble(j['pctGastoMensal']),
      saude: (j['saude'] ?? 'verde') as String,
      statusOrcamento: (j['statusOrcamento'] ?? 'No Planejado') as String,
      ordem: _toInt(j['ordem']),
      ativo: j['ativo'] != false,
      subcategorias: subs,
    );
  }

  Map<String, dynamic> toJson() => {
        '_id': id,
        'nome': nome,
        'icone': icone,
        'cor': cor,
        'tipo': tipo,
        'felicidade': felicidade,
        'significado': significado,
        'orcamentoMensal': orcamentoMensal,
        'orcamentoMaximo': orcamentoMaximo,
        'ordem': ordem,
        'ativo': ativo,
      };
}
