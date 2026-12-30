import { withPublishedPlans } from "./catalog";

/**
 * Conteúdo do site Growth Restaurante. Espelha `frontend/lib/features/alinhamento/data/infra_site_io.dart`
 * (editor no Triforce). O servidor devolve o conteúdo publicado; esta cópia é o fallback para o site
 * nunca ficar vazio (API fora do ar ou nada publicado ainda).
 */
export type SystemPageContent = {
  problemsTitle: string;
  hero: { eyebrow: string; title: string; subtitle: string; ctaLabel: string };
  problems: { title: string; text: string }[];
  features: { title: string; text: string; bullets: string[] }[];
  integrations: { title: string; text: string; items: string[] };
  stats: { value: string; label: string }[];
  testimonials: { name: string; role: string; quote: string }[];
  seo: { title: string; paragraphs: string[] };
  faq: { q: string; a: string }[];
  cta: { title: string; label: string };
};

export type PricingPlan = {
  name: string;
  tagline: string;
  price: string;
  period: string;
  /** Valor mensal no plano anual. Vazio = sem opção anual para este plano. */
  annualPrice: string;
  annualNote: string;
  /** Linha antes da lista, ex.: "Tudo do Essencial, mais:". */
  lead: string;
  features: string[];
  badge: string;
  highlight: boolean;
  ctaLabel: string;
  note: string;
};

export type PricingContent = {
  hero: { eyebrow: string; title: string; subtitle: string };
  plans: PricingPlan[];
  custom: { title: string; text: string; ctaLabel: string };
  /** Montador de plano personalizado. `price`: mensal em reais ("15" ou "15,90"); vazio = sob consulta. */
  builder: { title: string; text: string; sendLabel: string; modules: { title: string; text: string; price: string }[] };
  /** Linhas no formato "Recurso | valor do plano 1 | valor do plano 2 | ..." (sim, não ou texto livre). */
  comparison: { title: string; subtitle: string; groups: { title: string; rows: string[] }[] };
  compare: { withoutTitle: string; without: string[]; withTitle: string; with: string[] };
  steps: { title: string; text: string }[];
  faq: { q: string; a: string }[];
  cta: { title: string; label: string };
};

export type HomeContent = {
  heroNote: string;
  facts: string[];
  whyTitle: string;
  why: { title: string; text: string }[];
  compareTitle: string;
  solutionsTitle: string;
  solutions: { title: string; text: string; href: string }[];
};

export type ResourcesContent = {
  hero: { eyebrow: string; title: string; subtitle: string; ctaLabel: string };
  groups: { title: string; text: string; items: string[] }[];
  faq: { q: string; a: string }[];
};

export type SupportContent = {
  hero: { eyebrow: string; title: string; subtitle: string };
  searchPlaceholder: string;
  /** Cada artigo é uma linha "Pergunta | Resposta". */
  topics: { title: string; articles: string[] }[];
  contact: { title: string; text: string; hours: string };
};

export type SiteContent = {
  theme: { accent: string };
  hero: { eyebrow: string; title: string; subtitle: string; ctaLabel: string; ctaUrl: string };
  metrics: { value: string; label: string }[];
  layers: { id: string; title: string; text: string }[];
  modules: { title: string; text: string }[];
  testimonials: { name: string; role: string; quote: string }[];
  faq: { q: string; a: string }[];
  contact: { whatsapp: string; email: string };
  systems: { churrascaria: SystemPageContent };
  solutions: { garcom: SystemPageContent; gestao: SystemPageContent };
  pricing: PricingContent;
  home: HomeContent;
  resources: ResourcesContent;
  support: SupportContent;
};

export const DEFAULT_CHURRASCARIA: SystemPageContent = {
  problemsTitle: "Sua churrascaria está com o giro de mesa lento?",
  hero: {
    eyebrow: "Sistema para churrascaria",
    title: "Controle total da sua churrascaria, do salão à cozinha.",
    subtitle:
      "Mesas, comandas, cozinha e faturamento conversando entre si, para você vender mais e perder menos no rodízio, no à la carte e no delivery.",
    ctaLabel: "Quero ver em ação",
  },
  problems: [
    { title: "Atendimento demorado", text: "Comanda no papel, pedido que se perde e mesa esperando: o giro cai e o cliente não volta." },
    { title: "Cozinha desconectada", text: "O pedido chega atrasado ou errado na churrasqueira porque ninguém avisa a tempo." },
    { title: "Fechamento no escuro", text: "Sem dados confiáveis, você só descobre o lucro do mês quando já não dá para corrigir." },
    { title: "Estoque no achismo", text: "Carne que acaba no meio do serviço ou sobra e estraga, sem controle do que entra e sai." },
    { title: "Delivery separado do salão", text: "Dois sistemas, duas telas e retrabalho para conciliar o que cada canal vendeu." },
    { title: "Equipe sem processo", text: "Cada garçom faz de um jeito, e fica difícil treinar e escalar a operação." },
  ],
  features: [
    {
      title: "Salão e comandas sem atrito",
      text: "Abra mesas, lance pedidos e acompanhe cada comanda em tempo real, no celular do garçom ou no PDV Windows.",
      bullets: ["Mesas e comandas", "União de mesas no PDV", "Recebimento no caixa, pelo PDV Windows"],
    },
    {
      title: "Pedido direto para a cozinha",
      text: "Lance o pedido na mesa e imprima para a cozinha, sem papel solto e sem recado de boca em boca.",
      bullets: ["Impressão do pedido para a cozinha", "Pré-visualização antes de imprimir", "Menos erro e menos retrabalho"],
    },
    {
      title: "Caixa no PDV, gestão no painel",
      text: "O caixa recebe no PDV Windows e o dono acompanha vendas e relatórios no painel web.",
      bullets: ["Faturamento por período e canal", "Fechamento de caixa no PDV", "Relatórios no painel do dono"],
    },
  ],
  integrations: {
    title: "Tudo conectado numa só infraestrutura",
    text: "As aplicações da ChefGrowth compartilham os mesmos dados, então o que é lançado no salão aparece no PDV e no painel do dono.",
    items: ["PDV Windows", "App do Garçom", "Painel do dono"],
  },
  stats: [],
  testimonials: [],
  seo: {
    title: "Gestão de churrascaria: do rodízio ao delivery em um só sistema",
    paragraphs: [
      "Uma churrascaria opera com muitos pedidos ao mesmo tempo, itens que dependem do ponto da carne e um fluxo intenso entre salão e cozinha. Por isso, controlar tudo no papel ou em planilhas custa caro em tempo, erro e cliente insatisfeito.",
      "Com um sistema para churrascaria integrado, mesas, comandas, cozinha e financeiro passam a funcionar como uma operação só, e o dono ganha visão do negócio em tempo real.",
    ],
  },
  faq: [
    { q: "O sistema serve para rodízio e à la carte?", a: "Sim. Você controla mesas e comandas nos dois formatos e acompanha o faturamento por período." },
    { q: "Funciona sem internet?", a: "O PDV para Windows opera offline e sincroniza quando a conexão volta." },
    { q: "Atende delivery e salão no mesmo sistema?", a: "Sim. Os canais compartilham os mesmos dados e o mesmo faturamento." },
    { q: "Como começo?", a: "Preencha o formulário no topo da página e falamos com você pelo WhatsApp para uma demonstração." },
  ],
  cta: { title: "Pronto para transformar a gestão da sua churrascaria?", label: "Agendar minha demonstração" },
};

