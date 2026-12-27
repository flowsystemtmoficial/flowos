// Prompts e importações da Infraestrutura (imob_data_layer_io.dart, imob_modules_io.dart e
// imob_connections_io.dart). Ao mudar lá, atualize aqui.
import { RULES, SECTOR, cleanList, cleanText, extractAiJson, infraContext, line, pretty } from "../ai";
import {
  ITEM_STATUS, ITEM_TYPES, LAYERS, clipText, isModuleNode, layerName, linkAttrs, mergeJourneys,
  type Item, type Link, type Node,
} from "../infra";
import { obj, str, type Obj } from "../mapping";

type Ctx = { infraName: string; mechanism: string; offer: string };

const rawList = (v: unknown) => (Array.isArray(v) ? v.filter((e) => e && typeof e === "object").map(obj) : []);
const clip = (s: string, max: number) => (s.length > max ? s.slice(0, max).trim() : s);

// ── Camada ──────────────────────────────────────────────────────────────────

const COPY: Record<string, { role: string; goal: string; guidelines: string; inventory: string }> = {
  dados: {
    role: "arquiteto de dados e CRM",
    goal: "Defina o PLANO de implantação e o INVENTÁRIO do que a IA precisa para não chutar: fontes de dados, canais e CRM conectados, memória do negócio e dados do processo.",
    guidelines: `- Liste só dados e sistemas realistas para o cliente; não invente ferramentas que o produto não usa.
- Marque dado pessoal e base legal (LGPD) onde houver.
- O plano diz o que coletar primeiro e como a IA vai usar cada dado.`,
    inventory: "fontes, canais/CRM, memória e dados de processo",
  },
  inteligencia: {
    role: "arquiteto de agentes de IA e engenharia de contexto",
    goal: "Defina o PLANO de implantação e o INVENTÁRIO da inteligência: agentes com papel definido, base de conhecimento da vertical, skills/prompts versionados e o contexto do negócio que torna a IA diferente de um modelo genérico.",
    guidelines: `- Cada agente tem papel, objetivo, entradas, saídas, gatilho e quando passa para o humano; nada de agente "faz tudo".
- A base de conhecimento e o contexto devem ser específicos da vertical (termos, regras, objeções, políticas), não genéricos.
- Prompts/skills com versão (ex.: v1.0) e onde são usados; no campo "texto" coloque um rascunho curto e útil do prompt.
- Agentes só podem depender de dados que a camada Dados prevê ou que o produto já tem.`,
    inventory: "agentes, bases de conhecimento, prompts/skills e contexto",
  },
  orquestracao: {
    role: "arquiteto de automação e operações",
    goal: "Defina o PLANO de implantação e o INVENTÁRIO da orquestração: fluxos e gatilhos, integrações entre sistemas, SOPs digitais, tratamento de erro e handoff para o humano, para transformar a resposta da IA em ação.",
    guidelines: `- Cada fluxo tem gatilho, passos, fila/agendamento e a ferramenta que executa (servidor, cron, n8n...); use só o que o produto já tem ou é realista adotar.
- Integrações dizem origem, destino e como conectam (API, webhook, fila, arquivo, manual).
- Toda falha prevista tem resposta e quem é avisado; todo handoff diz quando acontece, para quem e em quanto tempo.
- SOPs em passo a passo curto e executável.`,
    inventory: "fluxos, integrações, SOPs, tratamento de erro e handoff",
  },
  interface: {
    role: "designer de experiência e canais de atendimento",
    goal: "Defina o PLANO de implantação e o INVENTÁRIO da interface: canais de contato, CRM/painel do dono, site/LP/formulários e a experiência do cliente, ou seja, por onde o cliente e o dono falam com o sistema.",
    guidelines: `- Canais com tipo, público, ferramenta e horário; o painel do dono diz onde acessa e o que mostra.
- Sites, LPs e formulários com endereço (quando houver) e objetivo claro.
- Experiência do cliente por momento da jornada e como ele deve se sentir; linguagem simples, sem jargão.`,
    inventory: "canais, painel/CRM, site/formulário e experiência do cliente",
  },
  governanca: {
    role: "especialista em governança de IA, LGPD e métricas",
    goal: "Defina o PLANO de implantação e o INVENTÁRIO da governança: KPIs, logs e rastreabilidade, revisão humana, segurança/LGPD e custo por execução, para a IA ser confiável e a margem previsível.",
    guidelines: `- KPIs com meta, frequência e a fonte do número; nada de métrica de vaidade.
- Logs dizem o que é registrado, onde fica e por quanto tempo; revisão humana aponta o ponto crítico e quem revisa.
- Segurança/LGPD: controle concreto e o risco que ele cobre.
- Custo por execução em R$ com a unidade (mensagem, registro, chamada de IA) e limite mensal.`,
    inventory: "KPIs, logs, revisão humana, segurança/LGPD e custos",
  },
};

