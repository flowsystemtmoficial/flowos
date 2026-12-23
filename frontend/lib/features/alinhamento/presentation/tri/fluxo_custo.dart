part of '../assistente_bot.dart';

/// Slug da plataforma na tela Financeiro & Custos (`.../infra-ia/<slug>/financeiro`
/// ou `.../plataformas/<slug>/custos`). Nulo fora dessas telas.
String? _plataformaDaRotaCustos(String rota) => RegExp(
  r'/(?:infra-ia|plataformas)/([^/?]+)/(?:financeiro|custos)',
).firstMatch(rota.toLowerCase())?.group(1);

String _nomeSaas(String slug, Map<String, dynamic> d) {
  final infra = InfraWorkspaceConfig.byKey(slug);
  if (infra != null) return _nomeInfra(d, infra);
  for (final (id, nome) in kCustoSaasOpcoes) {
    if (id == slug) return nome;
  }
  return slug;
}

/// Fluxos das telas de Financeiro & Custos: é por aqui que se cadastra.
/// A rota decide qual aparece primeiro em "Nesta tela".
Map<String, _Fluxo> _fluxosCustos(
  Map<String, dynamic> d,
  String plataforma,
  String rota,
) {
  final r = rota.toLowerCase();
  final naCompra = r.contains('/investimentos');
  final noEstoque = r.contains('/estoque');
  return {
    'custo_plataforma': _fluxoCusto(d, plataforma, prioridade: 10),
    'compra_insumo': _fluxoCompra(d, plataforma, prioridade: naCompra ? 20 : 9),
    'novo_insumo': _fluxoInsumo(d, plataforma, prioridade: noEstoque ? 20 : 8),
    if (_insumos(d).isNotEmpty)
      'baixa_estoque': _fluxoBaixa(d, plataforma, prioridade: noEstoque ? 19 : 7),
  };
}

List<Map<String, dynamic>> _insumos(Map<String, dynamic> d) =>
    (d['insumos'] as List<Map<String, dynamic>>?) ?? const [];

/// Insumos da plataforma, para as escolhas dos fluxos.
Future<void> _carregarInsumos(
  WidgetRef ref,
  Map<String, dynamic> d,
  String plataforma,
) async {
  try {
    final res = await ref
        .read(convexClientProvider)
        .query('platform_inventory:overview', {'platform': plataforma});
    d['insumos'] = _maps((res as Map)['items']);
  } catch (_) {
    // Sem a lista, o Tri ainda cadastra custo, compra e insumo novo.
  }
}

String _idInsumo(Map<String, dynamic> it) => '${it['_id'] ?? it['id']}';

String _nomeInsumo(Map<String, dynamic> d, dynamic id) =>
    '${_insumos(d).where((it) => _idInsumo(it) == id).firstOrNull?['nome'] ?? '-'}';

List<_Opcao> _opcoesInsumos(Map<String, dynamic> d) => [
  for (final it in _insumos(d))
    _Opcao(
      _idInsumo(it),
      '${it['nome']} (saldo: ${_fmt(num.tryParse('${it['quantidade_atual']}'))} ${it['unidade'] ?? 'un'})',
    ),
];

double _valorDe(dynamic v) => parseValor('${v ?? ''}') ?? 0;

String _reais(dynamic v) =>
    'R\$ ${_valorDe(v).toStringAsFixed(2).replaceAll('.', ',')}';

String _textoDe(dynamic v) => '${v ?? ''}'.trim();

String? _maiorQueZero(String v) =>
    (parseValor(v) ?? 0) > 0 ? null : 'Informe um valor maior que zero.';

String? _zeroOuMais(String v) =>
    (parseValor(v) ?? -1) >= 0 ? null : 'Informe um número (pode ser 0).';

/// Salvou: a tela aberta recarrega e a lista de insumos do Tri também.
Future<void> _custosMudaram(
  WidgetRef ref,
  Map<String, dynamic> d,
  String plataforma,
) async {
  ref.read(platformCostsReloadProvider.notifier).state++;
  await _carregarInsumos(ref, d, plataforma);
}

