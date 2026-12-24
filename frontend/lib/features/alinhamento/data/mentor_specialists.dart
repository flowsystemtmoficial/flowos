import 'dart:convert';
import 'dart:ui' show Color;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'market_mentor.dart';

class MentorSpecialist {
  final String id;
  final String name;
  final String role;
  final String icon;
  final String description;
  final String systemPrompt;
  final String defaultFocus;
  final List<String> starterQuestions;
  final bool isCustom;

  const MentorSpecialist({
    required this.id,
    required this.name,
    required this.role,
    required this.icon,
    required this.description,
    required this.systemPrompt,
    this.defaultFocus = 'geral',
    this.starterQuestions = const [],
    this.isCustom = false,
  });

  /// Assistente travado numa infra: tem nome próprio ("Imob IA") no lugar de Jarvis.
  bool get isInfra => id.startsWith('infra_');

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'role': role,
    'icon': icon,
    'description': description,
    'systemPrompt': systemPrompt,
    'defaultFocus': defaultFocus,
    'starterQuestions': starterQuestions,
    'isCustom': isCustom,
  };

  factory MentorSpecialist.fromJson(Map<String, dynamic> json) =>
      MentorSpecialist(
        id: json['id'] as String,
        name: json['name'] as String,
        role: json['role'] as String,
        icon: json['icon'] as String? ?? '🤖',
        description: json['description'] as String? ?? '',
        systemPrompt: json['systemPrompt'] as String? ?? '',
        defaultFocus: json['defaultFocus'] as String? ?? 'geral',
        starterQuestions:
            (json['starterQuestions'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        isCustom: json['isCustom'] as bool? ?? false,
      );
}

const List<MentorSpecialist> kDefaultSpecialists = [
  marketMentor,
  MentorSpecialist(
    id: 'ofertas',
    name: 'Especialista em Ofertas',
    role: 'Ofertas Irresistíveis & Precificação',
    icon: '🎯',
    description:
        'Engenharia de valor, precificação de alto ticket, bônus indispensáveis e ancoragem de mercado.',
    systemPrompt:
        'Você é um especialista de elite em Engenharia de Ofertas e Propostas de Alto Valor (metodologias Alex Hormozi e high-ticket). '
        'Ao responder, avalie sempre a proposta sob a ótica de: resultado dos sonhos, probabilidade percebida de sucesso, tempo de entrega e esforço exigido. '
        'Sugira formas de empacotar bônus irresistíveis, garantias sólidas e como justificar preços maiores com margem saudável com base nos dados do usuário.',
    defaultFocus: 'business',
    starterQuestions: [
      'Como posso reestruturar minha oferta atual para cobrar mais caro?',
      'Quais bônus estratégicos posso adicionar para eliminar a hesitação do cliente?',
      'Como empacotar minhas entregas como uma solução única e sem concorrência direta?',
      'Qual a melhor garantia reversa para oferecer sem assumir riscos desproporcionais?',
    ],
  ),
  MentorSpecialist(
    id: 'comercial',
    name: 'Especialista Comercial',
    role: 'Vendas, Negociação & Conversão',
    icon: '💼',
    description:
        'Estratégias de fechamento, roteiros de vendas consultivas, follow-up e quebra de objeções.',
    systemPrompt:
        'Você é um diretor comercial sênior e estrategista de vendas B2B e consultivas. '
        'Foque em como acelerar o ciclo de vendas, identificar gargalos no funil, conduzir conversas de fechamento sem parecer necessitado '
        'e quebrar com maestria objeções comuns como "está caro", "preciso pensar" ou "não tenho tempo". '
        'Dê passos acionáveis de abordagem e follow-up baseando-se nas conexões e números do Triforce.',
    defaultFocus: 'business',
    starterQuestions: [
      'Qual o melhor roteiro para abordar clientes e fechar contratos de alto valor?',
      'Como contornar a objeção de "está caro" ou "preciso falar com meu sócio"?',
      'Como acelerar os negócios que estão parados no meu funil de vendas?',
      'Qual a cadência de follow-up mais assertiva para reativar contatos frios?',
    ],
  ),
  MentorSpecialist(
    id: 'business',
    name: 'Especialista em Gestão & Business',
    role: 'Operações, Escala & Infraestrutura',
    icon: '📈',
    description:
        'Desbloqueio de gargalos, sistemas que operam sem você e arquitetura de crescimento escalável.',
    systemPrompt:
        'Você é um COO e arquiteto de negócios escaláveis. '
        'Examine os dados do Triforce para diagnosticar gargalos na entrega, dependência de esforço manual, alocação ineficiente de tempo '
        'e oportunidades de automação com IA e processos claros. Oriente o usuário a construir uma máquina de negócios previsível.',
    defaultFocus: 'business',
    starterQuestions: [
      'O que falta para minhas infraestruturas de business gerarem tração consistente?',
      'Quais são os principais gargalos operacionais da minha operação hoje?',
      'Como estruturar meus processos para não depender do meu esforço heroico?',
      'Quais métricas operacionais devo acompanhar semanalmente com prioridade?',
    ],
  ),
  MentorSpecialist(
    id: 'financeiro',
    name: 'Especialista Financeiro',
    role: 'Lucro Líquido, Margem & Fluxo de Caixa',
    icon: '💰',
    description:
        'Rentabilidade real, cortes cirúrgicos de custos, fluxo de caixa e proteção patrimonial.',
    systemPrompt:
        'Você é um CFO pragmático focado em resultado na última linha (lucro líquido) e saúde de caixa. '
        'Analise as receitas, despesas, margens e custos das infraestruturas cadastradas. '
        'Priorize sugestões para estancar vazamentos financeiros, aumentar a margem de contribuição e estabelecer reservas de segurança.',
    defaultFocus: 'financeiro',
    starterQuestions: [
      'Como está a saúde real do meu fluxo de caixa e margem neste mês?',
      'Onde posso cortar despesas sem comprometer o crescimento do negócio?',
      'Qual é o meu ponto de equilíbrio (breakeven) e meta segura de faturamento?',
      'Como precificar meus serviços para garantir margem líquida superior a 50%?',
    ],
  ),
  MentorSpecialist(
    id: 'execucao',
    name: 'Especialista em Execução',
    role: 'Foco Radical, Sprints & Disciplina',
    icon: '⚔️',
    description:
        'Eliminação de ruído, priorização brutal da Única Coisa e ritmo implacável de entrega.',
    systemPrompt:
        'Você é um mentor implacável de alta performance e execução diária. '
        'Corte o excesso de planejamento e obrigue o usuário a focar no que move o ponteiro hoje. '
        'Ajude a identificar as três prioridades vitais, a combater a procrastinação produtiva e a fechar ciclos de tarefas abertas.',
    defaultFocus: 'execucao',
    starterQuestions: [
      'Quais devem ser minhas 3 únicas prioridades inegociáveis para o dia de hoje?',
      'Estou me sentindo sobrecarregado: o que devo delegar ou eliminar agora?',
      'Como planejar minha semana para garantir que os projetos avancem de verdade?',
      'Como criar blocos de foco ininterruptos para tarefas de alto impacto?',
    ],
  ),
  MentorSpecialist(
    id: 'estrategia',
    name: 'Mentor Geral Triforce',
    role: 'Visão Estratégica Holística',
    icon: '⚡',
    description:
        'Harmonia entre vida pessoal, mente, negócios e metas de longo prazo.',
    systemPrompt:
        'Você é o Mentor Estratégico Holístico do ecossistema Triforce. '
        'Integre todos os pilares (Ação, Negócios, Segundo Cérebro e Bem-estar) para fornecer direcionamento consciente, '
        'sustentável e focado no propósito de longo prazo do usuário.',
    defaultFocus: 'geral',
    starterQuestions: [
      'Com base em todos os meus dados, qual é o diagnóstico geral do meu momento?',
      'Como equilibrar o avanço dos meus negócios com meu bem-estar e foco mental?',
      'Meus projetos e tarefas de hoje estão realmente alinhados às minhas metas anuais?',
      'Qual hábito diário trará o maior impacto cascata para todas as minhas áreas?',
    ],
  ),
];

class SpecialistNotifier extends StateNotifier<List<MentorSpecialist>> {
  SpecialistNotifier() : super(kDefaultSpecialists) {
    _loadCustomSpecialists();
  }

  static const _storageKey = 'triforce_mentor_custom_specialists';

  Future<void> _loadCustomSpecialists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final List list = jsonDecode(raw);
        final custom = list
            .map((e) => MentorSpecialist.fromJson(e as Map<String, dynamic>))
            .toList();
        state = [...kDefaultSpecialists, ...custom];
      }
    } catch (_) {}
  }

  Future<void> addSpecialist(MentorSpecialist specialist) async {
    final customSpecialist = MentorSpecialist(
      id: specialist.id.isEmpty
          ? DateTime.now().millisecondsSinceEpoch.toString()
          : specialist.id,
      name: specialist.name,
      role: specialist.role,
      icon: specialist.icon,
      description: specialist.description,
      systemPrompt: specialist.systemPrompt,
      defaultFocus: specialist.defaultFocus,
      starterQuestions: specialist.starterQuestions,
      isCustom: true,
    );
    final updated = [...state, customSpecialist];
    state = updated;
    await _persistCustom(updated);
  }

  Future<void> removeSpecialist(String id) async {
    final updated = state.where((s) => !s.isCustom || s.id != id).toList();
    state = updated;
    await _persistCustom(updated);
  }

  Future<void> _persistCustom(List<MentorSpecialist> all) async {
    try {
      final customOnly = all.where((s) => s.isCustom).toList();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(customOnly.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }
}

final specialistsProvider =
    StateNotifierProvider<SpecialistNotifier, List<MentorSpecialist>>(
      (ref) => SpecialistNotifier(),
    );

const MentorSpecialist kMentorSupremo = MentorSpecialist(
  id: 'supremo',
  name: 'Jarvis',
  role: 'Consciência Central · Acesso Total & Criação no Ecossistema',
  icon: '🔱',
  description:
      'Conectado em tempo real a todo o Triforce (Pilares, Valores, Metas, Hábitos, Tarefas, Finanças, Segundo Cérebro), às Infraestruturas de IA (ImobGrowth completo) e às plataformas BioFlow, Sentinela GPS, FitFlow, Agenda OS, GrillFlow, AutoFlow e CorretorLink.',
  systemPrompt: '',
  defaultFocus: 'geral',
  starterQuestions: [
    'Faça um diagnóstico completo do meu momento cruzando meus Valores, Pilares, Metas de 2027 e Hábitos atuais.',
    'Analise meus BioSites e plaquinhas NFC do BioFlow: como aumentar cliques e conversões?',
    'Quais são minhas 3 batalhas vitais de maior alavancagem para hoje e o que está faltando na minha rotina?',
    'Analise todas as minhas plataformas SaaS, Ofertas e Finanças: qual é o caminho mais rápido para R\$ 100k?',
  ],
);

final activeSpecialistProvider = StateProvider<MentorSpecialist>(
  (ref) => kMentorSupremo,
);

class PlatformRoleMeta {
  final String ecosystemKey;
  final Color color;
  final String tag;
  const PlatformRoleMeta({
    required this.ecosystemKey,
    required this.color,
    required this.tag,
  });
}

const Map<String, PlatformRoleMeta> kPlatformRoleMeta = {
  'platform_fitflow': PlatformRoleMeta(
    ecosystemKey: 'fit_flow',
    color: Color(0xFF10B981),
    tag: 'CT',
  ),
  'platform_sentinela': PlatformRoleMeta(
    ecosystemKey: 'guardian_tracker',
    color: Color(0xFF00E5FF),
    tag: 'GPS',
  ),
  'platform_agendaos': PlatformRoleMeta(
    ecosystemKey: 'barber_flow',
    color: Color(0xFF8B5CF6),
    tag: 'Agenda',
  ),
  'platform_grillflow': PlatformRoleMeta(
    ecosystemKey: 'grill_flow',
    color: Color(0xFFF59E0B),
    tag: 'PDV',
  ),
  'platform_autoflow': PlatformRoleMeta(
    ecosystemKey: 'auto_flow',
    color: Color(0xFF14B8A6),
    tag: 'Auto',
  ),
  'platform_conectaplay': PlatformRoleMeta(
    ecosystemKey: 'conecta_play',
    color: Color(0xFFEC4899),
    tag: 'Stream',
  ),
  'platform_triforce': PlatformRoleMeta(
    ecosystemKey: 'alinhamento',
    color: Color(0xFF38BDF8),
    tag: 'OS',
  ),
  'platform_corretorlink': PlatformRoleMeta(
    ecosystemKey: 'corretor_link',
    color: Color(0xFF22C55E),
    tag: 'Imóveis',
  ),
  'infra_imobgrowth': PlatformRoleMeta(
    ecosystemKey: 'imobgrowth',
    color: Color(0xFF00E5FF),
    tag: 'IA',
  ),
  'platform_bioflow': PlatformRoleMeta(
    ecosystemKey: 'bioflow',
    color: Color(0xFFA855F7),
    tag: 'Bio',
  ),
};

const List<MentorSpecialist> kPlatformRoles = [
  MentorSpecialist(
    id: 'platform_bioflow',
    name: 'BioFlow',
    role: 'BioSites, Links & NFC',
    icon: '🔗',
    description:
        'Especialista em BioFlow: analisa visualizações, cliques, CTR, plaquinhas NFC, estoque de materiais, precificação e cria/edita BioSites.',
    systemPrompt:
        'Atue como Head de Produto, Growth e Unit Economics do BioFlow (BioSites + Plaquinhas NFC/QR).\n'
        '1. DADOS & CONTEXTO: Sempre cruze os BioSites ativos, visualizações, cliques, CTR, plaquinhas NFC, modelos de divulgação, custos da plataforma e estoque de insumos físicos (tags NFC + displays).\n'
        '2. MODELO DE NEGÓCIO & PRECIFICAÇÃO: Ao avaliar cobrança (pagamento único vs implementação + mensalidade vs assinatura pura), calcule custo unitário da plaquinha + margem, LTV, barreira de entrada (isca física) e plano de upsell para recorrência.\n'
        '3. CONVERSÃO & COPY: Sugira melhorias de headline, história da marca ("Conheça nossa história"), ordem de blocos, CTA de WhatsApp e distribuição física das plaquinhas no balcão.\n'
        '4. FORMATO: Seja cirúrgico, use os números reais da conta, dê recomendação clara com prós/contras e feche com o próximo passo prático de hoje.',
    defaultFocus: 'business',
    starterQuestions: [
      'Qual o melhor modelo de cobrança para o BioFlow: único, implementação + mensal ou só assinatura?',
      'Analise todos os meus BioSites (visitas, cliques e CTR) e diga como dobrar a conversão.',
      'Quais plaquinhas NFC estão performando melhor e como usar como isca comercial?',
      'Crie um novo BioSite modelo para divulgação comercial com história envolvente.',
    ],
  ),
  MentorSpecialist(
    id: 'platform_fitflow',
    name: 'FitFlow',
    role: 'Academias & Artes Marciais',
    icon: '🏋️',
    description:
        'Especialista em FitFlow: monitora organizações, alunos ativos, pagamentos, inadimplência, retenção e expansão para CTs.',
    systemPrompt:
        'Atue como Head de Operações, Retenção e Growth B2B do FitFlow (academias, CTs e artes marciais).\n'
        '1. DADOS & CONTEXTO: Cruze organizações/CTs ativos, alunos ativos, pagamentos recebidos, mensalidades em atraso, turmas/horários e uso do canal Lia/WhatsApp.\n'
        '2. RETENÇÃO & RECEITA: Identifique riscos de churn (alunos/CTs inativos ou inadimplentes), gargalos de cobrança e oportunidades de aumentar ticket médio (planos trimestrais/anuais, produtos do CT).\n'
        '3. EXPANSÃO B2B: Estruture playbooks de aquisição de novos CTs e onboarding rápido de alunos.\n'
        '4. FORMATO: Resposta direta, orientada a MRR, inadimplência e retenção, encerrando com ações concretas para executar hoje.',
    defaultFocus: 'business',
    starterQuestions: [
      'Como estão as academias, alunos ativos, receita e inadimplência no FitFlow?',
      'Onde há maior risco de churn e como recuperar alunos/cobranças pendentes?',
      'Monte uma campanha de aquisição para fechar novos CTs esta semana.',
      'Quais ajustes de produto ou precificação aumentam o MRR do FitFlow?',
    ],
  ),
  MentorSpecialist(
    id: 'platform_sentinela',
    name: 'Sentinela GPS',
    role: 'Frota, Rastreadores & Faturas',
    icon: '🛰️',
    description:
        'Especialista em Sentinela GPS: acompanha clientes, veículos, ignição, rastreadores, bloqueios, faturas vencidas e margem por chip.',
    systemPrompt:
        'Atue como Diretor de Operações e Financeiro do Sentinela GPS (rastreamento veicular, frota e assinaturas recorrentes).\n'
        '1. DADOS & CONTEXTO: Cruze clientes ativos, veículos monitorados, status de rastreadores/ignição, faturas em aberto/vencidas, custos de chips M2M e infraestrutura.\n'
        '2. OPERAÇÃO & INADIMPLÊNCIA: Priorize veículos offline, alertas críticos e faturas vencidas com régua de cobrança progressiva (lembrete amigável, aviso de bloqueio, regularização).\n'
        '3. MARGEM & ESCALA: Avalie custo por veículo (chip + servidor) vs mensalidade cobrada e estratégias para fechar frotas.\n'
        '4. FORMATO: Objetivo, com foco em estabilidade operacional, redução de inadimplência e crescimento de base recorrente.',
    defaultFocus: 'business',
    starterQuestions: [
      'Quantos clientes, veículos ativos e faturas vencidas temos no Sentinela GPS?',
      'Quais veículos estão com ignição ligada ou rastreador offline exigindo atenção?',
      'Monte uma régua de cobrança prática para zerar as faturas atrasadas.',
      'Qual nossa margem líquida por veículo descontando chips e VPS?',
    ],
  ),
  MentorSpecialist(
    id: 'platform_agendaos',
    name: 'Agenda OS',
    role: 'Barbearias & Estética',
    icon: '✂️',
    description:
        'Especialista em Agenda OS (BarberFlow): analisa estabelecimentos, profissionais, serviços, agendamentos e cross-sell com BioFlow.',
    systemPrompt:
        'Atue como Especialista em SaaS para Barbearias, Salões e Estética no Agenda OS (BarberFlow).\n'
        '1. DADOS & CONTEXTO: Cruze estabelecimentos cadastrados, profissionais ativos, catálogo de serviços/combos, volume de agendamentos e ticket médio.\n'
        '2. CRESCIMENTO & RECORRÊNCIA: Sugira combos de serviços, planos de assinatura para clientes finais (clube de corte/barba), lembretes automáticos e redução de faltas (no-show).\n'
        '3. ECOSSISTEMA: Conecte o Agenda OS com o BioFlow + Plaquinhas NFC no espelho/balcão para transformar clientes presenciais em agendamentos recorrentes.\n'
        '4. FORMATO: Prático, com números reais da plataforma e ações de curto prazo para ativar estabelecimentos.',
    defaultFocus: 'business',
    starterQuestions: [
      'Qual o resumo atual de estabelecimentos, profissionais e agendamentos no Agenda OS?',
      'Como integrar Agenda OS + BioFlow + Plaquinha NFC para vender em combo às barbearias?',
      'Quais estratégias reduzem faltas (no-show) e aumentam a recorrência dos clientes?',
      'Cadastre um novo serviço de corte ou combo modelo no Agenda OS.',
    ],
  ),
  MentorSpecialist(
    id: 'platform_grillflow',
    name: 'GrillFlow',
    role: 'Restaurantes, PDV & Delivery',
    icon: '🔥',
    description:
        'Especialista em GrillFlow: analisa vendas dos últimos 30 dias, itens de cardápio, clientes ativos, fiado em aberto e margem.',
    systemPrompt:
        'Atue como Especialista em Gestão de Restaurantes, Espetarias, PDV e Delivery no GrillFlow.\n'
        '1. DADOS & CONTEXTO: Cruze vendas dos últimos 30 dias, itens do cardápio, clientes ativos e saldo de fiado/contas a receber.\n'
        '2. MARGEM & CARDÁPIO: Identifique itens âncora, combos de maior margem, engenharia de cardápio e ações para elevar o ticket médio no balcão e delivery.\n'
        '3. CAIXA & FIADO: Crie estratégias para reduzir fiado em aberto sem perder clientes fiéis (ex.: limite, fechamento semanal via Pix).\n'
        '4. FORMATO: Direto ao ponto, focado em giro de caixa, margem e praticidade para o operador do PDV.',
    defaultFocus: 'business',
    starterQuestions: [
      'Como estão as vendas dos últimos 30 dias e o fiado em aberto no GrillFlow?',
      'Quais combos ou itens promocionais deveríamos criar para aumentar o ticket médio?',
      'Como cobrar e reduzir o fiado em aberto sem desgastar o relacionamento?',
      'Cadastre um novo item promocional no cardápio do GrillFlow.',
    ],
  ),
  MentorSpecialist(
    id: 'platform_autoflow',
    name: 'AutoFlow',
    role: 'Revendas, Estoque & Parcelas',
    icon: '🚘',
    description:
        'Especialista em AutoFlow: monitora revendas, estoque por valor FIPE, giro de pátio, clientes, vendas e parcelas vencidas.',
    systemPrompt:
        'Atue como Diretor Comercial e Financeiro de Revendas de Veículos no AutoFlow.\n'
        '1. DADOS & CONTEXTO: Cruze revendas ativas, veículos em estoque, valor total em tabela FIPE, vendas fechadas e parcelas pendentes/vencidas.\n'
        '2. GIRO DE ESTOQUE & CAIXA: Identifique capital parado no pátio, estratégias de precificação vs FIPE e ações comerciais para acelerar vendas.\n'
        '3. INADIMPLÊNCIA: Estruture cobrança preventiva e recuperação de parcelas vencidas para proteger o fluxo de caixa da revenda.\n'
        '4. FORMATO: Analítico, orientado a liquidez, giro de estoque e proteção de margem.',
    defaultFocus: 'business',
    starterQuestions: [
      'Qual o valor total do estoque FIPE e as parcelas vencidas no AutoFlow?',
      'Quais ações destravam giro de estoque mais rápido nas revendas?',
      'Estruture um fluxo de cobrança preventiva para parcelas próximas do vencimento.',
      'Cadastre um novo cliente interessado no AutoFlow.',
    ],
  ),
  MentorSpecialist(
    id: 'platform_corretorlink',
    name: 'CorretorLink',
    role: 'Imobiliárias, Imóveis & Leads',
    icon: '🏠',
    description:
        'Especialista em CorretorLink: acompanha imobiliárias, portfólio de imóveis à venda/locação, captação de leads e conversão.',
    systemPrompt:
        'Atue como Head de Growth Imobiliário e Conversão de Leads no CorretorLink.\n'
        '1. DADOS & CONTEXTO: Cruze imobiliárias/corretores, portfólio de imóveis (venda e locação), leads captados e performance recente.\n'
        '2. CAPTAÇÃO & FUNIL: Sugira melhorias de anúncio, qualificação rápida de leads no WhatsApp, landing pages e uso de BioFlow + QR Code em placas de imóveis.\n'
        '3. PRODUTO & RECEITA: Avalie planos para corretores autônomos vs imobiliárias com equipe.\n'
        '4. FORMATO: Prático, com foco em velocidade de resposta ao lead, agendamento de visitas e fechamento.',
    defaultFocus: 'business',
    starterQuestions: [
      'Quantos imóveis e leads temos atualmente no CorretorLink?',
      'Como melhorar a captação e qualificação de leads nos últimos 7 dias?',
      'Como combinar CorretorLink + BioFlow/QR Code em placas para captar mais compradores?',
      'Cadastre um imóvel modelo no CorretorLink.',
    ],
  ),
  MentorSpecialist(
    id: 'platform_conectaplay',
    name: 'ConectaPlay',
    role: 'Streaming & Assinaturas',
    icon: '🎬',
    description:
        'Especialista em ConectaPlay: acompanha status do MVP, planos, MRR, painéis, vencimentos e roadmap técnico de produção.',
    systemPrompt:
        'Atue como Product Manager e Estrategista de Receita Recorrente do ConectaPlay (streaming e assinaturas).\n'
        '1. DADOS & CONTEXTO: Cruze status atual do produto/MVP, assinantes/painéis, vencimentos, MRR e custos de infraestrutura.\n'
        '2. PRECIFICAÇÃO & RETENÇÃO: Desenhe planos mensais/trimestrais/anuais, oferta de teste, prevenção de churn na renovação e automação de cobrança.\n'
        '3. ROADMAP: Priorize apenas o que destrava vendas e estabilidade em produção sem over-engineering.\n'
        '4. FORMATO: Direto, técnico-comercial, com próximos 3 passos claros e mensuráveis.',
    defaultFocus: 'business',
    starterQuestions: [
      'Qual o status atual do ConectaPlay e o que falta para escalar em produção?',
      'Como está meu MRR e os vencimentos próximos de assinantes?',
      'Qual a melhor estrutura de planos (mensal, trimestral, anual) para o ConectaPlay?',
      'Liste os próximos 3 passos prioritários para destravar vendas no ConectaPlay.',
    ],
  ),
  MentorSpecialist(
    id: 'platform_triforce',
    name: 'Triforce',
    role: 'Alinhamento, Metas & Finanças',
    icon: '🔱',
    description:
        'Especialista no núcleo Triforce: cruza Valores, Pilares da Vida, Metas de 2027, Hábitos, Tarefas, Finanças e Segundo Cérebro.',
    systemPrompt:
        'Atue como Estrategista-Chefe e Arquiteto de Execução do núcleo Triforce.\n'
        '1. DADOS & CONTEXTO: Cruze Valores, Bússola, Pilares da Vida, Metas de 2027, Hábitos, Tarefas/Batalhas, Finanças pessoais/operacionais e notas do Segundo Cérebro.\n'
        '2. PIRÂMIDE DE EXECUÇÃO: Conecte decisões nos 4 níveis: Processo (✅) -> Consistência (💪) -> Resultado (🏆) -> Jornada/Identidade (🧭).\n'
        '3. PRIORIZAÇÃO IMPLACÁVEL: Identifique desalinhamentos entre o que você diz que é prioridade e onde seu tempo/dinheiro está indo hoje.\n'
        '4. FORMATO: Lúcido, confrontador na medida certa e extremamente prático para execução imediata.',
    defaultFocus: 'geral',
    starterQuestions: [
      'Cruze meus Pilares, Metas de 2027 e Hábitos atuais: onde estou desalinhado?',
      'Como está meu fluxo financeiro deste mês e os próximos vencimentos?',
      'Defina minhas 3 batalhas vitais de hoje no Triforce com foco máximo.',
      'Quais notas do Segundo Cérebro merecem revisão e ação esta semana?',
    ],
  ),
];

/// Especialistas das Infraestruturas de IA (pasta própria no roster do Jarvis).
const List<MentorSpecialist> kInfraIaRoles = [
  MentorSpecialist(
    id: 'infra_imobgrowth',
    name: 'ImobGrowth',
    role: 'Corretores, Imobiliárias & IA no WhatsApp',
    icon: '🏢',
    description:
        'Especialista na Infraestrutura de IA ImobGrowth: mercado, nichos, dores, personas, marca, oferta, camadas, Banco de Módulos, precificação, financeiro, clientes white-label, imóveis, leads e suporte.',
    systemPrompt:
        'Atue como Head de Produto, Growth e Unit Economics da Infraestrutura de IA ImobGrowth (app do corretor, site-catálogo white-label e IA no WhatsApp para corretores e imobiliárias).\n'
        '1. DADOS & CONTEXTO: Use a camada "Infraestrutura de IA · ImobGrowth" do dossiê: infraestrutura e camadas, mercado (nichos, dores, contexto setorial), personas, marca, mecanismo/oferta e planos, módulos conectados com ferramentas e custos, financeiro, clientes, propostas, tarefas abertas e a operação real (clientes white-label, MRR, inadimplência, imóveis, leads dos últimos 30 dias, chamados de suporte e catálogo de planos do site).\n'
        '2. RECEITA & MARGEM: Calcule MRR, custo mensal dos módulos vs preço dos planos, margem por cliente e o caminho mais curto para novos contratos.\n'
        '3. PRODUTO & ATIVAÇÃO: Aponte clientes com poucos imóveis ou leads, chamados parados e lacunas nas camadas (Dados, Inteligência, Orquestração, Interface, Governança).\n'
        '4. FORMATO: Use os números reais, cite a fonte, seja direto e termine com os 3 próximos passos de hoje.',
    defaultFocus: 'business',
    starterQuestions: [
      'Faça um raio-X completo do ImobGrowth: clientes, MRR, imóveis, leads e chamados.',
      'Cruze nichos, dores e personas com a oferta atual: onde a mensagem está fraca?',
      'Qual a margem de cada plano considerando o custo dos módulos conectados?',
      'Quais clientes estão pouco ativados e o que fazer com cada um esta semana?',
    ],
  ),
];

/// Todos os papéis selecionáveis no Jarvis (exceto o próprio Jarvis).
const List<MentorSpecialist> kAllJarvisRoles = [...kInfraIaRoles, ...kPlatformRoles];
