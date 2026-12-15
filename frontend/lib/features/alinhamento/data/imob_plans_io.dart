part of 'imob_niche_io.dart';

// ───────────────────────────── Planos do site (/planos) ─────────────────────────────

/// Resultado da importação dos Planos do site: planos, linhas de recursos e adicionais.
/// Só monta o rascunho local; quem salva e publica é a tela.
class ImobPlansImport {
  final double? yearlyDiscount; // 0..0.9
  final List<ImobPlanRow> rows;
  final List<ImobSitePlan> plans;
  final List<ImobPlanAddon> addons;
  const ImobPlansImport({this.yearlyDiscount, this.rows = const [], this.plans = const [], this.addons = const []});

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
    );
  }

  Map<String, int> get counts => {
        'Planos': plans.length,
        'Recursos (linhas)': rows.length,
        'Adicionais': addons.length,
        'Desconto anual': yearlyDiscount == null ? 0 : 1,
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

/// Prompt dos Planos do site: monta os planos, a tabela de recursos (ligada ao Banco de Módulos)
/// e os adicionais exibidos em /planos.
String buildImobPlansPrompt({
  required String infraName,
  String mechanism = '',
  String offer = '',
  String focusNiche = '',
  String pricing = '',
  List<(String id, String name)> modules = const [],
}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'desconto_anual_percent': 20,
    'planos': [
      {
        'nome': 'Essencial',
        'publico': 'corretor autônomo começando no digital',
        'mensalidade': 97,
        'implantacao': 0,
        'nota_implantacao': 'Consulte valor de implantação',
        'mais_popular': false,
      },
      {
        'nome': 'Profissional',
        'publico': 'corretor ou imobiliária em crescimento',
        'mensalidade': 197,
        'implantacao': 1500,
        'mais_popular': true,
      },
      {
        'nome': 'Imobiliária',
        'publico': 'operação completa com marca própria',
        'mensalidade': 397,
        'implantacao': 3000,
        'mais_popular': false,
      },
    ],
    'recursos': [
      {
        'nome': 'Site com catálogo, busca e filtros',
        'modulo_id': 'id do módulo da lista (ou vazio)',
        'planos': {'essencial': true, 'profissional': true, 'imobiliaria': true},
      },
      {
        'nome': 'Imóveis cadastrados',
        'modulo_id': '',
        'planos': {'essencial': 'até 30', 'profissional': 'até 150', 'imobiliaria': 'ilimitado'},
      },
      {
        'nome': 'App com a sua marca (white-label)',
        'modulo_id': '',
        'planos': {'essencial': false, 'profissional': false, 'imobiliaria': true},
      },
    ],
    'adicionais': [
      {
        'nome': 'Domínio próprio',
        'descricao': 'frase curta do que o cliente ganha',
        'preco': 49,
        'cobranca': 'mensal (ou: unico, consulta)',
        'icone': 'globe (ou: palette, rocket, sparkles, shield, chart, users, phone)',
        'modulo_id': '',
      },
    ],
  });
  String line(String label, String v) => v.trim().isEmpty ? '' : '- $label: ${v.trim()}\n';
  final mods = modules.isEmpty
      ? ''
      : '\nMÓDULOS DO BANCO DE MÓDULOS (use o id em modulo_id quando o recurso for entregue por um deles):\n'
          '${modules.map((m) => '- ${m.$1}: ${m.$2}').join('\n')}\n';
  return '''Você é um estrategista de produto e preços de SaaS para o mercado imobiliário brasileiro.

Monte a página pública de PLANOS (/planos) da infraestrutura abaixo: de 2 a 4 planos em degraus claros, a tabela de recursos (o que cada plano inclui) e os adicionais vendidos à parte.

${_ctx(infraName: infraName, basicOnly: true)}${line('Mecanismo', mechanism)}${line('Oferta', offer)}${line('Nicho em foco', focusNiche)}${line('Precificação definida', pricing)}$mods
DIRETRIZES
- Os planos precisam ser coerentes com a precificação definida acima (mesma faixa de mensalidade e implantação) e subir de degrau em valor percebido.
- Marque no máximo um plano como mais_popular.
- Cada recurso vale para todos os planos: em "planos" use a chave em minúsculas sem acento do nome do plano, com true (incluso), false (não incluso) ou um texto curto de até 60 caracteres (limite, ex.: "até 30").
- No máximo 6 planos, 30 recursos e 12 adicionais. Linguagem do corretor, sem jargão técnico.
- Valores de mensalidade, implantacao e preco: só número, sem "R\$". desconto_anual_percent: só número.
- Não invente módulos: use só os ids da lista; sem correspondência, deixe modulo_id vazio.

${_rules(kImobSector)}
$example
''';
}
