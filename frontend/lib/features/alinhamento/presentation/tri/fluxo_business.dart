part of '../assistente_bot.dart';

Map<String, _Fluxo> _fluxosBusiness(Map<String, dynamic> d) {
  final map = <String, _Fluxo>{
    'business_infra': _Fluxo(
      chave: 'business_infra',
      emoji: '🏗️',
      titulo: 'Nova Stack de IA',
      sub: 'Infraestrutura de cliente',
      intro: 'Vamos definir Mercado → Nicho → Dores → Mecanismo → Oferta e estruturar as cinco camadas: Dados, Inteligência, Orquestração, Interface e Governança.',
      passos: [
        _Passo('market', (_) => '1. Mercado: em qual mercado esta infraestrutura vai atuar?', _Tipo.texto, sugestoes: (_) => const ['Saúde e bem-estar', 'Serviços locais', 'Educação', 'Tecnologia']),
        _Passo('niche', (r) => '2. Nicho: qual público específico você atende no mercado ${r['market']}?', _Tipo.texto),
        _Passo('pains', (r) => '3. Dores: quais problemas, perdas e dificuldades o nicho ${r['niche']} enfrenta?', _Tipo.texto),
        _Passo('mechanism', (_) => '4. Criar um mecanismo: como sua solução resolve essas dores? Descreva o processo e o diferencial.', _Tipo.texto),
        _Passo('offer_definition', (_) => '5. Oferta: qual resultado você entrega com esse mecanismo? Defina entregáveis, preço e condições.', _Tipo.texto),
        for (final layer in bizLayers)
          _Passo('layer_${layer.id}', (_) => '${layer.name} · ${layer.purpose}: como esta camada vai funcionar?\n${layer.items.map((item) => '• $item').join('\n')}\n${layer.principle}', _Tipo.texto),
        _Passo(
          'name',
          (_) => 'Qual é o nome da Stack ou Infraestrutura?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Atendente IA · WhatsApp & Agentes',
            'Assistente Jurídico · RAG & LLMs',
            'Recepcionista Inteligente · CT & Fitness',
            'Motor de Atendimento · Barbearia VIP',
          ],
        ),
        _Passo(
          'client',
          (_) => 'Qual é o cliente ou projeto atendido por esta infra?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const [
            'FGA Group',
            'JOHNTOPTEAM',
            'FitFlow',
            'BarberFlow',
          ],
        ),
        _Passo(
          'environment',
          (_) => 'Qual é o ambiente de execução?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('producao', '🚀 Produção', 'Ambiente real em operação'),
            _Opcao('homologacao', '🧪 Homologação', 'Testes e validações com cliente'),
            _Opcao('desenvolvimento', '💻 Desenvolvimento', 'Ambiente local de build'),
          ],
        ),
        _Passo(
          'status',
          (_) => 'Qual o status inicial desta infra?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('planejada', '📋 Planejada', 'Em desenho de arquitetura'),
            _Opcao('ativa', '🟢 Ativa', 'Em operação imediata'),
          ],
        ),
        _Passo(
          'revenue',
          (_) => 'Qual a receita mensal prevista ou contratada (R\$)?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const ['0', '1500', '2500', '5000', '10000'],
        ),
        _Passo(
          'description',
          (_) => 'Descrição rápida do escopo técnico:',
          _Tipo.texto,
          opcional: true,
        ),
      ],
      resumo: (r) => [
        'Mercado: ${r['market']}',
        'Nicho: ${r['niche']}',
        'Dores: ${r['pains']}',
        'Mecanismo: ${r['mechanism']}',
        'Oferta: ${r['offer_definition']}',
        for (final layer in bizLayers) '${layer.name}: ${r['layer_${layer.id}']}',
        '🏗️ Stack: ${r['name']}',
        if ((r['client'] as String? ?? '').isNotEmpty) 'Cliente: ${r['client']}',
        'Ambiente: ${r['environment'] == 'homologacao' ? 'Homologação' : (r['environment'] == 'desenvolvimento' ? 'Desenvolvimento' : 'Produção')}',
        'Status: ${r['status'] == 'ativa' ? 'Ativa' : 'Planejada'}',
        if (parseValor(r['revenue']?.toString() ?? '') != null && parseValor(r['revenue']?.toString() ?? '')! > 0)
          'Receita: R\$ ${parseValor(r['revenue']?.toString() ?? '')!.toStringAsFixed(2)}/mês',
        if ((r['description'] as String? ?? '').isNotEmpty) 'Escopo: ${r['description']}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(businessRepositoryProvider);
        await repo.salvar('infrastructure', {
          for (final field in ['market', 'niche', 'pains', 'mechanism', 'offer_definition']) field: (r[field] as String? ?? '').trim(),
          'architecture': {'outcome': (r['offer_definition'] as String? ?? '').trim()},
          'layers': {for (final layer in bizLayers) layer.id: {'plan': (r['layer_${layer.id}'] as String? ?? '').trim(), 'status': 'definida', 'owner': '', 'evidence': ''}},
          'name': (r['name'] as String? ?? 'Nova Stack').trim(),
          'client': (r['client'] as String? ?? '').trim(),
          'environment': r['environment'] as String? ?? 'producao',
          'status': r['status'] as String? ?? 'planejada',
          'revenue': parseValor(r['revenue']?.toString() ?? '') ?? 0.0,
          'description': (r['description'] as String? ?? '').trim(),
        });
        ref.invalidate(businessProvider);
        return _Resultado(
          '🏗️ Infraestrutura "${r['name']}" criada com sucesso pelo TRI!',
          rota: '/alinhamento/business',
          rotuloRota: 'Abrir Business',
        );
      },
    ),
    'business_module': _Fluxo(
      chave: 'business_module',
      emoji: '🧩',
      titulo: 'Novo Módulo de IA',
      sub: 'Peça reutilizável no Banco',
      intro: 'Vamos cadastrar uma peça reutilizável para seu Banco de Módulos com o TRI.',
      passos: [
        _Passo(
          'name',
          (_) => 'Qual é o nome do módulo?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Atendimento · WhatsApp (Evolution API)',
            'Inteligência · LLMs (Gemini / OpenAI)',
            'Conhecimento · RAG (pgvector)',
            'Guardrails · Handoff Humano',
            'Observabilidade & Custos de Tokens',
            'Cobrança & Conciliação PIX',
          ],
        ),
        _Passo(
          'kind',
          (_) => 'Qual é a camada ou tipo deste módulo?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('atendimento', '📱 Atendimento', 'WhatsApp, Evolution API, mensageria'),
            _Opcao('ia', '🧠 Inteligência', 'Modelos LLM, agentes, prompts'),
            _Opcao('dados', '🗄️ Dados & Memória', 'RAG, pgvector, base de conhecimento'),
            _Opcao('automacao', '⚡ Automação', 'Regras, handoff, rotinas'),
            _Opcao('observabilidade', '📊 Observabilidade', 'Telemetria, latência, custos'),
            _Opcao('outro', '🧩 Outro', 'Componente complementar'),
          ],
        ),
        _Passo(
          'provider',
          (_) => 'Qual o provedor ou tecnologia?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (r) => r['kind'] == 'atendimento'
              ? const ['Evolution API', 'Z-API', 'Meta Cloud API']
              : (r['kind'] == 'ia'
                  ? const ['Google Gemini', 'OpenAI', 'Anthropic', 'Groq']
                  : (r['kind'] == 'dados'
                      ? const ['PostgreSQL / pgvector', 'Pinecone', 'Qdrant']
                      : const ['Node.js', 'Python FastAPI', 'Docker'])),
        ),
        _Passo(
          'tools',
          (_) => 'Quais ferramentas compõem este módulo? (ex: Claude, Higgsfield)',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const [
            'Claude, Higgsfield',
            'Claude',
            'Evolution API',
            'OpenAI GPT-4o',
          ],
        ),
        _Passo(
          'tool_cost',
          (_) => 'Qual o custo mensal estimado das ferramentas (R\$)?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const ['0', '120', '200', '320', '500'],
        ),
        _Passo(
          'version',
          (_) => 'Qual a versão do módulo?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const ['1.0', '1.1', '2.0'],
        ),
        _Passo(
          'description',
          (_) => 'Qual a responsabilidade deste módulo?',
          _Tipo.texto,
          opcional: true,
        ),
        _Passo(
          'provides',
          (_) => 'Quais capacidades ele entrega (formato dominio.capacidade)?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (r) => r['kind'] == 'atendimento'
              ? const ['canal.mensagens']
              : (r['kind'] == 'ia'
                  ? const ['cerebro.resposta', 'avatar.video']
                  : (r['kind'] == 'dados'
                      ? const ['memoria.contexto']
                      : const ['humano.handoff', 'custo.telemetria', 'cobranca.pix'])),
        ),
        _Passo(
          'needs',
          (_) => 'De quais capacidades ele precisa para operar?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (r) => r['kind'] == 'atendimento'
              ? const ['cerebro.resposta']
              : (r['kind'] == 'ia'
                  ? const ['canal.mensagens']
                  : (r['kind'] == 'dados'
                      ? const []
                      : const ['canal.mensagens'])),
        ),
      ],
      resumo: (r) => [
        '🧩 Módulo: ${r['name']}',
        'Tipo: ${r['kind'] ?? 'atendimento'}',
        if ((r['provider'] as String? ?? '').isNotEmpty) 'Provedor: ${r['provider']}',
        if ((r['tools'] as String? ?? '').isNotEmpty) '🛠️ Ferramentas: ${r['tools']}',
        if (parseValor(r['tool_cost']?.toString() ?? '') != null && parseValor(r['tool_cost']?.toString() ?? '')! > 0)
          'Custo Ferramentas: R\$ ${parseValor(r['tool_cost']?.toString() ?? '')!.toStringAsFixed(2)}/mês',
        'Versão: ${(r['version'] as String? ?? '').isEmpty ? '1.0' : r['version']}',
        if ((r['provides'] as String? ?? '').isNotEmpty) 'Entrega: ${r['provides']}',
        if ((r['needs'] as String? ?? '').isNotEmpty) 'Precisa: ${r['needs']}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(businessRepositoryProvider);
        final rawTools = (r['tools'] as String? ?? '')
            .split(RegExp(r'[,;+]'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        final costMonthly = parseValor(r['tool_cost']?.toString() ?? '') ?? 0.0;
        final toolsList = rawTools.map((tName) => {
          'name': tName,
          'cost_monthly': rawTools.length == 1 ? costMonthly : (costMonthly / rawTools.length),
        }).toList();

        await repo.salvar('module', {
          'name': (r['name'] as String? ?? 'Novo Módulo').trim(),
          'kind': r['kind'] as String? ?? 'atendimento',
          'provider': (r['provider'] as String? ?? '').trim(),
          'version': (r['version'] as String? ?? '').trim().isEmpty ? '1.0' : (r['version'] as String).trim(),
          'description': (r['description'] as String? ?? '').trim(),
          'provides': parsePortas(r['provides']?.toString() ?? ''),
          'needs': parsePortas(r['needs']?.toString() ?? ''),
          if (toolsList.isNotEmpty) 'tools': toolsList,
        });
        ref.invalidate(businessProvider);
        return _Resultado(
          '🧩 Módulo "${r['name']}" cadastrado no Banco com sucesso pelo TRI!',
          rota: '/alinhamento/business',
          rotuloRota: 'Abrir Business',
        );
      },
    ),
    'business_server': _Fluxo(
      chave: 'business_server',
      emoji: '🖥️',
      titulo: 'Novo Servidor / VPS',
      sub: 'Custo & Infraestrutura de Servidor',
      intro: 'Vamos cadastrar um servidor/VPS e seu custo mensal no Triforce Business.',
      passos: [
        _Passo(
          'name',
          (_) => 'Qual é o nome ou identificação do servidor?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'VPS Principal · FlowOS',
            'Servidor de IA · LLMs',
            'VPS Evolution API',
            'Servidor Hetzner CPX',
            'VPS Hostinger KVM',
            'VPS DigitalOcean Droplet',
          ],
        ),
        _Passo(
          'provider',
          (_) => 'Qual é o provedor ou empresa de hospedagem?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const [
            'Hostinger',
            'Hetzner',
            'AWS',
            'DigitalOcean',
            'Oracle Cloud',
            'Vercel / Supabase',
            'Servidor Próprio / Bare Metal',
          ],
        ),
        _Passo(
          'pricing_model',
          (_) => 'Qual é o modelo de cobrança?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('mensal', '📅 Assinatura Mensal', 'Custo fixo todo mês'),
            _Opcao('anual', '📆 Anual (rateado mensal)', 'Custo anual dividido por 12'),
            _Opcao('uso', '⚡ Por Consumo / Hora', 'Cobrança sob demanda'),
            _Opcao('gratuito', '🎁 Gratuito / Tier Grátis', 'Sem custos de hospedagem'),
            _Opcao('outro', '📦 Outro Modelo', 'Planos customizados'),
          ],
        ),
        _Passo(
          'cost_monthly',
          (_) => 'Qual o custo mensal em reais (R\$)?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const ['45', '65', '80', '120', '180', '250', '450'],
        ),
        _Passo(
          'notes',
          (_) => 'Especificações do servidor (ex.: 4 vCPU, 8GB RAM, 100GB NVMe, Ubuntu):',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const [
            '2 vCPU, 4GB RAM, 50GB NVMe',
            '4 vCPU, 8GB RAM, 100GB NVMe',
            '8 vCPU, 16GB RAM, 200GB NVMe',
            'Ubuntu 24.04 LTS · Docker + Portainer',
          ],
        ),
      ],
      resumo: (r) => [
        '🖥️ Servidor: ${r['name']}',
        if ((r['provider'] as String? ?? '').isNotEmpty) 'Provedor: ${r['provider']}',
        'Modelo: ${r['pricing_model'] == 'uso' ? 'Por Consumo' : (r['pricing_model'] == 'gratuito' ? 'Gratuito' : (r['pricing_model'] == 'anual' ? 'Anual Rateado' : 'Mensal'))}',
        if (parseValor(r['cost_monthly']?.toString() ?? '') != null)
          'Custo: R\$ ${parseValor(r['cost_monthly']?.toString() ?? '')!.toStringAsFixed(2)}/mês',
        if ((r['notes'] as String? ?? '').isNotEmpty) 'Specs: ${r['notes']}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(businessRepositoryProvider);
        await repo.salvar('tool', {
          'category': 'servidor',
          'name': (r['name'] as String? ?? 'Novo Servidor').trim(),
          'provider': (r['provider'] as String? ?? '').trim(),
          'pricing_model': r['pricing_model'] == 'anual' ? 'mensal' : (r['pricing_model'] as String? ?? 'mensal'),
          'cost_monthly': parseValor(r['cost_monthly']?.toString() ?? '') ?? 0.0,
          'notes': (r['notes'] as String? ?? '').trim(),
        });
        ref.invalidate(businessProvider);
        return _Resultado(
          '🖥️ Servidor "${r['name']}" cadastrado com sucesso no Triforce Business!',
          rota: '/alinhamento/business',
          rotuloRota: 'Abrir Business',
        );
      },
    ),
    'business_tool': _Fluxo(
      chave: 'business_tool',
      emoji: '🛠️',
      titulo: 'Nova Ferramenta de IA',
      sub: 'Preço & Custo de Ferramenta',
      intro: 'Vamos cadastrar uma ferramenta e seu preço com o assistente TRI.',
      passos: [
        _Passo(
          'category',
          (_) => 'Qual é o tipo de recurso?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('ferramenta', '🛠️ Ferramenta / Software de IA', 'Claude, OpenAI, Higgsfield, APIs'),
            _Opcao('servidor', '🖥️ Servidor / VPS / Hospedagem', 'Hostinger, Hetzner, AWS, Bare Metal'),
          ],
        ),
        _Passo(
          'name',
          (r) => r['category'] == 'servidor' ? 'Qual é o nome do servidor/VPS?' : 'Qual é o nome da ferramenta?',
          _Tipo.texto,
          sugestoes: (r) => r['category'] == 'servidor'
              ? const [
                  'VPS Principal · FlowOS',
                  'Servidor de IA · LLMs',
                  'VPS Evolution API',
                  'Servidor Hetzner CPX',
                ]
              : const [
                  'Claude',
                  'Higgsfield',
                  'Evolution API',
                  'OpenAI GPT-4o',
                  'Midjourney',
                  'ElevenLabs',
                ],
        ),
        _Passo(
          'provider',
          (r) => r['category'] == 'servidor' ? 'Qual é a empresa de hospedagem?' : 'Qual é o provedor ou desenvolvedor?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (r) => r['category'] == 'servidor'
              ? const [
                  'Hostinger',
                  'Hetzner',
                  'AWS',
                  'DigitalOcean',
                  'Oracle Cloud',
                  'Vercel / Supabase',
                ]
              : const [
                  'Anthropic',
                  'Higgsfield AI',
                  'OpenAI',
                  'Self-hosted / VPS',
                  'ElevenLabs',
                ],
        ),
        _Passo(
          'pricing_model',
          (_) => 'Qual é o modelo de precificação?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('mensal', '📅 Assinatura Mensal', 'Valor fixo todo mês'),
            _Opcao('uso', '⚡ Por Consumo / Token', 'Cobrança por requisições ou créditos'),
            _Opcao('gratuito', '🎁 Gratuito / Open Source', 'Sem custo de licença'),
            _Opcao('outro', '📦 Outro Modelo', 'Planos customizados'),
          ],
        ),
        _Passo(
          'cost_monthly',
          (r) => r['category'] == 'servidor'
              ? 'Qual o custo mensal do servidor (R\$)?'
              : 'Qual o preço ou custo mensal fixo (R\$)?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const ['0', '45', '80', '120', '200', '250', '350', '500'],
        ),
        _Passo(
          'notes',
          (r) => r['category'] == 'servidor'
              ? 'Especificações ou notas da máquina:'
              : 'Notas sobre limites ou uso desta ferramenta:',
          _Tipo.texto,
          opcional: true,
        ),
      ],
      resumo: (r) => [
        r['category'] == 'servidor' ? '🖥️ Servidor: ${r['name']}' : '🛠️ Ferramenta: ${r['name']}',
        if ((r['provider'] as String? ?? '').isNotEmpty) 'Provedor: ${r['provider']}',
        'Modelo: ${r['pricing_model'] == 'uso' ? 'Por Uso' : (r['pricing_model'] == 'gratuito' ? 'Gratuito' : 'Mensal')}',
        if (parseValor(r['cost_monthly']?.toString() ?? '') != null)
          'Custo: R\$ ${parseValor(r['cost_monthly']?.toString() ?? '')!.toStringAsFixed(2)}/mês',
        if ((r['notes'] as String? ?? '').isNotEmpty) 'Notas: ${r['notes']}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(businessRepositoryProvider);
        final cat = r['category'] as String? ?? 'ferramenta';
        await repo.salvar('tool', {
          'category': cat,
          'name': (r['name'] as String? ?? (cat == 'servidor' ? 'Novo Servidor' : 'Nova Ferramenta')).trim(),
          'provider': (r['provider'] as String? ?? '').trim(),
          'pricing_model': r['pricing_model'] as String? ?? 'mensal',
          'cost_monthly': parseValor(r['cost_monthly']?.toString() ?? '') ?? 0.0,
          'notes': (r['notes'] as String? ?? '').trim(),
        });
        ref.invalidate(businessProvider);
        return _Resultado(
          cat == 'servidor'
              ? '🖥️ Servidor "${r['name']}" cadastrado com sucesso no Triforce Business!'
              : '🛠️ Ferramenta "${r['name']}" cadastrada com sucesso no Triforce Business!',
          rota: '/alinhamento/business',
          rotuloRota: 'Abrir Business',
        );
      },
    ),
    'business_strategy': _Fluxo(
      chave: 'business_strategy',
      emoji: '🗺️',
      titulo: 'Novo Mapa Estratégico',
      sub: 'Nicho, ICP & Conversão',
      intro: 'Vamos desenhar o mapa estratégico completo do seu negócio com o TRI.',
      passos: [
        _Passo(
          'name',
          (_) => 'Qual é o nome deste Mapa Estratégico?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Estratégia Triforce IA',
            'Escala Clínicas Odonto',
            'Infraestrutura Agências & Gestores',
            'Automação Imobiliárias Alta Renda',
          ],
        ),
        _Passo(
          'niche',
          (_) => 'Qual é o Nicho de atuação?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Clínicas de Odontologia & Estética',
            'Agências de Tráfego & IA',
            'Infoprodutores & Criadores',
            'Imobiliárias & Corretores',
            'Escritórios de Advocacia',
          ],
        ),
        _Passo(
          'icp_description',
          (_) => 'Descreva o ICP (Perfil de Cliente Ideal):',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Donos de clínicas faturando acima de 40k com secretária sobrecarregada',
            'Empresas B2B que perdem leads fora do horário comercial',
            'Agências precisando escalar entrega sem contratar mais devs',
          ],
        ),
        _Passo(
          'buying_triggers',
          (_) => 'Gatilhos de Compra do ICP (o que faz ele comprar agora? separe por vírgula):',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const [
            'Perda de pacientes fora do horário, Fila de espera lenta, WhatsApp lotado',
            'Falta de braço operacional, Custo alto de funcionários, Falha de follow-up',
          ],
        ),
        _Passo(
          'objections',
          (_) => 'Principais Objeções do cliente (separe por vírgula):',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const [
            'Robô é impessoal, Muito caro, Já contratei chatbot antes e não funcionou',
            'Preciso falar com meu sócio, Não tenho tempo para implementar',
          ],
        ),
        _Passo(
          'limiting_beliefs',
          (_) => 'Crenças Limitantes do cliente (separe por vírgula):',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const [
            'Atendimento humanizado só pessoas fazem, IA é difícil demais, Meu nicho é diferente',
          ],
        ),
        _Passo(
          'communication_channels',
          (_) => 'Quais os Canais de Comunicação? (separe por vírgula):',
          _Tipo.texto,
          sugestoes: (_) => const [
            'WhatsApp, Instagram Direct, Meta Ads, Cold Mail, LinkedIn',
            'WhatsApp, Instagram, Ligação, Reunião Zoom',
          ],
        ),
        _Passo(
          'conversion_points',
          (_) => 'Quais os Pontos de Conversão? (onde o lead vira cliente? separe por vírgula):',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Call de Diagnóstico de 30min, Demonstração ao vivo do bot, Link de Checkout',
            'Auditoria Gratuita de WhatsApp, Teste Prático de 7 dias',
          ],
        ),
        _Passo(
          'notes',
          (_) => 'Notas ou observações estratégicas adicionais:',
          _Tipo.texto,
          opcional: true,
        ),
      ],
      resumo: (r) => [
        '🗺️ Mapa: ${r['name']}',
        if ((r['niche'] as String? ?? '').isNotEmpty) 'Nicho: ${r['niche']}',
        if ((r['icp_description'] as String? ?? '').isNotEmpty) 'ICP: ${r['icp_description']}',
        if ((r['buying_triggers'] as String? ?? '').isNotEmpty) '⚡ Gatilhos: ${r['buying_triggers']}',
        if ((r['objections'] as String? ?? '').isNotEmpty) '🛡️ Objeções: ${r['objections']}',
        if ((r['limiting_beliefs'] as String? ?? '').isNotEmpty) '🧠 Crenças: ${r['limiting_beliefs']}',
        if ((r['communication_channels'] as String? ?? '').isNotEmpty) '📡 Canais: ${r['communication_channels']}',
        if ((r['conversion_points'] as String? ?? '').isNotEmpty) '🎯 Pontos de Conversão: ${r['conversion_points']}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(businessRepositoryProvider);
        List<String> list(dynamic v) => (v?.toString() ?? '')
            .split(RegExp(r'[\n,;]+'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();

        await repo.salvar('strategy', {
          'name': (r['name'] as String? ?? 'Novo Mapa Estratégico').trim(),
          'niche': (r['niche'] as String? ?? '').trim(),
          'icp_description': (r['icp_description'] as String? ?? '').trim(),
          'buying_triggers': list(r['buying_triggers']),
          'objections': list(r['objections']),
          'limiting_beliefs': list(r['limiting_beliefs']),
          'communication_channels': list(r['communication_channels']),
          'conversion_points': list(r['conversion_points']),
          'notes': (r['notes'] as String? ?? '').trim(),
          'status': 'ativa',
        });
        ref.invalidate(businessProvider);
        return _Resultado(
          '🗺️ Mapa Estratégico "${r['name']}" estruturado com sucesso pelo TRI!',
          rota: '/alinhamento/business',
          rotuloRota: 'Abrir Business',
        );
      },
    ),
    'business_offer': _Fluxo(
      chave: 'business_offer',
      emoji: '💎',
      titulo: 'Nova Oferta Irresistível',
      sub: 'Headline, Preço & Entregáveis',
      intro: 'Vamos criar uma oferta separada e precificada para seu negócio com o TRI.',
      passos: [
        _Passo(
          'name',
          (_) => 'Qual é o nome da Oferta?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Setup Agente SDR + Mensalidade',
            'Implantação Atendimento IA Completo',
            'Auditoria de Infraestrutura & Otimização',
            'Mentoria & Suporte IA VIP',
          ],
        ),
        _Passo(
          'category', (_) => 'Qual é a categoria da oferta?', _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('servico', 'Serviço', 'Execução, conhecimento ou suporte'),
            _Opcao('produto', 'Produto', 'Produto ou ativo definido'),
            _Opcao('assinatura', 'Assinatura', 'Relacionamento recorrente'),
            _Opcao('consultoria', 'Consultoria', 'Diagnóstico e orientação'),
            _Opcao('infraestrutura', 'Infraestrutura', 'Sistema ou operação de IA'),
            _Opcao('outro', 'Outro', 'Categoria personalizada'),
          ],
        ),
        _Passo('positioning', (_) => 'Como a oferta deve ser posicionada no mercado?', _Tipo.texto,
          sugestoes: (_) => const ['Premium e especializada', 'Acessível e simples', 'Resultado e performance', 'Infraestrutura completa de crescimento']),
        _Passo('personality', (_) => 'Qual personalidade a oferta deve transmitir?', _Tipo.texto,
          sugestoes: (_) => const ['Clara, estratégica e confiável', 'Direta, prática e orientada a resultado', 'Premium, próxima e consultiva']),
        _Passo(
          'headline',
          (_) => 'Qual é a Headline ou Promessa Principal?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Automatize 80% do seu suporte e dobre seus agendamentos no WhatsApp em 14 dias',
            'Recupere leads perdidos fora do expediente sem contratar recepcionistas',
            'Infraestrutura de IA pronta para sua agência vender em 48 horas',
          ],
        ),
        _Passo('description', (_) => 'Descreva a Oferta: qual transformação, escopo e resultado ela entrega?', _Tipo.texto,
          opcional: true),
        _Passo('expanded_promise', (_) => 'Qual é a Promessa expandida: que transformação o cliente deve alcançar nos primeiros 90 dias?', _Tipo.texto,
          sugestoes: (_) => const ['Nos primeiros 90 dias, o cliente terá a operação organizada, os principais fluxos implantados e indicadores para acompanhar o crescimento.']),
        _Passo(
          'plans',
          (_) => 'Quais são os planos? Uma linha por plano: Nome | Modelo | Implementação | Mensalidade | Headline | Bullet 1; Bullet 2. Ex.: Essencial | DIY | 2000 | 500 | Faça sozinho com método | Aulas; Templates; Comunidade',
          _Tipo.texto,
          sugestoes: (_) => const ['Essencial | DIY | 2000 | 500 | Estruture sua operação com autonomia | Aulas; Templates; Comunidade\nProfissional | DWY | 4000 | 1200 | Faça com orientação de especialistas | Reuniões; Implementação guiada; Suporte\nPremium | DFY | 8000 | 2500 | Receba a operação pronta para crescer | Execução completa; Relatórios; Otimização'],
        ),
        _Passo(
          'pricing_model',
          (_) => 'Qual o Modelo de Cobrança?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('recorrente_mensal', '📅 Mensalidade Recorrente', 'Cobrança todo mês'),
            _Opcao('setup_mais_mensal', '🛠️ Setup + Mensalidade', 'Taxa de implementação + mensal'),
            _Opcao('unico', '💵 Pagamento Único', 'Projeto fechado'),
            _Opcao('por_performance', '📈 Por Performance / Sucesso', 'Comissão sobre agendamentos'),
          ],
        ),
        _Passo(
          'deliverables',
          (_) => 'Quais os Entregáveis incluídos? (separe por vírgula):',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Agente WhatsApp Evolution, Integração Google Agenda, Dashboard em tempo real, Suporte VIP',
            'Fluxo de Atendimento, Integração CRM, Prompt Customizado, 30 dias de garantia',
          ],
        ),
        _Passo(
          'guarantee',
          (_) => 'Qual é a Garantia oferecida?',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const [
            'Garantia condicional de 30 dias ou devolvemos o setup',
            'Garantia incondicional de 7 dias',
            'Resultado comprovado em 14 dias',
          ],
        ),
        _Passo(
          'bonuses',
          (_) => 'Bônus inclusos (separe por vírgula):',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const [
            'Treinamento de vendas para secretária, Pack de scripts de fechamento',
            'Auditoria de processo comercial, Template de prompts',
          ],
        ),
        _Passo(
          'infrastructure_id',
          (_) => 'Deseja conectar esta oferta a uma Infraestrutura de IA? (opcional)',
          _Tipo.escolha,
          opcional: true,
          opcoes: (_) {
            final infras = (d['infrastructures'] as List? ?? []).whereType<Map>().toList();
            return [
              const _Opcao('', 'Nenhuma infraestrutura conectada (Geral)'),
              for (final i in infras)
                _Opcao(
                  i['id']?.toString() ?? '',
                  '⚡ ${i['name'] ?? 'Infraestrutura'}',
                  i['client'] != null && i['client'].toString().isNotEmpty ? 'Cliente: ${i['client']}' : null,
                ),
            ];
          },
        ),
        _Passo('status', (_) => 'Qual é o status da oferta?', _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('ativa', 'Ativa', 'Pode ser apresentada e vendida'),
            _Opcao('rascunho', 'Rascunho', 'Ainda em construção'),
            _Opcao('pausada', 'Pausada', 'Temporariamente fora de venda'),
            _Opcao('arquivada', 'Arquivada', 'Não utilizar atualmente'),
          ]),
        _Passo(
          'notes',
          (_) => 'Observações adicionais da oferta:',
          _Tipo.texto,
          opcional: true,
        ),
      ],
      resumo: (r) => [
        '💎 Oferta: ${r['name']}',
        'Categoria: ${r['category'] ?? 'servico'} · Status: ${r['status'] ?? 'rascunho'}',
        if ((r['infrastructure_id'] as String? ?? '').isNotEmpty) ...[
          () {
            final infras = (d['infrastructures'] as List? ?? []).whereType<Map>().toList();
            final infra = infras.where((i) => i['id']?.toString() == r['infrastructure_id']?.toString()).firstOrNull;
            return '⚡ Infraestrutura conectada: ${infra?['name'] ?? r['infrastructure_id']}';
          }(),
        ],
        if ((r['expanded_promise'] as String? ?? '').isNotEmpty) 'Promessa expandida (90 dias): ${r['expanded_promise']}',
        if ((r['positioning'] as String? ?? '').isNotEmpty) 'Posicionamento: ${r['positioning']}',
        if ((r['personality'] as String? ?? '').isNotEmpty) 'Personalidade: ${r['personality']}',
        if ((r['headline'] as String? ?? '').isNotEmpty) 'Promessa: ${r['headline']}',
        if (parseValor(r['price']?.toString() ?? '') != null)
          'Preço: R\$ ${parseValor(r['price']?.toString() ?? '')!.toStringAsFixed(2)}',
        'Modelo: ${r['pricing_model'] == 'setup_mais_mensal' ? 'Setup + Mensal' : (r['pricing_model'] == 'unico' ? 'Único' : 'Recorrente Mensal')}',
        if ((r['deliverables'] as String? ?? '').isNotEmpty) '📦 Entregáveis: ${r['deliverables']}',
        if ((r['guarantee'] as String? ?? '').isNotEmpty) '🛡️ Garantia: ${r['guarantee']}',
        if ((r['bonuses'] as String? ?? '').isNotEmpty) '🎁 Bônus: ${r['bonuses']}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(businessRepositoryProvider);
        List<String> list(dynamic v) => (v?.toString() ?? '')
            .split(RegExp(r'[\n,;]+'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        List<Map<String, dynamic>> plans(dynamic value) => (value?.toString() ?? '')
            .split('\n').map((line) => line.trim()).where((line) => line.isNotEmpty).map((line) {
              final parts = line.split('|').map((part) => part.trim()).toList();
              double money(String raw) => double.tryParse(raw.replaceAll('.', '').replaceAll(',', '.')) ?? 0;
              final bullets = parts.length > 5 ? parts[5].split(';').map((item) => item.trim()).where((item) => item.isNotEmpty).toList() : <String>[];
              return {'name': parts.isNotEmpty ? parts[0] : 'Plano',
                'model': parts.length > 1 ? parts[1].toUpperCase() : 'DIY',
                'headline': parts.length > 4 ? parts[4] : '', 'bullets': bullets,
                'setup_price': parts.length > 2 ? money(parts[2]) : 0,
                'monthly_price': parts.length > 3 ? money(parts[3]) : 0};
            }).toList();

        final rawInfraId = r['infrastructure_id']?.toString().trim();
        final infraId = (rawInfraId != null && rawInfraId.isNotEmpty) ? rawInfraId : null;

        await repo.salvar('offer', {
          'name': (r['name'] as String? ?? 'Nova Oferta').trim(),
          'description': (r['description'] as String? ?? '').trim(),
          'expanded_promise': (r['expanded_promise'] as String? ?? '').trim(),
          'category': r['category'] as String? ?? 'servico',
          'positioning': (r['positioning'] as String? ?? '').trim(),
          'personality': (r['personality'] as String? ?? '').trim(),
          'headline': (r['headline'] as String? ?? '').trim(),
          'price': 0.0,
          'pricing_model': r['pricing_model'] as String? ?? 'recorrente_mensal',
          'plans': plans(r['plans']),
          'deliverables': list(r['deliverables']),
          'guarantee': (r['guarantee'] as String? ?? '').trim(),
          'bonuses': list(r['bonuses']),
          'notes': (r['notes'] as String? ?? '').trim(),
          'status': r['status'] as String? ?? 'rascunho',
          'infrastructure_id': infraId,
          'market_id': null,
          'strategy_id': null,
        });
        ref.invalidate(businessProvider);
        return _Resultado(
          '💎 Oferta "${r['name']}" cadastrada com sucesso no Triforce Business!',
          rota: '/alinhamento/business',
          rotuloRota: 'Abrir Business',
        );
      },
    ),
    'business_market': _Fluxo(
      chave: 'business_market',
      emoji: '🌐',
      titulo: 'Novo Mercado',
      sub: 'Critérios de validação e escolha',
      intro: 'Como escolher o mercado certo:\nCinco critérios, um mercado só. A decisão mais cara do negócio é tomada antes da primeira linha de código...',
      passos: [
        _Passo(
          'name',
          (_) => '1. Qual é o Nome do Mercado ou Segmento?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Saúde e Bem-Estar',
            'Fitness e Artes Marciais',
            'Clínicas e Odontologia',
            'Serviços Automotivos',
            'Barbearias e Estética',
            'Advocacia e Jurídico',
            'Imobiliárias e Corretores',
          ],
        ),
        _Passo(
          'description',
          (r) => '2. Descrição e contexto do mercado ${r['name']}:',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Mercado em rápida digitalização buscando automação de atendimento e fidelização.',
            'Prestadores de serviços locais com alto volume de agendamentos e clientes.',
            'Negócios locais com forte concorrência física buscando eficiência com IA.',
          ],
        ),
        _Passo(
          'urgencia',
          (_) => '⚡ CRITÉRIO 1: URGÊNCIA (Dói toda semana?)\nO problema acontece com frequência e custa dinheiro enquanto não é resolvido?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('Sim', 'Sim', 'Dói toda semana e custa caro ao negócio'),
            _Opcao('Não', 'Não', 'É dor esporádica ou de baixo impacto'),
          ],
        ),
        _Passo(
          'poder_compra',
          (_) => '💰 CRITÉRIO 2: PODER DE COMPRA (Tem caixa para isso?)\nO player fatura o suficiente para pagar setup premium mais recorrência?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('Sim', 'Sim', 'Tem faturamento e caixa para investir'),
            _Opcao('Não', 'Não', 'Caixa apertado ou ticket muito baixo'),
          ],
        ),
        _Passo(
          'demanda_existente',
          (_) => '📊 CRITÉRIO 3: DEMANDA EXISTENTE (Já existe orçamento?)\nJá gasta dinheiro tentando resolver (agência, tráfego, ferramenta, pessoa)?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('Sim', 'Sim', 'Já gasta dinheiro tentando resolver'),
            _Opcao('Não', 'Não', 'Ainda não gasta nada com essa dor'),
          ],
        ),
        _Passo(
          'acessibilidade',
          (_) => '🎯 CRITÉRIO 4: ACESSIBILIDADE (Chega até o decisor?)\nVocê consegue identificar, encontrar e chegar até o decisor sem intermediários?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('Sim', 'Sim', 'Acesso direto ao decisor'),
            _Opcao('Não', 'Não', 'Decisor inacessível ou difícil'),
          ],
        ),
        _Passo(
          'onde_dinheiro_perdido',
          (_) => '💸 AS 4 PERGUNTAS DO MERCADO (1/4)\nOnde o dinheiro está sendo perdido no negócio deles?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Leads que chamam à noite e fins de semana e esfriam sem atendimento imediato.',
            'Faltas de clientes em horários nobres e falta de follow-up ativo de remarcação.',
            'Clientes inativos e churn sem nenhuma esteira automatizada de retenção.',
          ],
        ),
        _Passo(
          'como_conseguem_cliente',
          (_) => '🧲 AS 4 PERGUNTAS DO MERCADO (2/4)\nComo essas empresas conseguem cliente hoje?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Tráfego pago no Instagram (Meta Ads) + indicação boca a boca.',
            'Google Meu Negócio, passagem na porta do ponto físico e parcerias.',
            'Divulgação em redes sociais, panfletagem e prospecção direta.',
          ],
        ),
        _Passo(
          'top_player_vs_mediano',
          (_) => '🏆 AS 4 PERGUNTAS DO MERCADO (3/4)\nO que o top player desse mercado faz que o mediano não faz?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Responde em menos de 2 minutos, possui CRM estruturado e esteira de produtos.',
            'Processo de onboarding de clientes impecável e retenção ativa contínua.',
            'Roteiros de vendas afiados, métricas diárias e acompanhamento por IA.',
          ],
        ),
        _Passo(
          'ticket_e_fechamento',
          (_) => '🏷️ AS 4 PERGUNTAS DO MERCADO (4/4)\nQual o ticket médio e a taxa de fechamento?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Ticket: R\$ 150 a R\$ 350/mês · Fechamento: 25% a 35% dos contatos.',
            'Ticket: R\$ 500 a R\$ 2.000 · Fechamento: 15% a 25% das reuniões.',
            'Ticket: R\$ 80 a R\$ 200 por atendimento · Alta recorrência semanal.',
          ],
        ),
        _Passo(
          'repetibilidade',
          (_) => '🔁 CRITÉRIO 5: REPETIBILIDADE (Dá para produtizar?)\nO mesmo problema se repete em dezenas de empresas e pode ser resolvido com a mesma estrutura?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('Sim', 'Sim', '100% produtizável e repetível'),
            _Opcao('Não', 'Não', 'Muito customizado e artesanal'),
          ],
        ),
        _Passo(
          'ddra_dor',
          (_) => '🔥 D.D.R.A [1/4] · D — DOR (Nota de 1 a 5)\nO problema incomoda de verdade?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('5', '5 ★★★★★', 'Extrema: dói todo dia, queima dinheiro e tira o sono do dono'),
            _Opcao('4', '4 ★★★★☆', 'Alta: incomoda muito e gera atrito operacional contínuo'),
            _Opcao('3', '3 ★★★☆☆', 'Média: incomoda, mas conseguem conviver sem pressa'),
            _Opcao('2', '2 ★★☆☆☆', 'Baixa: desconforto pontual, prioridade secundária'),
            _Opcao('1', '1 ★☆☆☆☆', 'Mínima: dor quase imperceptível / supérfluo'),
          ],
        ),
        _Passo(
          'ddra_dinheiro',
          (_) => '💰 D.D.R.A [2/4] · D — DINHEIRO (Nota de 1 a 5)\nResolver gera ou economiza caixa?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('5', '5 ★★★★★', 'Brutal: ROI imediato e mensurável no 1º mês (gera ou estanca muito caixa)'),
            _Opcao('4', '4 ★★★★☆', 'Forte: retorno financeiro claro que paga setup e mensalidade'),
            _Opcao('3', '3 ★★★☆☆', 'Moderado: gera economia indireta de tempo, ROI menos palpável'),
            _Opcao('2', '2 ★★☆☆☆', 'Fraco: impacto financeiro pequeno ou difícil de justificar'),
            _Opcao('1', '1 ★☆☆☆☆', 'Nulo: não afeta receita nem reduz custos'),
          ],
        ),
        _Passo(
          'ddra_repeticao',
          (_) => '🔁 D.D.R.A [3/4] · R — REPETIÇÃO (Nota de 1 a 5)\nAcontece igual em empresas parecidas?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('5', '5 ★★★★★', '100% Repetível: mesmo processo e dor em centenas de empresas idênticas'),
            _Opcao('4', '4 ★★★★☆', 'Muito padrão: 80%+ da solução é idêntica para todos'),
            _Opcao('3', '3 ★★★☆☆', 'Médio: padrão existe, mas exige customizações frequentes'),
            _Opcao('2', '2 ★★☆☆☆', 'Baixo: cada empresa tem um modelo e regras muito próprios'),
            _Opcao('1', '1 ★☆☆☆☆', 'Artesanal: totalmente customizado e inviável de produtizar'),
          ],
        ),
        _Passo(
          'ddra_acesso',
          (_) => '🎯 D.D.R.A [4/4] · A — ACESSO (Nota de 1 a 5)\nVocê chega em quem assina o contrato?\n⚠️ REGRA FATAL: Corte qualquer vertical com acesso abaixo de 3, mesmo com as outras notas altas!',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('5', '5 ★★★★★', 'Imediato: WhatsApp pessoal do dono/sócio decisor'),
            _Opcao('4', '4 ★★★★☆', 'Fácil: direct do Instagram, indicação direta ou ligação ao dono'),
            _Opcao('3', '3 ★★★☆☆', 'Viável: exige cadência e prospecção ativa para furar a barreira'),
            _Opcao('2', '2 ★★☆☆☆ [CORTE]', 'Difícil: secretárias e gerentes barram sempre ➔ CORTE A VERTICAL'),
            _Opcao('1', '1 ★☆☆☆☆ [CORTE]', 'Inacessível: barreiras corporativas / decisor oculto ➔ CORTE A VERTICAL'),
          ],
        ),
        _Passo(
          'niches',
          (_) => 'Nichos e sub-segmentos específicos (separe por vírgula):',
          _Tipo.texto,
          opcional: true,
          sugestoes: (_) => const [
            'CTs de Luta, Academias de Crossfit, Studios de Pilates',
            'Clínicas Odontológicas, Consultórios de Psicologia',
            'Oficinas Mecânicas, Lava-Rápidos, Estética Automotiva',
          ],
        ),
        _Passo(
          'notes',
          (_) => 'Observações estratégicas finais:',
          _Tipo.texto,
          opcional: true,
        ),
      ],
      resumo: (r) {
        final dor = int.tryParse(r['ddra_dor']?.toString() ?? '0') ?? 0;
        final din = int.tryParse(r['ddra_dinheiro']?.toString() ?? '0') ?? 0;
        final rep = int.tryParse(r['ddra_repeticao']?.toString() ?? '0') ?? 0;
        final ace = int.tryParse(r['ddra_acesso']?.toString() ?? '0') ?? 0;
        final totalDdra = dor + din + rep + ace;
        final cortado = ace > 0 && ace < 3;

        return [
          '🌐 Mercado: ${r['name']}',
          if ((r['description'] as String? ?? '').isNotEmpty) 'Contexto: ${r['description']}',
          '⚖️ MECANISMO D.D.R.A: Dor $dor · Dinheiro $din · Repetição $rep · Acesso $ace',
          if (cortado)
            '🚫 REGRA DE CORTE DISPARADA: Acesso abaixo de 3 ($ace/5)! Corte esta vertical mesmo com as outras notas altas.'
          else if (totalDdra >= 17)
            '💎 STATUS D.D.R.A: MERCADO OURO ($totalDdra/20) — Alta Prioridade de Ataque'
          else if (totalDdra >= 14)
            '⚡ STATUS D.D.R.A: MERCADO FORTE ($totalDdra/20) — Excelente Viabilidade'
          else if (totalDdra > 0)
            '⚠️ STATUS D.D.R.A: Score $totalDdra/20 — Atenção aos pontos fracos',
          '⚡ 1. URGÊNCIA (Dói toda semana?): ${r['urgencia']}',
          '💰 2. PODER DE COMPRA (Tem caixa?): ${r['poder_compra']}',
          '📊 3. DEMANDA EXISTENTE (Já gasta?): ${r['demanda_existente']}',
          '🎯 4. ACESSIBILIDADE (Chega no decisor?): ${r['acessibilidade']}',
          '💸 Onde o dinheiro é perdido: ${r['onde_dinheiro_perdido']}',
          '🧲 Como conseguem clientes: ${r['como_conseguem_cliente']}',
          '🏆 Diferencial do top player: ${r['top_player_vs_mediano']}',
          '🏷️ Ticket médio e fechamento: ${r['ticket_e_fechamento']}',
          '🔁 5. REPETIBILIDADE (Dá para produtizar?): ${r['repetibilidade']}',
          if ((r['niches'] as String? ?? '').isNotEmpty) 'Nichos: ${r['niches']}',
          if ((r['notes'] as String? ?? '').isNotEmpty) 'Notas: ${r['notes']}',
        ];
      },
      criar: (ref, r) async {
        final repo = ref.read(marketRepositoryProvider);
        final name = (r['name'] as String? ?? 'Novo Mercado').trim();
        final details = <String, dynamic>{
          'name': name,
          'description': (r['description'] as String? ?? '').trim(),
          'ddra_dor': (r['ddra_dor'] as String? ?? '0').trim(),
          'ddra_dinheiro': (r['ddra_dinheiro'] as String? ?? '0').trim(),
          'ddra_repeticao': (r['ddra_repeticao'] as String? ?? '0').trim(),
          'ddra_acesso': (r['ddra_acesso'] as String? ?? '0').trim(),
          'urgencia': (r['urgencia'] as String? ?? '').trim(),
          'poder_compra': (r['poder_compra'] as String? ?? '').trim(),
          'demanda_existente': (r['demanda_existente'] as String? ?? '').trim(),
          'acessibilidade': (r['acessibilidade'] as String? ?? '').trim(),
          'repetibilidade': (r['repetibilidade'] as String? ?? '').trim(),
          'onde_dinheiro_perdido': (r['onde_dinheiro_perdido'] as String? ?? '').trim(),
          'como_conseguem_cliente': (r['como_conseguem_cliente'] as String? ?? '').trim(),
          'top_player_vs_mediano': (r['top_player_vs_mediano'] as String? ?? '').trim(),
          'ticket_e_fechamento': (r['ticket_e_fechamento'] as String? ?? '').trim(),
          'pains': (r['urgencia'] as String? ?? '').trim(),
          'audience': (r['poder_compra'] as String? ?? '').trim(),
          'channels': (r['acessibilidade'] as String? ?? '').trim(),
          'competitors': (r['demanda_existente'] as String? ?? '').trim(),
          'niches': (r['niches'] as String? ?? '').trim(),
          'evidence': 'Validação D.D.R.A via Assistente TRI',
          'notes': (r['notes'] as String? ?? '').trim(),
        };

        await repo.save({
          'revision': 0,
          'name': name,
          'details': details,
          'status': 'ativo',
        });
        ref.invalidate(businessMarketsProvider);

        return _Resultado(
          '🌐 Mercado "$name" avaliado no D.D.R.A e cadastrado com sucesso no Triforce Business!',
          rota: '/alinhamento/business?aba=8',
          rotuloRota: 'Ver Mercados',
        );
      },
    ),
  };
  map['business_agent'] = _Fluxo(
    chave: 'business_agent',
    emoji: '🤖',
    titulo: 'Novo Agente de IA',
    sub: 'FGA CONNECT · agente independente',
    intro: 'Vamos definir o papel, os limites e a base de contexto. Depois o agente aparecerá na Central de operação.',
    passos: [
      _Passo('name', (_) => 'Como este agente será chamado?', _Tipo.texto, sugestoes: (_) => const ['FGA CONNECT · Qualificação de leads', 'FGA CONNECT · Recuperação de alunos', 'FGA CONNECT · Análise comercial']),
      _Passo('role', (r) => 'Qual é a responsabilidade principal de ${r['name']}?', _Tipo.texto, sugestoes: (_) => const ['Identificar intenção, qualificar o contato e encaminhar o próximo passo.', 'Acompanhar alunos com risco de evasão e organizar retornos.', 'Ler indicadores do CT e sugerir prioridades operacionais.']),
      _Passo('functions', (_) => 'Liste as ações que ele pode realizar. Separe por ponto e vírgula ou uma por linha.', _Tipo.texto, sugestoes: (_) => const ['Classificar o pedido; registrar o contexto; sugerir o próximo passo', 'Consolidar indicadores; sinalizar desvios; preparar resumo para o administrador']),
      _Passo('context', (_) => 'Quais fontes de contexto este agente deve consultar? Separe por ponto e vírgula.', _Tipo.texto, sugestoes: (_) => const ['FitFlow; histórico de conversas; turmas e horários', 'FitFlow; mensalidades; pipeline de interessados']),
      _Passo('notes', (_) => 'Algum limite ou observação para este agente?', _Tipo.texto, opcional: true, sugestoes: (_) => const ['Não confirmar pagamentos ou alterações financeiras.', 'Encaminhar qualquer exceção ao administrador.']),
    ],
    resumo: (r) => ['🤖 Agente: ${r['name']}', 'Papel: ${r['role']}', 'Ações: ${r['functions']}', 'Contexto: ${r['context']}', if ((r['notes'] as String? ?? '').isNotEmpty) 'Limites: ${r['notes']}'],
    criar: (ref, r) async {
      List<String> list(String key) => (r[key] as String? ?? '').split(RegExp(r'[\n;]+')).map((item) => item.trim()).where((item) => item.isNotEmpty).toList();
      final name = (r['name'] as String? ?? 'Novo agente').trim();
      await ref.read(businessRepositoryProvider).salvar('agent', {
        'name': name,
        'role_description': (r['role'] as String? ?? '').trim(),
        'functions': list('functions'),
        'context_inputs': list('context'),
        'performance_metrics': const [],
        'status': 'ativo',
        'notes': (r['notes'] as String? ?? '').trim(),
      });
      ref.invalidate(businessProvider);
      return _Resultado('🤖 Agente "$name" criado e pronto para configuração operacional.', rota: '/alinhamento/business?aba=3', rotuloRota: 'Abrir agentes de IA');
    },
  );
  map['business_niche'] = _Fluxo(
    chave: 'business_niche',
    emoji: '🎯',
    titulo: 'Novo Nicho',
    sub: 'Playbook, oportunidade e esteira de valor',
    intro: 'Vamos desenhar um nicho de mercado: público específico, dores críticas, tese de valor e solução inicial de IA.',
    passos: [
      _Passo(
        'market_name',
        (_) => '1. Em qual Mercado este Nicho será criado?',
        _Tipo.texto,
        sugestoes: (_) => const [
          'Alimentação e agronegócio',
          'Automotivo',
          'Casa e construção',
          'Educação',
          'Saúde e Bem-Estar',
          'Fitness e Artes Marciais',
        ],
      ),
      _Passo(
        'name',
        (_) => '2. Qual é o Nome ou Título do Nicho?',
        _Tipo.texto,
        sugestoes: (_) => const [
          'Clínicas Odontológicas',
          'Academias e Crossfit',
          'Estética Automotiva',
          'Restaurantes e Bares',
          'Advocacia Trabalhista',
        ],
      ),
      _Passo(
        'description',
        (r) => '3. Descrição ou recorte do nicho ${r['name']}:',
        _Tipo.texto,
        sugestoes: (_) => const [
          'Operações comerciais que recebem alto volume de leads no WhatsApp.',
          'Negócios locais com forte dependência de agendamentos e alto no-show.',
          'Prestadores de serviço que perdem oportunidades fora do horário comercial.',
        ],
      ),
      _Passo(
        'dor',
        (_) => '4. Qual é a principal Dor ou Tese de Valor deste nicho?',
        _Tipo.texto,
        sugestoes: (_) => const [
          'Perdem vendas e agendamentos por demora no primeiro contato e falta de follow-up.',
          'Alto índice de faltas na agenda sem confirmação ativa ou encaixe inteligente.',
          'Dificuldade de reter e reativar clientes inativos de forma contínua.',
        ],
      ),
      _Passo(
        'solucao',
        (_) => '5. O que será vendido ou oferecido (Solução Inicial)?',
        _Tipo.texto,
        sugestoes: (_) => const [
          'Infraestrutura comercial de IA para atendimento imediato e agendamento automático.',
          'Agente de IA para confirmação de presença, recuperação de no-show e pós-venda.',
          'Sistema automatizado de retenção e reativação de clientes inativos.',
        ],
      ),
    ],
    resumo: (r) => [
      '🌐 Mercado: ${r['market_name']}',
      '🎯 Nicho: ${r['name']}',
      if ((r['description'] as String? ?? '').isNotEmpty) 'Contexto: ${r['description']}',
      if ((r['dor'] as String? ?? '').isNotEmpty) 'Dor / Tese: ${r['dor']}',
      if ((r['solucao'] as String? ?? '').isNotEmpty) 'Solução: ${r['solucao']}',
    ],
    criar: (ref, r) async {
      final repo = ref.read(marketRepositoryProvider);
      final marketsData = await repo.list();
      final markets = companyRows(marketsData['markets']);
      final targetInput = (r['market_name'] as String? ?? '').trim().toLowerCase();

      CompanyRow? targetMarket;
      if (targetInput.isNotEmpty) {
        targetMarket = markets.where((m) {
          final id = '${m['id']}'.toLowerCase();
          final name = '${m['name']}'.toLowerCase();
          return id == targetInput || name == targetInput || name.contains(targetInput);
        }).firstOrNull;
      }
      targetMarket ??= markets.firstOrNull;

      final name = (r['name'] as String? ?? 'Novo Nicho').trim();
      final desc = (r['description'] as String? ?? '').trim();
      final dor = (r['dor'] as String? ?? '').trim();
      final solucao = (r['solucao'] as String? ?? '').trim();

      if (targetMarket != null) {
        final details = companyRow(targetMarket['details']);
        final structured = MarketStructuredData.fromDetails(details);

        final newNiche = MarketNiche(
          id: 'niche_${DateTime.now().microsecondsSinceEpoch}',
          name: name,
          description: desc,
          opportunity: MarketNicheOpportunity(
            thesis: dor,
          ),
          solution: MarketNicheSolution(
            whatToSell: solucao,
          ),
          account: const MarketNicheAccount(),
        );

        final updatedStructured = structured.copyWith(
          niches: [...structured.niches, newNiche],
        );

        final updatedDetails = Map<String, dynamic>.from(details);
        updatedDetails.addAll(updatedStructured.toDetailsFields());

        await repo.save({
          'id': targetMarket['id'],
          'revision': targetMarket['revision'],
          'name': targetMarket['name'],
          'details': updatedDetails,
          'status': targetMarket['status'] ?? 'ativo',
        });
        ref.invalidate(businessMarketsProvider);
      }

      return _Resultado(
        '🎯 Nicho "$name" cadastrado com sucesso no mercado "${targetMarket?['name'] ?? 'selecionado'}"!',
        rota: '/alinhamento/business?aba=8',
        rotuloRota: 'Ver Mercados e Nichos',
      );
    },
  );
  map['iptv_cliente'] = _Fluxo(
    chave: 'iptv_cliente',
    emoji: '📺',
    titulo: 'Novo Cliente IPTV',
    sub: 'Cadastro de assinatura ou teste',
    intro: 'Vamos cadastrar um novo cliente ou teste IPTV com login, senha, app e vencimento.',
    passos: [
      _Passo('nome', (_) => 'Qual é o nome do cliente?', _Tipo.texto),
      _Passo('whatsapp', (_) => 'Qual é o WhatsApp do cliente?', _Tipo.texto, opcional: true),
      _Passo('usuarioPainel', (_) => 'Qual é o Login no painel?', _Tipo.texto, opcional: true),
      _Passo('senhaPainel', (_) => 'Qual é a Senha no painel?', _Tipo.texto, opcional: true),
      _Passo(
        'appDispositivo',
        (_) => 'Qual App / Dispositivo ele vai usar?',
        _Tipo.texto,
        sugestoes: (_) => const [
          'IPTV Smarters',
          'XCIPTV',
          'IBO Player',
          'DuplexPlay',
          'SmartOne',
          'ConectaPlay',
          'TiviMate',
        ],
      ),
      _Passo(
        'planoNome',
        (_) => 'Qual é o plano?',
        _Tipo.texto,
        sugestoes: (_) => const ['Mensal', 'Trimestral', 'Semestral', 'Anual', 'Teste 24h'],
      ),
      _Passo(
        'valorMensal',
        (_) => 'Qual o valor cobrado (em R\$)?',
        _Tipo.numero,
        sugestoes: (_) => const ['30', '35', '40', '80', '150'],
      ),
      _Passo(
        'telas',
        (_) => 'Quantas telas?',
        _Tipo.numero,
        sugestoes: (_) => const ['1', '2', '3'],
      ),
      _Passo(
        'status',
        (_) => 'Qual o status inicial?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('ativo', 'Ativo'),
          _Opcao('teste', 'Teste'),
        ],
      ),
      _Passo('observacoes', (_) => 'Alguma observação (MAC, DNS, servidor)?', _Tipo.texto, opcional: true),
    ],
    resumo: (r) => [
      '📺 ${r['nome']} (${r['planoNome'] ?? 'Mensal'})',
      'App: ${r['appDispositivo'] ?? 'IPTV Smarters'} · ${r['telas'] ?? 1} tela(s)',
      'Valor: R\$ ${r['valorMensal'] ?? 0} · Status: ${r['status'] ?? 'ativo'}',
      if ('${r['usuarioPainel'] ?? ''}'.isNotEmpty) 'Login: ${r['usuarioPainel']}',
    ],
    criar: (ref, r) async {
      final status = '${r['status'] ?? 'ativo'}';
      final dias = status == 'teste' ? 1 : 30;
      final venc = DateTime.now().add(Duration(days: dias)).toIso8601String().substring(0, 10);
      final valor = double.tryParse('${r['valorMensal'] ?? 0}'.replaceAll(',', '.')) ?? 0;
      final telas = int.tryParse('${r['telas'] ?? 1}') ?? 1;
      await ref.read(alinhamentoRepositoryProvider).saveIptvCliente({
        'nome': '${r['nome'] ?? ''}'.trim(),
        'whatsapp': '${r['whatsapp'] ?? ''}'.trim(),
        'usuarioPainel': '${r['usuarioPainel'] ?? ''}'.trim(),
        'senhaPainel': '${r['senhaPainel'] ?? ''}'.trim(),
        'appDispositivo': '${r['appDispositivo'] ?? 'IPTV Smarters'}'.trim(),
        'planoNome': '${r['planoNome'] ?? 'Mensal'}'.trim(),
        'telas': telas,
        'valorMensal': valor,
        'custoCreditos': 1,
        'dataVencimento': venc,
        'status': status,
        'observacoes': '${r['observacoes'] ?? ''}'.trim(),
      });
      ref.invalidate(iptvDashboardProvider);
      return _Resultado(
        '📺 Cliente "${r['nome']}" cadastrado no IPTV!',
        rota: '/alinhamento/business/iptv/clientes',
        rotuloRota: 'Ver Clientes IPTV',
      );
    },
  );
  map['iptv'] = map['iptv_cliente']!;
  map['mercado'] = map['business_market']!;
  map['nicho'] = map['business_niche']!;
  return map;
}
