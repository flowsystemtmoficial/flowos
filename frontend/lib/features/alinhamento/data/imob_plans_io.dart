part of 'imob_niche_io.dart';

// ───────────────────────────── Planos do site (/planos) ─────────────────────────────

/// Resultado da importação da Precificação com planos do site: a decisão (preço fixo ou planos),
/// planos, recursos, adicionais e a conta e os custos do nicho. Quem salva e publica é a tela.
class ImobPlansImport {
  final double? yearlyDiscount; // 0..0.9
  final List<ImobPlanRow> rows;
  final List<ImobSitePlan> plans;
  final List<ImobPlanAddon> addons;
  final String billingType; // 'preco_fixo', 'planos' ou '' (JSON sem a decisão)
  final String rationale;
  final MarketNicheAccount? account; // "A conta" do nicho em foco
  final List<MarketCostItem> costs; // "Custos" do nicho em foco
  const ImobPlansImport({
    this.yearlyDiscount,
    this.rows = const [],
    this.plans = const [],
    this.addons = const [],
    this.billingType = '',
    this.rationale = '',
    this.account,
    this.costs = const [],
  });

  /// A conta e os custos no formato que já sabe se aplicar ao nicho.
  ImobPricingImport get nicheData => ImobPricingImport(
        recommended: '',
        rationale: '',
        metric: '',
        models: const {},
        notes: const {},
        account: account,
        costs: costs,
      );

  static String _clip(String s, int max) => s.length > max ? s.substring(0, max).trim() : s;

  static Object? _cellValue(Object? v) {
    if (v is bool) return v;
    final s = _cleanText(v);
    final l = s.toLowerCase();
    if (l.isEmpty || const {'nao', 'não', 'false', 'no', '-', '—'}.contains(l)) return false;
    if (const {'sim', 'true', 'yes', 'incluso', 'incluído', 'incluido'}.contains(l)) return true;
    return _clip(s, 60);
  }

  /// [moduleIds]: ids do Banco de Módulos; um `modulo_id` fora dessa lista vira "sem módulo".
  static ImobPlansImport parse(String text, {Set<String> moduleIds = const {}}) {
    final json = extractAiJson(text);
    final rawPlans = json['planos'] ?? json['plans'];
    final rawRows = json['recursos'] ?? json['rows'];
    final rawAddons = json['adicionais'] ?? json['addons'];
    if (rawPlans is! List || rawPlans.isEmpty) {
      throw const FormatException('O JSON não tem "planos". Confira se a IA seguiu o formato do prompt.');
    }

    final plans = <ImobSitePlan>[];
    var popularSeen = false;
    for (final e in rawPlans.whereType<Map>().take(6)) {
      final m = _asMap(e);
      final name = _clip(_cleanText(m['nome'] ?? m['name']), 60);
      if (name.isEmpty) continue;
      final popular = !popularSeen && (m['mais_popular'] == true || m['popular'] == true);
      if (popular) popularSeen = true;
      plans.add(ImobSitePlan(
        id: ImobPlanCatalog.uniqueId(name, plans.map((p) => p.id), fallback: 'plano'),
        name: name,
        audience: _clip(_cleanText(m['publico'] ?? m['audience']), 160),
        monthlyPrice: _cleanMoney(m['mensalidade'] ?? m['monthly']).toDouble(),
        setupPrice: _cleanMoney(m['implantacao'] ?? m['setup']).toDouble(),
        setupNote: _clip(_cleanText(m['nota_implantacao'] ?? m['setup_note']), 120),
        popular: popular,
      ));
    }
    if (plans.isEmpty) throw const FormatException('Nenhum plano com nome em "planos".');

    final billingType = _cleanText(json['tipo_de_cobranca'] ?? json['billing_type']).toLowerCase();
    if (billingType == 'preco_fixo' && plans.length > 1) {
      final only = plans.firstWhere((p) => p.popular, orElse: () => plans.first)..popular = false;
      plans
        ..clear()
        ..add(only);
    }

    final rows = <ImobPlanRow>[];
    if (rawRows is List) {
      for (final e in rawRows.whereType<Map>().take(30)) {
        final m = _asMap(e);
        final label = _clip(_cleanText(m['nome'] ?? m['label']), 120);
        if (label.isEmpty) continue;
        final moduleId = _cleanText(m['modulo_id'] ?? m['module_id']);
        final row = ImobPlanRow(
          id: ImobPlanCatalog.uniqueId(label, rows.map((r) => r.id), fallback: 'recurso'),
          label: label,
          moduleId: moduleIds.contains(moduleId) ? moduleId : null,
        );
        rows.add(row);
        final byPlan = _asMap(m['planos'] ?? m['plans']);
        for (final plan in plans) {
          final entry = byPlan.entries.where((k) => k.key == plan.id || imobSlug(k.key) == plan.id).firstOrNull;
          if (entry != null) plan.items[row.id] = ImobPlanValue.parse(_cellValue(entry.value));
        }
      }
    }

    final addons = <ImobPlanAddon>[];
    if (rawAddons is List) {
      for (final e in rawAddons.whereType<Map>().take(12)) {
        final m = _asMap(e);
        final label = _clip(_cleanText(m['nome'] ?? m['label']), 80);
        if (label.isEmpty) continue;
        final billing = _cleanText(m['cobranca'] ?? m['billing']);
        final icon = _cleanText(m['icone'] ?? m['icon']);
        final module = _cleanText(m['modulo_id'] ?? m['module_id']);
        addons.add(ImobPlanAddon(
          id: ImobPlanCatalog.uniqueId(label, addons.map((a) => a.id), fallback: 'adicional'),
          label: label,
          moduleId: moduleIds.contains(module) ? module : null,
          description: _clip(_cleanText(m['descricao'] ?? m['description']), 240),
          price: _cleanMoney(m['preco'] ?? m['price']).toDouble(),
          billing: kImobAddonBillings.containsKey(billing) ? billing : 'consulta',
          icon: kImobAddonIcons.contains(icon) ? icon : 'sparkles',
        ));
      }
    }

    final d = json['desconto_anual_percent'] ?? json['yearly_discount_percent'];
    return ImobPlansImport(
      yearlyDiscount: d == null ? null : _cleanMoney(d).toDouble().clamp(0, 90) / 100,
      rows: rows,
      plans: plans,
      addons: addons,
      billingType: billingType,
      rationale: _cleanText(json['justificativa'] ?? json['rationale']),
      account: ImobPricingImport._parseAccount(json['conta_do_nicho'] ?? json['account']),
      costs: ImobPricingImport._parseCosts(json['custos'] ?? json['costs']),
    );
  }

