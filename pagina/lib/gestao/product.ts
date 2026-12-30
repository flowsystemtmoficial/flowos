// Um painel `/gestao`, vários produtos. Tudo o que muda de um para o outro mora aqui.
// O produto vem do domínio (chefgrowth.* abre o ChefGrowth, fightgrowth.* o FightGrowth); cada domínio carrega uma página própria,
// então `P` pode ser uma constante. No servidor `P` é sempre o ImobGrowth: lá use `serverProduct()`.

export type ProductId = "imobgrowth" | "chefgrowth" | "fightgrowth";

export type Scope = { key: string; label: string; detail: string };

/** Frentes do checklist: [frente, [[id, título, detalhe]]]. */
export type Checklist = [string, [string, string, string][]][];

export type GestaoProduct = {
  id: ProductId;
  /** `system_key` da infra no servidor: estratégia, custos, funis, equipe. */
  key: string;
  name: string;
  /** Prefixo das rotas do produto na API (`imob:adminListTickets`). */
  ns: "imob" | "grill" | "fit";
  /** `X-App-Flavor` das chamadas à API. */
  flavor: string;
  /** `product_id` dos leads em `gt_leads`. */
  leadsProduct: string;
  /** `ecosystem_configs` com nome, cor e logo. */
  ecosystem: string;
  primary: string;
  /** Tag e palavras que ligam uma tarefa do Triforce a este produto. */
  tag: string;
  keywords: string[];
  aiName: string;
  /** "cliente: <customer>" nos prompts. */
  customer: string;
  customerPlural: string;
  /** "corretor ou imobiliária". */
  audience: string;
  /** Produtos da infra, na ordem da Odisseia. */
  scopes: Scope[];
  sectorBr: string;
  appUrl: string;
  siteUrl: string;
  /** Telas do menu que este produto ainda não tem. */
  hidden: string[];
  /** Tela App: `platform` é o slug do APK padrão e o workflow de build. */
  app: { platform: string; releaseFilter: string; sources: string[]; checklist: Checklist };
  /** Tela Web: o painel do cliente no navegador e como PWA. */
  web: { panelUrl: string; subtitle: string; who: string; sources: string[]; checklist: Checklist };
  /** Quem usa o sistema do cliente (tela Usuários). */
  users: {
    /** `app` em `auth_users` e prefixo dos cargos. */
    app: string; rolePrefix: string;
    manager: string; member: string; roles: Record<string, string>;
    /** Como se chama quem não é gestor, e o negócio do cliente. */
    memberNoun: string; org: string;
  };
  /** Opções de cliente-alvo da ficha "Sobre o app". */
  audiences: string[];
};

