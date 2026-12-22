/// Vocabulário do setor de uma Infraestrutura de IA, usado para montar os prompts de IA
/// (mercado, nichos, dores, persona, oferta) sem texto de outro setor.
///
/// O padrão é o ImobGrowth ([kImobSector]): os prompts dele não mudam. Cada nova infra
/// (ver `InfraWorkspaceConfig`) traz o seu.
class InfraSector {
  /// "setor imobiliário brasileiro": entra em "analista do ..." e "específico para o ...".
  final String sectorBr;

  /// Linha "Setor:" do contexto da infraestrutura.
  final String sectorLine;

  /// Como chamar o cliente final da infra ("corretor", "dono de restaurante").
  final String customer;

  /// Porte típico do cliente, para preços ("corretor autônomo e imobiliária pequena").
  final String customerSmall;

  /// "O que o produto já faz", no contexto dos prompts.
  final String productDoes;

  /// Exemplo de nome de nicho no JSON de exemplo.
  final String nicheExample;

  /// Escopo do mapeamento de mercado ("de intermediação imobiliária no Brasil (...)").
  final String marketScope;

  /// "mercado imobiliário brasileiro", no papel do analista do prompt de mercado.
  final String marketAnalyst;

  /// Números-chave sugeridos para o contexto do setor.
  final String statExamples;

  /// Concorrentes típicos do mercado (lista em texto).
  final String competitors;

  /// Tendências e regulação típicas do setor.
  final String regulation;

  /// Quem percorre a jornada ("cliente final do corretor").
  final String journeyOwner;

  /// Exemplos do JSON de mercado.
  final String exampleStatLabel;
  final String exampleSegment;
  final List<String> touchpoints;
  final String playerKinds;
  final String nichePlayerKinds;
  final String nicheTools;
  final String nichePlayersLine;

  /// Matéria-prima do mecanismo ("leads, imóveis, conversas").
  final String inputExample;

  /// Unidade de volume do porte do cliente ("leads por mês").
  final String volumeUnit;

  /// Precificação: exemplo de variável de performance ("vendas fechadas pelo canal do corretor").
  final String performanceExample;

  /// Faixa típica de setup do modelo "projeto" ("R\$ 5 mil a R\$ 30 mil").
  final String projectSetupRange;

  /// O que o cliente recebe por mês ("leads/contatos").
  final String opportunityUnit;

  /// O que o cliente ganha por venda ("comissão/contribuição").
  final String saleMarginHint;

  /// Números de exemplo do JSON de precificação (oportunidades por mês e margem por venda, em R\$).
  final int exampleOpportunities;
  final int exampleSaleMargin;

  const InfraSector({
    required this.sectorBr,
    required this.sectorLine,
    required this.customer,
    required this.customerSmall,
    required this.productDoes,
    required this.nicheExample,
    required this.marketScope,
    required this.marketAnalyst,
    required this.statExamples,
    required this.competitors,
    required this.regulation,
    required this.journeyOwner,
    required this.exampleStatLabel,
    required this.exampleSegment,
    required this.touchpoints,
    required this.playerKinds,
    required this.nichePlayerKinds,
    required this.nicheTools,
    required this.nichePlayersLine,
    required this.inputExample,
    required this.volumeUnit,
    required this.performanceExample,
    required this.projectSetupRange,
    required this.opportunityUnit,
    required this.saleMarginHint,
    required this.exampleOpportunities,
    required this.exampleSaleMargin,
  });
}

