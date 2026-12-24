part of 'imob_niche_io.dart';

// ───────────────────── Infraestrutura › camadas (Dados, Inteligência…) ─────────────────────

/// Chave (em `attrs`) do item de memória que o app mantém sozinho; a importação nunca o remove.
const _kAutoMemoryAttr = 'auto';

/// Resultado da importação de uma camada da infra (Dados, Inteligência…): plano + inventário.
/// Só monta o rascunho; quem salva é a tela.
class ImobLayerImport {
  final String layerId;
  final String plan;
  final String owner;
  final String evidence;
  final List<BizLayerItem> items;
  const ImobLayerImport({this.layerId = 'dados', this.plan = '', this.owner = '', this.evidence = '', this.items = const []});

  static String _clip(String s, int max) => s.length > max ? s.substring(0, max).trim() : s;

  static ImobLayerImport parse(String text, {String layerId = 'dados'}) {
    final json = extractAiJson(text);
    final rawPlan = json['plano'] ?? json['plan'];
    final rawItems = json['itens'] ?? json['items'];

    var plan = '', owner = '', evidence = '';
    if (rawPlan is Map) {
      final m = _asMap(rawPlan);
      plan = _clip(_cleanText(m['texto'] ?? m['plano'] ?? m['plan']), 4000);
      owner = _clip(_cleanText(m['responsavel'] ?? m['owner']), 160);
      evidence = _clip(_cleanText(m['evidencia'] ?? m['evidence']), 4000);
    } else if (rawPlan != null) {
      plan = _clip(_cleanText(rawPlan), 4000);
    }

    final types = layerItemTypes(layerId);
    final items = <BizLayerItem>[];
    if (rawItems is List) {
      for (final e in rawItems.whereType<Map>()) {
        if (items.length >= 30) break;
        final m = _asMap(e);
        final type = types.where((t) => t.id == _cleanText(m['tipo'] ?? m['type'])).firstOrNull;
        final name = _clip(_cleanText(m['nome'] ?? m['name']), 160);
        if (type == null || name.isEmpty) continue;
        final status = _cleanText(m['status']).toLowerCase();
        final raw = _asMap(m['atributos'] ?? m['attrs']);
        final attrs = <String, String>{};
        for (final f in type.fields) {
          var v = _cleanText(raw[f.key]);
          if (f.options.isNotEmpty && !f.options.contains(v)) {
            v = f.options.where((o) => o.toLowerCase() == v.toLowerCase()).firstOrNull ?? '';
          }
          if (v.isNotEmpty) attrs[f.key] = _clip(v, 1000);
        }
        items.add(BizLayerItem(
          type: type.id,
          name: name,
          description: _clip(_cleanText(m['descricao'] ?? m['description']), 2000),
          owner: _clip(_cleanText(m['responsavel'] ?? m['owner']), 160),
          status: bizLayerItemStatuses.containsKey(status) ? status : 'planejado',
          attrs: attrs,
        ));
      }
    }

    if (plan.isEmpty && items.isEmpty) {
      throw const FormatException('O JSON não tem "plano" nem "itens" válidos. Confira se a IA seguiu o formato do prompt.');
    }
    return ImobLayerImport(layerId: layerId, plan: plan, owner: owner, evidence: evidence, items: items);
  }

  Map<String, int> get counts => {
        'Plano': plan.isEmpty ? 0 : 1,
        for (final t in layerItemTypes(layerId)) t.label: items.where((i) => i.type == t.id).length,
      };

