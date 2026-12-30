/**
 * Conteúdo do site do FightGrowth. O servidor devolve o conteúdo publicado; esta cópia é o fallback para o
 * site nunca ficar vazio (API fora do ar ou nada publicado ainda). As chaves seguem o site do ChefGrowth.
 * Sem depoimentos, números de mercado ou clientes: só entra o que o produto faz.
 */
const API = "https://api.fgaos.com.br/api/fightgrowth/public/site";

export type Qa = { q: string; a: string };
export type Block = { title: string; text: string };

export type SiteContent = {
  theme: { accent: string };
  hero: { eyebrow: string; title: string; subtitle: string; ctaLabel: string };
  layers: (Block & { id: string })[];
  faq: Qa[];
  contact: { whatsapp: string; email: string };
  home: {
    heroNote: string;
    facts: string[];
    whyTitle: string;
    why: Block[];
    compareTitle: string;
    solutionsTitle: string;
    solutions: (Block & { href: string })[];
    aiTitle: string;
    aiText: string;
    aiItems: string[];
    ctaTitle: string;
  };
  pricing: {
    hero: { eyebrow: string; title: string; subtitle: string };
    plans: { name: string; tagline: string; price: string; period: string; lead: string; features: string[]; ctaLabel: string; note: string }[];
    builder: { title: string; text: string; sendLabel: string; modules: Block[] };
    compare: { withoutTitle: string; without: string[]; withTitle: string; with: string[] };
    steps: Block[];
    faq: Qa[];
  };
  resources: {
    hero: { eyebrow: string; title: string; subtitle: string; ctaLabel: string };
    groups: (Block & { items: string[] })[];
    faq: Qa[];
  };
  support: {
    hero: { eyebrow: string; title: string; subtitle: string };
    searchPlaceholder: string;
    /** Cada artigo é uma linha "Pergunta | Resposta". */
    topics: { title: string; articles: string[] }[];
    contact: { title: string; text: string; hours: string };
  };
};