_Fluxo _fluxoCompra(
  Map<String, dynamic> d,
  String plataforma, {
  required int prioridade,
}) {
  final nomePlat = _nomeSaas(plataforma, d);
  bool compra(_R r) => r['tipo'] != 'investimento';
  bool itemNovo(_R r) =>
      compra(r) && (r['item'] == null || r['item'] == '__novo__');
  return _Fluxo(
    rotas: ['/${RegExp.escape(plataforma)}/(?:financeiro|custos)'],
    prioridade: prioridade,
    chave: 'compra_insumo',
    emoji: '🛒',
    titulo: 'Nova compra / investimento',
    sub: 'Compra do $nomePlat (Investimentos)',
    intro: 'Vamos registrar uma compra ou investimento do $nomePlat.',
    passos: [
      _Passo(
        'tipo',
        (_) => 'O que você quer lançar?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('compra', '📦 Compra de insumo (soma no estoque)'),
          _Opcao('investimento', '💼 Investimento avulso (sem estoque)'),
        ],
      ),
      _Passo(
        'item',
        (_) => 'Qual insumo do estoque?',
        _Tipo.escolha,
        mostrar: (r) => compra(r) && _insumos(d).isNotEmpty,
        opcoes: (_) => [
          const _Opcao('__novo__', '➕ Criar um insumo novo'),
          ..._opcoesInsumos(d),
        ],
      ),
      _Passo(
        'novoItem',
        (_) => 'Nome do insumo no estoque? (pule para usar a descrição da compra)',
        _Tipo.texto,
        opcional: true,
        mostrar: itemNovo,
      ),
      _Passo(
        'nome',
        (_) => 'Descreva a compra (ex.: Kit 10 Tag NFC - Mercado Livre)',
        _Tipo.texto,
        validar: (v, _) => v.trim().length < 2 ? 'Informe a descrição.' : null,
      ),
      _Passo(
        'quantidade',
        (_) => 'Quantas unidades vieram?',
        _Tipo.texto,
        sugestoes: (_) => const ['1', '10', '50', '100'],
        validar: (v, _) => _maiorQueZero(v),
      ),
      _Passo(
        'valor',
        (_) => 'Valor total pago (R\$)?',
        _Tipo.texto,
        validar: (v, _) => _maiorQueZero(v),
      ),
      _Passo(
        'fornecedor',
        (_) => 'Qual o fornecedor?',
        _Tipo.texto,
        opcional: true,
        sugestoes: (_) => const ['Mercado Livre'],
      ),
      _Passo(
        'link',
        (_) => 'Link do anúncio para recompra?',
        _Tipo.texto,
        opcional: true,
      ),
      _Passo(
        'minimo',
        (_) => 'Estoque mínimo desse insumo?',
        _Tipo.texto,
        mostrar: itemNovo,
        sugestoes: (_) => const ['0', '3', '10'],
        validar: (v, _) => _zeroOuMais(v),
      ),
      _Passo(
        'porKit',
        (_) => 'Quantas unidades vão em 1 kit? (0 se for avulso)',
        _Tipo.texto,
        mostrar: itemNovo,
        sugestoes: (_) => const ['0', '1', '2'],
        validar: (v, _) => _zeroOuMais(v),
      ),
      _Passo(
        'essencial',
        (_) => 'É essencial para montar o kit?',
        _Tipo.escolha,
        mostrar: itemNovo,
        opcoes: (_) => _simNao,
      ),
      _Passo(
        'obs',
        (_) => 'Alguma observação?',
        _Tipo.texto,
        opcional: true,
      ),
    ],
    resumo: (r) => [
      '🛒 ${r['nome']}',
      '${compra(r) ? 'Compra de insumo' : 'Investimento avulso'} · ${r['quantidade']} un · ${_reais(r['valor'])}',
      if (itemNovo(r))
        'Insumo novo: ${_textoDe(r['novoItem']).isEmpty ? r['nome'] : r['novoItem']}'
      else if (compra(r))
        'Soma no estoque de ${_nomeInsumo(d, r['item'])}',
      if (_textoDe(r['fornecedor']).isNotEmpty) 'Fornecedor: ${r['fornecedor']}',
      if (_textoDe(r['link']).isNotEmpty) 'Link: ${r['link']}',
      if (_textoDe(r['obs']).isNotEmpty) 'Obs.: ${r['obs']}',
    ],
    criar: (ref, r) async {
      final desc = _textoDe(r['nome']);
      final novoNome = _textoDe(r['novoItem']);
      final novo = itemNovo(r);
      await ref
          .read(convexClientProvider)
          .mutation('platform_inventory:registerPurchase', {
            'platform': plataforma,
            'tipo': compra(r) ? 'compra' : 'investimento',
            'inventoryItemId': compra(r) && !novo ? r['item'] : null,
            'createNewItem': novo,
            'novoItemNome': novoNome.isEmpty ? desc : novoNome,
            'nome': desc,
            'quantidade': _valorDe(r['quantidade']),
            'valorTotal': _valorDe(r['valor']),
            'fornecedor': _textoDe(r['fornecedor']),
            'linkProduto': _textoDe(r['link']),
            'estoqueMinimo': _valorDe(r['minimo']),
            'kitPorProduto': _valorDe(r['porKit']),
            'essencial': r['essencial'] != 'nao',
            'observacoes': _textoDe(r['obs']),
          });
      await _custosMudaram(ref, d, plataforma);
      return _Resultado('🛒 "$desc" registrado no $nomePlat!');
    },
  );
}