export const DEFAULT_GARCOM: SystemPageContent = {
  problemsTitle: "Cansado de erros nos pedidos e de garçom sobrecarregado?",
  hero: {
    eyebrow: "App do Garçom",
    title: "App do Garçom: a comanda no celular que agiliza o salão.",
    subtitle:
      "Lance pedidos direto da mesa, sem papel e sem correria até o caixa. Cada garçom entra com o próprio usuário e vê só o que precisa: as mesas.",
    ctaLabel: "Quero ver em ação",
  },
  problems: [
    { title: "Pedido no papel", text: "Letra ruim, comanda perdida e item esquecido viram prejuízo e cliente chateado." },
    { title: "Ida e volta ao caixa", text: "O garçom sai da mesa para lançar o pedido e o atendimento demora." },
    { title: "Mesa sem dono", text: "Ninguém sabe quem atende cada mesa, e a conta fica confusa no fechamento." },
    { title: "Erro de lançamento", text: "Item errado ou duplicado só aparece na hora de cobrar." },
    { title: "Acesso demais para a equipe", text: "Quem só deveria atender enxerga caixa e financeiro." },
    { title: "Conta que demora", text: "O cliente pede a conta e o aviso demora a chegar ao caixa." },
  ],
  features: [
    {
      title: "Mesas e comandas na palma da mão",
      text: "Abra a mesa, defina o garçom responsável e lance os itens pelo celular, no próprio salão.",
      bullets: ["Abertura de mesa e garçom responsável", "Lançamento e remoção de itens", "Mapa do salão com o status das mesas"],
    },
    {
      title: "Conta pedida direto da mesa",
      text: "O garçom avisa que a mesa pediu a conta e manda imprimir no computador. O recebimento é no caixa, no PDV Windows.",
      bullets: ["Aviso de conta pedida", "Impressão da conta no computador", "Recebimento só no caixa"],
    },
    {
      title: "Pedido para a cozinha sem papel solto",
      text: "Envie o pedido e imprima para a cozinha, com pré-visualização antes de imprimir.",
      bullets: ["Impressão do pedido para a cozinha", "Pré-visualização do pedido", "Menos erro de comunicação"],
    },
    {
      title: "Cada garçom vê só o que precisa",
      text: "O perfil de garçom tem acesso restrito às mesas, e caixa e gestão ficam protegidos.",
      bullets: ["Usuário individual por garçom", "Acesso restrito às mesas", "Caixa e financeiro protegidos"],
    },
  ],
  integrations: {
    title: "Conectado ao PDV e ao painel do dono",
    text: "O que o garçom lança aparece no PDV e no painel do dono, sem digitar duas vezes.",
    items: ["App do Garçom", "PDV Windows", "Painel do dono"],
  },
  stats: [],
  testimonials: [],
  seo: {
    title: "Comanda digital para garçom: mais agilidade no atendimento",
    paragraphs: [
      "No salão, cada minuto entre o pedido e a cozinha pesa na experiência do cliente. Lançar a comanda direto do celular reduz o vai e volta do garçom e diminui os erros de anotação.",
      "Com o App do Garçom integrado ao PDV Windows, o pedido lançado na mesa já vale para o caixa, e o dono mantém o controle de quem acessa o quê.",
    ],
  },
  faq: [
    { q: "O que é o App do Garçom?", a: "É o acesso do garçom ao sistema pelo celular, com perfil próprio para atender mesas e lançar comandas." },
    { q: "O garçom vê o caixa e o financeiro?", a: "Não. O perfil de garçom tem acesso restrito às mesas; o caixa fica no PDV Windows e a gestão no painel web do dono." },
    { q: "Preciso instalar algum aplicativo?", a: "O app funciona no navegador do celular (PWA) e também pode ser instalado como app Android com a marca do seu restaurante." },
    { q: "E se a internet cair?", a: "O app avisa quando está offline. Para operar sem internet, o PDV para Windows sincroniza quando a conexão volta." },
  ],
  cta: { title: "Pronto para agilizar o atendimento do seu salão?", label: "Quero o App do Garçom" },
};

