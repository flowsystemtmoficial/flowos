import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/config/dynamic_config_service.dart' show ecosystemNamesProvider;
import 'alinhamento_theme.dart';
import 'infra_workspace_config.dart';

/// Item de tela pesquisável do ecossistema Triforce.
/// Busca, palavras-chave e descrição das telas de infra que pedem mais que o nome.
const _kBuscaPorTela = <InfraScreen, (List<String>, String)>{
  InfraScreen.estrategia: (
    ['estrategia', 'objetivos', 'metas', 'projetos alvo', 'odisseia', 'trimestre'],
    'Objetivos, metas e Projetos Alvo de todas as Odisseias desta infraestrutura',
  ),
  InfraScreen.funilVendas: (
    ['funil', 'vendas', 'webinario', 'renovacao', 'lead', 'low ticket', 'prospeccao', 'aplicacao'],
    'Funis de venda desta infraestrutura, com meta reversa, gargalo e tarefas',
  ),
  InfraScreen.concorrentes: (
    ['concorrencia', 'competidores', 'precos', 'prints'],
    'Mapeamento dos concorrentes: planos, funcionalidades, marketing, reclamações e prints',
  ),
};

/// Catálogo completo: as telas escritas à mão em [triforceScreens] mais uma entrada por tela de cada
/// infra que ainda não tenha a sua. Telas de infra oculta ficam de fora.
final List<TriforceScreenItem> _catalogo = () {
  final rotas = {for (final item in triforceScreens) item.route};
  final ocultas = [for (final c in InfraWorkspaceConfig.all) if (c.oculta) '${c.basePath}/'];
  return [
    ...triforceScreens,
    for (final c in InfraWorkspaceConfig.generated)
      for (final s in c.screens)
        if (!rotas.contains(c.screenPath(s)))
          TriforceScreenItem(
            title: '${c.label} · ${c.screenLabel(s)}',
            route: c.screenPath(s),
            category: 'Operação',
            icon: s.icon,
            color: c.accent,
            keywords: [c.key, c.screenLabel(s).toLowerCase(), s.label.toLowerCase(), s.seg, ...?_kBuscaPorTela[s]?.$1],
            description: _kBuscaPorTela[s]?.$2 ?? '${s.label} da infraestrutura ${c.label}',
          ),
  ].where((item) => !ocultas.any(item.route.startsWith)).toList();
}();

class TriforceScreenItem {
  final String title;
  final String route;
  final String category;
  final IconData icon;
  final Color color;
  final List<String> keywords;
  final String? description;

  const TriforceScreenItem({
    required this.title,
    required this.route,
    required this.category,
    required this.icon,
    required this.color,
    this.keywords = const [],
    this.description,
  });
}