const kImobSector = InfraSector(
  sectorBr: 'setor imobiliário brasileiro',
  sectorLine: 'mercado imobiliário brasileiro (corretores autônomos e imobiliárias)',
  customer: 'corretor',
  customerSmall: 'corretor autônomo e imobiliária pequena',
  productDoes:
      'app do corretor para cadastrar imóveis, site-catálogo com a marca do corretor, contato pelo WhatsApp e painel com os imóveis.',
  nicheExample: 'Corretor autônomo de imóveis usados',
  marketScope: 'de intermediação imobiliária no Brasil (corretores de imóveis autônomos e imobiliárias)',
  marketAnalyst: 'mercado imobiliário brasileiro',
  statExamples: 'corretores ativos, imobiliárias, transações por ano, volume financeiro, tempo médio de venda, comissão média',
  competitors: 'CRMs imobiliários, portais, construtores de site, ferramentas de atendimento',
  regulation: 'CRECI/COFECI, LGPD, portais, crédito imobiliário/juros',
  journeyOwner: 'cliente final do corretor',
  exampleStatLabel: 'corretores ativos no Brasil',
  exampleSegment: 'Corretor autônomo',
  touchpoints: ['Portais', 'Instagram'],
  playerKinds: 'CRM | portal | site | outro',
  nichePlayerKinds: 'CRM | portal | site | agência | outro',
  nicheTools: 'o que ele já usa hoje (CRM, planilha, portais...)',
  nichePlayersLine: 'CRMs, portais, agências, ferramentas',
  inputExample: 'leads, imóveis, conversas',
  volumeUnit: 'leads por mês',
  performanceExample: 'vendas fechadas pelo canal do corretor',
  projectSetupRange: 'R\$ 5 mil a R\$ 30 mil',
  opportunityUnit: 'leads/contatos',
  saleMarginHint: 'comissão/contribuição',
  exampleOpportunities: 40,
  exampleSaleMargin: 6000,
);

/// Growth Restaurante: oferta e produto ainda em definição; os textos são hipóteses.
const kRestauranteSector = InfraSector(
  sectorBr: 'setor de alimentação fora do lar brasileiro (restaurantes e bares)',
  sectorLine: 'alimentação fora do lar no Brasil (restaurantes, bares e similares)',
  customer: 'dono de restaurante',
  customerSmall: 'restaurante e bar de pequeno e médio porte',
  productDoes:
      'ainda em definição: atendimento e vendas por IA no WhatsApp para restaurantes e bares (sem produto no ar ainda).',
  nicheExample: 'Pizzaria com delivery',
  marketScope: 'de alimentação fora do lar no Brasil (restaurantes e bares)',
  marketAnalyst: 'mercado brasileiro de alimentação fora do lar',
  statExamples:
      'restaurantes e bares ativos, faturamento do setor, ticket médio, taxa de recompra, participação do delivery, margem média',
  competitors: 'sistemas de PDV e gestão, plataformas de delivery, cardápios digitais, ferramentas de atendimento',
  regulation: 'vigilância sanitária, LGPD, taxas dos marketplaces de delivery, legislação trabalhista do setor',
  journeyOwner: 'cliente final do restaurante',
  exampleStatLabel: 'restaurantes e bares ativos no Brasil',
  exampleSegment: 'Restaurante de bairro',
  touchpoints: ['Google Maps', 'Instagram', 'iFood'],
  playerKinds: 'PDV | delivery | cardápio digital | outro',
  nichePlayerKinds: 'PDV | delivery | cardápio digital | agência | outro',
  nicheTools: 'o que ele já usa hoje (PDV, planilha, iFood...)',
  nichePlayersLine: 'PDVs, plataformas de delivery, agências, ferramentas',
  inputExample: 'pedidos, cardápio, conversas',
  volumeUnit: 'pedidos por mês',
  performanceExample: 'pedidos feitos pelo WhatsApp do restaurante',
  // Hipótese a validar: faixa menor que a do setor imobiliário, por causa do porte dos restaurantes.
  projectSetupRange: 'R\$ 2 mil a R\$ 15 mil',
  opportunityUnit: 'pedidos/contatos de clientes',
  saleMarginHint: 'margem de contribuição',
  exampleOpportunities: 600,
  exampleSaleMargin: 15,
);