export const DEFAULT_GESTAO: SystemPageContent = {
  problemsTitle: "Você sabe quanto o seu restaurante lucrou de verdade?",
  hero: {
    eyebrow: "Painel de Gestão",
    title: "Controle seu restaurante pelo Painel de Gestão na web.",
    subtitle:
      "Financeiro, relatórios, estoque, cardápio, equipe e loja num painel web do dono, para decidir com dados mesmo longe do restaurante.",
    ctaLabel: "Quero ver em ação",
  },
  problems: [
    { title: "Lucro no escuro", text: "Sem números confiáveis, o resultado do mês só aparece quando já não dá para corrigir." },
    { title: "Caixa sem controle", text: "Abertura e fechamento sem registro dificultam achar diferenças." },
    { title: "Estoque no achismo", text: "Falta e sobra de insumos sem controle de entrada e saída." },
    { title: "Equipe sem gestão", text: "Cadastro espalhado e sem perfil de acesso por função." },
    { title: "Fiado perdido", text: "Valores a receber anotados em caderno e esquecidos." },
    { title: "Decisão no feeling", text: "Preço e cardápio mudam sem olhar para o que realmente vende." },
  ],
  features: [
    {
      title: "Visão geral do restaurante",
      text: "A primeira tela do painel mostra como está o restaurante no dia, com os caixas abertos no PDV.",
      bullets: ["Resumo do dia", "Caixas abertos no PDV", "Acesso do dono pelo navegador"],
    },
    {
      title: "Financeiro em dia",
      text: "Lançamentos, contas a pagar, fiado e acerto de garçons. O caixa é operado no PDV Windows e acompanhado no painel.",
      bullets: ["Lançamentos e contas a pagar", "Controle de fiado", "Acerto de garçons"],
    },
    {
      title: "Relatórios para decidir",
      text: "Vendas, itens vendidos, fluxo de caixa e DRE para entender o desempenho e decidir melhor.",
      bullets: ["Vendas por período e pagamento", "Itens vendidos", "Fluxo de caixa e DRE"],
    },
    {
      title: "Cardápio, estoque, equipe e loja",
      text: "Mantenha cardápio, estoque, equipe e dados da loja organizados no mesmo lugar.",
      bullets: ["Categorias e itens, com pausa e ativação", "Controle de estoque", "Cadastro de equipe por função"],
    },
  ],
  integrations: {
    title: "O painel que enxerga todo o salão",
    text: "O que o App do Garçom e o PDV Windows registram chega ao painel, sem digitar duas vezes.",
    items: ["Painel do dono", "PDV Windows", "App do Garçom"],
  },
  stats: [],
  testimonials: [],
  seo: {
    title: "Gestão de restaurante na web: financeiro, relatórios e estoque",
    paragraphs: [
      "Quem administra um restaurante precisa de respostas rápidas: quanto vendeu, como está o caixa, o que falta no estoque. Reunir isso num painel web evita planilhas soltas e decisões no escuro.",
      "Com o Painel de Gestão integrado ao PDV Windows e ao App do Garçom, os dados da operação chegam sozinhos, e o dono acompanha o negócio de onde estiver.",
    ],
  },
  faq: [
    { q: "O que o Painel de Gestão mostra?", a: "Visão geral, cardápio, equipe, financeiro, relatórios, estoque e loja. O caixa é operado no PDV Windows." },
    { q: "Preciso instalar um app para a gestão?", a: "Não. A gestão é um painel web, aberto no navegador. O app Android é só para o garçom." },
    { q: "Controla o fiado?", a: "Sim. No painel web você acompanha os valores e registra os pagamentos parciais de cada cliente." },
    { q: "Quem pode acessar a gestão?", a: "Os usuários com perfil de administrador, no painel web. Garçom usa o app e o caixa usa o PDV Windows." },
  ],
  cta: { title: "Pronto para organizar a gestão do seu restaurante?", label: "Quero o Painel de Gestão" },
};