/// Catálogo completo de todas as telas do ecossistema Triforce.
const triforceScreens = <TriforceScreenItem>[
  // ── CENTRAL ──
  TriforceScreenItem(
    title: 'Início',
    route: '/alinhamento/inicio',
    category: 'Central',
    icon: Icons.home_rounded,
    color: Color(0xFF8B5CF6),
    keywords: ['home', 'dashboard', 'principal', 'painel', 'comeco'],
    description: 'Painel central do Triforce com jornada, hábitos e métricas',
  ),
  TriforceScreenItem(
    title: 'Jarvis',
    route: '/alinhamento/mentor',
    category: 'Central',
    icon: Icons.auto_awesome_rounded,
    color: Color(0xFFA78BFA),
    keywords: ['mentor', 'ia', 'inteligencia', 'chat', 'tri', 'conselho', 'bot'],
    description: 'Converse com o Mentor Estratégico do Triforce',
  ),
  TriforceScreenItem(
    title: 'Comece Aqui',
    route: '/alinhamento/comece?ver=1',
    category: 'Central',
    icon: Icons.flag_rounded,
    color: Color(0xFFFBBF24),
    keywords: ['comece', 'onboarding', 'guia', 'inicio', 'introducao', 'boas-vindas'],
    description: 'Trilha guiada de ativação e primeiros passos',
  ),
  TriforceScreenItem(
    title: 'Memória',
    route: '/alinhamento/memoria',
    category: 'Central',
    icon: Icons.bookmarks_rounded,
    color: Color(0xFF38BDF8),
    keywords: ['memoria', 'registros', 'historico', 'salvos', 'lembrancas'],
    description: 'Linha do tempo e registros de memória',
  ),

  // ── OPERAÇÃO & ATENDIMENTO ──
  TriforceScreenItem(
    title: 'Atendimento (WhatsApp)',
    route: '/alinhamento/operacao/atendimento',
    category: 'Operação',
    icon: Icons.chat_bubble_outline_rounded,
    color: Color(0xFF25D366),
    keywords: ['whatsapp', 'atendimento', 'mensagens', 'conversas', 'chat', 'operacao', 'suporte', 'clientes'],
    description: 'Central de atendimento e conversas via WhatsApp integrado',
  ),
  TriforceScreenItem(
    title: 'Conectar WhatsApp',
    route: '/alinhamento/operacao/conexao',
    category: 'Operação',
    icon: Icons.qr_code_2_rounded,
    color: Color(0xFF10B981),
    keywords: ['conectar', 'whatsapp', 'qr code', 'pareamento', 'instancia', 'evolution', 'operacao'],
    description: 'Conecte e sincronize seu WhatsApp via QR Code',
  ),
  TriforceScreenItem(
    title: 'Domínios & DNS',
    route: '/alinhamento/operacao/dominios',
    category: 'Operação',
    icon: Icons.language_rounded,
    color: Color(0xFF06B6D4),
    keywords: ['dominios', 'dominio', 'dns', 'ssl', 'vercel', 'registro.br', 'cname', 'renovacao', 'site', 'operacao'],
    description: 'Gerencie domínios, DNS, SSL, projetos vinculados e renovações',
  ),
  TriforceScreenItem(
    title: 'Chips & Linhas',
    route: '/alinhamento/operacao/chips',
    category: 'Operação',
    icon: Icons.sim_card_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['chips', 'chip', 'sim', 'linhas', 'telefone', 'numero', 'operadora', 'vivo', 'claro', 'tim', 'recarga', 'aquecimento', 'iccid'],
    description: 'Controle de chips, operadoras, aquecimento, recargas e dispositivos',
  ),
  TriforceScreenItem(
    title: 'Google Maps',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/extracao-maps',
    category: 'Operação',
    icon: Icons.travel_explore_rounded,
    color: Color(0xFF38BDF8),
    keywords: ['extracao', 'maps', 'google maps', 'leads', 'prospeccao', 'scraper', 'clientes'],
    description: 'Extração de leads comerciais diretamente do Google Maps',
  ),
  TriforceScreenItem(
    title: 'Monitor VPS',
    route: '/alinhamento/operacao/vps',
    category: 'Operação',
    icon: Icons.dns_rounded,
    color: Color(0xFF10B981),
    keywords: ['vps', 'servidor', 'cpu', 'ram', 'disco', 'pm2', 'docker', 'infra', 'api'],
    description: 'Monitoramento em tempo real de CPU, RAM, disco e processos da VPS',
  ),
  TriforceScreenItem(
    title: 'Consumo de API',
    route: '/alinhamento/operacao/consumo-api',
    category: 'Operação',
    icon: Icons.query_stats_rounded,
    color: Color(0xFFA855F7),
    keywords: ['api', 'consumo', 'tokens', 'gemini', 'openai', 'ia', 'jarvis', 'custos', 'logs'],
    description: 'Auditoria de chamadas, tokens e custos de APIs de IA e serviços',
  ),

  // ── INFRAESTRUTURAS DE IA ──
  TriforceScreenItem(
    title: 'Relatórios das Infraestruturas',
    route: '/alinhamento/business/relatorios',
    category: 'Negócio',
    icon: Icons.assignment_outlined,
    color: Color(0xFF34D399),
    keywords: ['relatorio', 'relatorios', 'mensal', 'dados', 'fitflow', 'mercados vinculados', 'receita', 'margem', 'infra'],
    description: 'Relatório mensal, dados do negócio e mercados vinculados de cada infraestrutura',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Relatórios',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/relatorios',
    category: 'Operação',
    icon: Icons.assignment_outlined,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'relatorio', 'mensal', 'dados', 'mercados'],
    description: 'Relatórios da infraestrutura ImobGrowth',
  ),
  TriforceScreenItem(
    title: 'Precificação das Infraestruturas',
    route: '/alinhamento/business/precificacao',
    category: 'Negócio',
    icon: Icons.price_change_outlined,
    color: Color(0xFF34D399),
    keywords: ['precificacao', 'precificar', 'preco', 'setup', 'recorrencia', 'mensalidade', 'performance', 'modelos', 'infra'],
    description: 'Os 4 modelos de monetização aplicados a cada infraestrutura',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Oferta',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/oferta',
    category: 'Operação',
    icon: Icons.diamond_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'mecanismo', 'mecanismo unico', 'oferta', 'ofertas', 'promessa', 'planos'],
    description: 'Mecanismo Único da infraestrutura ImobGrowth e as ofertas vinculadas',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Infraestrutura · Dados',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/dados',
    category: 'Operação',
    icon: Icons.storage_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'infraestrutura', 'camada', 'dados', 'dados'],
    description: 'Camada Dados da infraestrutura ImobGrowth: inventário, plano e módulos',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Infraestrutura · Inteligência',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/inteligencia',
    category: 'Operação',
    icon: Icons.psychology_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'infraestrutura', 'camada', 'inteligencia', 'inteligência'],
    description: 'Camada Inteligência da infraestrutura ImobGrowth: inventário, plano e módulos',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Infraestrutura · Orquestração',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/orquestracao',
    category: 'Operação',
    icon: Icons.account_tree_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'infraestrutura', 'camada', 'orquestracao', 'orquestração'],
    description: 'Camada Orquestração da infraestrutura ImobGrowth: inventário, plano e módulos',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Infraestrutura · Interface',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/interface',
    category: 'Operação',
    icon: Icons.forum_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'infraestrutura', 'camada', 'interface', 'interface'],
    description: 'Camada Interface da infraestrutura ImobGrowth: inventário, plano e módulos',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Infraestrutura · Governança',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/infraestrutura/governanca',
    category: 'Operação',
    icon: Icons.verified_user_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'infraestrutura', 'camada', 'governanca', 'governança'],
    description: 'Camada Governança da infraestrutura ImobGrowth: inventário, plano e módulos',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Manuais',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/manuais',
    category: 'Operação',
    icon: Icons.library_books_outlined,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'manuais', 'vendas', 'roteiro', 'onboarding', 'suporte', 'juridico', 'jurídico', 'lgpd', 'creci'],
    description: 'Roteiro de vendas, onboarding, suporte e checklist jurídico do ImobGrowth',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Marca',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/marca',
    category: 'Operação',
    icon: Icons.palette_outlined,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'marca', 'logo', 'tom de voz', 'identidade', 'branding'],
    description: 'Identidade visual, logo, tom de voz e mensagens do ImobGrowth',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Precificação',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/precificacao',
    category: 'Operação',
    icon: Icons.price_change_outlined,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'precificacao', 'preco', 'setup', 'recorrencia'],
    description: 'Precificação da infraestrutura ImobGrowth (4 modelos)',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Tarefas',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/tarefas',
    category: 'Operação',
    icon: Icons.task_alt_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'tarefas', 'tarefa', 'todo', 'pendencias', 'vitais'],
    description: 'Tarefas Vitais do Triforce vinculadas ao ImobGrowth',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Concorrentes',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/concorrentes',
    category: 'Operação',
    icon: Icons.groups_2_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'concorrentes', 'concorrencia', 'competidores', 'precos', 'prints'],
    description: 'Mapeamento dos concorrentes: planos, funcionalidades, marketing, reclamações e prints',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Mapeamento',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/mapeamento',
    category: 'Operação',
    icon: Icons.map_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'mapeamento', 'visao geral', 'visão geral', 'estrategia', 'estratégia', 'exportar'],
    description: 'Visão estratégica do mercado, concorrentes, nichos, dores e persona, com exportação',
  ),
  TriforceScreenItem(
    title: 'Placar do Dia',
    route: '/alinhamento/operacao/empresa/placar',
    category: 'Operação',
    icon: Icons.local_fire_department_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['placar', 'abordagem', 'abordagens', 'donos', 'meta', 'diaria', 'diária', 'prospeccao'],
    description: 'Donos de negócio abordados hoje, contra a meta do dia',
  ),
  TriforceScreenItem(
    title: 'Empresa · Financeiro',
    route: '/alinhamento/operacao/empresa/financeiro',
    category: 'Operação',
    icon: Icons.account_balance_wallet_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['financeiro', 'empresa', 'lucro', 'porcentagem', 'percentual', 'minha parte', 'mrr', 'custos', 'infra'],
    description: 'Receita, custo e lucro de todas as infras e a sua parte do lucro',
  ),
  TriforceScreenItem(
    title: 'Funil de Vendas',
    route: '/alinhamento/operacao/empresa/funil-de-vendas',
    category: 'Operação',
    icon: Icons.filter_alt_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['funil', 'vendas', 'webinario', 'lancamento', 'captacao', 'renovacao', 'low ticket', 'prospeccao'],
    description: 'Todos os funis de venda, com meta e real por infraestrutura',
  ),
  TriforceScreenItem(
    title: 'Funil de Vendas · Estratégias',
    route: '/alinhamento/operacao/empresa/funil-de-vendas/estrategias',
    category: 'Operação',
    icon: Icons.auto_stories_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['estrategia', 'modelos', 'funil', 'webinario', 'aplicacao direta'],
    description: 'Modelos prontos e estratégias próprias para criar funis',
  ),
  TriforceScreenItem(
    title: 'Posicionamento · Instagram',
    route: '/alinhamento/operacao/empresa/posicionamento/redes-sociais/instagram',
    category: 'Operação',
    icon: Icons.camera_alt_outlined,
    color: Color(0xFFE1306C),
    keywords: ['instagram', 'redes sociais', 'posicionamento', 'seguidores', 'métricas', 'metricas', 'perfil'],
    description: 'Perfil, métricas, publicações e estratégia do Instagram conectado',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Posicionamento',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/posicionamento',
    category: 'Operação',
    icon: Icons.track_changes_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'posicionamento', 'visao geral', 'visão geral', 'marca', 'manuais', 'oferta', 'exportar'],
    description: 'Visão estratégica da marca, manuais e oferta, com exportação',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Mercado',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/mercado',
    category: 'Operação',
    icon: Icons.public_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'mercado', 'imobiliario', 'setor', 'corretores', 'jornada', 'ia'],
    description: 'Mapeamento do mercado imobiliário: contexto do setor e onde a IA entra na jornada',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Nichos',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/nichos',
    category: 'Operação',
    icon: Icons.hub_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'nicho', 'nichos', 'market data', 'money gap', 'niche score', 'gap analysis', 'custos', 'conta'],
    description: 'Nichos do mercado imobiliário: Market Data, Money Gap, Niche Score, Oportunidade, Solução, A conta e Custos',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Dores',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/dores',
    category: 'Operação',
    icon: Icons.healing_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'dores', 'dor', 'money gap', 'oportunidade', 'gap analysis', 'solucao'],
    description: 'Dores por nicho: Money Gap, Oportunidade, Gap Analysis e Solução',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Persona',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/personas',
    category: 'Operação',
    icon: Icons.person_search_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'persona', 'personas', 'corretor', 'imobiliaria', 'decisor', 'cliente ideal', 'icp'],
    description: 'A persona do ImobGrowth: quem é, dores, desejos, como fala e objeções',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Clientes',
    route: '/alinhamento/operacao/clientes',
    category: 'Operação',
    icon: Icons.real_estate_agent_rounded,
    color: Color(0xFF0EA5E9),
    keywords: ['imobgrowth', 'imob', 'corretor', 'imoveis', 'imobiliaria', 'clientes', 'infraestrutura', 'ia', 'catalogo'],
    description: 'Clientes da infraestrutura de IA ImobGrowth: app e site-catálogo de imóveis',
  ),

  // ── PLATAFORMAS SAAS ──
  TriforceScreenItem(
    title: 'Conexões (Infras)',
    route: '/alinhamento/operacao/plataformas/conexoes',
    category: 'Plataformas',
    icon: Icons.cable_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['conexoes', 'infras', 'plataformas', 'saas', 'chaves', 'api', 'integracoes'],
    description: 'Infraestruturas e conexões globais das plataformas SaaS',
  ),
  TriforceScreenItem(
    title: 'FightGrowth App · Usuários',
    route: '/alinhamento/operacao/plataformas/fitflow/usuarios',
    category: 'Plataformas',
    icon: Icons.fitness_center_rounded,
    color: Color(0xFF3B82F6),
    keywords: ['fitflow', 'fightgrowth', 'usuarios', 'academias', 'ct', 'alunos', 'saas'],
    description: 'Gestão de usuários e academias do FitFlow',
  ),
  TriforceScreenItem(
    title: 'FightGrowth App · Planos',
    route: '/alinhamento/operacao/plataformas/fitflow/planos',
    category: 'Plataformas',
    icon: Icons.workspace_premium_outlined,
    color: Color(0xFF3B82F6),
    keywords: ['fitflow', 'fightgrowth', 'planos', 'precos', 'assinatura'],
    description: 'Planos comerciais e precificação do FitFlow',
  ),
  TriforceScreenItem(
    title: 'FightGrowth App · Marca',
    route: '/alinhamento/operacao/plataformas/fitflow/whitelabel',
    category: 'Plataformas',
    icon: Icons.palette_outlined,
    color: Color(0xFF3B82F6),
    keywords: ['fitflow', 'fightgrowth', 'marca', 'logo', 'cores', 'branding', 'video', 'whitelabel', 'white label', 'personalizacao'],
    description: 'Identidade visual, logo e vídeo de abertura do FitFlow',
  ),
  TriforceScreenItem(
    title: 'FightGrowth App · Versões & Distribuição',
    route: '/alinhamento/operacao/plataformas/fitflow/versoes',
    category: 'Plataformas',
    icon: Icons.system_update_rounded,
    color: Color(0xFF10B981),
    keywords: ['fitflow', 'fightgrowth', 'versoes', 'apk', 'ota', 'build', 'android', 'pwa', 'distribuicao'],
    description: 'Builds APK na nuvem, OTA e links de distribuição do FitFlow',
  ),
  TriforceScreenItem(
    title: 'FightGrowth App · Relatórios',
    route: '/alinhamento/operacao/plataformas/fitflow/relatorios',
    category: 'Plataformas',
    icon: Icons.analytics_outlined,
    color: Color(0xFF3B82F6),
    keywords: ['fitflow', 'fightgrowth', 'relatorios', 'metricas', 'saas', 'instalacoes'],
    description: 'Relatórios operacionais e instalações do FitFlow',
  ),
  TriforceScreenItem(
    title: 'FightGrowth App · Financeiro',
    route: '/alinhamento/operacao/plataformas/fitflow/custos',
    category: 'Plataformas',
    icon: Icons.account_balance_wallet_outlined,
    color: Color(0xFF10B981),
    keywords: ['fitflow', 'fightgrowth', 'financeiro', 'custos', 'opex', 'saas'],
    description: 'Custos operacionais e rateio do FitFlow',
  ),
  TriforceScreenItem(
    title: 'Sentinela GPS · Usuários',
    route: '/alinhamento/operacao/plataformas/sentinela/usuarios',
    category: 'Plataformas',
    icon: Icons.gps_fixed_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['sentinela', 'gps', 'usuarios', 'clientes', 'rastreador'],
    description: 'Clientes e usuários do Sentinela GPS',
  ),
  TriforceScreenItem(
    title: 'Sentinela GPS · Rastreadores',
    route: '/alinhamento/operacao/plataformas/sentinela/rastreadores',
    category: 'Plataformas',
    icon: Icons.sensors_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['sentinela', 'rastreadores', 'imei', 'veiculos', 'traccar', 'gt06'],
    description: 'Dispositivos, IMEIs e veículos cadastrados no Sentinela GPS',
  ),
  TriforceScreenItem(
    title: 'Sentinela GPS · Veículos',
    route: '/alinhamento/operacao/plataformas/sentinela/veiculos',
    category: 'Plataformas',
    icon: Icons.directions_car_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['sentinela', 'veiculos', 'frota', 'placa', 'modelo', 'motos', 'carros'],
    description: 'Listagem geral de todos os veículos cadastrados no Sentinela GPS',
  ),
  TriforceScreenItem(
    title: 'Sentinela GPS · Mapa em Tempo Real',
    route: '/alinhamento/operacao/plataformas/sentinela/mapa',
    category: 'Plataformas',
    icon: Icons.map_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['sentinela', 'mapa', 'tempo real', 'localizacao', 'gps'],
    description: 'Visualização ao vivo da frota e veículos no mapa',
  ),
  TriforceScreenItem(
    title: 'Sentinela GPS · Histórico',
    route: '/alinhamento/operacao/plataformas/sentinela/historico',
    category: 'Plataformas',
    icon: Icons.route_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['sentinela', 'historico', 'rotas', 'viagens', 'trajeto'],
    description: 'Histórico de rotas e viagens no Sentinela GPS',
  ),
  TriforceScreenItem(
    title: 'Sentinela GPS · Comandos',
    route: '/alinhamento/operacao/plataformas/sentinela/comandos',
    category: 'Plataformas',
    icon: Icons.terminal_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['sentinela', 'comandos', 'bloqueio', 'desbloqueio', 'imei'],
    description: 'Envio de comandos remotos para rastreadores',
  ),
  TriforceScreenItem(
    title: 'Sentinela GPS · Planos',
    route: '/alinhamento/operacao/plataformas/sentinela/planos',
    category: 'Plataformas',
    icon: Icons.workspace_premium_outlined,
    color: Color(0xFF00E5FF),
    keywords: ['sentinela', 'planos', 'mensalidade', 'rastreamento'],
    description: 'Planos comerciais do Sentinela GPS',
  ),
  TriforceScreenItem(
    title: 'Sentinela GPS · Marca',
    route: '/alinhamento/operacao/plataformas/sentinela/marca',
    category: 'Plataformas',
    icon: Icons.palette_outlined,
    color: Color(0xFF00E5FF),
    keywords: ['sentinela', 'marca', 'logo', 'cores', 'branding'],
    description: 'Personalização visual do Sentinela GPS',
  ),
  TriforceScreenItem(
    title: 'Sentinela GPS · Versões & Distribuição',
    route: '/alinhamento/operacao/plataformas/sentinela/versoes',
    category: 'Plataformas',
    icon: Icons.system_update_rounded,
    color: Color(0xFF10B981),
    keywords: ['sentinela', 'versoes', 'apk', 'ota', 'build', 'android', 'pwa'],
    description: 'Gerar APK na nuvem, OTA e links de distribuição do Sentinela GPS',
  ),
  TriforceScreenItem(
    title: 'Sentinela GPS · Relatórios',
    route: '/alinhamento/operacao/plataformas/sentinela/relatorios',
    category: 'Plataformas',
    icon: Icons.analytics_outlined,
    color: Color(0xFF00E5FF),
    keywords: ['sentinela', 'relatorios', 'metricas', 'saas', 'instalacoes'],
    description: 'Relatórios e métricas operacionais do Sentinela GPS',
  ),
  TriforceScreenItem(
    title: 'Sentinela GPS · Financeiro',
    route: '/alinhamento/operacao/plataformas/sentinela/financeiro',
    category: 'Plataformas',
    icon: Icons.account_balance_wallet_outlined,
    color: Color(0xFF10B981),
    keywords: ['sentinela', 'financeiro', 'custos', 'opex'],
    description: 'Custos operacionais do Sentinela GPS',
  ),
  TriforceScreenItem(
    title: 'AutoGrowth App · Usuários',
    route: '/alinhamento/operacao/plataformas/autoflow/usuarios',
    category: 'Plataformas',
    icon: Icons.directions_car_rounded,
    color: Color(0xFF14B8A6),
    keywords: ['autoflow', 'autogrowth', 'usuarios', 'revendas', 'lojas', 'veiculos'],
    description: 'Usuários e revendas cadastradas no AutoFlow',
  ),
  TriforceScreenItem(
    title: 'AutoGrowth App · Planos',
    route: '/alinhamento/operacao/plataformas/autoflow/planos',
    category: 'Plataformas',
    icon: Icons.workspace_premium_outlined,
    color: Color(0xFF14B8A6),
    keywords: ['autoflow', 'autogrowth', 'planos', 'precos'],
    description: 'Planos comerciais do AutoFlow',
  ),
  TriforceScreenItem(
    title: 'AutoGrowth App · Marca',
    route: '/alinhamento/operacao/plataformas/autoflow/marca',
    category: 'Plataformas',
    icon: Icons.palette_outlined,
    color: Color(0xFF14B8A6),
    keywords: ['autoflow', 'autogrowth', 'marca', 'logo', 'cores'],
    description: 'Personalização visual do AutoFlow',
  ),
  TriforceScreenItem(
    title: 'AutoGrowth App · Versões & Distribuição',
    route: '/alinhamento/operacao/plataformas/autoflow/versoes',
    category: 'Plataformas',
    icon: Icons.system_update_rounded,
    color: Color(0xFF14B8A6),
    keywords: ['autoflow', 'autogrowth', 'versoes', 'apk', 'ota', 'build', 'android', 'pwa'],
    description: 'Gerar APK na nuvem e canais de distribuição do AutoFlow',
  ),
  TriforceScreenItem(
    title: 'AutoGrowth App · Relatórios',
    route: '/alinhamento/operacao/plataformas/autoflow/relatorios',
    category: 'Plataformas',
    icon: Icons.analytics_outlined,
    color: Color(0xFF14B8A6),
    keywords: ['autoflow', 'autogrowth', 'relatorios', 'metricas', 'saas'],
    description: 'Métricas e relatórios operacionais do AutoFlow',
  ),
  TriforceScreenItem(
    title: 'AutoGrowth App · Financeiro',
    route: '/alinhamento/operacao/plataformas/autoflow/financeiro',
    category: 'Plataformas',
    icon: Icons.account_balance_wallet_outlined,
    color: Color(0xFF10B981),
    keywords: ['autoflow', 'autogrowth', 'financeiro', 'custos', 'opex'],
    description: 'Custos operacionais do AutoFlow',
  ),
  TriforceScreenItem(
    title: 'ConectaPlay · Clientes IPTV',
    route: '/alinhamento/business/iptv/clientes',
    category: 'Plataformas',
    icon: Icons.people_alt_rounded,
    color: Color(0xFFEC4899),
    keywords: ['conectaplay', 'iptv', 'clientes', 'assinantes', 'streaming'],
    description: 'Gestão de clientes IPTV do ConectaPlay',
  ),
  TriforceScreenItem(
    title: 'ConectaPlay · Painéis IPTV',
    route: '/alinhamento/business/iptv/paineis',
    category: 'Plataformas',
    icon: Icons.dns_rounded,
    color: Color(0xFFEC4899),
    keywords: ['conectaplay', 'iptv', 'paineis', 'servidores', 'revenda'],
    description: 'Painéis e servidores IPTV do ConectaPlay',
  ),
  TriforceScreenItem(
    title: 'Agenda OS · Usuários',
    route: '/alinhamento/operacao/plataformas/agenda/usuarios',
    category: 'Plataformas',
    icon: Icons.calendar_month_rounded,
    color: Color(0xFF8B5CF6),
    keywords: ['agenda os', 'barberflow', 'usuarios', 'barbearias', 'saloes'],
    description: 'Usuários e estabelecimentos do Agenda OS',
  ),
  TriforceScreenItem(
    title: 'Growth Restaurante · Usuários',
    route: '/alinhamento/operacao/clientes?aba=usuarios&infra=growth-restaurante',
    category: 'Plataformas',
    icon: Icons.restaurant_rounded,
    color: Color(0xFFF97316),
    keywords: ['grillflow', 'usuarios', 'restaurantes', 'espetarias'],
    description: 'Usuários e estabelecimentos do GrillFlow',
  ),
  TriforceScreenItem(
    title: 'Growth Restaurante App',
    route: '/alinhamento/operacao/infra-ia/growth-restaurante/aplicacoes/app',
    category: 'Plataformas',
    icon: Icons.smartphone_rounded,
    color: Color(0xFFF97316),
    keywords: ['grillflow', 'app', 'aplicacoes', 'produtos', 'restaurante', 'mrr', 'erros', 'white label', 'simulador', 'ambiente de teste'],
    description: 'Visão estratégica do app GrillFlow: receita, uso, erros e marca',
  ),
  TriforceScreenItem(
    title: 'Growth Restaurante PDV',
    route: '/alinhamento/operacao/infra-ia/growth-restaurante/aplicacoes/pdv',
    category: 'Plataformas',
    icon: Icons.point_of_sale_rounded,
    color: Color(0xFFF97316),
    keywords: ['pdv', 'desktop', 'versoes', 'erros', 'logs', 'aplicacoes', 'produtos', 'restaurante'],
    description: 'Visão estratégica do PDV: versões, erros e adoção',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Marca',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/marca',
    category: 'Plataformas',
    icon: Icons.palette_outlined,
    color: Color(0xFF10B981),
    keywords: ['corretorlink', 'marca', 'logo', 'cores', 'branding'],
    description: 'Personalização visual do CorretorLink',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · ImobGrowth App',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/app',
    category: 'Plataformas',
    icon: Icons.system_update_rounded,
    color: Color(0xFF10B981),
    keywords: ['imobgrowth', 'app', 'aplicacoes', 'produtos', 'versoes', 'apk', 'pwa', 'distribuicao', 'erros', 'logs', 'checklist'],
    description: 'Central estratégica do app: versões, adoção, saúde e lançamento',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Relatórios',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/relatorios',
    category: 'Plataformas',
    icon: Icons.analytics_outlined,
    color: Color(0xFF10B981),
    keywords: ['corretorlink', 'relatorios', 'metricas', 'saas'],
    description: 'Métricas e relatórios operacionais do CorretorLink',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · ImobGrowth Sites',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/sites',
    category: 'Plataformas',
    icon: Icons.language_rounded,
    color: Color(0xFF14B8A6),
    keywords: ['imobgrowth', 'sites', 'dominio', 'leads', 'seo', 'landing', 'aplicacoes', 'produtos'],
    description: 'Central estratégica dos sites: clientes, leads, saúde e checklist',
  ),
  TriforceScreenItem(
    title: 'ImobGrowth · Financeiro',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/financeiro',
    category: 'Plataformas',
    icon: Icons.account_balance_wallet_outlined,
    color: Color(0xFF10B981),
    keywords: ['corretorlink', 'financeiro', 'custos', 'opex'],
    description: 'Custos operacionais e rateio do CorretorLink',
  ),
  TriforceScreenItem(
    title: 'Triforce · Versões & Distribuição',
    route: '/alinhamento/operacao/plataformas/triforce/versoes',
    category: 'Plataformas',
    icon: Icons.system_update_rounded,
    color: Color(0xFF8B5CF6),
    keywords: ['triforce', 'versoes', 'apk', 'ota', 'pwa', 'distribuicao'],
    description: 'Gerar APK na nuvem e links de distribuição do Triforce',
  ),
  TriforceScreenItem(
    title: 'Triforce · Relatórios',
    route: '/alinhamento/operacao/plataformas/triforce/relatorios',
    category: 'Plataformas',
    icon: Icons.analytics_outlined,
    color: Color(0xFF8B5CF6),
    keywords: ['triforce', 'relatorios', 'metricas', 'saas'],
    description: 'Métricas e relatórios operacionais do Triforce',
  ),
  TriforceScreenItem(
    title: 'Triforce · Financeiro',
    route: '/alinhamento/operacao/plataformas/triforce/financeiro',
    category: 'Plataformas',
    icon: Icons.account_balance_wallet_outlined,
    color: Color(0xFF8B5CF6),
    keywords: ['triforce', 'financeiro', 'custos', 'opex'],
    description: 'Custos operacionais e rateio do Triforce',
  ),

  // ── PILARES ──
  TriforceScreenItem(
    title: 'Alinhamento & Clareza',
    route: '/alinhamento/zona',
    category: 'Pilares',
    icon: Icons.explore_rounded,
    color: Color(0xFF8B5CF6),
    keywords: ['alinhamento', 'zona', 'pilares', 'valores', 'identidade', 'sonhos'],
    description: 'Zona de alinhamento de vida, pilares e identidade',
  ),
  TriforceScreenItem(
    title: 'Zona de Ação',
    route: '/alinhamento/acao',
    category: 'Pilares',
    icon: Icons.sports_martial_arts_rounded,
    color: Color(0xFFF97316),
    keywords: ['acao', 'execucao', 'foco', 'espada', 'tarefas do dia', 'vital'],
    description: 'Modo de guerra, batalha do dia e foco cirúrgico',
  ),
  TriforceScreenItem(
    title: 'Planner de Ação',
    route: '/alinhamento/planner',
    category: 'Pilares',
    icon: Icons.bolt_rounded,
    color: Color(0xFFEAB308),
    keywords: ['planner', 'planos', 'projetos', 'planos poderosos', 'plano agil'],
    description: 'Gestão de planos de ação estruturados e ágeis',
  ),
  TriforceScreenItem(
    title: 'Planner Financeiro',
    route: '/alinhamento/planner-financeiro',
    category: 'Pilares',
    icon: Icons.account_balance_wallet_rounded,
    color: Color(0xFF10B981),
    keywords: ['financeiro', 'dinheiro', 'saldo', 'entradas', 'saidas', 'investimentos', 'contas', 'financas'],
    description: 'Planejamento de orçamento, contas e investimentos',
  ),
  TriforceScreenItem(
    title: 'Revisão de Ciclos',
    route: '/alinhamento/revisao',
    category: 'Pilares',
    icon: Icons.autorenew_rounded,
    color: Color(0xFF6366F1),
    keywords: ['revisao', 'ciclos', 'retrospectiva', 'resultados', 'fechamento', 'avaliacao'],
    description: 'Avaliação de ciclos, trimestres e fechamentos',
  ),
  TriforceScreenItem(
    title: 'Bem-estar & Saúde',
    route: '/alinhamento/bem-estar',
    category: 'Pilares',
    icon: Icons.self_improvement_rounded,
    color: Color(0xFFEC4899),
    keywords: ['bem-estar', 'saude', 'sono', 'energia', 'corpo', 'mente', 'cardapio', 'corridas'],
    description: 'Saúde física, rituais, alimentação e sono',
  ),
  TriforceScreenItem(
    title: 'Segundo Cérebro',
    route: '/alinhamento/cerebro',
    category: 'Pilares',
    icon: Icons.psychology_rounded,
    color: Color(0xFF06B6D4),
    keywords: ['cerebro', 'segundo cerebro', 'notas', 'estudos', 'livros', 'cursos', 'conhecimento'],
    description: 'Central de conhecimento, ideias e notas',
  ),

  // ── AÇÃO & PRODUTIVIDADE ──
  TriforceScreenItem(
    title: 'Tarefas Vitais',
    route: '/alinhamento/tarefas',
    category: 'Ação',
    icon: Icons.check_circle_outline_rounded,
    color: Color(0xFF10B981),
    keywords: ['tarefas', 'to-do', 'afazeres', 'kanban', 'vital', 'checklist', 'pendencias'],
    description: 'Lista e Kanban de tarefas organizadas por plano',
  ),
  TriforceScreenItem(
    title: 'Cadastros (Projetos & Metas)',
    route: '/alinhamento/tarefas/cadastros',
    category: 'Ação',
    icon: Icons.app_registration_rounded,
    color: Color(0xFF8B5CF6),
    keywords: ['cadastros', 'projetos', 'metas', 'configurar tarefas', 'batalhas'],
    description: 'Gestão de projetos e metas base das tarefas',
  ),
  TriforceScreenItem(
    title: 'Calendário Vital',
    route: '/alinhamento/calendario',
    category: 'Ação',
    icon: Icons.calendar_month_rounded,
    color: Color(0xFF3B82F6),
    keywords: ['calendario', 'agenda', 'horarios', 'dias', 'eventos', 'cronograma'],
    description: 'Visão em calendário de rotinas e tarefas',
  ),
  TriforceScreenItem(
    title: 'Metas Planner',
    route: '/alinhamento/metas-planner',
    category: 'Ação',
    icon: Icons.track_changes_rounded,
    color: Color(0xFFF59E0B),
    keywords: ['metas', 'planner de metas', 'objetivos', 'anual', 'resultados'],
    description: 'Metas do ano e alinhamento de resultados',
  ),
  TriforceScreenItem(
    title: 'Kaizen (Melhoria Contínua)',
    route: '/alinhamento/planner/kaizen',
    category: 'Ação',
    icon: Icons.trending_up_rounded,
    color: Color(0xFF10B981),
    keywords: ['kaizen', 'melhoria', 'ajustes', 'sprints', 'evolucao'],
    description: 'Ciclos rápidos de aperfeiçoamento contínuo',
  ),
  TriforceScreenItem(
    title: 'Mapa de Decomposição',
    route: '/alinhamento/mapa',
    category: 'Ação',
    icon: Icons.account_tree_rounded,
    color: Color(0xFF8B5CF6),
    keywords: ['mapa', 'decomposicao', 'arvore', 'quebra', 'macro para micro'],
    description: 'Visualização em árvore da visão até as tarefas',
  ),
  TriforceScreenItem(
    title: 'Mapas Mentais',
    route: '/alinhamento/mapas-mentais',
    category: 'Ação',
    icon: Icons.hub_rounded,
    color: Color(0xFFA855F7),
    keywords: ['mapas mentais', 'mindmap', 'brainstorming', 'diagrama', 'ideias'],
    description: 'Criação e edição visual de mapas mentais',
  ),
  TriforceScreenItem(
    title: 'Diário de Bordo',
    route: '/alinhamento/diario',
    category: 'Ação',
    icon: Icons.book_rounded,
    color: Color(0xFFF43F5E),
    keywords: ['diario', 'bordo', 'reflexao', 'anotacoes', 'registros', 'dia'],
    description: 'Anotações diárias e reflexões de progresso',
  ),
  TriforceScreenItem(
    title: 'Rituais & Hábitos',
    route: '/alinhamento/rituais',
    category: 'Ação',
    icon: Icons.wb_sunny_rounded,
    color: Color(0xFFF59E0B),
    keywords: ['rituais', 'habitos', 'rotina matinal', 'rotina noturna', 'disciplina'],
    description: 'Rituais matinais, noturnos e hábitos consolidados',
  ),
  TriforceScreenItem(
    title: 'Gamificação & Ranking',
    route: '/alinhamento/gamificacao',
    category: 'Ação',
    icon: Icons.emoji_events_rounded,
    color: Color(0xFFEAB308),
    keywords: ['gamificacao', 'pontos', 'xp', 'nivel', 'rank', 'trofeus'],
    description: 'Pontuação de XP, conquistas e níveis do jogador',
  ),
  TriforceScreenItem(
    title: 'Conquistas da Jornada',
    route: '/alinhamento/conquistas',
    category: 'Ação',
    icon: Icons.military_tech_rounded,
    color: Color(0xFFFBBF24),
    keywords: ['conquistas', 'vitorias', 'marcos', 'medalhas', 'trofeus'],
    description: 'Galeria de marcos e vitórias desbloqueadas',
  ),
  TriforceScreenItem(
    title: 'Habilidades Valiosas',
    route: '/alinhamento/habilidades',
    category: 'Ação',
    icon: Icons.auto_awesome_rounded,
    color: Color(0xFFA78BFA),
    keywords: ['habilidades', 'skills', 'maestria', 'competencias', 'talentos'],
    description: 'Catálogo de habilidades a desenvolver e dominar',
  ),
  TriforceScreenItem(
    title: 'Corridas & Treinos',
    route: '/alinhamento/corridas',
    category: 'Ação',
    icon: Icons.directions_run_rounded,
    color: Color(0xFFF97316),
    keywords: ['corridas', 'treinos', 'exercicio', 'esporte', 'pace', 'km'],
    description: 'Registro de corridas, pace e atividade física',
  ),
  TriforceScreenItem(
    title: 'Cardápio & Refeições',
    route: '/alinhamento/cardapio',
    category: 'Ação',
    icon: Icons.restaurant_rounded,
    color: Color(0xFF10B981),
    keywords: ['cardapio', 'refeicoes', 'alimentacao', 'dieta', 'nutricao'],
    description: 'Gestão de alimentos e refeições planejadas',
  ),
  TriforceScreenItem(
    title: 'Gratidão Diária',
    route: '/alinhamento/gratidao',
    category: 'Ação',
    icon: Icons.favorite_rounded,
    color: Color(0xFFEC4899),
    keywords: ['gratidao', 'agradecimento', 'positividade', 'diario'],
    description: 'Registro de gratidão e momentos marcantes',
  ),

  // ── TEMPO & HORIZONTES ──
  TriforceScreenItem(
    title: 'Anos / Odisseia',
    route: '/alinhamento/anos',
    category: 'Tempo',
    icon: Icons.calendar_today_rounded,
    color: Color(0xFF8B5CF6),
    keywords: ['anos', 'odisseia', 'longo prazo', 'ano', 'visao anual'],
    description: 'Visão de longo prazo e mapa dos anos',
  ),
  TriforceScreenItem(
    title: 'Meses',
    route: '/alinhamento/meses',
    category: 'Tempo',
    icon: Icons.view_timeline_rounded,
    color: Color(0xFF3B82F6),
    keywords: ['meses', 'planejamento mensal', 'mes', 'fechamento do mes'],
    description: 'Planejamento e análise de cada mês',
  ),
  TriforceScreenItem(
    title: 'Semanas',
    route: '/alinhamento/semanas',
    category: 'Tempo',
    icon: Icons.date_range_rounded,
    color: Color(0xFF06B6D4),
    keywords: ['semanas', 'semanal', 'registro semanal', 'semana'],
    description: 'Histórico e registros de semanas',
  ),
  TriforceScreenItem(
    title: 'Trimestre',
    route: '/alinhamento/trimestre',
    category: 'Tempo',
    icon: Icons.hourglass_top_rounded,
    color: Color(0xFFF59E0B),
    keywords: ['trimestre', 'ciclo', 'trimestral', 'q1', 'q2', 'q3', 'q4', 'okr'],
    description: 'Gestão do ciclo de 12 semanas',
  ),
  TriforceScreenItem(
    title: 'Planejamento Semanal',
    route: '/alinhamento/semana',
    category: 'Tempo',
    icon: Icons.event_note_rounded,
    color: Color(0xFF10B981),
    keywords: ['planejamento semanal', 'semana atual', 'planejar semana'],
    description: 'Estruturação da semana atual e prioridades',
  ),
  TriforceScreenItem(
    title: 'Semana Ideal',
    route: '/alinhamento/semana-ideal',
    category: 'Tempo',
    icon: Icons.schedule_rounded,
    color: Color(0xFF6366F1),
    keywords: ['semana ideal', 'grade', 'blocos de tempo', 'rotina ideal'],
    description: 'Construção da grade de horários perfeita',
  ),
  TriforceScreenItem(
    title: 'Dias & Registros',
    route: '/alinhamento/dias',
    category: 'Tempo',
    icon: Icons.today_rounded,
    color: Color(0xFF8B5CF6),
    keywords: ['dias', 'hoje', 'historico', 'dia a dia'],
    description: 'Linha do tempo diária e fechamento do dia',
  ),
  TriforceScreenItem(
    title: 'Ciclos',
    route: '/alinhamento/ciclos',
    category: 'Tempo',
    icon: Icons.all_inclusive_rounded,
    color: Color(0xFF14B8A6),
    keywords: ['ciclos', 'temporadas', 'etapas'],
    description: 'Visão ampla dos grandes ciclos de evolução',
  ),

  // ── ESTRATÉGIA & IDENTIDADE ──
  TriforceScreenItem(
    title: 'Visões Infinitas',
    route: '/alinhamento/visoes',
    category: 'Estratégia',
    icon: Icons.all_inclusive_rounded,
    color: Color(0xFF8B5CF6),
    keywords: ['visoes infinitas', 'legado', 'longo prazo', 'futuro'],
    description: 'Aspirações e visões de vida sem prazo fixo',
  ),
  TriforceScreenItem(
    title: 'Bússola Interna',
    route: '/alinhamento/bussola',
    category: 'Estratégia',
    icon: Icons.explore_rounded,
    color: Color(0xFF38BDF8),
    keywords: ['bussola', 'norte', 'direcao', 'proposito', 'sentido'],
    description: 'Diretrizes mestras e bússola de decisões',
  ),
  TriforceScreenItem(
    title: 'Pirâmide de Alinhamento',
    route: '/alinhamento/piramide',
    category: 'Estratégia',
    icon: Icons.change_history_rounded,
    color: Color(0xFFF59E0B),
    keywords: ['piramide', 'hierarquia', 'niveis', 'alinhamento'],
    description: 'Estrutura hierárquica do propósito às ações',
  ),
  TriforceScreenItem(
    title: 'Horizontes de Tempo',
    route: '/alinhamento/horizontes',
    category: 'Estratégia',
    icon: Icons.panorama_horizontal_rounded,
    color: Color(0xFF6366F1),
    keywords: ['horizontes', 'tempo', 'curto prazo', 'medio prazo', 'futuro'],
    description: 'Divisão em horizontes temporais de realização',
  ),
  TriforceScreenItem(
    title: 'Governantes & Arquétipos',
    route: '/alinhamento/governantes',
    category: 'Estratégia',
    icon: Icons.shield_rounded,
    color: Color(0xFFF43F5E),
    keywords: ['governantes', 'arquetipos', 'personalidade', 'identidade'],
    description: 'Arquétipos e vozes que regem sua conduta',
  ),
  TriforceScreenItem(
    title: 'Yin & Yang',
    route: '/alinhamento/yinyang',
    category: 'Estratégia',
    icon: Icons.contrast_rounded,
    color: Color(0xFFCBD5E1),
    keywords: ['yin', 'yang', 'equilibrio', 'luz', 'sombra', 'dualidade'],
    description: 'Harmonia entre forças complementares e descanso',
  ),
  TriforceScreenItem(
    title: 'Fatores Críticos de Sucesso',
    route: '/alinhamento/fatores',
    category: 'Estratégia',
    icon: Icons.fact_check_rounded,
    color: Color(0xFF10B981),
    keywords: ['fatores', 'sucesso', 'alavancas', 'regras de ouro'],
    description: 'Alavancas centrais que movem o ponteiro',
  ),
  TriforceScreenItem(
    title: 'Lei da Atração',
    route: '/alinhamento/lei-atracao',
    category: 'Estratégia',
    icon: Icons.auto_awesome_motion_rounded,
    color: Color(0xFFA78BFA),
    keywords: ['lei da atracao', 'mentalizacao', 'cocriacao', 'frequencia', 'manifestacao'],
    description: 'Práticas de mentalização, frequência e intenção',
  ),
  TriforceScreenItem(
    title: 'Tribo & Pessoas',
    route: '/alinhamento/tribo',
    category: 'Estratégia',
    icon: Icons.groups_rounded,
    color: Color(0xFFEC4899),
    keywords: ['tribo', 'amigos', 'relacionamentos', 'circulo intimo', 'rede'],
    description: 'Círculo de aliados, mentores e pessoas próximas',
  ),
  TriforceScreenItem(
    title: 'Pessoas & Contatos',
    route: '/alinhamento/pessoas',
    category: 'Estratégia',
    icon: Icons.person_pin_rounded,
    color: Color(0xFF38BDF8),
    keywords: ['pessoas', 'networking', 'parceiros', 'contatos'],
    description: 'Relações de valor e conexões estratégicas',
  ),
  TriforceScreenItem(
    title: 'Cápsulas do Tempo',
    route: '/alinhamento/capsulas',
    category: 'Estratégia',
    icon: Icons.lock_clock_rounded,
    color: Color(0xFFFBBF24),
    keywords: ['capsulas', 'tempo', 'cartas', 'mensagens para o futuro'],
    description: 'Mensagens guardadas para serem abertas no futuro',
  ),
  TriforceScreenItem(
    title: 'Lista do NÃO',
    route: '/alinhamento/lista-nao',
    category: 'Estratégia',
    icon: Icons.block_rounded,
    color: Color(0xFFEF4444),
    keywords: ['lista do nao', 'o que evitar', 'distracoes', 'limites', 'foco'],
    description: 'Lista estrita de hábitos e distrações proibidas',
  ),

  // ── NEGÓCIO ──
  TriforceScreenItem(
    title: 'INFRA IA',
    route: '/alinhamento/business',
    category: 'Negócio',
    icon: Icons.smart_toy_rounded,
    color: Color(0xFF6366F1),
    keywords: ['infra ia', 'business', 'ia', 'inteligencia artificial', 'stacks', 'sistemas', 'negocios', 'empresa'],
    description: 'Arquitetura e infraestrutura de IA e 12 áreas do negócio',
  ),
  TriforceScreenItem(
    title: 'Financeiro da Operação · Dashboard & Sobrevivência',
    route: '/alinhamento/business?aba=13&sub=0',
    category: 'Negócio',
    icon: Icons.analytics_rounded,
    color: Color(0xFF10B981),
    keywords: ['financeiro operacao', 'sobrevivencia', 'piso financeiro', 'recorrencia', 'ticket', 'clientes meta'],
    description: 'Dashboard de sobrevivência, piso operacional e clientes necessários para cobrir a operação',
  ),
  TriforceScreenItem(
    title: 'Pró-labore · Custo de Vida',
    route: '/alinhamento/business?aba=13&sub=1',
    category: 'Negócio',
    icon: Icons.person_rounded,
    color: Color(0xFF38BDF8),
    keywords: ['pro-labore', 'custo de vida', 'salario', 'retirada', 'pessoal'],
    description: 'Definição do pró-labore baseado no custo de vida do negócio',
  ),
  TriforceScreenItem(
    title: 'Ferramentas & Preços',
    route: '/alinhamento/business?aba=13&sub=2',
    category: 'Negócio',
    icon: Icons.handyman_rounded,
    color: Color(0xFFFBBF24),
    keywords: ['ferramentas', 'precos', 'custos ia', 'planos', 'tecnologia'],
    description: 'Custos mensais de ferramentas, APIs e infraestrutura de tecnologia',
  ),
  TriforceScreenItem(
    title: 'Impostos da Operação',
    route: '/alinhamento/business?aba=13&sub=3',
    category: 'Negócio',
    icon: Icons.account_balance_rounded,
    color: Color(0xFFA78BFA),
    keywords: ['impostos', 'tributos', 'simples nacional', 'nota fiscal'],
    description: 'Planejamento e provisão de tributos e impostos mensais',
  ),
  TriforceScreenItem(
    title: 'Reservas de Caixa',
    route: '/alinhamento/business?aba=13&sub=4',
    category: 'Negócio',
    icon: Icons.shield_rounded,
    color: Color(0xFF34D399),
    keywords: ['reservas', 'caixa', 'capital de giro', 'seguranca'],
    description: 'Provisão de meses de sobrevivência e capital de giro',
  ),
  TriforceScreenItem(
    title: 'Fornecedores',
    route: '/alinhamento/business?aba=13&sub=5',
    category: 'Negócio',
    icon: Icons.local_shipping_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['fornecedores', 'parceiros', 'cnpj', 'compras', 'whatsapp'],
    description: 'Central de fornecedores operacionais, contatos e categorias',
  ),
  TriforceScreenItem(
    title: 'Marca · Brand Studio',
    route: '/alinhamento/operacao/plataformas/triforce/marca',
    category: 'Operação',
    icon: Icons.brush_rounded,
    color: Color(0xFF8B5CF6),
    keywords: ['marca', 'logo', 'favicon', 'video', 'login', 'branding'],
    description: 'Gerenciar vídeo de login, logotipo, favicon e cor primária dos apps',
  ),
  TriforceScreenItem(
    title: 'Consultoria',
    route: '/alinhamento/consultoria',
    category: 'Negócio',
    icon: Icons.person_search_rounded,
    color: Color(0xFF38BDF8),
    keywords: ['consultoria', 'consultor', 'assessoria', 'negocio', 'mentoria'],
    description: 'Central de consultoria e diagnósticos de negócios',
  ),
  TriforceScreenItem(
    title: 'Dashboard do Negócio',
    route: '/alinhamento/business?aba=9',
    category: 'Negócio',
    icon: Icons.dashboard_rounded,
    color: Color(0xFF6366F1),
    keywords: ['dashboard', 'business', 'negocios', 'empresa', 'visao geral business', 'inicio'],
    description: 'Painel mestre das áreas estratégicas do negócio',
  ),
  TriforceScreenItem(
    title: 'Mercados & Nichos',
    route: '/alinhamento/business?aba=8',
    category: 'Business',
    icon: Icons.public_rounded,
    color: Color(0xFF3B82F6),
    keywords: ['mercados', 'nichos', 'concorrentes', 'segmento'],
    description: 'Mapeamento de nichos e oportunidades de mercado',
  ),
  TriforceScreenItem(
    title: 'Operação · Leads & Diagnósticos',
    route: '/alinhamento/operacao/leads',
    category: 'Operação',
    icon: Icons.person_pin_circle_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['leads', 'diagnostico', 'simulador', 'prospeccao', 'contatos', 'conversao', 'ticket', 'operacao'],
    description: 'Pipeline de leads da operação, diagnóstico das 5 áreas e simulador de infraestrutura',
  ),
  TriforceScreenItem(
    title: 'Personas & Público',
    route: '/alinhamento/business?aba=10',
    category: 'Business',
    icon: Icons.person_search_rounded,
    color: Color(0xFF06B6D4),
    keywords: ['personas', 'cliente ideal', 'publico alvo', 'perfil'],
    description: 'Definição detalhada do cliente ideal e dores',
  ),
  TriforceScreenItem(
    title: 'Marca & Branding',
    route: '/alinhamento/business?aba=11',
    category: 'Business',
    icon: Icons.palette_rounded,
    color: Color(0xFFEC4899),
    keywords: ['marca', 'branding', 'identidade visual', 'posicionamento'],
    description: 'Identidade da marca, tom de voz e elementos visuais',
  ),
  TriforceScreenItem(
    title: 'Clientes & Jornadas',
    route: '/alinhamento/business?aba=7',
    category: 'Business',
    icon: Icons.route_rounded,
    color: Color(0xFF10B981),
    keywords: ['jornadas', 'funil', 'aquisicao', 'vendas', 'experiencia'],
    description: 'Funil e etapas da jornada de compra do cliente',
  ),
  TriforceScreenItem(
    title: 'Sistemas Integrados',
    route: '/alinhamento/business?aba=6',
    category: 'Business',
    icon: Icons.account_tree_rounded,
    color: Color(0xFF8B5CF6),
    keywords: ['sistemas', 'integracoes', 'processos', 'fluxos', 'automacao'],
    description: 'Arquitetura de sistemas operacionais da empresa',
  ),
  TriforceScreenItem(
    title: 'Infraestruturas',
    route: '/alinhamento/business?aba=0',
    category: 'Business',
    icon: Icons.hub_rounded,
    color: Color(0xFFF59E0B),
    keywords: ['infraestruturas', 'stacks', 'servidores', 'tecnologias'],
    description: 'Camadas de tecnologia, hospedagem e banco de dados',
  ),
  TriforceScreenItem(
    title: 'Banco de Módulos',
    route: '/alinhamento/operacao/infra-ia/imobgrowth/modulos',
    category: 'Business',
    icon: Icons.extension_rounded,
    color: Color(0xFF14B8A6),
    keywords: ['modulos', 'componentes', 'banco de modulos', 'blocos'],
    description: 'Módulos reutilizáveis de sistemas e código',
  ),
  TriforceScreenItem(
    title: 'Ferramentas & Preços',
    route: '/alinhamento/business?aba=2',
    category: 'Business',
    icon: Icons.handyman_rounded,
    color: Color(0xFFF97316),
    keywords: ['ferramentas', 'precos', 'custos', 'software', 'assinaturas'],
    description: 'Stack de softwares contratados e custos recorrentes',
  ),
  TriforceScreenItem(
    title: 'Agentes de IA',
    route: '/alinhamento/business?aba=3',
    category: 'Business',
    icon: Icons.smart_toy_rounded,
    color: Color(0xFFA78BFA),
    keywords: ['agentes', 'ia', 'automacoes', 'prompts', 'bots'],
    description: 'Especialistas e agentes autônomos de inteligência',
  ),
  TriforceScreenItem(
    title: 'Mapas Estratégicos',
    route: '/alinhamento/business?aba=4',
    category: 'Business',
    icon: Icons.map_rounded,
    color: Color(0xFF38BDF8),
    keywords: ['mapas estrategicos', 'planos de negocio', 'estrategia'],
    description: 'Visão executiva dos caminhos de crescimento',
  ),
  TriforceScreenItem(
    title: 'Ofertas',
    route: '/alinhamento/business?aba=5',
    category: 'Business',
    icon: Icons.diamond_rounded,
    color: Color(0xFFEAB308),
    keywords: ['ofertas', 'produtos', 'servicos', 'precificacao', 'ticket'],
    description: 'Estruturação de ofertas de alto valor e catálogo',
  ),

  // ── SEGUNDO CÉREBRO ──
  TriforceScreenItem(
    title: 'Zona de Maestria',
    route: '/cerebro/zona',
    category: '2º Cérebro',
    icon: Icons.explore_outlined,
    color: Color(0xFF8B5CF6),
    keywords: ['maestria', 'estudo', 'dominio', 'aprendizado'],
    description: 'Acompanhamento do domínio de conhecimentos',
  ),
  TriforceScreenItem(
    title: 'PCLR - Plano de Estudos',
    route: '/cerebro/pclr',
    category: '2º Cérebro',
    icon: Icons.route_outlined,
    color: Color(0xFF3B82F6),
    keywords: ['pclr', 'estudo', 'livros', 'cursos', 'pesquisas'],
    description: 'Plano de conexões de livros e cursos com as metas',
  ),
  TriforceScreenItem(
    title: 'Metas Anuais (Cérebro)',
    route: '/cerebro/metas',
    category: '2º Cérebro',
    icon: Icons.flag_outlined,
    color: Color(0xFFFBBF24),
    keywords: ['metas do cerebro', 'estudos anuais'],
    description: 'Metas de estudo e desenvolvimento intelectual',
  ),
  TriforceScreenItem(
    title: 'Biblioteca de Livros',
    route: '/cerebro/biblioteca',
    category: '2º Cérebro',
    icon: Icons.menu_book_outlined,
    color: Color(0xFFF59E0B),
    keywords: ['livros', 'biblioteca', 'leitura', 'resumos', 'estante'],
    description: 'Estante de livros lidos, resumos e notas',
  ),
  TriforceScreenItem(
    title: 'Cursos & Treinamentos',
    route: '/cerebro/cursos',
    category: '2º Cérebro',
    icon: Icons.school_outlined,
    color: Color(0xFF10B981),
    keywords: ['cursos', 'aulas', 'treinamentos', 'formacoes'],
    description: 'Gestão de cursos em andamento e conclusões',
  ),
  TriforceScreenItem(
    title: 'Pesquisas & Referências',
    route: '/cerebro/pesquisas',
    category: '2º Cérebro',
    icon: Icons.search_rounded,
    color: Color(0xFF06B6D4),
    keywords: ['pesquisas', 'investigacoes', 'artigos', 'temas'],
    description: 'Dossiês de temas pesquisados a fundo',
  ),
  TriforceScreenItem(
    title: 'Estudos & Cadernos',
    route: '/cerebro/estudos',
    category: '2º Cérebro',
    icon: Icons.edit_note_rounded,
    color: Color(0xFF38BDF8),
    keywords: ['estudos', 'notas', 'anotacoes', 'caderno'],
    description: 'Sessões de estudo e anotações ativas',
  ),
  TriforceScreenItem(
    title: 'Ideias Rápidas',
    route: '/cerebro/ideias',
    category: '2º Cérebro',
    icon: Icons.lightbulb_outline,
    color: Color(0xFFFBBF24),
    keywords: ['ideias', 'pensamentos', 'insights rapidos', 'caixa de entrada'],
    description: 'Captura ágil de pensamentos e lampejos',
  ),
  TriforceScreenItem(
    title: 'Hierarquia de Conhecimento',
    route: '/cerebro/hierarquia',
    category: '2º Cérebro',
    icon: Icons.schema_outlined,
    color: Color(0xFFA855F7),
    keywords: ['hierarquia', 'arvore', 'conceitos', 'estruturacao'],
    description: 'Mapa de árvore Skill ▸ Tópicos ▸ Conceitos',
  ),
  TriforceScreenItem(
    title: 'Conceitos Chave',
    route: '/cerebro/conceitos',
    category: '2º Cérebro',
    icon: Icons.hub_outlined,
    color: Color(0xFF6366F1),
    keywords: ['conceitos', 'modelos mentais', 'principios'],
    description: 'Banco de definições e modelos mentais',
  ),
  TriforceScreenItem(
    title: 'Revisão Espaçada',
    route: '/cerebro/revisar',
    category: '2º Cérebro',
    icon: Icons.replay_rounded,
    color: Color(0xFFEC4899),
    keywords: ['revisao espacada', 'flashcards', 'memorizacao', 'anki'],
    description: 'Treino de memória e fixação de longo prazo',
  ),
  TriforceScreenItem(
    title: 'Frases & Citações',
    route: '/cerebro/frases',
    category: '2º Cérebro',
    icon: Icons.format_quote_rounded,
    color: Color(0xFFF43F5E),
    keywords: ['frases', 'citacoes', 'quotes', 'sabedoria', 'trechos'],
    description: 'Coleção de frases inspiradoras e citações de ouro',
  ),
  TriforceScreenItem(
    title: 'Insights',
    route: '/cerebro/insights',
    category: '2º Cérebro',
    icon: Icons.bolt_outlined,
    color: Color(0xFFEAB308),
    keywords: ['insights', 'epifanias', 'conexoes'],
    description: 'Epifanias e aprendizados práticos',
  ),
  TriforceScreenItem(
    title: 'Sementes',
    route: '/cerebro/sementes',
    category: '2º Cérebro',
    icon: Icons.eco_outlined,
    color: Color(0xFF10B981),
    keywords: ['sementes', 'ideias brutas', 'embrioes'],
    description: 'Ideias em estágio embrionário prontas para germinar',
  ),
  TriforceScreenItem(
    title: 'Tópicos',
    route: '/cerebro/topicos',
    category: '2º Cérebro',
    icon: Icons.tag_rounded,
    color: Color(0xFF38BDF8),
    keywords: ['topicos', 'tags', 'temas', 'assuntos'],
    description: 'Agrupamentos temáticos de notas',
  ),
  TriforceScreenItem(
    title: 'Fontes & Referências',
    route: '/cerebro/fontes',
    category: '2º Cérebro',
    icon: Icons.source_outlined,
    color: Color(0xFF64748B),
    keywords: ['fontes', 'links', 'autores', 'origens'],
    description: 'Origem de materiais, links e autores',
  ),
  TriforceScreenItem(
    title: 'Cadernos de Notas',
    route: '/cerebro/cadernos',
    category: '2º Cérebro',
    icon: Icons.draw_outlined,
    color: Color(0xFF8B7CF6),
    keywords: ['caderno', 'cadernos', 'caneta', 'stylus', 'escrever', 'desenho', 'manuscrito', 'tablet'],
    description: 'Escreva à mão com caneta no tablet',
  ),
  TriforceScreenItem(
    title: 'Links Importantes',
    route: '/cerebro/links',
    category: '2º Cérebro',
    icon: Icons.link_rounded,
    color: Color(0xFF00E5FF),
    keywords: ['links', 'favoritos', 'urls', 'bookmarks', 'referencias'],
    description: 'Cofre de links importantes, ferramentas e referências',
  ),
  TriforceScreenItem(
    title: 'Camadas de Conhecimento',
    route: '/cerebro/camadas',
    category: '2º Cérebro',
    icon: Icons.layers_outlined,
    color: Color(0xFF8B5CF6),
    keywords: ['camadas', 'sintese', 'resumos progressivos'],
    description: 'Surgimento de sínteses e resumos em camadas',
  ),

  // ── SISTEMA ──
  TriforceScreenItem(
    title: 'Minha Conta & Configurações',
    route: '/alinhamento/configuracoes',
    category: 'Sistema',
    icon: Icons.settings_rounded,
    color: Color(0xFF94A3B8),
    keywords: ['configuracoes', 'conta', 'perfil', 'senha', 'preferencias', 'sair'],
    description: 'Configurações de perfil, conta e preferências do sistema',
  ),
];