_Fluxo _fluxoInsumo(
  Map<String, dynamic> d,
  String plataforma, {
  required int prioridade,
}) {
  final nomePlat = _nomeSaas(plataforma, d);
  return _Fluxo(
    rotas: ['/${RegExp.escape(plataforma)}/(?:financeiro|custos)'],
    prioridade: prioridade,
    chave: 'novo_insumo',
    emoji: '📦',
    titulo: 'Novo insumo',
    sub: 'Estoque do $nomePlat',
    intro: 'Vamos cadastrar um insumo no estoque do $nomePlat.',
    passos: [
      _Passo(
        'nome',
        (_) => 'Qual o material? (ex.: Display de Mesa A6 Preto)',
        _Tipo.texto,
        validar: (v, _) => v.trim().length < 2 ? 'Informe o nome.' : null,
      ),
      _Passo(
        'unidade',
        (_) => 'Qual a unidade?',
        _Tipo.texto,
        sugestoes: (_) => const ['un', 'm', 'kg'],
      ),
      _Passo(
        'saldo',
        (_) => 'Saldo atual em estoque?',
        _Tipo.texto,
        sugestoes: (_) => const ['0', '10', '50'],
        validar: (v, _) => _zeroOuMais(v),
      ),
      _Passo(
        'minimo',
        (_) => 'Estoque mínimo?',
        _Tipo.texto,
        sugestoes: (_) => const ['0', '3', '10'],
        validar: (v, _) => _zeroOuMais(v),
      ),
      _Passo(
        'custo',
        (_) => 'Custo unitário (R\$)?',
        _Tipo.texto,
        sugestoes: (_) => const ['0'],
        validar: (v, _) => _zeroOuMais(v),
      ),
      _Passo(
        'porKit',
        (_) => 'Quantas unidades vão em 1 kit? (0 se for avulso)',
        _Tipo.texto,
        sugestoes: (_) => const ['0', '1', '2'],
        validar: (v, _) => _zeroOuMais(v),
      ),
      _Passo(
        'essencial',
        (_) => 'É essencial para montar o kit?',
        _Tipo.escolha,
        opcoes: (_) => _simNao,
      ),
      _Passo(
        'fornecedor',
        (_) => 'Fornecedor padrão?',
        _Tipo.texto,
        opcional: true,
        sugestoes: (_) => const ['Mercado Livre'],
      ),
      _Passo(
        'link',
        (_) => 'Link de recompra?',
        _Tipo.texto,
        opcional: true,
      ),
    ],
    resumo: (r) => [
      '📦 ${r['nome']}',
      'Saldo: ${r['saldo']} ${r['unidade']} · mínimo: ${r['minimo']}',
      '${_reais(r['custo'])} por unidade · ${r['porKit']} por kit · ${r['essencial'] == 'nao' ? 'não essencial' : 'essencial'}',
      if (_textoDe(r['fornecedor']).isNotEmpty) 'Fornecedor: ${r['fornecedor']}',
      if (_textoDe(r['link']).isNotEmpty) 'Link: ${r['link']}',
    ],
    criar: (ref, r) async {
      final unidade = _textoDe(r['unidade']);
      await ref
          .read(convexClientProvider)
          .mutation('platform_inventory:upsertItem', {
            'platform': plataforma,
            'nome': _textoDe(r['nome']),
            'unidade': unidade.isEmpty ? 'un' : unidade,
            'quantidadeAtual': _valorDe(r['saldo']),
            'estoqueMinimo': _valorDe(r['minimo']),
            'custoUnitario': _valorDe(r['custo']),
            'kitPorProduto': _valorDe(r['porKit']),
            'fornecedor': _textoDe(r['fornecedor']),
            'linkRecompra': _textoDe(r['link']),
            'essencial': r['essencial'] != 'nao',
          });
      await _custosMudaram(ref, d, plataforma);
      return _Resultado('📦 Insumo "${r['nome']}" cadastrado no $nomePlat!');
    },
  );
}