export const DEFAULT_PRICING: PricingContent = {
  hero: {
    eyebrow: "Planos e preços",
    title: "O plano certo para o seu restaurante.",
    subtitle: "Valores claros, pagamento por Pix e sem limite de mesas. Escolha o plano e comece a usar.",
  },
  plans: [
    {
      name: "Essencial",
      tagline: "Para começar com salão e caixa.",
      price: "70",
      period: "/mês",
      annualPrice: "",
      annualNote: "Cobrado por ano",
      lead: "Inclui:",
      features: ["Mesas e comandas", "Comanda rápida", "Cardápio com categorias e itens", "Caixa no PDV Windows: abertura e fechamento", "Balcão"],
      badge: "",
      highlight: false,
      ctaLabel: "Quero o Essencial",
      note: "Pagamento por Pix.",
    },
    {
      name: "Profissional",
      tagline: "Para salão, caixa e gestão trabalhando juntos.",
      price: "99,90",
      period: "/mês",
      annualPrice: "",
      annualNote: "Cobrado por ano",
      lead: "Tudo do Essencial, mais:",
      features: ["App do Garçom", "Painel de Gestão na web", "Financeiro e relatórios", "Controle de estoque", "Controle de fiado", "Equipe por função"],
      badge: "Mais escolhido",
      highlight: true,
      ctaLabel: "Quero o Profissional",
      note: "Pagamento por Pix.",
    },
    {
      name: "Rede",
      tagline: "Para quem tem mais de uma unidade.",
      price: "Sob consulta",
      period: "",
      annualPrice: "",
      annualNote: "",
      lead: "Tudo do Profissional, mais:",
      features: ["Apoio para várias unidades", "App Android do garçom com a marca do restaurante", "Implantação combinada com a nossa equipe"],
      badge: "",
      highlight: false,
      ctaLabel: "Falar com a gente",
      note: "Valores combinados conforme a operação.",
    },
  ],
  custom: {
    title: "Monte um plano do seu jeito",
    text: "Escolha só os módulos que o seu restaurante precisa e envie para a nossa equipe.",
    ctaLabel: "Configurar plano",
  },
  builder: {
    title: "Monte seu plano",
    text: "Marque os módulos que você quer. A nossa equipe confirma o valor e combina a implantação com você.",
    sendLabel: "Enviar pelo WhatsApp",
    modules: [
      { title: "Salão e comandas", text: "Mesas, comandas e comanda rápida.", price: "" },
      { title: "Caixa e balcão", text: "Abertura e fechamento de caixa e vendas no balcão, no PDV Windows.", price: "" },
      { title: "App do Garçom", text: "Comanda no celular, com acesso restrito às mesas.", price: "" },
      { title: "Painel de Gestão", text: "Painel web com a visão do negócio para o dono.", price: "" },
      { title: "Financeiro e relatórios", text: "Lançamentos financeiros e relatórios por tipo.", price: "" },
      { title: "Controle de estoque", text: "Entradas e saídas de insumos.", price: "" },
      { title: "Controle de fiado", text: "Valores a receber e pagamentos parciais.", price: "" },
      { title: "Equipe por função", text: "Cadastro de equipe com perfis de acesso.", price: "" },
      { title: "App do garçom para Android com a sua marca", text: "APK do garçom com a identidade do restaurante.", price: "" },
    ],
  },
  comparison: {
    title: "Compare os planos",
    subtitle: "Veja lado a lado o que cada plano inclui.",
    groups: [
      {
        title: "Salão e comandas",
        rows: ["Mesas e comandas | sim | sim | sim", "Comanda rápida | sim | sim | sim", "App do Garçom | não | sim | sim"],
      },
      {
        title: "Caixa e vendas",
        rows: ["Caixa no PDV Windows | sim | sim | sim", "Balcão | sim | sim | sim", "Controle de fiado | não | sim | sim"],
      },
      {
        title: "Gestão do negócio",
        rows: ["Painel de Gestão na web | não | sim | sim", "Financeiro e relatórios | não | sim | sim", "Controle de estoque | não | sim | sim"],
      },
      {
        title: "Cardápio e equipe",
        rows: ["Cardápio com categorias e itens | sim | sim | sim", "Equipe por função | não | sim | sim"],
      },
      {
        title: "Limites",
        rows: ["Mesas | Ilimitadas | Ilimitadas | Ilimitadas", "Usuários | Ilimitados | Ilimitados | Ilimitados", "Produtos | Ilimitados | Ilimitados | Ilimitados"],
      },
      {
        title: "Para redes",
        rows: [
          "Apoio para várias unidades | não | não | sim",
          "App Android do garçom com a marca | não | não | sim",
          "Implantação combinada com a nossa equipe | não | não | sim",
        ],
      },
    ],
  },
  compare: {
    withoutTitle: "Sem sistema",
    without: ["Comanda no papel e item esquecido", "Caixa sem registro de abertura e fechamento", "Fiado anotado em caderno", "Resultado do mês no escuro"],
    withTitle: "Com a ChefGrowth",
    with: ["Comanda lançada no celular do garçom", "Caixa no PDV com histórico de aberturas e fechamentos", "Fiado com valores e pagamentos registrados", "Vendas, financeiro e relatórios num só lugar"],
  },
  steps: [
    { title: "Fale com a gente", text: "Chame no WhatsApp e conte como é a operação do seu restaurante." },
    { title: "Configure o sistema", text: "Cadastre cardápio e equipe no painel, as mesas no PDV, e comece a usar." },
    { title: "Pague por Pix", text: "A mensalidade é gerada no painel do dono, com QR Code e copia e cola." },
  ],
  faq: [
    { q: "Quanto custa?", a: "Os planos começam em R$ 70,00 por mês. O plano Rede é sob consulta." },
    { q: "Existe limite de mesas, usuários ou produtos?", a: "Não. Os planos não limitam mesas, usuários nem produtos." },
    { q: "Como eu pago?", a: "Por Pix, gerado no painel web do dono. Para renovar, basta gerar um novo Pix." },
    { q: "Posso cancelar?", a: "Sim, o cancelamento é fácil e pode ser feito a qualquer momento." },
    { q: "Funciona sem internet?", a: "O PDV para Windows opera offline e sincroniza quando a conexão volta." },
  ],
  cta: { title: "Pronto para organizar o seu restaurante?", label: "Quero assinar" },
};

