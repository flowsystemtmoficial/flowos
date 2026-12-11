part of '../assistente_bot.dart';

Map<String, _Fluxo> _fluxosFinanceiros(Map<String, dynamic> d) {
  // 💸 Nova conta / saída
  String? dataDe(_R r) => r['venc'] == 'outra'
      ? _dataBr('${r['vencOutra']}')
      : r['venc'] as String?;
  final hojeS = DateTime.now();
  DateTime diaDoMes(int d) {
    final este = DateTime(hojeS.year, hojeS.month, d);
    return este.isBefore(DateTime(hojeS.year, hojeS.month, hojeS.day))
        ? DateTime(hojeS.year, hojeS.month + 1, d)
        : este;
  }

  final finCats =
      (d['finCategorias'] as List?)?.whereType<CategoriaFinanceira>().toList() ??
      const <CategoriaFinanceira>[];

  CategoriaFinanceira? catPorNome(String? nome) {
    if (nome == null || nome.isEmpty) return null;
    for (final c in finCats) {
      if (c.nome == nome) return c;
    }
    return null;
  }

  final saida = _Fluxo(
    chave: 'saida',
    emoji: '💸',
    titulo: 'Nova conta / saída',
    sub: 'Conta fixa, parcela ou gasto do Planner Financeiro',
    intro: 'Vamos lançar uma conta ou saída no seu Planner Financeiro.',
    passos: [
      _Passo(
        'descricao',
        (_) => 'O que é? (nome da conta ou do gasto)',
        _Tipo.texto,
        dica: 'Ex.: Aluguel, Energia, Academia',
        sugestoes: (_) => const [
          'Aluguel',
          'Energia',
          'Internet',
          'Academia',
          'Mercado',
          'Cartão de crédito',
        ],
      ),
      _Passo(
        'valor',
        (r) => 'Qual o valor de "${r['descricao']}" (R\$)?',
        _Tipo.numero,
        dica: 'Ex.: 150,90',
      ),
      _Passo(
        'categoria',
        (_) => 'Em qual categoria?',
        _Tipo.escolha,
        opcoes: (_) {
          if (finCats.isNotEmpty) {
            return [for (final c in finCats) _Opcao(c.nome, c.nome)];
          }
          return [for (final c in kCategoriasSugeridas) _Opcao(c, c)];
        },
      ),
      _Passo(
        'subcategoria',
        (r) => 'Em qual subcategoria de "${r['categoria']}"?',
        _Tipo.escolha,
        mostrar: (r) {
          final cat = catPorNome(r['categoria'] as String?);
          return cat != null && cat.subcategorias.isNotEmpty;
        },
        opcoes: (r) {
          final cat = catPorNome(r['categoria'] as String?);
          if (cat == null) return const [];
          return [
            for (final s in cat.subcategorias) _Opcao(s.nome, s.nome),
            const _Opcao('', 'Sem subcategoria'),
          ];
        },
      ),
      _Passo(
        'recorrencia',
        (_) => 'Com que frequência?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('mensal', '🔁 Todo mês'),
          _Opcao('unica', '1️⃣ Só esta vez'),
          _Opcao('semanal', 'Toda semana'),
          _Opcao('anual', 'Todo ano'),
        ],
      ),
      _Passo(
        'parcelado',
        (_) => 'É parcelada?',
        _Tipo.escolha,
        mostrar: (r) =>
            r['recorrencia'] == 'unica' || r['recorrencia'] == 'mensal',
        opcoes: (_) => _simNao,
      ),
      _Passo(
        'parcelas',
        (_) => 'Em quantas parcelas no total?',
        _Tipo.numero,
        mostrar: (r) => r['parcelado'] == 'sim',
        sugestoes: (_) => const ['3', '6', '10', '12'],
        validar: (v, _) =>
            (_num(v) ?? 0) < 2 ? 'Informe 2 parcelas ou mais.' : null,
      ),
      _Passo(
        'pagas',
        (_) => 'Quantas já foram pagas?',
        _Tipo.numero,
        mostrar: (r) => r['parcelado'] == 'sim',
        sugestoes: (_) => const ['0', '1', '2'],
      ),
      _Passo(
        'venc',
        (_) => 'Quando vence (a próxima)?',
        _Tipo.escolha,
        opcoes: (_) => [
          _Opcao(_iso(hojeS), 'Hoje'),
          _Opcao(_iso(diaDoMes(5)), 'Dia 5 (${_br(_iso(diaDoMes(5)))})'),
          _Opcao(_iso(diaDoMes(10)), 'Dia 10 (${_br(_iso(diaDoMes(10)))})'),
          _Opcao(_iso(diaDoMes(20)), 'Dia 20 (${_br(_iso(diaDoMes(20)))})'),
          const _Opcao('outra', '📅 Outra data'),
        ],
      ),
      _Passo(
        'vencOutra',
        (_) => 'Qual data? (DD/MM/AAAA)',
        _Tipo.texto,
        mostrar: (r) => r['venc'] == 'outra',
        validar: (v, _) =>
            _dataBr(v) == null ? 'Use o formato DD/MM/AAAA.' : null,
      ),
      _Passo(
        'pago',
        (_) => 'Já está paga neste mês?',
        _Tipo.escolha,
        mostrar: (r) => r['recorrencia'] != 'unica',
        opcoes: (_) => _simNao,
      ),
      _Passo(
        'cartao',
        (_) => 'Vai no cartão de crédito? Se sim, qual cartão?',
        _Tipo.texto,
        opcional: true,
        sugestoes: (_) => const ['Nubank', 'Inter', 'Itaú'],
      ),
    ],
    resumo: (r) => [
      '💸 ${r['descricao']} · R\$ ${_fmt(r['valor'] as num?)}',
      'Categoria: ${r['categoria']}${(r['subcategoria'] ?? '').toString().isNotEmpty ? ' → ${r['subcategoria']}' : ''}',
      'Frequência: ${{'mensal': 'todo mês', 'unica': 'só esta vez', 'semanal': 'toda semana', 'anual': 'todo ano'}[r['recorrencia']] ?? r['recorrencia']}',
      if (r['parcelado'] == 'sim')
        'Parcelas: ${_fmt(r['pagas'] as num?)} de ${_fmt(r['parcelas'] as num?)} pagas',
      'Vencimento: ${_br(dataDe(r))}',
      if (r['pago'] == 'sim') '✅ Já paga neste mês',
      if (r['cartao'] != null) '💳 Cartão: ${r['cartao']}',
    ],
    criar: (ref, r) async {
      final parcelado = r['parcelado'] == 'sim';
      final recorrencia = parcelado && r['recorrencia'] == 'unica'
          ? 'mensal'
          : '${r['recorrencia']}';
      final cat = catPorNome(r['categoria'] as String?);
      final subNome = (r['subcategoria'] ?? '').toString().trim();
      SubcategoriaFinanceira? sub;
      if (cat != null && subNome.isNotEmpty) {
        for (final s in cat.subcategorias) {
          if (s.nome == subNome) {
            sub = s;
            break;
          }
        }
      }
      await ref.read(financeiroRepositoryProvider).createSaida({
        'descricao': '${r['descricao']}',
        'categoria': r['categoria'] ?? 'Outros',
        'categoriaId': cat?.id,
        'subcategoria': subNome.isEmpty ? null : subNome,
        'subcategoriaId': sub?.id,
        'tipoValor': 'fixo',
        'valorMensal': r['valor'],
        'valorStatus': 'confirmado',
        'parcelado': parcelado,
        'totalParcelas': parcelado ? (r['parcelas'] as num?)?.round() : null,
        'parcelasPagasIniciais': parcelado
            ? ((r['pagas'] as num?)?.round() ?? 0)
            : 0,
        'recorrencia': recorrencia,
        'frequencia': 1,
        'dataVencimento': dataDe(r),
        'inclusoCartao': r['cartao'] != null,
        'cartaoNome': r['cartao'],
        'observacoes': '',
        'pagoEsteMes': r['pago'] == 'sim',
      });
      ref.invalidate(plannerFinanceiroProvider);
      ref.invalidate(saidasProvider);
      return const _Resultado(
        '💸 Conta lançada em Contas & Saídas!',
        rota: '/alinhamento/saidas',
        rotuloRota: 'Abrir Contas & Saídas',
      );
    },
  );

  // 💵 Nova entrada do mês
  final entrada = _Fluxo(
    chave: 'entrada',
    emoji: '💵',
    titulo: 'Nova entrada do mês',
    sub: 'Salário, pró-labore, freela, dividendo ou receita',
    intro: 'Vamos lançar uma entrada no seu Planner Financeiro.',
    passos: [
      _Passo(
        'descricao',
        (_) => 'O que é? (nome ou fonte da receita)',
        _Tipo.texto,
        dica: 'Ex.: Salário, Freelance, Dividendos, Venda...',
        sugestoes: (_) => const [
          'Salário',
          'Pró-labore',
          'Freelance',
          'Dividendos',
          'Vendas',
          'Rendimento',
        ],
      ),
      _Passo(
        'valor',
        (r) => 'Qual o valor de "${r['descricao']}" (R\$)?',
        _Tipo.numero,
        dica: 'Ex.: 3000,00',
      ),
      _Passo(
        'categoria',
        (_) => 'Em qual categoria?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('Salário', '💼 Salário'),
          _Opcao('Pró-labore', '🏢 Pró-labore'),
          _Opcao('Freelance / Extra', '⚡ Freelance / Extra'),
          _Opcao('Vendas / Negócio', '🛍️ Vendas / Negócio'),
          _Opcao('Investimentos / Dividendos', '📈 Investimentos / Dividendos'),
          _Opcao('Outros', '💵 Outros'),
        ],
      ),
      _Passo(
        'recorrencia',
        (_) => 'Com que frequência?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('mensal', '🔁 Todo mês (recorrente)'),
          _Opcao('unica', '1️⃣ Só este mês (única)'),
        ],
      ),
      _Passo(
        'recebido',
        (_) => 'Já caiu na conta ou ainda vai receber?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('sim', '✅ Já recebido (caiu na conta)'),
          _Opcao('nao', '⏳ Ainda vou receber (previsto)'),
        ],
      ),
      _Passo(
        'data',
        (r) => r['recebido'] == 'sim'
            ? 'Quando caiu na conta?'
            : 'Quando vai cair?',
        _Tipo.escolha,
        // Já recebida → datas passadas; prevista → próximas datas comuns de pagamento.
        opcoes: (r) => r['recebido'] == 'sim'
            ? [
                _Opcao(_iso(hojeS), 'Hoje'),
                _Opcao(_iso(hojeS.subtract(const Duration(days: 1))), 'Ontem'),
                const _Opcao('outra', '📅 Outra data'),
              ]
            : [
                _Opcao(_iso(diaDoMes(5)), 'Dia 5 (${_br(_iso(diaDoMes(5)))})'),
                _Opcao(
                  _iso(diaDoMes(10)),
                  'Dia 10 (${_br(_iso(diaDoMes(10)))})',
                ),
                _Opcao(
                  _iso(diaDoMes(20)),
                  'Dia 20 (${_br(_iso(diaDoMes(20)))})',
                ),
                const _Opcao('outra', '📅 Outra data'),
              ],
      ),
      _Passo(
        'dataOutra',
        (_) => 'Qual data? (DD/MM/AAAA)',
        _Tipo.texto,
        mostrar: (r) => r['data'] == 'outra',
        validar: (v, _) =>
            _dataBr(v) == null ? 'Use o formato DD/MM/AAAA.' : null,
      ),
    ],
    resumo: (r) => [
      '💵 ${r['descricao']} · R\$ ${_fmt(r['valor'] as num?)}',
      'Categoria: ${r['categoria']}',
      'Frequência: ${r['recorrencia'] == 'mensal' ? 'todo mês' : 'só este mês'}',
      'Status: ${r['recebido'] == 'sim' ? '✅ Já recebido' : '⏳ Previsto'}',
      'Data: ${_br(r['data'] == 'outra' ? _dataBr('${r['dataOutra']}') : r['data'] as String?)}',
    ],
    criar: (ref, r) async {
      final dtStr = r['data'] == 'outra'
          ? _dataBr('${r['dataOutra']}')
          : r['data'] as String?;
      await ref.read(financeiroRepositoryProvider).createEntrada({
        'descricao': '${r['descricao']}',
        'categoria': r['categoria'] ?? 'Outros',
        'valor': r['valor'],
        'data': dtStr,
        'recebido': r['recebido'] == 'sim',
        'recorrencia': r['recorrencia'] ?? 'mensal',
        'observacoes': '',
      });
      ref.invalidate(plannerFinanceiroProvider);
      return const _Resultado(
        '💵 Entrada lançada no seu Planner Financeiro!',
        rota: '/alinhamento/planner-financeiro',
        rotuloRota: 'Abrir o Planner Financeiro',
      );
    },
  );

  return {'saida': saida, 'entrada': entrada};
}