/// FightGrowth (academias de artes marciais, app FitFlow): os textos são hipóteses a validar.
const kFightSector = InfraSector(
  sectorBr: 'setor de academias de artes marciais brasileiro',
  sectorLine: 'academias, centros de treinamento e escolas de artes marciais no Brasil',
  customer: 'dono de academia',
  customerSmall: 'academia de artes marciais de pequeno e médio porte',
  productDoes:
      'FitFlow: app da academia (PWA e APK) com alunos, turmas, graduação, mensalidades por Pix e cobrança automática no WhatsApp.',
  nicheExample: 'Academia de jiu-jitsu de bairro',
  marketScope: 'de academias de artes marciais no Brasil (jiu-jitsu, muay thai, karatê, judô e similares)',
  marketAnalyst: 'mercado brasileiro de academias de artes marciais',
  statExamples:
      'academias e centros de treinamento ativos, praticantes, mensalidade média, evasão mensal de alunos, inadimplência, alunos por academia',
  competitors: 'sistemas de gestão de academia, controle em planilha, ferramentas de cobrança e de atendimento',
  regulation: 'LGPD (inclusive dados de menores), federações e confederações das modalidades, regras de educação física',
  journeyOwner: 'aluno da academia',
  exampleStatLabel: 'academias de artes marciais no Brasil',
  exampleSegment: 'Academia de bairro',
  touchpoints: ['Instagram', 'Indicação', 'Google Maps'],
  playerKinds: 'gestão | cobrança | app do aluno | outro',
  nichePlayerKinds: 'gestão | cobrança | app do aluno | agência | outro',
  nicheTools: 'o que ele já usa hoje (planilha, caderno, sistema de academia...)',
  nichePlayersLine: 'sistemas de gestão, apps de cobrança, agências, ferramentas',
  inputExample: 'alunos, mensalidades, presenças, conversas',
  volumeUnit: 'alunos ativos',
  performanceExample: 'matrículas vindas do WhatsApp da academia',
  projectSetupRange: 'R\$ 500 a R\$ 5 mil',
  opportunityUnit: 'interessados em aula experimental',
  saleMarginHint: 'margem por aluno matriculado',
  exampleOpportunities: 30,
  exampleSaleMargin: 600,
);

/// AutoGrowth (revendas multimarcas de carros e motos, app AutoFlow): os textos são hipóteses a validar.
const kAutoSector = InfraSector(
  sectorBr: 'setor de revenda de veículos usados e seminovos brasileiro',
  sectorLine: 'revendas multimarcas de carros e motos no Brasil',
  customer: 'dono de revenda',
  customerSmall: 'revenda multimarcas de pequeno e médio porte',
  productDoes: 'AutoFlow: app da revenda com estoque, consulta FIPE, vendas parceladas e cobrança.',
  nicheExample: 'Revenda multimarcas de carros e motos',
  marketScope: 'de revenda de veículos usados e seminovos no Brasil (lojas multimarcas de carros e motos)',
  marketAnalyst: 'mercado brasileiro de revenda de veículos',
  statExamples:
      'revendas ativas, veículos usados vendidos por ano, ticket médio, tempo médio de estoque, margem por veículo, participação do financiamento',
  competitors: 'sistemas de gestão de revenda, portais de anúncio de veículos, CRMs, controle em planilha, ferramentas de atendimento',
  regulation: 'Código de Defesa do Consumidor (garantia de usados), LGPD, Detran e transferência de veículos, crédito e financiamento',
  journeyOwner: 'comprador do veículo',
  exampleStatLabel: 'revendas de veículos ativas no Brasil',
  exampleSegment: 'Revenda de bairro',
  touchpoints: ['Portais de anúncio', 'Instagram', 'WhatsApp'],
  playerKinds: 'gestão | portal | CRM | outro',
  nichePlayerKinds: 'gestão | portal | CRM | agência | outro',
  nicheTools: 'o que ele já usa hoje (planilha, portais, sistema de revenda...)',
  nichePlayersLine: 'sistemas de revenda, portais de anúncio, agências, ferramentas',
  inputExample: 'veículos, interessados, parcelas, conversas',
  volumeUnit: 'veículos vendidos por mês',
  performanceExample: 'vendas vindas do WhatsApp da revenda',
  // Hipótese a validar.
  projectSetupRange: 'R\$ 2 mil a R\$ 15 mil',
  opportunityUnit: 'interessados em veículos',
  saleMarginHint: 'margem por veículo vendido',
  exampleOpportunities: 80,
  exampleSaleMargin: 3000,
);
