part of '../assistente_bot.dart';

/// Slug da plataforma na tela Financeiro & Custos (`.../infra-ia/<slug>/financeiro`
/// ou `.../plataformas/<slug>/custos`). Nulo fora dessas telas.
String? _plataformaDaRotaCustos(String rota) => RegExp(
  r'/(?:infra-ia|plataformas)/([^/?]+)/(?:financeiro|custos)',
).firstMatch(rota.toLowerCase())?.group(1);

String _nomeSaas(String slug, Map<String, dynamic> d) {
  if (slug == InfraWorkspaceConfig.imobgrowth.key) {
    return '${d['infraImobNome'] ?? InfraWorkspaceConfig.imobgrowth.label}';
  }
  if (slug == InfraWorkspaceConfig.growthRestaurante.key) {
    return '${d['infraGrillNome'] ?? InfraWorkspaceConfig.growthRestaurante.label}';
  }
  for (final (id, nome) in kCustoSaasOpcoes) {
    if (id == slug) return nome;
  }
  return slug;
}

/// Novo custo da plataforma (Financeiro & Custos), pelo Tri.
_Fluxo _fluxoCusto(Map<String, dynamic> d, String plataforma) {
  final nomePlat = _nomeSaas(plataforma, d);
  return _Fluxo(
    rotas: ['/${RegExp.escape(plataforma)}/(?:financeiro|custos)'],
    prioridade: 10,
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