export const DEFAULT_HOME: HomeContent = {
  heroNote: "A partir de R$ 70/mês · sem limite de mesas · cancele quando quiser",
  facts: ["Planos a partir de R$ 70/mês", "Sem limite de mesas e usuários", "PDV opera offline", "App do Garçom e painel do dono"],
  whyTitle: "Por que escolher a ChefGrowth?",
  why: [
    { title: "Simples", text: "Planos claros, a partir de R$ 70/mês, com pagamento por Pix e sem limite de mesas." },
    { title: "Completo", text: "Salão, caixa, financeiro, cardápio, equipe e relatórios no mesmo sistema." },
    { title: "Conectado", text: "O que o garçom lança chega ao PDV e ao painel do dono, sem digitar duas vezes." },
  ],
  compareTitle: "O que muda no seu restaurante",
  solutionsTitle: "Soluções para cada parte da operação",
  solutions: [
    { title: "Sistema para churrascaria", text: "Mesas, comandas e faturamento num só sistema.", href: "/sistemas/churrascaria" },
    { title: "App do Garçom", text: "Comanda no celular, direto da mesa.", href: "/solucoes/app-do-garcom" },
    { title: "Painel de Gestão", text: "Financeiro, relatórios e estoque no painel web do dono.", href: "/solucoes/app-de-gestao" },
    { title: "Planos e preços", text: "Três planos, a partir de R$ 70/mês.", href: "/planos" },
  ],
};

export const DEFAULT_RESOURCES: ResourcesContent = {
  hero: {
    eyebrow: "Recursos",
    title: "Tudo o que o seu restaurante usa no dia a dia.",
    subtitle: "Salão, caixa, cardápio, equipe e gestão no mesmo sistema, com app para o garçom, painel web para o dono e PDV no caixa.",
    ctaLabel: "Falar com a gente",
  },
  groups: [
    {
      title: "Salão e comandas",
      text: "O atendimento da mesa ao fechamento da conta.",
      items: [
        "Abertura de mesa e garçom responsável",
        "Comandas, inclusive avulsas no PDV",
        "Comanda rápida no PDV",
        "Lançamento e remoção de itens",
        "União de mesas no PDV",
        "Histórico de mesas no PDV",
        "Impressão do pedido para a cozinha, com pré-visualização",
      ],
    },
    {
      title: "Caixa e vendas",
      text: "O dinheiro do restaurante sob controle, no PDV Windows.",
      items: [
        "Abertura e fechamento de caixa",
        "Painel do caixa",
        "Balcão e delivery",
        "Formas de pagamento",
        "Recibo com pré-visualização",
        "Fiado com pagamentos parciais",
        "Histórico de vendas",
      ],
    },
    {
      title: "Gestão do negócio",
      text: "Números para decidir com segurança.",
      items: ["Visão geral no painel web", "Financeiro", "Relatórios", "Controle de estoque", "Configurações da loja"],
    },
    {
      title: "Cardápio e equipe",
      text: "Organização sem planilha.",
      items: [
        "Categorias e itens do cardápio",
        "Pausa e ativação de itens",
        "Cadastro de equipe por função",
        "Perfil de garçom com acesso restrito às mesas",
        "Perfil de administrador com acesso ao painel web",
      ],
    },
    {
      title: "Onde cada um usa",
      text: "Painel na web, app do garçom no celular e PDV no computador.",
      items: [
        "App do Garçom no celular (PWA)",
        "Painel web do dono",
        "APK Android do garçom com a marca do restaurante",
        "PDV para Windows com modo offline",
        "Aviso quando o app do garçom está sem internet",
      ],
    },
  ],
  faq: [
    { q: "Os recursos têm custo extra?", a: "Não. Cada plano mostra o que inclui; veja a página de planos e preços para escolher." },
    { q: "Posso usar no celular?", a: "Sim. O App do Garçom funciona no navegador do celular e pode ser instalado como app Android. A gestão é no painel web do dono." },
    { q: "Funciona sem internet?", a: "O PDV para Windows opera offline e sincroniza quando a conexão volta. No app do garçom, um aviso indica quando não há internet." },
    { q: "O garçom vê o caixa?", a: "Não. O perfil de garçom tem acesso restrito às mesas." },
  ],
};