export const PRODUCTS: Record<ProductId, GestaoProduct> = {
  imobgrowth: {
    id: "imobgrowth",
    key: "imobgrowth",
    name: "ImobGrowth",
    ns: "imob",
    flavor: "imobgrowth",
    leadsProduct: "imobgrowth",
    ecosystem: "imobgrowth",
    primary: "#0EA5E9",
    tag: "#imobgrowth",
    keywords: ["imobgrowth", "imob growth", "corretorlink"],
    aiName: "Imob IA",
    customer: "corretor",
    customerPlural: "corretores",
    audience: "corretor ou imobiliária",
    scopes: [
      { key: "app", label: "App", detail: "APK Android" },
      { key: "web", label: "Web", detail: "painel do corretor no navegador/PWA" },
      { key: "sites", label: "Sites", detail: "sites dos clientes" },
    ],
    sectorBr: "setor imobiliário brasileiro",
    users: {
      app: "imobgrowth", rolePrefix: "imobgrowth", manager: "imobgrowth_admin", member: "imobgrowth_corretor",
      roles: { imobgrowth_admin: "Gestor", imobgrowth_corretor: "Corretor" }, memberNoun: "Corretor", org: "imobiliária",
    },
    audiences: ["Corretor autônomo", "Imobiliária pequena", "Imobiliária média", "Imobiliária grande ou rede"],
    app: {
      platform: "imobgrowth",
      releaseFilter: "imob",
      sources: ["imobgrowth"],
      checklist: [
        ["Produto", [
          ["onboarding", "Onboarding do corretor", "Primeiro acesso guiado até a primeira captação."],
          ["push", "Notificações push", "Aviso de lead novo, follow-up e resposta de cliente."],
          ["deeplinks", "Deep links", "Abrir lead/conversa direto do WhatsApp e do e-mail."],
        ]],
        ["Marca e lojas", [
          ["icone", "Ícone e splash", "Identidade final do app em todas as densidades."],
          ["play", "Google Play", "Ficha da loja, screenshots e faixa de teste interno."],
        ]],
        ["Confiança e dados", [
          ["termos", "Termos e privacidade (LGPD)", "Links publicados no app e nas lojas."],
          ["analytics", "Analytics de uso", "Eventos de ativação e retenção do app."],
        ]],
      ],
    },
    web: {
      panelUrl: "https://imobgrowthos.com.br/painel",
      subtitle: "O painel do corretor no navegador e como PWA: adoção, saúde e lançamento",
      who: "corretor",
      sources: ["imobgrowth_web"],
      checklist: [
        ["Produto", [
          ["onboarding", "Onboarding no navegador", "Primeiro acesso guiado até a primeira captação."],
          ["instalacao", "Instalação como PWA", "Convite para instalar testado no Android e no iPhone."],
        ]],
        ["Endereço", [
          ["dominio", "Domínio do painel", "imobgrowthos.com.br/painel com HTTPS e instalação testada."],
        ]],
        ["Confiança e dados", [
          ["termos", "Termos e privacidade (LGPD)", "Links publicados no painel."],
          ["analytics", "Analytics de uso", "Eventos de ativação e retenção do painel."],
        ]],
      ],
    },
    appUrl: "https://imobgrowthos.com.br",
    siteUrl: "https://imobgrowthos.com.br",
    hidden: [],
  },
  chefgrowth: {
    id: "chefgrowth",
    key: "growth-restaurante",
    name: "ChefGrowth",
    // O mesmo do Triforce: admin da plataforma, sem escopo de restaurante.
    ns: "grill",
    flavor: "alinhamento",
    leadsProduct: "grillflow",
    ecosystem: "growth_restaurante",
    primary: "#FF6B00",
    tag: "#growthrestaurante",
    keywords: ["chefgrowth", "growth restaurante", "growth-restaurante"],
    aiName: "Chef IA",
    customer: "dono de restaurante",
    customerPlural: "restaurantes",
    audience: "dono de restaurante ou bar",
    scopes: [
      { key: "pdv", label: "PDV", detail: "caixa e pedidos do restaurante" },
      { key: "app", label: "App", detail: "atendimento do garçom no celular" },
    ],
    sectorBr: "setor de alimentação fora do lar brasileiro (restaurantes e bares)",
    users: {
      app: "grillflow", rolePrefix: "grill_", manager: "grill_admin", member: "grill_garcom",
      roles: { grill_admin: "Gestor", grill_caixa: "Caixa", grill_garcom: "Garçom", grill_cozinheiro: "Cozinha" }, memberNoun: "Funcionário", org: "restaurante",
    },
    audiences: ["Restaurante pequeno", "Bar", "Lanchonete ou hamburgueria", "Churrascaria", "Pizzaria", "Rede com várias unidades"],
    app: {
      platform: "grillflow",
      releaseFilter: "grill",
      sources: ["grillflow"],
      checklist: [
        ["Produto", [
          ["onboarding", "Onboarding do restaurante", "Primeiro acesso guiado até a primeira venda."],
          ["push", "Notificações push", "Aviso de pedido novo, mesa pedindo conta e assinatura vencendo."],
          ["deeplinks", "Deep links", "Abrir pedido ou comanda direto do WhatsApp."],
        ]],
        ["Marca e lojas", [
          ["icone", "Ícone e splash", "Identidade final do app em todas as densidades."],
          ["play", "Google Play", "Ficha da loja, screenshots e faixa de teste interno."],
        ]],
        ["Confiança e dados", [
          ["termos", "Termos e privacidade (LGPD)", "Links publicados no app e nas lojas."],
          ["analytics", "Analytics de uso", "Eventos de ativação e retenção do app."],
        ]],
      ],
    },
    web: {
      panelUrl: "https://chefgrowth.fgaos.com.br/app",
      subtitle: "O painel do dono no navegador e como PWA: adoção, saúde e lançamento",
      who: "restaurante",
      sources: ["grillflow"],
      checklist: [
        ["Produto", [
          ["onboarding", "Onboarding no navegador", "Primeiro acesso do dono guiado: cardápio, equipe e primeira venda."],
          ["instalacao", "Instalação como PWA", "Convite para instalar testado no Android e no iPhone."],
        ]],
        ["Endereço", [
          ["dominio", "Domínio do sistema", "chefgrowth.fgaos.com.br/app com HTTPS e instalação testada."],
        ]],
        ["Confiança e dados", [
          ["termos", "Termos e privacidade (LGPD)", "Links publicados no sistema."],
          ["analytics", "Analytics de uso", "Eventos de ativação e retenção no navegador."],
        ]],
      ],
    },
    appUrl: "https://chefgrowth.fgaos.com.br/app",
    siteUrl: "https://chefgrowth.fgaos.com.br",
    hidden: [],
  },
  fightgrowth: {
    id: "fightgrowth",
    key: "fightgrowth",
    name: "FightGrowth",
    ns: "fit",
    flavor: "alinhamento",
    leadsProduct: "fitflow",
    ecosystem: "fightgrowth",
    primary: "#E11D48",
    tag: "#fightgrowth",
    keywords: ["fightgrowth", "fight growth"],
    aiName: "Fight IA",
    customer: "dono de academia",
    customerPlural: "academias",
    audience: "dono de academia de artes marciais",
    scopes: [
      { key: "app", label: "App", detail: "academia e aluno no celular" },
      { key: "web", label: "Web", detail: "painel da academia no navegador" },
      { key: "sites", label: "Sites", detail: "sites das academias" },
    ],
    sectorBr: "setor brasileiro de academias de artes marciais",
    users: {
      app: "fitflow", rolePrefix: "fitflow_", manager: "fitflow_admin", member: "fitflow_instructor",
      roles: { fitflow_admin: "Gestor", fitflow_manager: "Gerente", fitflow_instructor: "Professor" }, memberNoun: "Professor", org: "academia",
    },
    audiences: ["Jiu-jitsu", "Muay thai", "Boxe", "Karatê ou judô", "Centro de treinamento com várias lutas", "Rede com várias unidades"],
    app: {
      platform: "fitflow",
      releaseFilter: "fit",
      sources: ["fitflow"],
      checklist: [
        ["Produto", [
          ["onboarding", "Onboarding da academia", "Primeiro acesso guiado até a primeira mensalidade recebida."],
          ["push", "Notificações push", "Aviso de mensalidade vencendo, aula e graduação."],
          ["deeplinks", "Deep links", "Abrir cobrança ou aula direto do WhatsApp."],
        ]],
        ["Marca e lojas", [
          ["icone", "Ícone e splash", "Identidade final do app em todas as densidades."],
          ["play", "Google Play", "Ficha da loja, screenshots e faixa de teste interno."],
        ]],
        ["Confiança e dados", [
          ["termos", "Termos e privacidade (LGPD)", "Links publicados no app e nas lojas."],
          ["analytics", "Analytics de uso", "Eventos de ativação e retenção do app."],
        ]],
      ],
    },
    web: {
      panelUrl: "https://fightgrowth.fgaos.com.br/painel-academia",
      subtitle: "O painel da academia no navegador: adoção, saúde e lançamento",
      who: "academia",
      sources: ["fitflow"],
      checklist: [
        ["Produto", [
          ["onboarding", "Onboarding no navegador", "Primeiro acesso guiado até o primeiro aluno cadastrado."],
          ["instalacao", "Instalação como PWA", "Convite para instalar testado no Android e no iPhone."],
        ]],
        ["Endereço", [
          ["dominio", "Domínio do painel", "fightgrowth.fgaos.com.br/painel-academia com HTTPS e acesso testado."],
        ]],
        ["Confiança e dados", [
          ["termos", "Termos e privacidade (LGPD)", "Links publicados no painel."],
          ["analytics", "Analytics de uso", "Eventos de ativação e retenção no navegador."],
        ]],
      ],
    },
    appUrl: "https://fightgrowth.fgaos.com.br/app",
    siteUrl: "https://fightgrowth.fgaos.com.br",
    hidden: [],
  },
};

export const isProductId = (v: unknown): v is ProductId => typeof v === "string" && Object.hasOwn(PRODUCTS, v);

export const productFromHost = (host: string): ProductId => {
  const label = host.toLowerCase().split(".")[0];
  return isProductId(label) ? label : "imobgrowth";
};

/** Produto desta página (no navegador). */
export const P: GestaoProduct = PRODUCTS[typeof window === "undefined" ? "imobgrowth" : productFromHost(window.location.hostname)];