export const DEFAULT_CONTENT: SiteContent = {
  theme: { accent: "#E11D48" },
  hero: {
    eyebrow: "Infraestrutura de IA para artes marciais",
    title: "Você cuida do tatame. A academia anda sozinha.",
    subtitle:
      "Alunos, turmas, faixas, mensalidades, eventos e app com a cara da sua academia, com a Fight IA apoiando o comercial, o financeiro e a permanência dos alunos.",
    ctaLabel: "Falar com a gente",
  },
  layers: [
    { id: "dados", title: "Dados", text: "Alunos, turmas, faixas, presenças e mensalidades num só lugar." },
    { id: "inteligencia", title: "Inteligência", text: "A Fight IA lê a operação e aponta o que precisa da sua atenção." },
    { id: "orquestracao", title: "Orquestração", text: "Cobrança, retorno ao interessado e acompanhamento do aluno viram rotina, não improviso." },
    { id: "interface", title: "Interface", text: "App do aluno, painel do professor, WhatsApp, TV do tatame e site falando a mesma língua." },
    { id: "governanca", title: "Governança", text: "Cada pessoa com o seu acesso, e os dados da sua academia separados das demais." },
  ],
  faq: [
    { q: "Para quais modalidades serve?", a: "Para academias e centros de treinamento de artes marciais: jiu-jitsu, muay thai, judô, karatê, boxe, MMA e outras. As modalidades e turmas são cadastradas por você." },
    { q: "O aluno precisa instalar alguma coisa?", a: "O app abre no navegador do celular e pode ser instalado na tela inicial. A marca é a da sua academia." },
    { q: "O que é a Fight IA?", a: "É a inteligência artificial do FightGrowth: apoia a gestão dentro do app e o atendimento no WhatsApp, configurada com os dados da sua academia." },
    { q: "Quanto custa?", a: "O valor é sob consulta, conforme o tamanho da academia e o que entra na implantação." },
  ],
  contact: { whatsapp: "", email: "" },
  home: {
    heroNote: "Implantação acompanhada · preço sob consulta",
    facts: ["App com a marca da academia", "Chamada por foto e QR Code", "Mensalidade por Pix", "Placar de luta na TV"],
    whyTitle: "O que tira o dono do tatame",
    why: [
      { title: "Mensalidade atrasada", text: "Cobrança feita à mão, no corredor ou no direct, e que constrange todo mundo." },
      { title: "Aluno que some", text: "A frequência cai, ninguém percebe a tempo e o cancelamento chega sem aviso." },
      { title: "Interessado sem retorno", text: "A pessoa pergunta da aula experimental no WhatsApp e a resposta vem tarde demais." },
    ],
    compareTitle: "Faixa branca na gestão, ou faixa preta",
    solutionsTitle: "Uma estrutura para cada canto da academia",
    solutions: [
      { title: "Secretaria e alunos", text: "Cadastro, turmas, modalidades e presença.", href: "/recursos#alunos" },
      { title: "Financeiro", text: "Planos, faturas, Pix, cupons e relatórios.", href: "/recursos#financeiro" },
      { title: "Eventos e placar", text: "Graduação, campeonatos, inscrições e placar na TV.", href: "/recursos#eventos" },
      { title: "Comercial", text: "Atendimento no WhatsApp, funil de interessados e site.", href: "/recursos#comercial" },
    ],
    aiTitle: "Fight IA, o corner da sua gestão",
    aiText: "Como um bom corner, ela não luta por você: observa, avisa e ajuda a decidir o próximo movimento.",
    aiItems: [
      "Apoio à gestão dentro do app, com os dados da própria academia",
      "Atendimento no WhatsApp para interessados e alunos",
      "Acompanhamento de quem precisa de retorno",
    ],
    ctaTitle: "Sua academia pronta para o próximo round.",
  },
  pricing: {
    hero: {
      eyebrow: "Planos e preços",
      title: "Sob medida para o seu tatame.",
      subtitle: "O valor depende do tamanho da academia e do que entra na implantação. Conte como é a sua operação e a gente monta a proposta.",
    },
    plans: [
      {
        name: "FightGrowth",
        tagline: "Implantação e gestão mensal da operação da academia.",
        price: "Sob consulta",
        period: "",
        lead: "A proposta pode incluir:",
        features: [
          "App da academia e do aluno com a sua marca",
          "Alunos, turmas, presença e faixa de cada um",
          "Planos, mensalidades e Pix",
          "Eventos, inscrições e placar de luta",
          "Fight IA e atendimento no WhatsApp",
        ],
        ctaLabel: "Pedir proposta",
        note: "O que entra e o valor são combinados antes de começar.",
      },
    ],
    builder: {
      title: "Monte o seu treino",
      text: "Marque o que a sua academia precisa e envie para a nossa equipe montar a proposta.",
      sendLabel: "Enviar pelo WhatsApp",
      modules: [
        { title: "Alunos e turmas", text: "Cadastro, modalidades, turmas e presença." },
        { title: "Financeiro", text: "Planos, faturas, Pix, cupons e relatórios." },
        { title: "App do aluno", text: "Aulas, faturas, eventos e loja no celular." },
        { title: "Eventos e campeonatos", text: "Inscrições, exames de graduação e placar na TV." },
        { title: "Loja e patrocinadores", text: "Kimonos, faixas e cotas de patrocínio." },
        { title: "Comercial no WhatsApp", text: "Atendimento com Fight IA e funil de interessados." },
        { title: "Site da academia", text: "Página com a sua marca, galeria e resultados." },
      ],
    },
    compare: {
      withoutTitle: "Sem estrutura",
      without: ["Chamada no caderno", "Mensalidade cobrada no constrangimento", "Inscrição de evento por mensagem solta", "Interessado perdido no WhatsApp"],
      withTitle: "Com o FightGrowth",
      with: ["Presença por foto, QR Code ou chamada no app", "Fatura e Pix no app do aluno", "Inscrição e placar no mesmo sistema", "Cada interessado com um próximo passo"],
    },
    steps: [
      { title: "Conversa", text: "Você conta no WhatsApp como funciona a academia hoje." },
      { title: "Implantação", text: "Configuramos marca, modalidades, turmas e planos junto com você." },
      { title: "Operação", text: "A academia passa a rodar no app, com acompanhamento mensal." },
    ],
    faq: [
      { q: "Por que não tem preço fixo no site?", a: "Porque uma academia com um professor e uma com várias turmas e campeonatos precisam de coisas diferentes. A proposta segue o que você vai usar." },
      { q: "Como começo?", a: "Chame no WhatsApp ou monte o seu treino nesta página e envie." },
    ],
  },
  resources: {
    hero: {
      eyebrow: "Recursos",
      title: "Do primeiro treino à faixa preta.",
      subtitle: "O que a sua equipe e os seus alunos usam no dia a dia.",
      ctaLabel: "Ver em ação",
    },
    groups: [
      {
        title: "Alunos",
        text: "A secretaria inteira num lugar só.",
        items: ["Cadastro de alunos", "Modalidades e turmas", "Chamada no app", "Presença por foto", "Check-in por QR Code", "Histórico de aulas", "Faixa e graus de cada aluno"],
      },
      {
        title: "Financeiro",
        text: "Receber sem precisar correr atrás.",
        items: ["Planos e mensalidades", "Faturas no app do aluno", "Pix e Mercado Pago", "Controle de pagamentos", "Cupons", "Relatório financeiro"],
      },
      {
        title: "Eventos",
        text: "Da graduação ao campeonato.",
        items: ["Eventos de graduação", "Campeonatos e inscrições", "Placar de luta na TV", "Placar de vários tatames", "Galeria e resultados", "Patrocinadores"],
      },
      {
        title: "Comercial",
        text: "Quem chega não pode esfriar.",
        items: ["Atendimento no WhatsApp", "Funil de interessados", "Agenda da operação", "Contatos", "Site da academia", "Fight IA"],
      },
      {
        title: "Aluno e comunidade",
        text: "O aluno com a academia no bolso.",
        items: ["App com a sua marca", "Aulas e presença", "Eventos e inscrições", "Loja da academia", "Tutoriais", "Minha graduação"],
      },
    ],
    faq: [
      { q: "Todos os recursos entram para toda academia?", a: "O que fica ligado é combinado na implantação, conforme a sua operação." },
      { q: "O placar precisa de equipamento especial?", a: "Não. Ele abre no navegador, em uma TV ou computador ligado à internet." },
    ],
  },
  support: {
    hero: { eyebrow: "Suporte", title: "Estamos no seu corner.", subtitle: "Busque sua dúvida ou fale direto com a nossa equipe." },
    searchPlaceholder: "Qual é a sua dúvida?",
    topics: [
      {
        title: "Primeiros passos",
        articles: [
          "Como começo a usar? | Fale com a nossa equipe. A implantação configura marca, modalidades, turmas e planos com você.",
          "Onde faço login? | No botão Entrar, no topo do site.",
        ],
      },
      {
        title: "Alunos e presença",
        articles: [
          "Como registro a presença? | Pela chamada no app, por foto ou pelo check-in por QR Code.",
          "O aluno vê as próprias aulas? | Sim, no app do aluno ficam as aulas, a presença e as faturas.",
        ],
      },
      {
        title: "Mensalidades",
        articles: [
          "Como o aluno paga? | A fatura aparece no app, com pagamento por Pix conforme a integração configurada pela academia.",
          "Dá para usar cupom de desconto? | Sim, você cadastra cupons e usa nos planos.",
        ],
      },
      {
        title: "Eventos e placar",
        articles: [
          "Como abro o placar na TV? | Abra o endereço do placar no navegador da TV ou do computador ligado a ela.",
          "Dá para receber inscrições de campeonato? | Sim, crie o evento e acompanhe as inscrições pelo painel.",
        ],
      },
    ],
    contact: { title: "Fale com a gente", text: "Conte o que está acontecendo e a nossa equipe ajuda.", hours: "" },
  },
};