/// Abre o modal interativo de pesquisa de telas do Triforce.
bool isTriforceSearchDialogOpen = false;

Future<void> showTriforceSearchDialog(BuildContext context, {String initialQuery = ''}) async {
  if (isTriforceSearchDialogOpen) return;
  isTriforceSearchDialogOpen = true;
  try {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (dialogContext) => TriforceScreenSearchDialog(initialQuery: initialQuery),
    );
  } finally {
    isTriforceSearchDialogOpen = false;
  }
}

/// Modal / Command Palette de busca de telas do app Triforce.
class TriforceScreenSearchDialog extends ConsumerStatefulWidget {
  final String initialQuery;
  const TriforceScreenSearchDialog({super.key, this.initialQuery = ''});

  @override
  ConsumerState<TriforceScreenSearchDialog> createState() => _TriforceScreenSearchDialogState();
}

class _TriforceScreenSearchDialogState extends ConsumerState<TriforceScreenSearchDialog> {
  static const _recentPrefsKey = 'triforce_recent_routes';
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  final ScrollController _scrollController = ScrollController();

  String _filtroCategoria = 'Todas';
  int _selectedIndex = 0;
  List<String> _recentRoutes = [];

  static const _categorias = [
    'Todas',
    'Central',
    'Pilares',
    'Operação',
    'Plataformas',
    'Ação',
    'Tempo',
    'Estratégia',
    'Negócio',
    '2º Cérebro',
    'Sistema',
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
    _focusNode = FocusNode();
    _controller.addListener(() {
      setState(() {
        _selectedIndex = 0;
      });
    });
    _loadRecents();
  }