export function layerPrompt(layerId: string, args: Ctx & { focusNiche: string; existing: Item[] }) {
  const layer = LAYERS.find((l) => l.id === layerId)!;
  const types = ITEM_TYPES[layerId] ?? [];
  const copy = COPY[layerId];
  const example = pretty({
    plano: {
      texto: `Como a camada ${layer.name} será implantada: o que coletar primeiro, onde guardar e em que ordem (3 a 8 linhas).`,
      responsavel: "quem cuida desta camada (opcional)",
      evidencia: "como saber que está pronto (opcional)",
    },
    itens: types.map((t) => ({
      tipo: t.id,
      nome: "nome curto do item",
      status: "planejado (ou: ativo, pausado, descontinuado)",
      descricao: "observação curta (opcional)",
      atributos: Object.fromEntries(t.fields.map(([key, label, kind]) => [key, typeof kind === "object" ? Object.keys(kind).join(" | ") : label])),
    })),
  });
  const already = args.existing.length ? `\nJÁ EXISTE NO INVENTÁRIO (não repita):\n${args.existing.map((i) => `- ${i.type}: ${i.name}`).join("\n")}\n` : "";
  return `Você é um ${copy.role} especializado no ${SECTOR.marketAnalyst}.
Monte a camada ${layer.name.toUpperCase()} da infraestrutura abaixo. Princípio da camada: "${layer.principle}". ${copy.goal}

${infraContext(args)}${line("Nicho em foco", args.focusNiche)}${already}
CHECKLIST DA CAMADA (cubra os ${layer.checklist.length}):
${layer.checklist.map((c, i) => `${i + 1}. ${c}`).join("\n")}

TIPOS DE ITEM PERMITIDOS EM "tipo":
${types.map((t, i) => `- ${t.id} (${t.label}) cobre "${layer.checklist[i]}": campos ${t.fields.map(([k]) => k).join(", ")}`).join("\n")}

DIRETRIZES
${copy.guidelines}
- Pense em ${SECTOR.customerSmall}. O que for recomendação e ainda não existe entra com status "planejado".
- Campos com opções aceitam só os valores listados, separados por "|" no exemplo.
- De 8 a 20 itens no total, com ao menos um de cada tipo (${copy.inventory}). Nomes curtos e específicos.

${RULES}
${example}
`;
}