_Fluxo _fluxoBaixa(
  Map<String, dynamic> d,
  String plataforma, {
  required int prioridade,
}) {
  final nomePlat = _nomeSaas(plataforma, d);
  return _Fluxo(
    rotas: ['/${RegExp.escape(plataforma)}/(?:financeiro|custos)'],
    prioridade: prioridade,
    chave: 'baixa_estoque',
    emoji: '➖',
    titulo: 'Baixa de estoque',
    sub: 'Saída do estoque do $nomePlat',
    intro: 'Vamos dar baixa no estoque do $nomePlat.',
    passos: [
      _Passo(
        'modo',
        (_) => 'O que saiu?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('kit', '🧰 Kit montado (desconta os insumos essenciais)'),
          _Opcao('item', '📦 Um insumo avulso'),
        ],
      ),
      _Passo(
        'item',
        (_) => 'Qual insumo?',
        _Tipo.escolha,
        mostrar: (r) => r['modo'] == 'item',
        opcoes: (_) => _opcoesInsumos(d),
      ),
      _Passo(
        'quantidade',
        (r) => r['modo'] == 'kit' ? 'Quantos kits?' : 'Qual a quantidade?',
        _Tipo.texto,
        sugestoes: (_) => const ['1', '2', '5'],
        validar: (v, _) => _maiorQueZero(v),
      ),
      _Passo(
        'obs',
        (_) => 'Motivo ou cliente?',
        _Tipo.texto,
        opcional: true,
      ),
    ],
    resumo: (r) => [
      r['modo'] == 'kit'
          ? '➖ ${r['quantidade']} kit(s) montado(s)'
          : '➖ ${r['quantidade']} de ${_nomeInsumo(d, r['item'])}',
      if (_textoDe(r['obs']).isNotEmpty) 'Motivo: ${r['obs']}',
    ],
    criar: (ref, r) async {
      await ref
          .read(convexClientProvider)
          .mutation('platform_inventory:consumeStock', {
            'platform': plataforma,
            'mode': r['modo'],
            'inventoryItemId': r['modo'] == 'item' ? r['item'] : null,
            'quantidade': _valorDe(r['quantidade']),
            'observacoes': _textoDe(r['obs']),
          });
      await _custosMudaram(ref, d, plataforma);
      return _Resultado('➖ Baixa registrada no $nomePlat!');
    },
  );
}