export const DEFAULT_SUPPORT: SupportContent = {
  hero: {
    eyebrow: "Suporte",
    title: "Como podemos ajudar?",
    subtitle: "Busque a sua dúvida ou escolha um assunto. Se não encontrar, fale com a nossa equipe.",
  },
  searchPlaceholder: "Digite aqui sua dúvida...",
  topics: [
    {
      title: "Primeiros passos",
      articles: [
        "Posso usar em mais de um dispositivo? | Sim. Use a mesma conta de login em cada aparelho. Recomendamos apenas um operador por turno de caixa aberto, para evitar conflitos no PDV.",
        "Preciso instalar algum aplicativo? | O garçom usa o app no navegador do celular (PWA) ou instalado no Android. O dono usa o painel web e o caixa usa o PDV Windows.",
        "Funciona sem internet? | O PDV para Windows opera offline e sincroniza quando a conexão volta. No app do garçom, um aviso indica quando não há internet.",
      ],
    },
    {
      title: "Mesas e comandas",
      articles: [
        "Como abrir uma mesa? | No Mapa do Salão, toque em uma mesa livre e use Abrir Mesa. Defina o garçom responsável: ele é obrigatório para finalizar a mesa.",
        "Como registrar uma venda no balcão? | No PDV Windows, abra uma nova comanda, lance os itens, feche o pedido e registre o pagamento.",
        "Posso unir mesas? | Sim, pelo PDV Windows. O sistema une mesas para grupos grandes e mantém o histórico.",
      ],
    },
    {
      title: "Caixa e vendas",
      articles: [
        "Como abrir o turno de caixa? | No PDV Windows, abra o caixa. Mesas, comandas, balcão e delivery só funcionam com o caixa aberto.",
        "O pedido de delivery não aparece na lista | Confirme se o caixa está aberto e se o pedido foi criado com itens válidos. Atualize a tela no PDV. Se continuar, fale com o nosso suporte.",
        "Como fechar o caixa? | No PDV Windows, feche o caixa para encerrar o turno e conferir as vendas.",
      ],
    },
    {
      title: "App do Garçom",
      articles: [
        "O garçom vê o caixa e o financeiro? | Não. O perfil de garçom tem acesso restrito às mesas.",
        "Como o garçom entra no sistema? | Com o próprio usuário, cadastrado pelo administrador na área Equipe do painel web.",
        "E se a internet cair? | O app avisa quando está offline. Para operar sem internet, use o PDV para Windows, que sincroniza quando a conexão volta.",
      ],
    },
    {
      title: "Painel de Gestão",
      articles: [
        "Quem pode acessar a gestão? | Os usuários com perfil de administrador, no painel web. Garçom usa o app e o caixa usa o PDV Windows.",
        "Onde vejo relatórios e financeiro? | No painel web do dono (/app), nas áreas Relatórios e Financeiro.",
      ],
    },
    {
      title: "Cardápio e equipe",
      articles: [
        "Não consigo adicionar item ao cardápio pela biblioteca | Verifique a sua conexão e tente de novo. Se o erro persistir, recarregue a página e fale com o suporte informando o nome do item e a categoria desejada.",
        "Posso pausar um item do cardápio? | Sim. O cardápio permite pausar e ativar itens. Se não encontrar a opção, fale com o suporte.",
      ],
    },
    {
      title: "Assinatura e pagamento",
      articles: [
        "Como renovar a minha assinatura? | No painel web (/app), abra Plano e suporte e pague por Pix. Depois da confirmação, o acesso é liberado automaticamente.",
        "Como funciona o pagamento? | A mensalidade é paga por Pix, gerado no painel web com QR Code e copia e cola.",
        "Posso cancelar? | Sim. O cancelamento é fácil e pode ser feito a qualquer momento.",
      ],
    },
  ],
  contact: {
    title: "Entre em contato",
    text: "Ainda não encontrou a resposta? Fale com a nossa equipe.",
    hours: "Seg–Sex, 8h às 18h",
  },
};

export const DEFAULT_CONTENT: SiteContent = {
  theme: { accent: "#FF6B00" },
  hero: {
    eyebrow: "Infraestrutura de IA para restaurantes",
    title: "O sistema nervoso do seu restaurante.",
    subtitle:
      "Dados, inteligência, orquestração, interface e governança trabalhando juntos: do pedido na mesa à decisão no fim do mês.",
    ctaLabel: "Conhecer a infraestrutura",
    ctaUrl: "#camadas",
  },
  metrics: [
    { value: "5", label: "camadas integradas" },
    { value: "3", label: "aplicações conectadas" },
    { value: "1", label: "operação, uma visão" },
  ],
  layers: [
    { id: "dados", title: "Dados", text: "Cada pedido, venda e cliente vira dado confiável e em tempo real." },
    { id: "inteligencia", title: "Inteligência", text: "IA que lê o salão e a cozinha e aponta onde está o lucro." },
    { id: "orquestracao", title: "Orquestração", text: "Automação que conecta pedido, cozinha, entrega e cobrança." },
    { id: "interface", title: "Interface", text: "PDV, app do garçom e painel do dono falando a mesma língua." },
    { id: "governanca", title: "Governança", text: "Perfis de acesso por função e segurança dos dados." },
  ],
  modules: [
    { title: "Painel do dono", text: "Financeiro, estoque, cardápio e equipe no painel web." },
    { title: "PDV", text: "Frente de caixa rápida, que continua vendendo sem internet." },
    { title: "App do Garçom", text: "Comanda no celular, direto da mesa." },
  ],
  testimonials: [],
  faq: [
    {
      q: "O que é a infraestrutura ChefGrowth?",
      a: "Um conjunto de 5 camadas que conecta dados, IA e aplicações para operar e fazer crescer um restaurante.",
    },
    { q: "Funciona sem internet?", a: "O PDV para Windows opera offline e sincroniza quando a conexão volta." },
  ],
  contact: { whatsapp: "", email: "" },
  systems: { churrascaria: DEFAULT_CHURRASCARIA },
  solutions: { garcom: DEFAULT_GARCOM, gestao: DEFAULT_GESTAO },
  pricing: DEFAULT_PRICING,
  home: DEFAULT_HOME,
  resources: DEFAULT_RESOURCES,
  support: DEFAULT_SUPPORT,
};

const API = process.env.GROWTH_RESTAURANTE_SITE_API_URL || "https://api.fgaos.com.br/api/growth-restaurante/public/site";

const isObj = (v: unknown): v is Record<string, unknown> => !!v && typeof v === "object" && !Array.isArray(v);
const arr = <T,>(v: unknown, fb: T[]): T[] => (Array.isArray(v) ? (v.filter(isObj) as T[]) : fb);
const str = (v: unknown, fb: string) => (typeof v === "string" && v.trim() ? v : fb);

const strs = (v: unknown, fb: string[]): string[] =>
  Array.isArray(v) ? v.filter((x): x is string => typeof x === "string" && x.trim() !== "") : fb;