/** Junta a resposta da IA com o plano e o inventário atuais. */
export function applyLayer(text: string, layerId: string, current: Obj, currentItems: Item[], replace: boolean) {
  const json = extractAiJson(text);
  const rawPlan = json.plano ?? json.plan;
  let plan = "", owner = "", evidence = "";
  if (rawPlan && typeof rawPlan === "object" && !Array.isArray(rawPlan)) {
    const m = obj(rawPlan);
    plan = clip(cleanText(m.texto ?? m.plano ?? m.plan), 4000);
    owner = clip(cleanText(m.responsavel ?? m.owner), 160);
    evidence = clip(cleanText(m.evidencia ?? m.evidence), 4000);
  } else if (rawPlan) plan = clip(cleanText(rawPlan), 4000);

  const types = ITEM_TYPES[layerId] ?? [];
  const incoming: Item[] = [];
  for (const m of rawList(json.itens ?? json.items)) {
    if (incoming.length >= 30) break;
    const type = types.find((t) => t.id === cleanText(m.tipo ?? m.type));
    const name = clip(cleanText(m.nome ?? m.name), 160);
    if (!type || !name) continue;
    const status = cleanText(m.status).toLowerCase();
    const raw = obj(m.atributos ?? m.attrs);
    const attrs: Record<string, string> = {};
    for (const [key, , kind] of type.fields) {
      let v = cleanText(raw[key]);
      if (typeof kind === "object" && !(v in kind)) v = Object.keys(kind).find((o) => o.toLowerCase() === v.toLowerCase()) ?? "";
      if (v) attrs[key] = clip(v, 1000);
    }
    incoming.push({
      type: type.id, name, attrs, status: status in ITEM_STATUS ? status : "planejado",
      description: clip(cleanText(m.descricao ?? m.description), 2000),
      owner: clip(cleanText(m.responsavel ?? m.owner), 160),
    });
  }
  if (!plan && !incoming.length) throw new Error('O JSON não tem "plano" nem "itens" válidos. Confira se a IA seguiu o formato do prompt.');

  const pick = (mine: string, theirs: string) => (replace ? theirs || mine : mine || theirs);
  const nextPlan = pick(str(current.plan), plan);
  const status = str(current.status) || "pendente";
  const key = (i: Item) => `${i.type}|${i.name.trim().toLowerCase()}`;
  let items: Item[];
  if (replace) {
    const old = new Map(currentItems.map((i) => [key(i), i]));
    items = [
      // A memória automática não é substituída.
      ...currentItems.filter((i) => i.type === "memoria" && i.attrs?.auto === "1"),
      ...incoming.map((i) => ({ ...i, id: old.get(key(i))?.id, attrs: { ...i.attrs, ...linkAttrs(old.get(key(i))?.attrs ?? {}) } })),
    ];
  } else {
    const seen = new Set(currentItems.map(key));
    items = [...currentItems, ...incoming.filter((i) => !seen.has(key(i)) && seen.add(key(i)))];
  }
  return {
    plan: {
      status: status === "pendente" && nextPlan ? "definida" : status,
      plan: nextPlan,
      owner: pick(str(current.owner), owner),
      evidence: pick(str(current.evidence), evidence),
    },
    items,
    count: incoming.length,
  };
}

// ── Banco de módulos ────────────────────────────────────────────────────────

const KINDS = ["atendimento", "ia", "automacao", "dados", "observabilidade", "outro"];
const CAPABILITY = /^[a-z][a-z0-9_-]*(\.[a-z][a-z0-9_-]*)+$/;
const KIND_LAYER: Record<string, string> = { atendimento: "interface", ia: "inteligencia", automacao: "orquestracao", dados: "dados", observabilidade: "governanca" };
const IMOB_CAPABILITIES = ["imoveis.catalogo", "leads.captura", "whatsapp.cliques"];

export function modulesPrompt(args: Ctx & { focusNiche: string; modules: Obj[] }) {
  const example = pretty({
    modulos: [{
      nome: "Atendimento · WhatsApp",
      camada: "interface (ou: dados, inteligencia, orquestracao, governanca)",
      tipo: KINDS.join(" | "),
      descricao: "o que o módulo faz, em 1 a 2 frases",
      provedor: "tecnologia ou parceiro (opcional)",
      versao: "1.0",
      entregaveis: ["o que o cliente recebe de concreto, um por item"],
      entrega: ["canal.mensagens"],
      precisa: ["cerebro.resposta"],
    }],
  });
  const already = args.modules.length
    ? `\nMÓDULOS QUE JÁ EXISTEM (não repita):\n${args.modules.map((m) => `- ${str(m.name)} (${layerName(str(m.layer))})`).join("\n")}\n`
    : "";
  const caps = [...new Set([...args.modules.flatMap((m) => [...cleanList(m.provides), ...cleanList(m.needs)]), ...IMOB_CAPABILITIES])];
  return `Você é um arquiteto de produto e plataforma especializado no ${SECTOR.marketAnalyst}.
Monte o BANCO DE MÓDULOS da infraestrutura abaixo: as peças reutilizáveis que ela entrega ao ${SECTOR.customer}. Cada módulo diz o que entrega, o que exige e a que camada da infraestrutura pertence.

${infraContext(args)}${line("Nicho em foco", args.focusNiche)}${already}
CAPACIDADES JÁ USADAS NA INFRA (reaproveite estes ids quando fizer sentido): ${caps.join(", ")}

CAMADAS (campo "camada"):
${LAYERS.map((l) => `- ${l.id} (${l.name}): ${l.principle}`).join("\n")}

DIRETRIZES
- De 6 a 15 módulos, bem distribuídos pelas camadas, nomes curtos no formato "Área · Função" (ex.: "Atendimento · WhatsApp").
- Cada módulo é uma peça que o ${SECTOR.customer} entende e valoriza; evite jargão técnico na descrição e nos entregáveis.
- Entregáveis são coisas concretas e verificáveis (de 2 a 6 por módulo), não promessas vagas.
- "entrega" e "precisa" são capacidades no formato dominio.capacidade (minúsculas, ex.: leads.captura, canal.mensagens), no máximo 12; use "precisa" para mostrar dependências reais entre módulos.
- Não invente ferramentas, preços nem conexões: o app cuida disso depois.
- "tipo" só aceita um dos valores listados; "camada" só aceita um dos ids acima.

${RULES}
${example}
`;
}