/// Novo custo da plataforma (Financeiro & Custos), pelo Tri.
_Fluxo _fluxoCusto(
  Map<String, dynamic> d,
  String plataforma, {
  required int prioridade,
}) {
  final nomePlat = _nomeSaas(plataforma, d);
  return _Fluxo(
    rotas: ['/${RegExp.escape(plataforma)}/(?:financeiro|custos)'],
    prioridade: prioridade,
    chave: 'custo_plataforma',
    emoji: '💸',
    titulo: 'Novo custo',
    sub: 'Custo do $nomePlat (Financeiro & Custos)',
    intro: 'Vamos cadastrar um custo do $nomePlat em Financeiro & Custos.',
    passos: [
      _Passo(
        'nome',
        (_) => 'Qual é o custo? (ex.: VPS Contabo, API Gemini, Domínio .com.br)',
        _Tipo.texto,
        validar: (v, _) => v.trim().length < 2 ? 'Informe a descrição.' : null,
      ),
      _Passo(
        'valor',
        (_) => 'Qual o valor (R\$)?',
        _Tipo.texto,
        sugestoes: (_) => const ['20', '35', '55', '100'],
        validar: (v, _) =>
            (parseValor(v) ?? 0) > 0 ? null : 'Informe um valor maior que zero.',
      ),
      _Passo(
        'recorrencia',
        (_) => 'Com que frequência cobra?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('mensal', '📆 Mensal'),
          _Opcao('anual', '🗓️ Anual'),
          _Opcao('unico', '1️⃣ Único / Setup'),
        ],
      ),
      _Passo(
        'categoria',
        (_) => 'Qual a categoria?',
        _Tipo.escolha,
        opcoes: (_) => [for (final c in kCustoCategorias) _Opcao(c, c)],
      ),
      _Passo(
        'rateio',
        (_) => 'Algum outro SaaS divide esse custo? (o valor é rateado igualmente)',
        _Tipo.multipla,
        opcional: true,
        opcoes: (_) => [
          for (final (slug, _) in kCustoSaasOpcoes)
            if (slug != plataforma) _Opcao(slug, _nomeSaas(slug, d)),
        ],
      ),
      _Passo(
        'obs',
        (_) => 'Alguma observação?',
        _Tipo.texto,
        opcional: true,
      ),
    ],
    resumo: (r) {
      final extras = ((r['rateio'] as List?) ?? const []).cast<String>();
      return [
        '💸 ${r['nome']}',
        'R\$ ${(parseValor('${r['valor']}') ?? 0).toStringAsFixed(2).replaceAll('.', ',')} · ${r['recorrencia']} · ${r['categoria']}',
        if (extras.isEmpty)
          'Só $nomePlat'
        else
          'Rateio entre: $nomePlat, ${extras.map((s) => _nomeSaas(s, d)).join(', ')}',
        if ('${r['obs'] ?? ''}'.isNotEmpty) 'Obs.: ${r['obs']}',
      ];
    },
    criar: (ref, r) async {
      final extras = ((r['rateio'] as List?) ?? const []).cast<String>();
      final plataformas = [plataforma, ...extras.where((s) => s != plataforma)];
      await ref.read(convexClientProvider).mutation('platform_costs:create', {
        'platform': plataforma,
        'platforms': plataformas,
        'nome': '${r['nome']}'.trim(),
        'categoria': r['categoria'],
        'valor': parseValor('${r['valor']}') ?? 0,
        'recorrencia': r['recorrencia'],
        'ativo': true,
        'observacoes': '${r['obs'] ?? ''}'.trim(),
        'domainId': null,
        'domainName': null,
      });
      ref.read(platformCostsReloadProvider.notifier).state++;
      return _Resultado('💸 Custo "${r['nome']}" cadastrado no $nomePlat!');
    },
  );
}