  /// Devolve o plano e os itens resultantes.
  /// Mesclar: plano só se estiver vazio; itens só se o nome (por tipo) ainda não existe.
  /// Substituir: o que veio da IA vence; itens com o mesmo nome mantêm o id; o item de memória automático é preservado.
  /// O estágio nunca vai para "validada" por importação.
  (BizLayerPlan, List<BizLayerItem>) applyTo(BizLayerPlan current, {bool replace = false}) {
    String key(BizLayerItem i) => '${i.type}|${i.name.trim().toLowerCase()}';
    final nextPlan = replace ? (plan.isNotEmpty ? plan : current.plan) : (current.plan.isNotEmpty ? current.plan : plan);
    final nextOwner = replace ? (owner.isNotEmpty ? owner : current.owner) : (current.owner.isNotEmpty ? current.owner : owner);
    final nextEvidence =
        replace ? (evidence.isNotEmpty ? evidence : current.evidence) : (current.evidence.isNotEmpty ? current.evidence : evidence);
    final status = current.status == 'pendente' && nextPlan.isNotEmpty ? 'definida' : current.status;

    final List<BizLayerItem> merged;
    if (replace) {
      final oldByKey = {for (final i in current.items) key(i): i};
      merged = [
        for (final i in current.items)
          if (i.type == 'memoria' && i.attrs[_kAutoMemoryAttr] == '1') i,
        for (final i in items)
          BizLayerItem(
            id: oldByKey[key(i)]?.id ?? '',
            type: i.type,
            name: i.name,
            description: i.description,
            owner: i.owner,
            status: i.status,
            attrs: {...i.attrs, ...linkAttrs(oldByKey[key(i)]?.attrs ?? const {})},
          ),
      ];
    } else {
      final seen = current.items.map(key).toSet();
      merged = [
        ...current.items,
        for (final i in items)
          if (seen.add(key(i))) i,
      ];
    }
    return (
      BizLayerPlan(status: status, plan: nextPlan, owner: nextOwner, evidence: nextEvidence, items: merged),
      merged,
    );
  }
}

/// Papel, objetivo e diretrizes do prompt de cada camada (as com catálogo em `kLayerItemTypes`).
const _kLayerPromptCopy = <String, ({String role, String goal, String guidelines, String inventory})>{
  'dados': (
    role: 'arquiteto de dados e CRM',
    goal: 'Defina o PLANO de implantação e o INVENTÁRIO do que a IA precisa para não chutar: fontes de dados, canais e CRM conectados, memória do negócio e dados do processo.',
    guidelines: '''- Liste só dados e sistemas realistas para o cliente; não invente ferramentas que o produto não usa.
- Marque dado pessoal e base legal (LGPD) onde houver.
- O plano diz o que coletar primeiro e como a IA vai usar cada dado.''',
    inventory: 'fontes, canais/CRM, memória e dados de processo',
  ),
  'inteligencia': (
    role: 'arquiteto de agentes de IA e engenharia de contexto',
    goal: 'Defina o PLANO de implantação e o INVENTÁRIO da inteligência: agentes com papel definido, base de conhecimento da vertical, skills/prompts versionados e o contexto do negócio que torna a IA diferente de um modelo genérico.',
    guidelines: '''- Cada agente tem papel, objetivo, entradas, saídas, gatilho e quando passa para o humano; nada de agente "faz tudo".
- A base de conhecimento e o contexto devem ser específicos da vertical (termos, regras, objeções, políticas), não genéricos.
- Prompts/skills com versão (ex.: v1.0) e onde são usados; no campo "texto" coloque um rascunho curto e útil do prompt.
- Agentes só podem depender de dados que a camada Dados prevê ou que o produto já tem.''',
    inventory: 'agentes, bases de conhecimento, prompts/skills e contexto',
  ),
  'orquestracao': (
    role: 'arquiteto de automação e operações',
    goal: 'Defina o PLANO de implantação e o INVENTÁRIO da orquestração: fluxos e gatilhos, integrações entre sistemas, SOPs digitais, tratamento de erro e handoff para o humano, para transformar a resposta da IA em ação.',
    guidelines: '''- Cada fluxo tem gatilho, passos, fila/agendamento e a ferramenta que executa (servidor, cron, n8n...); use só o que o produto já tem ou é realista adotar.
- Integrações dizem origem, destino e como conectam (API, webhook, fila, arquivo, manual).
- Toda falha prevista tem resposta e quem é avisado; todo handoff diz quando acontece, para quem e em quanto tempo.
- SOPs em passo a passo curto e executável.''',
    inventory: 'fluxos, integrações, SOPs, tratamento de erro e handoff',
  ),
  'interface': (
    role: 'designer de experiência e canais de atendimento',
    goal: 'Defina o PLANO de implantação e o INVENTÁRIO da interface: canais de contato, CRM/painel do dono, site/LP/formulários e a experiência do cliente, ou seja, por onde o cliente e o dono falam com o sistema.',
    guidelines: '''- Canais com tipo, público, ferramenta e horário; o painel do dono diz onde acessa e o que mostra.
- Sites, LPs e formulários com endereço (quando houver) e objetivo claro.
- Experiência do cliente por momento da jornada e como ele deve se sentir; linguagem simples, sem jargão.''',
    inventory: 'canais, painel/CRM, site/formulário e experiência do cliente',
  ),
  'governanca': (
    role: 'especialista em governança de IA, LGPD e métricas',
    goal: 'Defina o PLANO de implantação e o INVENTÁRIO da governança: KPIs, logs e rastreabilidade, revisão humana, segurança/LGPD e custo por execução, para a IA ser confiável e a margem previsível.',
    guidelines: '''- KPIs com meta, frequência e a fonte do número; nada de métrica de vaidade.
- Logs dizem o que é registrado, onde fica e por quanto tempo; revisão humana aponta o ponto crítico e quem revisa.
- Segurança/LGPD: controle concreto e o risco que ele cobre.
- Custo por execução em R\$ com a unidade (mensagem, imóvel, chamada de IA) e limite mensal.''',
    inventory: 'KPIs, logs, revisão humana, segurança/LGPD e custos',
  ),
};