/** Só módulos com nome novo entram. */
export function parseModules(text: string, existingNames: string[]) {
  const json = extractAiJson(text);
  const raw = rawList(json.modulos ?? json.modules);
  if (!raw.length) throw new Error('O JSON não tem "modulos". Confira se a IA seguiu o formato do prompt.');
  const seen = new Set(existingNames.map((n) => n.trim().toLowerCase()));
  const ports = (v: unknown) =>
    [...new Set(cleanList(v).map((p) => p.toLowerCase().replace(/\s+/g, "")).filter((p) => CAPABILITY.test(p)))].slice(0, 12);
  const out: Obj[] = [];
  let skipped = 0;
  for (const m of raw) {
    const name = clip(cleanText(m.nome ?? m.name), 160);
    if (!name) continue;
    if (seen.has(name.toLowerCase())) {
      skipped++;
      continue;
    }
    if (out.length >= 30) break;
    seen.add(name.toLowerCase());
    const kindRaw = cleanText(m.tipo ?? m.kind).toLowerCase();
    const kind = KINDS.includes(kindRaw) ? kindRaw : "outro";
    const layer = cleanText(m.camada ?? m.layer).toLowerCase();
    out.push({
      name, kind,
      layer: LAYERS.some((l) => l.id === layer) ? layer : (KIND_LAYER[kind] ?? "orquestracao"),
      description: clip(cleanText(m.descricao ?? m.description), 1000),
      provider: clip(cleanText(m.provedor ?? m.provider), 120),
      version: clip(cleanText(m.versao ?? m.version), 20) || "1.0",
      deliverables: cleanList(m.entregaveis ?? m.deliverables).map((d) => clip(d, 200)).slice(0, 30),
      provides: ports(m.entrega ?? m.provides),
      needs: ports(m.precisa ?? m.needs),
      cover_url: "", status: "ativo", tools: [],
    });
  }
  if (!out.length) throw new Error(skipped ? "Todos os módulos do JSON já existem no banco." : 'Nenhum módulo com nome em "modulos".');
  return { modules: out, skipped };
}

// ── Conexões ────────────────────────────────────────────────────────────────

const LETTERS: Record<string, string> = { dados: "D", inteligencia: "I", orquestracao: "O", interface: "F", governanca: "G" };

/** Código curto (D1, I2, M1...) → id da peça. */
function codesOf(nodes: Node[]) {
  const count: Record<string, number> = {};
  const codes = new Map<string, string>();
  for (const n of nodes) {
    const letter = isModuleNode(n.id) ? "M" : LETTERS[n.layer];
    count[letter] = (count[letter] ?? 0) + 1;
    codes.set(`${letter}${count[letter]}`, n.id);
  }
  return codes;
}