function mergeSystem(raw: unknown, d: SystemPageContent): SystemPageContent {
  if (!isObj(raw)) return d;
  const hero = isObj(raw.hero) ? raw.hero : {};
  const integ = isObj(raw.integrations) ? raw.integrations : {};
  const seo = isObj(raw.seo) ? raw.seo : {};
  const cta = isObj(raw.cta) ? raw.cta : {};
  const features = arr<Record<string, unknown>>(raw.features, []);
  return {
    problemsTitle: str(raw.problemsTitle, d.problemsTitle),
    hero: {
      eyebrow: str(hero.eyebrow, d.hero.eyebrow),
      title: str(hero.title, d.hero.title),
      subtitle: str(hero.subtitle, d.hero.subtitle),
      ctaLabel: str(hero.ctaLabel, d.hero.ctaLabel),
    },
    problems: arr<SystemPageContent["problems"][number]>(raw.problems, d.problems).filter((p) => p.title),
    features: Array.isArray(raw.features)
      ? features
          .filter((f) => str(f.title, ""))
          .map((f) => ({ title: str(f.title, ""), text: str(f.text, ""), bullets: strs(f.bullets, []) }))
      : d.features,
    integrations: {
      title: str(integ.title, d.integrations.title),
      text: str(integ.text, d.integrations.text),
      items: strs(integ.items, d.integrations.items),
    },
    stats: arr<SystemPageContent["stats"][number]>(raw.stats, d.stats).filter((m) => m.value || m.label),
    testimonials: arr<SystemPageContent["testimonials"][number]>(raw.testimonials, d.testimonials).filter((t) => t.quote),
    seo: { title: str(seo.title, d.seo.title), paragraphs: strs(seo.paragraphs, d.seo.paragraphs) },
    faq: arr<SystemPageContent["faq"][number]>(raw.faq, d.faq).filter((f) => f.q && f.a),
    cta: { title: str(cta.title, d.cta.title), label: str(cta.label, d.cta.label) },
  };
}

const asBool = (v: unknown, fb: boolean) => (typeof v === "boolean" ? v : typeof v === "string" ? /^(sim|true|1)$/i.test(v.trim()) : fb);

/** Plano a plano; rascunho antigo (sem `plans`) cai nos padrões. */
function mergePlans(raw: unknown, d: PricingPlan[]): PricingPlan[] {
  if (!Array.isArray(raw)) return d;
  const out = arr<Record<string, unknown>>(raw, [])
    .filter((p) => str(p.name, ""))
    .map((p) => ({
      name: str(p.name, ""),
      tagline: str(p.tagline, ""),
      price: str(p.price, ""),
      period: typeof p.period === "string" ? p.period : "",
      annualPrice: str(p.annualPrice, ""),
      annualNote: str(p.annualNote, ""),
      lead: str(p.lead, ""),
      features: strs(p.features, []),
      badge: str(p.badge, ""),
      highlight: asBool(p.highlight, false),
      ctaLabel: str(p.ctaLabel, "Falar com a gente"),
      note: str(p.note, ""),
    }));
  return out.length ? out : d;
}

function mergePricing(raw: unknown, d: PricingContent): PricingContent {
  if (!isObj(raw)) return d;
  const hero = isObj(raw.hero) ? raw.hero : {};
  const custom = isObj(raw.custom) ? raw.custom : {};
  const bld = isObj(raw.builder) ? raw.builder : {};
  const cmpTable = isObj(raw.comparison) ? raw.comparison : {};
  const cmp = isObj(raw.compare) ? raw.compare : {};
  const cta = isObj(raw.cta) ? raw.cta : {};
  return {
    hero: { eyebrow: str(hero.eyebrow, d.hero.eyebrow), title: str(hero.title, d.hero.title), subtitle: str(hero.subtitle, d.hero.subtitle) },
    plans: mergePlans(raw.plans, d.plans),
    builder: {
      title: str(bld.title, d.builder.title),
      text: str(bld.text, d.builder.text),
      sendLabel: str(bld.sendLabel, d.builder.sendLabel),
      modules: Array.isArray(bld.modules)
        ? arr<Record<string, unknown>>(bld.modules, [])
            .filter((m) => str(m.title, ""))
            .map((m) => ({ title: str(m.title, ""), text: str(m.text, ""), price: typeof m.price === "string" ? m.price.trim() : "" }))
        : d.builder.modules,
    },
    custom: { title: str(custom.title, d.custom.title), text: str(custom.text, d.custom.text), ctaLabel: str(custom.ctaLabel, d.custom.ctaLabel) },
    comparison: {
      title: str(cmpTable.title, d.comparison.title),
      subtitle: str(cmpTable.subtitle, d.comparison.subtitle),
      groups: Array.isArray(raw.comparison && (raw.comparison as Record<string, unknown>).groups)
        ? arr<Record<string, unknown>>(cmpTable.groups, [])
            .filter((g) => str(g.title, ""))
            .map((g) => ({ title: str(g.title, ""), rows: strs(g.rows, []) }))
        : d.comparison.groups,
    },
    compare: {
      withoutTitle: str(cmp.withoutTitle, d.compare.withoutTitle),
      without: strs(cmp.without, d.compare.without),
      withTitle: str(cmp.withTitle, d.compare.withTitle),
      with: strs(cmp.with, d.compare.with),
    },
    steps: arr<PricingContent["steps"][number]>(raw.steps, d.steps).filter((x) => x.title),
    faq: arr<PricingContent["faq"][number]>(raw.faq, d.faq).filter((f) => f.q && f.a),
    cta: { title: str(cta.title, d.cta.title), label: str(cta.label, d.cta.label) },
  };
}