const isObj = (v: unknown): v is Record<string, unknown> => !!v && typeof v === "object" && !Array.isArray(v);

/**
 * Mescla o publicado sobre o padrão, seguindo o formato do padrão. Campo ausente ou inválido cai no
 * fallback; dentro de listas publicadas (`blank`) ele fica vazio, para não misturar itens.
 */
function merge(d: unknown, raw: unknown, blank = false): unknown {
  if (typeof d === "string") return typeof raw === "string" && raw.trim() ? raw.trim() : blank ? "" : d;
  if (Array.isArray(d)) {
    if (!Array.isArray(raw)) return blank ? [] : d;
    if (typeof d[0] === "string") return raw.filter((x) => typeof x === "string" && x.trim());
    return raw.filter(isObj).map((x) => merge(d[0], x, true));
  }
  const src = isObj(raw) ? raw : {};
  return Object.fromEntries(Object.entries(d as Record<string, unknown>).map(([k, v]) => [k, merge(v, src[k], blank)]));
}

export function mergeContent(raw: unknown): SiteContent {
  if (!isObj(raw)) return DEFAULT_CONTENT;
  const c = merge(DEFAULT_CONTENT, raw) as SiteContent;
  if (!/^#[0-9a-fA-F]{6}$/.test(c.theme.accent)) c.theme.accent = DEFAULT_CONTENT.theme.accent;
  c.contact.whatsapp = c.contact.whatsapp.replace(/\D/g, "");
  if (!c.layers.length) c.layers = DEFAULT_CONTENT.layers;
  return c;
}

export async function loadContent(preview: boolean): Promise<SiteContent> {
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