export function connectionsPrompt(args: Ctx & { nodes: Node[]; links: Link[] }) {
  const codeOf = new Map([...codesOf(args.nodes)].map(([code, id]) => [id, code]));
  const inventory = LAYERS.map((layer) => {
    const mine = args.nodes.filter((n) => n.layer === layer.id);
    const lines = mine.map((n) => {
      const kind = isModuleNode(n.id) ? "módulo" : (ITEM_TYPES[n.layer]?.find((t) => t.id === n.type)?.label ?? n.type);
      return `- ${codeOf.get(n.id)}: ${n.name} [${kind}, ${n.status}]`;
    });
    return `${layer.name.toUpperCase()} (${layer.purpose})\n${lines.join("\n") || "- (vazia)"}`;
  }).join("\n");
  const existing = args.links.filter((l) => !l.ai && !l.auto)
    .map((l) => `- ${codeOf.get(l.from)} → ${codeOf.get(l.to)}${l.label ? ` (${l.label})` : ""}`).join("\n");
  const example = pretty({
    jornadas: [{ nome: "nome curto do caso, ex.: Lead chega", passos: ["F1", "D1", "I1", "O1", "F2", "G1"] }],
    ligacoes: [{ de: "D1", para: "I1", rotulo: "alimenta" }],
  });
  return `Você é um arquiteto de sistemas de IA especializado no ${SECTOR.marketAnalyst}.
Mostre como as peças da infraestrutura abaixo se conectam. O ciclo é: Dados alimenta Inteligência, que decide para a Orquestração, que entrega na Interface, que devolve aprendizado para os Dados. A Governança mede e protege todas.

${infraContext(args)}
PEÇAS CADASTRADAS (use só estes códigos)
${inventory}
${existing ? `\nLIGAÇÕES JÁ FEITAS À MÃO (não repita):\n${existing}\n` : ""}
DIRETRIZES
- "ligacoes": quem entrega algo para quem. "rotulo" é o que passa de um para o outro, em até 3 palavras.
- "jornadas": de 3 a 5 casos reais do começo ao fim (${SECTOR.customerSmall}), com os códigos na ordem em que o trabalho acontece.
- Não invente peças nem códigos. Se faltar uma peça, deixe a ligação de fora.
- Toda peça ativa deve aparecer em pelo menos uma ligação ou jornada.
- Não ligue um módulo (M) direto a outro módulo.

${RULES}
${example}
`;
}

/** Devolve o conjunto de ligações já com o que a IA trouxe. */
export function applyConnections(text: string, nodes: Node[], current: Link[], replace: boolean) {
  const json = extractAiJson(text);
  const codes = codesOf(nodes);
  const incoming: Link[] = [];
  const same = (a: Link, b: Link) => a.from === b.from && a.to === b.to;
  let journeys = 0;
  const add = (from: unknown, to: unknown, label: string, journey: string) => {
    const a = codes.get(cleanText(from).toUpperCase()), b = codes.get(cleanText(to).toUpperCase());
    if (!a || !b || a === b || (isModuleNode(a) && isModuleNode(b))) return;
    const link: Link = { from: a, to: b, label: clipText(label, 40), journey, ai: true };
    const found = incoming.find((l) => same(l, link));
    if (!found) return void incoming.push(link);
    found.label ||= link.label;
    found.journey = mergeJourneys(found.journey, journey);
  };
  for (const e of rawList(json.ligacoes ?? json.links)) add(e.de ?? e.from, e.para ?? e.to, cleanText(e.rotulo ?? e.label), "");
  for (const e of rawList(json.jornadas ?? json.journeys).slice(0, 8)) {
    const name = clipText(cleanText(e.nome ?? e.name).replace(/\|/g, "/"), 24);
    const steps = e.passos ?? e.steps;
    if (!name || !Array.isArray(steps) || steps.length < 2) continue;
    journeys++;
    for (let i = 0; i + 1 < steps.length; i++) add(steps[i], steps[i + 1], "", name);
  }
  if (!incoming.length) throw new Error("O JSON não tem ligações com códigos válidos. Confira se a IA usou os códigos do prompt.");

  const out = current.filter((l) => !l.auto && (!replace || !l.ai)).map((l) => ({ ...l }));
  for (const link of incoming) {
    const found = out.find((l) => same(l, link));
    if (!found) out.push(link);
    else {
      found.label ||= link.label;
      found.journey = mergeJourneys(found.journey, link.journey);
    }
  }
  return { links: out, count: incoming.length, journeys };
}