/// Prompt de uma camada da infra: plano de implantação + inventário conforme o catálogo da camada.
String buildImobLayerPrompt({
  String layerId = 'dados',
  required String infraName,
  String mechanism = '',
  String offer = '',
  String focusNiche = '',
  String existing = '',
  InfraSector sector = kImobSector,
}) {
  final spec = layerSpec(layerId);
  final types = layerItemTypes(layerId);
  final copy = _kLayerPromptCopy[layerId] ?? _kLayerPromptCopy['dados']!;
  final example = const JsonEncoder.withIndent('  ').convert({
    'plano': {
      'texto': 'Como a camada ${spec.name} será implantada: o que coletar primeiro, onde guardar e em que ordem (3 a 8 linhas).',
      'responsavel': 'quem cuida desta camada (opcional)',
      'evidencia': 'como saber que está pronto (opcional)',
    },
    'itens': [
      for (final t in types)
        {
          'tipo': t.id,
          'nome': 'nome curto do item',
          'status': 'planejado (ou: ativo, pausado, descontinuado)',
          'descricao': 'observação curta (opcional)',
          'atributos': {
            for (final f in t.fields) f.key: f.options.isNotEmpty ? f.options.join(' | ') : (f.hint.isEmpty ? f.label : f.hint),
          },
        },
    ],
  });
  String line(String label, String v) => v.trim().isEmpty ? '' : '- $label: ${v.trim()}\n';
  final typeHelp = [
    for (final t in types)
      '- ${t.id} (${t.label}) cobre "${spec.items[t.checklistIndex]}": campos ${t.fields.map((f) => f.key).join(', ')}',
  ].join('\n');
  final already = existing.trim().isEmpty ? '' : '\nJÁ EXISTE NO INVENTÁRIO (não repita):\n${existing.trim()}\n';
  return '''Você é um ${copy.role} especializado no ${sector.marketAnalyst}.

Monte a camada ${spec.name.toUpperCase()} da infraestrutura abaixo. Princípio da camada: "${spec.principle}". ${copy.goal}

${_ctx(infraName: infraName, mechanism: mechanism, offer: offer, sector: sector)}${line('Nicho em foco', focusNiche)}$already
CHECKLIST DA CAMADA (cubra os ${spec.items.length}):
${[for (var i = 0; i < spec.items.length; i++) '${i + 1}. ${spec.items[i]}'].join('\n')}

TIPOS DE ITEM PERMITIDOS EM "tipo":
$typeHelp

DIRETRIZES
${copy.guidelines}
- Pense em ${sector.customerSmall}. O que for recomendação e ainda não existe entra com status "planejado".
- Campos com opções aceitam só os valores listados, separados por "|" no exemplo.
- De 8 a 20 itens no total, com ao menos um de cada tipo (${copy.inventory}). Nomes curtos e específicos.

${_rules(sector)}
$example
''';
}