  Map<String, int> get counts => {
        'Planos': plans.length,
        'Recursos (linhas)': rows.length,
        'Adicionais': addons.length,
        'Desconto anual': yearlyDiscount == null ? 0 : 1,
        'A conta do nicho': account == null ? 0 : 1,
        'Custos do nicho': costs.length,
      };

  /// Devolve um novo rascunho. Substituir: a IA vence tudo. Mesclar: só acrescenta planos,
  /// recursos e adicionais que ainda não existem (mesmo id) e preserva o resto.
  ImobPlanCatalog applyTo(ImobPlanCatalog current, {bool replace = false}) {
    if (replace) {
      return ImobPlanCatalog(
        yearlyDiscount: yearlyDiscount ?? current.yearlyDiscount,
        rows: rows,
        plans: plans,
        addons: addons,
      );
    }
    final out = current.copy();
    final rowIds = out.rows.map((r) => r.id).toSet();
    final planIds = out.plans.map((p) => p.id).toSet();
    final addonIds = out.addons.map((a) => a.id).toSet();
    for (final r in rows) {
      if (out.rows.length >= 30 || rowIds.contains(r.id)) continue;
      out.rows.add(r);
    }
    for (final p in plans) {
      if (out.plans.length >= 6 || planIds.contains(p.id)) continue;
      p.popular = p.popular && !out.plans.any((x) => x.popular);
      out.plans.add(p);
    }
    final validRows = out.rows.map((r) => r.id).toSet();
    for (final p in out.plans) {
      p.items.removeWhere((k, _) => !validRows.contains(k));
    }
    for (final a in addons) {
      if (out.addons.length >= 12 || addonIds.contains(a.id)) continue;
      out.addons.add(a);
    }
    return out;
  }
}