function mergeHome(raw: unknown, d: HomeContent): HomeContent {
  if (!isObj(raw)) return d;
  return {
    heroNote: str(raw.heroNote, d.heroNote),
    facts: strs(raw.facts, d.facts),
    whyTitle: str(raw.whyTitle, d.whyTitle),
    why: arr<HomeContent["why"][number]>(raw.why, d.why).filter((w) => w.title),
    compareTitle: str(raw.compareTitle, d.compareTitle),
    solutionsTitle: str(raw.solutionsTitle, d.solutionsTitle),
    solutions: arr<HomeContent["solutions"][number]>(raw.solutions, d.solutions).filter((x) => x.title && x.href),
  };
}

function mergeResources(raw: unknown, d: ResourcesContent): ResourcesContent {
  if (!isObj(raw)) return d;
  const hero = isObj(raw.hero) ? raw.hero : {};
  return {
    hero: {
      eyebrow: str(hero.eyebrow, d.hero.eyebrow),
      title: str(hero.title, d.hero.title),
      subtitle: str(hero.subtitle, d.hero.subtitle),
      ctaLabel: str(hero.ctaLabel, d.hero.ctaLabel),
    },
    groups: Array.isArray(raw.groups)
      ? arr<Record<string, unknown>>(raw.groups, [])
          .filter((g) => str(g.title, ""))
          .map((g) => ({ title: str(g.title, ""), text: str(g.text, ""), items: strs(g.items, []) }))
      : d.groups,
    faq: arr<ResourcesContent["faq"][number]>(raw.faq, d.faq).filter((f) => f.q && f.a),
  };
}

function mergeSupport(raw: unknown, d: SupportContent): SupportContent {
  if (!isObj(raw)) return d;
  const hero = isObj(raw.hero) ? raw.hero : {};
  const contact = isObj(raw.contact) ? raw.contact : {};
  return {
    hero: { eyebrow: str(hero.eyebrow, d.hero.eyebrow), title: str(hero.title, d.hero.title), subtitle: str(hero.subtitle, d.hero.subtitle) },
    searchPlaceholder: str(raw.searchPlaceholder, d.searchPlaceholder),
    topics: Array.isArray(raw.topics)
      ? arr<Record<string, unknown>>(raw.topics, [])
          .filter((t) => str(t.title, ""))
          .map((t) => ({ title: str(t.title, ""), articles: strs(t.articles, []) }))
      : d.topics,
    contact: {
      title: str(contact.title, d.contact.title),
      text: str(contact.text, d.contact.text),
      hours: typeof contact.hours === "string" ? contact.hours.trim() : d.contact.hours,
    },
  };
}

/** Mescla o JSON do servidor sobre o padrão: campo ausente ou inválido cai no fallback. */
export function mergeContent(raw: unknown): SiteContent {
  if (!isObj(raw)) return DEFAULT_CONTENT;
  const d = DEFAULT_CONTENT;
  const hero = isObj(raw.hero) ? raw.hero : {};
  const theme = isObj(raw.theme) ? raw.theme : {};
  const contact = isObj(raw.contact) ? raw.contact : {};
  const accent = str(theme.accent, d.theme.accent);
  const layers = arr<SiteContent["layers"][number]>(raw.layers, d.layers);
  return {
    theme: { accent: /^#[0-9a-fA-F]{6}$/.test(accent) ? accent : d.theme.accent },
    hero: {
      eyebrow: str(hero.eyebrow, d.hero.eyebrow),
      title: str(hero.title, d.hero.title),
      subtitle: str(hero.subtitle, d.hero.subtitle),
      ctaLabel: str(hero.ctaLabel, d.hero.ctaLabel),
      ctaUrl: str(hero.ctaUrl, d.hero.ctaUrl),
    },
    metrics: arr(raw.metrics, d.metrics).filter((m) => m.value || m.label),
    layers: layers.length ? layers : d.layers,
    modules: arr(raw.modules, d.modules).filter((m) => m.title),
    testimonials: arr<SiteContent["testimonials"][number]>(raw.testimonials, []).filter((t) => t.quote),
    faq: arr<SiteContent["faq"][number]>(raw.faq, d.faq).filter((f) => f.q && f.a),
    contact: { whatsapp: str(contact.whatsapp, "").replace(/\D/g, ""), email: str(contact.email, "") },
    systems: {
      churrascaria: mergeSystem(isObj(raw.systems) ? raw.systems.churrascaria : undefined, d.systems.churrascaria),
    },
    solutions: {
      garcom: mergeSystem(isObj(raw.solutions) ? raw.solutions.garcom : undefined, d.solutions.garcom),
      gestao: mergeSystem(isObj(raw.solutions) ? raw.solutions.gestao : undefined, d.solutions.gestao),
    },
    pricing: mergePricing(raw.pricing, d.pricing),
    home: mergeHome(raw.home, d.home),
    resources: mergeResources(raw.resources, d.resources),
    support: mergeSupport(raw.support, d.support),
  };
}

/** Conteúdo do site com os planos e o preço publicados em Precificação. */
export async function loadContent(preview: boolean): Promise<SiteContent> {
  return withPublishedPlans(await loadEditedContent(preview));
}

async function loadEditedContent(preview: boolean): Promise<SiteContent> {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 2500);
  try {
    const res = await fetch(preview ? `${API}?preview=1` : API, {
      signal: ctrl.signal,
      ...(preview ? { cache: "no-store" as const } : { next: { revalidate: 60 } }),
    });
    if (!res.ok) return DEFAULT_CONTENT;
    const data = (await res.json()) as { content?: unknown };
    return mergeContent(data.content);
  } catch {
    return DEFAULT_CONTENT;
  } finally {
    clearTimeout(timer);
  }
}