  Future<void> _loadRecents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_recentPrefsKey) ?? [];
      if (mounted) {
        setState(() => _recentRoutes = list);
      }
    } catch (_) {}
  }

  Future<void> _saveRecent(String route) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final updated = [route, ..._recentRoutes.where((r) => r != route)].take(6).toList();
      await prefs.setStringList(_recentPrefsKey, updated);
    } catch (_) {}
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _normalizar(String texto) {
    var s = texto.toLowerCase();
    const comAcento = 'áàâãäéèêëíìîïóòôõöúùûüç';
    const semAcento = 'aaaaaeeeeiiiiooooouuuuc';
    for (int i = 0; i < comAcento.length; i++) {
      s = s.replaceAll(comAcento[i], semAcento[i]);
    }
    return s;
  }

  int _scoreItem(TriforceScreenItem item, String query) {
    final titulo = _normalizar(item.title);
    final rota = _normalizar(item.route);
    final cat = _normalizar(item.category);
    final desc = item.description != null ? _normalizar(item.description!) : '';
    final kws = item.keywords.map(_normalizar).toList();

    if (titulo == query) return 1000;
    if (titulo.startsWith(query)) return 850;
    if (kws.any((k) => k == query)) return 750;
    if (kws.any((k) => k.startsWith(query))) return 650;
    if (titulo.contains(query)) return 550;
    if (kws.any((k) => k.contains(query))) return 400;
    if (rota.contains(query)) return 250;
    if (cat.contains(query)) return 200;
    if (desc.contains(query)) return 100;
    return 0;
  }

  /// Catálogo com o nome salvo das infras (Marca › Nome da infraestrutura) no lugar do padrão.
  /// O nome novo também entra nas palavras-chave; o padrão continua achando a tela.
  List<TriforceScreenItem> _telasComNomesDasInfras() {
    final names = ref.watch(ecosystemNamesProvider).asData?.value ?? const <String, String>{};
    final renames = <(String, String)>[
      for (final c in InfraWorkspaceConfig.all)
        if (names[c.brandEcosystem] case final n? when n.isNotEmpty && n != c.label) (c.label, n),
    ];
    if (renames.isEmpty) return _catalogo;
    return [
      for (final item in _catalogo)
        () {
          var title = item.title;
          var desc = item.description;
          final extra = <String>[];
          for (final (from, to) in renames) {
            if (!title.contains(from) && !(desc?.contains(from) ?? false)) continue;
            title = title.replaceAll(from, to);
            desc = desc?.replaceAll(from, to);
            extra.add(to);
          }
          if (extra.isEmpty) return item;
          return TriforceScreenItem(
            title: title,
            route: item.route,
            category: item.category,
            icon: item.icon,
            color: item.color,
            keywords: [...item.keywords, ...extra],
            description: desc,
          );
        }(),
    ];
  }

  List<TriforceScreenItem> _filtrarTelas() {
    final query = _normalizar(_controller.text.trim());
    final byCategory = _telasComNomesDasInfras().where((item) =>
        _filtroCategoria == 'Todas' || item.category == _filtroCategoria);

    if (query.isEmpty) {
      final list = byCategory.toList();
      if (_recentRoutes.isEmpty) return list;
      list.sort((a, b) {
        final ia = _recentRoutes.indexOf(a.route);
        final ib = _recentRoutes.indexOf(b.route);
        if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
        if (ia >= 0) return -1;
        if (ib >= 0) return 1;
        return 0;
      });
      return list;
    }

    final scored = <(TriforceScreenItem, int)>[];
    for (final item in byCategory) {
      final s = _scoreItem(item, query);
      if (s > 0) scored.add((item, s));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.map((e) => e.$1).toList();
  }

  void _scrollToSelected() {
    if (!_scrollController.hasClients) return;
    const itemHeight = 64.0;
    final target = (_selectedIndex * itemHeight) - 120;
    final maxScroll = _scrollController.position.maxScrollExtent;
    _scrollController.animateTo(
      target.clamp(0.0, maxScroll),
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
    );
  }

  void _cycleCategory(int delta) {
    final idx = _categorias.indexOf(_filtroCategoria);
    final next = (_categorias.length + idx + delta) % _categorias.length;
    setState(() {
      _filtroCategoria = _categorias[next];
      _selectedIndex = 0;
    });
  }

  void _navegarPara(TriforceScreenItem item) {
    _saveRecent(item.route);
    // O diálogo vive no Navigator raiz, fora do GoRouterState da página:
    // GoRouterState.of(context) lançava erro e a navegação nunca acontecia.
    // Pegamos o router antes do pop e lemos a rota atual direto dele.
    final router = GoRouter.of(context);
    final rota = item.route;
    final atual = router.routeInformationProvider.value.uri.toString();
    Navigator.of(context).pop();
    if (atual != rota) {
      router.go(rota);
    }
  }

  @override
  Widget build(BuildContext context) {
    final telas = _filtrarTelas();
    final larguraTela = MediaQuery.sizeOf(context).width;
    final ehCompacto = larguraTela < 720;
    final queryEmpty = _controller.text.trim().isEmpty;

    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: ehCompacto ? larguraTela * 0.94 : 700,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.84,
          ),
          margin: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            color: const Color(0xFF0C0F17).withValues(alpha: 0.98),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.4), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.72),
                blurRadius: 40,
                offset: const Offset(0, 20),
              ),
              BoxShadow(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.12),
                blurRadius: 48,
                spreadRadius: -4,
              ),
              BoxShadow(
                color: kAlnPrimary.withValues(alpha: 0.14),
                blurRadius: 48,
                spreadRadius: -8,
              ),
            ],
          ),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowDown): () {
                if (telas.isNotEmpty) {
                  setState(() {
                    _selectedIndex = (_selectedIndex + 1) % telas.length;
                  });
                  _scrollToSelected();
                }
              },
              const SingleActivator(LogicalKeyboardKey.arrowUp): () {
                if (telas.isNotEmpty) {
                  setState(() {
                    _selectedIndex = (_selectedIndex - 1 + telas.length) % telas.length;
                  });
                  _scrollToSelected();
                }
              },
              const SingleActivator(LogicalKeyboardKey.tab): () => _cycleCategory(1),
              const SingleActivator(LogicalKeyboardKey.tab, shift: true): () =>
                  _cycleCategory(-1),
              const SingleActivator(LogicalKeyboardKey.enter): () {
                if (telas.isNotEmpty && _selectedIndex < telas.length) {
                  _navegarPara(telas[_selectedIndex]);
                }
              },
              const SingleActivator(LogicalKeyboardKey.escape): () {
                Navigator.of(context).pop();
              },
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Campo de Entrada no Topo ──
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 16, 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF00E5FF).withValues(alpha: 0.08),
                        kAlnPrimary.withValues(alpha: 0.06),
                      ],
                    ),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(18)),
                    border: const Border(bottom: BorderSide(color: kAlnBorder)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00E5FF).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: const Icon(Icons.bolt_rounded,
                            color: Color(0xFF00E5FF), size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          focusNode: _focusNode,
                          autofocus: true,
                          style: alnText(15.5, color: Colors.white, weight: FontWeight.w700),
                          cursorColor: const Color(0xFF00E5FF),
                          decoration: InputDecoration(
                            hintText: 'Buscar qualquer tela, plataforma, comando ou módulo...',
                            hintStyle: alnText(14, color: kAlnTextSec.withValues(alpha: 0.7)),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      if (_controller.text.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18, color: kAlnTextSec),
                          tooltip: 'Limpar busca',
                          onPressed: () {
                            _controller.clear();
                          },
                        ),
                      _kbdBadge('ESC'),
                    ],
                  ),
                ),

                // ── Filtro de Categorias em Chips ──
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      for (final cat in _categorias) ...[
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _filtroCategoria = cat;
                              _selectedIndex = 0;
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: _filtroCategoria == cat
                                  ? const Color(0xFF00E5FF).withValues(alpha: 0.18)
                                  : Colors.white.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _filtroCategoria == cat
                                    ? const Color(0xFF00E5FF).withValues(alpha: 0.65)
                                    : kAlnBorder,
                              ),
                            ),
                            child: Text(
                              cat,
                              style: alnText(
                                11,
                                weight: _filtroCategoria == cat ? FontWeight.w800 : FontWeight.w500,
                                color: _filtroCategoria == cat
                                    ? const Color(0xFF00E5FF)
                                    : kAlnTextSec,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const Divider(color: kAlnBorder, height: 1),

                // ── Lista de Resultados ──
                Flexible(
                  child: telas.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(36),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.search_off_rounded, size: 44, color: kAlnTextSec.withValues(alpha: 0.5)),
                              const SizedBox(height: 12),
                              Text(
                                'Nenhuma tela encontrada',
                                style: alnText(14, weight: FontWeight.w700, color: Colors.white),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Tente termos como "dominios", "chips", "sentinela", "fitflow", "autoflow", "fornecedores" ou "tarefas".',
                                textAlign: TextAlign.center,
                                style: alnText(12, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          itemCount: telas.length,
                          itemBuilder: (context, index) {
                            final item = telas[index];
                            final isSelected = index == _selectedIndex;
                            final isRecent = queryEmpty && _recentRoutes.contains(item.route);

                            return InkWell(
                              onTap: () => _navegarPara(item),
                              onHover: (hovered) {
                                if (hovered && _selectedIndex != index) {
                                  setState(() => _selectedIndex = index);
                                }
                              },
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2.5),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFF00E5FF).withValues(alpha: 0.12)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(
                                    color: isSelected
                                        ? const Color(0xFF00E5FF).withValues(alpha: 0.5)
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: item.color.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(color: item.color.withValues(alpha: 0.35)),
                                      ),
                                      child: Icon(item.icon, color: item.color, size: 18),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  item.title,
                                                  style: alnText(
                                                    13.5,
                                                    weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                                    color: Colors.white,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: item.color.withValues(alpha: 0.14),
                                                  borderRadius: BorderRadius.circular(5),
                                                ),
                                                child: Text(
                                                  item.category,
                                                  style: alnText(9.5, weight: FontWeight.w700, color: item.color),
                                                ),
                                              ),
                                              if (isRecent) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFF00E5FF).withValues(alpha: 0.14),
                                                    borderRadius: BorderRadius.circular(5),
                                                  ),
                                                  child: Text(
                                                    'RECENTE',
                                                    style: alnText(9, weight: FontWeight.w800, color: const Color(0xFF00E5FF)),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            item.description ?? item.route,
                                            style: alnText(11, color: kAlnTextSec),
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (isSelected)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF00E5FF).withValues(alpha: 0.18),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                              color: const Color(0xFF00E5FF).withValues(alpha: 0.4)),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Abrir',
                                              style: alnText(10.5, weight: FontWeight.w800, color: const Color(0xFF00E5FF)),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(Icons.keyboard_return_rounded, size: 12, color: Color(0xFF00E5FF)),
                                          ],
                                        ),
                                      )
                                    else
                                      const Icon(Icons.chevron_right_rounded, size: 18, color: kAlnBorder),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),

                // ── Rodapé Informativo ──
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: const BoxDecoration(
                    color: kAlnBackground,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(18)),
                    border: Border(top: BorderSide(color: kAlnBorder)),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _hintPair('↑↓', 'Navegar'),
                          _hintPair('↵', 'Abrir'),
                          _hintPair('Tab', 'Categoria'),
                          _hintPair('Ctrl+K ou /', 'Atalho'),
                        ],
                      ),
                      Text(
                        '${telas.length} telas',
                        style: alnText(10.5, weight: FontWeight.w700, color: const Color(0xFF00E5FF)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kbdBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Text(
        text,
        style: alnText(10, color: kAlnTextSec, weight: FontWeight.w700),
      ),
    );
  }

  Widget _hintPair(String kbd, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _kbdBadge(kbd),
        const SizedBox(width: 5),
        Text(label, style: alnText(10.5, color: kAlnTextSec)),
      ],
    );
  }
}