/// Prompt único da Precificação: a IA decide entre preço fixo e planos e devolve tudo o que o site
/// e a conta do nicho precisam.
String buildImobPlansPrompt({
  required String infraName,
  String mechanism = '',
  String offer = '',
  String focusNiche = '',
  String nicheEconomics = '',
  String currentPricing = '',
  String modules = '',
  String foundation = '',
  String clientsRevenue = '',
  List<(String id, String name)> moduleIds = const [],
  InfraSector sector = kImobSector,
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'tipo_de_cobranca': 'preco_fixo (ou: planos)',
    'justificativa': 'por que cobrar assim agora, em 2 a 4 frases',
    'desconto_anual_percent': 20,
    'planos': [
      {
        'nome': 'nome do plano (no preço fixo, o nome do produto)',
        'publico': 'para quem é',
        'mensalidade': 147,
        'implantacao': 297,
        'nota_implantacao': 'o que a implantação inclui',
        'mais_popular': false,
      },
    ],
    'recursos': [
      {
        'nome': 'Site com catálogo, busca e filtros',
        'modulo_id': 'id do módulo da lista (ou vazio)',
        'planos': {'nome-do-plano': true},
      },
    ],
    'adicionais': [
      {
        'nome': 'nome do adicional',
        'descricao': 'frase curta do que o cliente ganha',
        'preco': 49,
        'cobranca': 'mensal (ou: unico, consulta)',
        'icone': 'globe (ou: palette, rocket, sparkles, shield, chart, users, phone)',
        'modulo_id': '',
      },
    ],
    'conta_do_nicho': {
      'oportunidades_mes': sector.exampleOpportunities,
      'melhora_conversao_percent': 10,
      'margem_por_venda': sector.exampleSaleMargin,
      'implantacao': 'o que é feito na implantação para este nicho',
      'recorrencia': 'o que é entregue todo mês para este nicho',
    },
    'custos': [
      {'categoria': 'Equipe (ou: Aluguel / estrutura, Equipamentos, Marketing, Outros)', 'nome': 'Suporte e acompanhamento', 'valor': 40, 'recorrencia': 'mensal (ou: unico)'},
    ],
  });
  String line(String label, String v) => v.trim().isEmpty ? '' : '- $label: ${v.trim()}\n';
  final builtLines = '${line('Módulos ativos (Banco de Módulos)', modules)}'
      '${line('Fundação (mercado, nicho e dores)', foundation)}${line('Clientes e receita hoje', clientsRevenue)}';
  final built = builtLines.isEmpty ? '' : '\nO QUE JÁ ESTÁ CONSTRUÍDO\n$builtLines';
  final mods = moduleIds.isEmpty
      ? ''
      : '\nMÓDULOS DO BANCO DE MÓDULOS (use o id em modulo_id quando o recurso for entregue por um deles):\n'
          '${moduleIds.map((m) => '- ${m.$1}: ${m.$2}').join('\n')}\n';
  return '''Você é um estrategista de precificação de SaaS para o ${sector.marketAnalyst}.

Decida como devo cobrar pela infraestrutura abaixo, pensando em ${sector.customerSmall}, e monte tudo o que a página de planos precisa. Primeiro escolha UM caminho:
- preco_fixo: um preço só (implantação + mensalidade). Devolva exatamente 1 plano.
- planos: de 2 a 4 planos em degraus claros, no máximo um como mais_popular.
Escolha o mais simples que se sustente e justifique com o que já está construído (módulos, clientes, receita, nicho).

${_ctx(infraName: infraName, basicOnly: true, sector: sector)}${line('Mecanismo', mechanism)}${line('Oferta', offer)}${line('Nicho em foco', focusNiche)}${line('Conta e mercado do nicho', nicheEconomics)}${line('Preço atual', currentPricing)}$built$mods
DIRETRIZES
- Valores em R\$ realistas para o ${sector.customer}; compare com o que o mercado cobra. Só número em mensalidade, implantacao, preco e desconto_anual_percent.
- desconto_anual_percent: de 0 a 50 (0 = sem plano anual).
- recursos: em "planos" use como chave o nome do plano em minúsculas, sem acento e com hífen no lugar de espaço, com true, false ou um texto curto de até 60 caracteres.
- Só prometa como pronto o que está nos módulos ativos; o que ainda não existe sai como "Em breve".
- Não invente módulos: sem correspondência, deixe modulo_id vazio. No máximo 30 recursos e 12 adicionais.
- conta_do_nicho: o ganho mensal para UM cliente. oportunidades_mes = ${sector.opportunityUnit} por mês; melhora_conversao_percent só número; margem_por_venda = ganho em cada venda (${sector.saleMarginHint}), em R\$. Seja conservador.
- custos: o que custa operar um cliente (IA, hospedagem, suporte, ferramentas).
- O site publica esta resposta na hora: escreva para o visitante, sem jargão, e não invente dados.

${_rules(sector)}
$example
''';
}