/// Widget do campo de pesquisa para inclusão direta na Navbar do Triforce.
class TriforceNavSearchField extends StatefulWidget {
  final bool compact;
  const TriforceNavSearchField({super.key, this.compact = false});

  @override
  State<TriforceNavSearchField> createState() => _TriforceNavSearchFieldState();
}

class _TriforceNavSearchFieldState extends State<TriforceNavSearchField> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    if (widget.compact) {
      return IconButton(
        tooltip: 'Pesquisar telas do app (Ctrl+K)',
        icon: const Icon(Icons.search_rounded, size: 20, color: kAlnTextSec),
        onPressed: () => showTriforceSearchDialog(context),
      );
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () => showTriforceSearchDialog(context),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: _hovered
                ? Colors.white.withValues(alpha: 0.08)
                : kAlnBackground.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _hovered
                  ? kAlnPrimary.withValues(alpha: 0.5)
                  : kAlnBorder,
              width: 1,
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final showShortcut = constraints.maxWidth >= 190;
              final showText = constraints.maxWidth >= 120;

              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.search_rounded,
                    size: 16,
                    color: _hovered ? const Color(0xFFA78BFA) : kAlnTextSec,
                  ),
                  if (showText) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Pesquisar telas do app...',
                        overflow: TextOverflow.ellipsis,
                        style: alnText(
                          11.5,
                          color: _hovered ? Colors.white : kAlnTextSec,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                  if (showShortcut) ...[
                    const SizedBox(width: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Text(
                        'Ctrl K',
                        style: alnText(
                          9.5,
                          color: kAlnTextSec,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
