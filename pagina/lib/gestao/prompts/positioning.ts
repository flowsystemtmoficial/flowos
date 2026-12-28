// Prompts e importações do Posicionamento (imob_niche_io.dart, brand_visual_prompts.dart,
// offer_details_screen.dart e business.dart).
import { RULES, SECTOR, cleanList, cleanMoney, cleanText, extractAiJson, infraContext, line, pretty, toMarkdown } from "../ai";
import { list, obj, str, type Obj } from "../mapping";
import { mergeAi, researchContext } from "./mapping";
import { offerSheet } from "../positioning";
import type { Market } from "../business";

export type InfraInfo = { infraName: string; mechanism: string; offer: string };
export type Audience = { focusNiche: string; persona: string };

const unwrap = (text: string, ...keys: string[]) => {
  const json = extractAiJson(text);
  const key = keys.find((k) => json[k] && typeof json[k] === "object");
  return key ? obj(json[key]) : json;
};
/** Sem "substituir", só preenche o que está vazio. */
const fill = (current: Obj | undefined, values: Record<string, string>, replace: boolean): Obj => Object.fromEntries(
  Object.entries(values).map(([k, v]) => [k, replace ? v || str(current?.[k]) : str(current?.[k]) || v]),
);

// ── Marca ──────────────────────────────────────────────────────────────────

const BRAND_KEYS = ["name", "voice_tone", "personality", "keywords", "service_terms", "avoid_terms", "master_message", "commercial_message", "notes"];

/** A oferta como a marca a enxerga: sem custo, margem, CAC, ROI ou premissa. */
function offerContext(offer: Obj | undefined) {
  const one = obj(offer?.one_sentence_offer);
  const money = (v: unknown) => cleanMoney(v) || undefined;
  const body = offer ? toMarkdown({
    nome: offer.name, descricao: offer.description, posicionamento: offer.positioning, personalidade: offer.personality,
    headline: offer.headline, promessa_expandida: offer.expanded_promise, publico: one.target, problema: one.problem,
    mecanismo: one.mechanism, resultado: one.result, metodo_antigo: one.old_method, equacao_de_valor: one.value_equation,
    diferencial: obj(one.client_page).differentiator, preco: money(offer.price), garantia: offer.guarantee,
    entregaveis: offer.deliverables, bonus: offer.bonuses,
    planos: list(offer.plans).map((p) => ({
      nome: p.name, modelo: p.model, headline: p.headline, inclui: p.bullets,
      entrada: money(p.setup_price), mensalidade: money(p.monthly_price),
    })),
  }).trim() : "";
  return `OFERTA
${body || "A oferta ainda não foi definida."}
`;
}

export const brandExample = (name: string) => ({
    name,
    primary_color: "hex de 6 dígitos, ex.: 1A2B3C",
    voice_tone: "Como a marca fala, em 2 a 4 linhas (formalidade, postura, o que nunca faz).",
    personality: ["exatamente 3 traços da marca, um por item"],
    keywords: [`3 a 5 expressões que falam com o ${SECTOR.customer} e só esta marca diria`],
    service_terms: ["3 a 6 palavras que descrevem o serviço"],
    avoid_terms: ["4 a 8 palavras, clichês e promessas que a marca evita"],
    master_message: "A frase que resume a marca e a transformação, em 1 frase.",
    commercial_message: `Pitch de 2 a 4 linhas para o ${SECTOR.customer}: o ganho concreto e o que deixa de fazer à mão.`,
    notes: "Só princípios de relação e transparência com o cliente final, um por linha.",
});

export function brandPrompt(a: { infraName: string; offer: Obj | undefined; color: string }) {
  const example = brandExample(a.infraName);
  return `Você é um estrategista de branding especializado no ${SECTOR.marketAnalyst} e em produtos de IA para ${SECTOR.customer}.

Defina a MARCA do produto a partir da OFERTA abaixo: cor primária, tom de voz, personalidade, palavras que usa e evita, mensagem-mestra e mensagem comercial. Vale para o site, o comercial, o WhatsApp e o Playbook, e é o que o ${SECTOR.customer} leva consigo para falar com o cliente dele.

Produto: ${a.infraName}. Monte tudo a partir dos dados abaixo.

${offerContext(a.offer)}
DIRETRIZES
- Marca para ${SECTOR.customer}: confiável, prática e sem jargão de tecnologia.
- A IA ajuda o ${SECTOR.customer} a vender mais; ela não o substitui. Evite promessas milagrosas.
- Palavras a evitar devem ser termos que baratearam a marca ou geram desconfiança neste setor.
- Listas (personalidade, palavras que falam com o cliente, que descrevem o serviço e a evitar): um array de textos, ou um por linha no mesmo texto.
- Não coloque em "notes" roteiro de vendas, onboarding, suporte nem regras jurídicas: isso fica nos Manuais.
- Nome: repita exatamente "${a.infraName}". Não invente outro nome nem acrescente sufixo.
- Cor primária (primary_color): a cor de destaque do app, em hex de 6 dígitos sem "#", que combine com a marca e o setor e seja legível sobre fundo escuro.${a.color ? ` Cor atual: ${a.color}.` : ""}

${RULES}
${pretty(example)}
`;
}

export function parseBrand(current: Obj | undefined, text: string, replace: boolean) {
  const json = unwrap(text, "marca", "brand");
  const values = Object.fromEntries(BRAND_KEYS.map((k) => [k, cleanText(json[k])]));
  const hex = str(json.primary_color).replace("#", "").toUpperCase();
  const color = /^[0-9A-F]{6}$/.test(hex) ? hex : "";
  if (!color && !Object.values(values).some(Boolean)) throw new Error("O JSON não tem nenhum campo da marca. Confira se a IA seguiu o formato do prompt.");
  const merged = fill(current, values, replace);
  // O nome vindo da IA vale sempre.
  if (values.name) merged.name = values.name;
  return { values: merged, name: values.name, color };
}

const hashColor = (hex: string) => {
  const h = hex.trim().replace("#", "").toUpperCase();
  return h.length === 6 ? `#${h}` : "";
};

export function logoPrompt(name: string, hex: string, extra: string) {
  const color = hashColor(hex);
  return `Você é um designer de identidade visual sênior, especialista em logos para produtos digitais (SaaS e apps).

Crie a LOGO de "${name}".

CONTEXTO
${line("Nome", name)}${line("Cor primária", color)}${extra ? `${extra}\n` : ""}
ENTREGA
- Um símbolo (ícone) simples e memorável, que funcione sozinho como favicon e como avatar do app.
- Opcional: versão com o nome "${name}" ao lado do símbolo, em tipografia sans-serif moderna e legível.
- Formato quadrado 1:1, 1024x1024 px, fundo transparente (PNG) ou fundo sólido escuro se a IA não gerar transparência.

DIRETRIZES
- Estilo minimalista, geométrico e profissional, com poucas formas e traço limpo. Sem textos pequenos, sem degradês complexos, sem sombras pesadas.
- ${color ? `Use ${color} como cor principal; no máximo mais 1 cor de apoio.` : "Escolha uma cor principal forte e coerente com o setor."}
- Precisa continuar legível em 32x32 px (favicon) e sobre fundo escuro (#0B0D12).
- A forma deve sugerir o setor sem clichês genéricos (sem globo, sem lâmpada, sem engrenagem).
- Não copie logos existentes nem use marcas registradas.

Gere 3 variações de símbolo e diga qual você recomenda e por quê.
`;
}

export function loginVideoPrompt(name: string, hex: string, extra: string) {
  const color = hashColor(hex);
  return `Você é um diretor de arte e motion designer, especialista em vídeos de fundo para telas de login de apps SaaS.

Crie um VÍDEO CURTO EM LOOP para a tela de login de "${name}".

CONTEXTO
${line("Nome", name)}${line("Cor de destaque", color)}${extra ? `${extra}\n` : ""}
ESPECIFICAÇÕES
- Duração: 6 a 10 segundos, com loop contínuo (o último quadro emenda com o primeiro, sem corte visível).
- Formato: MP4 (H.264), sem áudio, 1080p. Proporção 9:16 (vertical) ou 16:9, conforme a IA aceitar; prefira 16:9 para o painel de login no desktop.
- Câmera lenta e suave, movimento sutil e contínuo. Sem cortes bruscos, sem texto na tela, sem legendas, sem logos de terceiros.

DIREÇÃO DE ARTE
- Clima premium, tecnológico e escuro, com fundo próximo de #0B0D12 para o formulário de login ficar legível por cima.
- ${color ? `Use ${color} como cor de destaque, em luzes e brilhos suaves.` : "Use uma cor de destaque única e coerente com o setor."}
- Cenas que remetam ao setor, em imagens abstratas ou cinematográficas, sem pessoas reconhecíveis.
- Pouco contraste e sem áreas muito claras, para não competir com os campos de login.

Entregue: (1) o prompt final em inglês, pronto para colar numa IA de vídeo (Veo, Runway, Kling, Sora ou similar); (2) uma versão alternativa com outro clima visual; (3) o storyboard em 3 a 4 quadros.
`;
}

export const brandContext = (a: InfraInfo & Audience) =>
  `${line("Mecanismo da infraestrutura", a.mechanism)}${line("Oferta", a.offer)}${line("Nicho em foco", a.focusNiche)}${line("Persona (cliente ideal)", a.persona)}`;

// ── Manuais ────────────────────────────────────────────────────────────────

const MANUALS: [string, string][] = [
  ["sales_script", "Roteiro de vendas"], ["onboarding_plan", "Plano de onboarding"],
  ["support_manual", "Manual de suporte"], ["legal_checklist", "Checklist jurídico"],
];

export const manualsExample = () => ({
    sales_script: [
      `Abertura: a pergunta que faz o ${SECTOR.customer} contar o problema`,
      "Conta do ganho: como mostrar o retorno com os números dele",
      "Não prometer: o que o vendedor nunca garante",
    ],
    onboarding_plan: ["Dia 1: o que é configurado e quem faz", "Fim da semana 1: o que o painel já mostra"],
    support_manual: ["Quando acontecer X: o que responder, o que verificar e quando escalar"],
    legal_checklist: ['Regra que todo canal precisa respeitar (marque "validar" quando depender de advogado)'],
});

export function manualsPrompt(a: { brand: Obj | undefined; offer: Obj | undefined; current: Obj | undefined }) {
  const example = manualsExample();
  const brand = toMarkdown(Object.fromEntries(BRAND_KEYS.map((k) => [k, str(a.brand?.[k])]))).trim();
  const offer = a.offer ? offerSheet(a.offer) : "";
  const saved = MANUALS.filter(([k]) => str(a.current?.[k])).map(([k, label]) => `${label}:\n${str(a.current?.[k])}`).join("\n\n");
  return `Você é um especialista em vendas, sucesso do cliente e operação de SaaS de IA para o ${SECTOR.marketAnalyst}.

Escreva os MANUAIS do produto, a partir da marca e da oferta abaixo: roteiro de vendas, plano de onboarding, manual de suporte e checklist jurídico. São usados pela equipe no dia a dia com o ${SECTOR.customer}.

MARCA
${brand || "A marca ainda não foi definida."}

OFERTA
${offer || "A oferta ainda não foi definida."}
${saved ? `\nMANUAIS ATUAIS (melhore e complete, mantendo o que já funciona)\n${saved}\n` : ""}
DIRETRIZES
- Cada manual é uma lista: um item por texto do array, curto e acionável (o que fazer ou dizer), em ordem de execução. De 5 a 12 itens por manual.
- Todo item segue o formato "Título: instrução". A tela depende dos títulos: no roteiro, as objeções são 'Objeção "a fala do cliente": resposta' e o limite é "Não prometer: ..."; no onboarding, "Antes do dia 1: ..." e "Dia N (dia da semana): ..."; no suporte, cada falha é "Quando X: ...". Falas prontas vão entre aspas.
- Roteiro de vendas: pergunta de abertura, diagnóstico, conta do ganho, objeções comuns, próximo passo e o que não prometer.
- Plano de onboarding: a primeira semana, dia a dia, o que o ${SECTOR.customer} precisa enviar e o que o painel mostra.
- Manual de suporte: como atender, prazo de resposta, o que fazer quando cada coisa falha e quando escalar.
- Checklist jurídico: LGPD, consentimento, mensagens automáticas e regras do setor. Não invente lei, artigo ou número; o que depender de advogado termina com "(validar)".
- Só afirme o que está na oferta; o resto vai em "o que não prometer".

${RULES}
${pretty(example)}
`;
}

export function parseManuals(current: Obj | undefined, text: string, replace: boolean): Obj {
  const json = unwrap(text, "manuais", "manual");
  const values = Object.fromEntries(MANUALS.map(([k]) => [k, cleanText(json[k]).split("\n").map((l) => l.trim()).filter(Boolean).join("\n")]));
  if (!Object.values(values).some(Boolean)) throw new Error("O JSON não tem nenhum dos manuais. Confira se a IA seguiu o formato do prompt.");
  const long = MANUALS.find(([k]) => values[k].length > 10000);
  if (long) throw new Error(`"${long[1]}" passou de 10000 caracteres. Peça à IA uma versão mais curta.`);
  return fill(current, values, replace);
}

// ── Mecanismo e oferta ─────────────────────────────────────────────────────

export const OPERATION_STEPS = ["CONTEXTO", "QUALIFICAÇÃO", "PRÓXIMO PASSO", "ACOMPANHAMENTO", "CONTINUIDADE"]
  .map((title, i) => ({ code: `0${i + 1}`, title, description: "" }));

export const offerExample = (n: string) => ({
  name: "nome da oferta", description: "o que é a oferta em 1 a 2 frases", positioning: "posicionamento em 1 a 2 frases (até 1000 caracteres)",
  personality: "personalidade da oferta (até 1000 caracteres)", headline: "promessa central em 1 frase (até 255 caracteres)",
  expanded_promise: "a promessa expandida, em um parágrafo", pricing_model: "setup_mais_mensal (ou: recorrente_mensal, unico, por_performance, outro)",
  price: 97, guarantee: "garantia em 1 frase (até 255 caracteres)", deliverables: ["o que o cliente recebe, um por item"], bonuses: ["bônus, um por item"],
  one_sentence_offer: {
    target: "para quem", problem: "qual problema", mechanism: `o próprio ${n}`, result: "com qual resultado", old_method: "sem depender de quê",
    value_equation: { problem_eliminated: "problema que deixa de existir", result_created: "resultado criado", financial_impact: "impacto financeiro em R$", why_now: "por que agora" },
    monetization: { setup_fee: "R$ ...", fulfillment_cost: "R$ ... por cliente/mês", target_cac: "R$ ...", management_retainer: "R$ ... por mês", gross_margin: "... %" },
    roi_logic: {
      results_to_breakeven: "quantos resultados pagam o investimento", new_client_value: `quanto vale um novo cliente para o ${SECTOR.customer}`,
      problem_value: "quanto o problema custa hoje", why_obvious: "por que o retorno é óbvio",
    },
    client_page: {
      plan_name: "nome do único plano oferecido agora", differentiator: "uma frase curta: o que os outros fazem e o que a gente faz",
      usage_limit: "limite de uso do plano oferecido", one_sale_math: "custo do 1º ano contra uma venda a mais, em até 3 frases",
      how_to_start: ["passo 1", "passo 2", "passo 3"], assumptions: ["premissa interna que ainda precisa ser validada"],
    },
  },
  plans: [{ name: "Essencial", model: "DIY", headline: "para quem quer fazer sozinho", bullets: ["o que está incluído"], setup_price: 97, monthly_price: 67 }],
});

export function mechanismOfferPrompt(a: { infraName: string; market: Market | null | undefined; persona: Obj | undefined }) {
  const n = a.infraName;
  const example = {
    mecanismo: {
      name_options: [], chosen_name: n, chosen_suffix: "",
      why_different_new_approach: "o que existe de novo nessa abordagem",
      why_different_hard_to_compare: "por que é difícil de comparar com outras soluções",
      why_different_not_just_automation: "por que não é só automação",
      one_liner_mechanism: n, one_liner_what: "o que o mecanismo usa (a tecnologia/método)",
      one_liner_input: `o que entra (a matéria-prima: ${SECTOR.inputExample})`, one_liner_output: "o que sai (o resultado concreto)",
      one_liner_old_way: `o método antigo de que o ${SECTOR.customer} deixa de depender`,
    },
    oferta: offerExample(n),
    solucao: {
      what_to_sell: "o que vender",
      operation_steps: OPERATION_STEPS.map((s) => ({ ...s, description: "..." })),
      start_with_cut: "piloto: o recorte inicial", track_result: "piloto: as métricas que mostram o resultado",
    },
    prova: PROOF_EXAMPLE,
  };
  return `Você é um estrategista de ofertas e produto especializado em SaaS de IA para o ${SECTOR.marketAnalyst}.

Defina o MECANISMO ÚNICO e a OFERTA do produto abaixo. O mecanismo é o "como" proprietário (nome comercial, frase de uma linha e por que é diferente). A oferta empacota a promessa, a equação de valor, a monetização, o ROI e os planos para vender ao ${SECTOR.customer}.

Produto: ${n}. Monte tudo a partir dos dados abaixo.

${researchContext(a.market, a.persona)}
DIRETRIZES
- Parta das dores mapeadas e use a linguagem da persona. Não prometa nada que não responda a uma dessas dores.
- Diferencie pelas brechas e reclamações dos concorrentes.
- Ancore preço e planos no que os concorrentes cobram e no que o nicho já gasta.
- O mecanismo É o próprio "${n}". Não invente nome comercial nem sufixo (OS, SYSTEM, ENGINE…): use "${n}" como nome e deixe name_options vazio.
- A frase do mecanismo segue: "O ${n} utiliza [o quê] para transformar [input] em [resultado], sem depender de [método antigo]".
- Preços em R$ realistas para ${SECTOR.customerSmall}; compare com o que o mercado cobra e explique a margem.
- Planos: modelo DIY (faz sozinho), DWY (feito junto) ou DFY (feito para o cliente). De 2 a 3 planos. Valores dos planos só em número, sem "R$".
- A oferta vira uma folha de uma página para o ${SECTOR.customer}: UMA só promessa (headline), sem repeti-la com outras palavras; "deliverables" com no máximo 5 itens; "bonuses" com no máximo 1, que ajude direto a vender; obrigação legal (LGPD) é parte do serviço, não bônus.
- Na folha não entram juros, crédito ou outro dado macroeconômico, nem estimativa de quanto o ${SECTOR.customer} perde. Custo, margem e CAC ficam só em "monetization".
- "solucao": a operação de ponta a ponta nas cinco etapas, o recorte do piloto e como medi-lo.
- Não invente dados; quando for estimativa, diga que é estimativa.

${proofRules()}
${RULES}
${pretty(example)}
`;
}

const MECHANISM_KEYS = [
  "name_options", "chosen_name", "chosen_suffix", "why_different_new_approach", "why_different_hard_to_compare", "why_different_not_just_automation",
  "one_liner_mechanism", "one_liner_what", "one_liner_input", "one_liner_output", "one_liner_old_way",
];
const LIMITS: Record<string, number> = { headline: 255, guarantee: 255, name: 160, positioning: 1000, personality: 1000 };
const MODELS = ["recorrente_mensal", "unico", "setup_mais_mensal", "por_performance", "outro"];

/** Só os campos preenchidos. */
const textsOf = (source: unknown, keys: string[]) =>
  Object.fromEntries(keys.map((k) => [k, cleanText(obj(source)[k])]).filter(([, v]) => v)) as Obj;
const filled = (o: Obj) => Object.keys(o).length > 0;

export function parseMechanismOffer(text: string) {
  const json = extractAiJson(text);
  const rawMechanism = obj(json.mecanismo ?? json.mechanism ?? json.unique_mechanism);
  const rawOffer = obj(json.oferta ?? json.offer);

  const mechanism = textsOf(rawMechanism, MECHANISM_KEYS.slice(1));
  const names = cleanList(rawMechanism.name_options).slice(0, 5);
  if (names.length) mechanism.name_options = [...names, ...Array(5 - names.length).fill("")];

  const offer = textsOf(rawOffer, ["name", "description", "positioning", "personality", "headline", "expanded_promise", "guarantee"]);
  for (const [k, max] of Object.entries(LIMITS)) if (offer[k]) offer[k] = str(offer[k]).slice(0, max).trim();
  const model = cleanText(rawOffer.pricing_model) === "mensal" ? "recorrente_mensal" : cleanText(rawOffer.pricing_model);
  if (MODELS.includes(model)) offer.pricing_model = model;
  if (cleanMoney(rawOffer.price) > 0) offer.price = cleanMoney(rawOffer.price);
  for (const k of ["deliverables", "bonuses"]) if (cleanList(rawOffer[k]).length) offer[k] = cleanList(rawOffer[k]);

  const rawOne = obj(rawOffer.one_sentence_offer);
  const one = textsOf(rawOne, ["target", "problem", "mechanism", "result", "old_method"]);
  const groups: [string, string[]][] = [
    ["value_equation", ["problem_eliminated", "result_created", "financial_impact", "why_now"]],
    ["monetization", ["setup_fee", "fulfillment_cost", "target_cac", "management_retainer", "gross_margin"]],
    ["roi_logic", ["results_to_breakeven", "new_client_value", "problem_value", "why_obvious"]],
    ["client_page", ["plan_name", "differentiator", "usage_limit", "one_sale_math", "how_to_start", "assumptions"]],
  ];
  for (const [group, keys] of groups) {
    const values = textsOf(rawOne[group], keys);
    if (filled(values)) one[group] = values;
  }
  if (filled(one)) offer.one_sentence_offer = one;

  const plans = list(rawOffer.plans).filter((p) => cleanText(p.name)).slice(0, 12).map((p) => {
    const delivery = cleanText(p.model).toUpperCase();
    return {
      name: cleanText(p.name).slice(0, 120), model: ["DIY", "DWY", "DFY"].includes(delivery) ? delivery : "DIY", headline: cleanText(p.headline),
      bullets: cleanList(p.bullets), setup_price: cleanMoney(p.setup_price), monthly_price: cleanMoney(p.monthly_price),
    };
  });
  if (plans.length) offer.plans = plans;

  const rawSolution = obj(json.solucao ?? json.solution);
  const solution = textsOf(rawSolution, ["what_to_sell", "start_with_cut", "track_result"]);
  if (list(rawSolution.operation_steps).length) solution.operation_steps = list(rawSolution.operation_steps);

  const proof = parseProof(json.prova);

  if (!filled(mechanism) && !filled(offer) && !filled(solution)) throw new Error('O JSON não tem "mecanismo" nem "oferta". Confira se a IA seguiu o formato do prompt.');
  return { mechanism, offer, solution, proof };
}

export function mergeOffer(current: Obj, incoming: Obj, replace: boolean): Obj {
  const merged = mergeAi(current, incoming, replace) as Obj;
  if (!replace && list(current.plans).length) merged.plans = current.plans;
  return merged;
}

// ── Detalhes da oferta: perguntas para continuar no chat da IA ─────────────

export function offerQuestions(offer: Obj, infraName: string): [string, string][] {
  const one = obj(offer.one_sentence_offer);
  const sentence = str(one.sentence) || str(offer.headline);
  const eliminated = str(obj(one.value_equation).problem_eliminated);
  const context = (extra: [string, string][]) => [
    ["Oferta Comercial", str(offer.name) || "Oferta Comercial"], ["Nicho / Segmento", str(one.target) || "Nicho de Mercado"],
    ["Mecanismo Único", str(one.mechanism) || infraName || "Mecanismo Único"], ...extra,
  ].filter(([, v]) => v).map(([k, v]) => `- **${k}:** ${v}`).join("\n");
  const build = (title: string, intro: string, extra: [string, string][], body: string, format: string) => `# ${title}
No mesmo chat e contexto anterior, ${intro}

## CONTEXTO ATIVO:
${context(extra)}

---

${body}

### FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):
${format}
- Todos os valores monetários em R$ com ponto separador de milhar (ex.: R$ 2.000, R$ 10.000).
`;
  const promise: [string, string][] = [["Promessa", sentence]];

  return [
    ["A promessa", build("CRIAÇÃO DA PROMESSA DA OFERTA (THE ONE-SENTENCE OFFER · $100M OFFERS)", "vamos construir a **Promessa Central Irresistível** para esta oferta:",
      [["Problema Nº 1 a eliminar", eliminated]],
      `Crie 3 opções poderosas da promessa na fórmula:
**"Nós ajudamos [1. Nicho/ICP] a [2. Resultado Específico & Mensurável] através de [3. Mecanismo Único] sem [4. Maior Dor / Método Antigo / Sacrifício]."**`,
      "- Apresente a frase completa pronta para o campo Headline, seguida dos 4 campos individuais em 1 única linha cada.")],
    ["Equação de valor", build("EQUAÇÃO DE VALOR DA OFERTA ($100M OFFERS)", "vamos destrinchar a **Equação de Valor** para maximizar a conversão:",
      [["Promessa Central", sentence], ["Problema Eliminado", eliminated]],
      `Com base em Valor = (Dream Outcome × Likelihood) / (Time Delay × Effort & Sacrifice), responda:
1. PROBLEMA QUE ELIMINAMOS: qual a dor central estancada? Como o cliente sofre sem a solução?
2. RESULTADO QUE CRIAMOS: o que passa a acontecer no dia a dia do cliente com o sistema ativo?
3. IMPACTO FINANCEIRO POTENCIAL: qual o retorno esperado em R$ por mês?
4. POR QUE ISSO IMPORTA AGORA: qual o custo de adiar a decisão?`,
      "- Parágrafos únicos e ultra-compactos (1 a 2 linhas por campo).")],
    ["O que eles ganham", build("O QUE ELES GANHAM · ENTREGÁVEIS, GARANTIA & BÔNUS", "vamos empilhar valor e reverter o risco para a oferta:", promise,
      `1. ENTREGÁVEIS PRINCIPAIS: 3 a 5 entregáveis de alto valor percebido (soluções, não tarefas), com foco no resultado e no Mecanismo.
2. GARANTIA IRRESISTÍVEL: 2 opções, uma condicional (baseada em ação/resultado) e uma incondicional (satisfação).
3. BÔNUS DE ACELERAÇÃO: 2 a 3 bônus que resolvem o próximo problema do cliente.`,
      "- Entregáveis em tópicos de 1 linha, garantia em parágrafo de 2 linhas e bônus em 1 linha cada.")],
    ["Monetização", build("MONETIZAÇÃO & PRECIFICAÇÃO PREMIUM (SETUP + RECORRÊNCIA)", "vamos calibrar a precificação e a economia da oferta:", promise,
      `Considerando implementação (Setup) + acompanhamento contínuo (MRR):
1. SETUP: qual o valor defensável de implementação?
2. CUSTO DE ENTREGA: custo mensal estimado de APIs, servidores e horas.
3. CAC ALVO: quanto podemos pagar por cliente com payback no setup?
4. MENSALIDADE: qual a recorrência justa para sustentação e suporte?
5. MARGEM BRUTA ALVO (%): meta acima de 75%.`,
      "- 1 linha por item, sem justificativas longas.")],
    ["Lógica de ROI", build("LÓGICA DE ROI · A CONTA ECONOMICAMENTE ÓBVIA", "vamos construir a matemática de ROI e o argumento de fechamento:",
      [["Promessa", sentence], ["Problema Resolvido", eliminated]],
      `1. Quantas vendas o cliente precisa para pagar 100% da solução?
2. Quanto vale um novo cliente para ele?
3. Quanto ele perde hoje todo mês com o problema sem solução?
4. Por que o investimento é economicamente óbvio?`,
      "- Parágrafos únicos e compactos (1 a 2 linhas cada).")],
    ["Metas", build("METAS & MATEMÁTICA DO NEGÓCIO AI-FIRST (THE $100K MATH)", "vamos desenhar a **Matemática do Negócio**:", promise,
      `Objetivo: receita previsível de R$ 30K a R$ 100K/mês com setup + mensalidade.
1. SETUP MÉDIO POR CLIENTE
2. MRR MÉDIO POR CLIENTE
3. NOVOS CLIENTES / MÊS (meta realista)
4. CLIENTES RECORRENTES ATIVOS para estabilidade de caixa`,
      "- Só os números recomendados e o cálculo final, 1 linha por item.")],
    ["Planos", build("ARQUITETURA DE PLANOS DA OFERTA (DIY / DWY / DFY)", "vamos estruturar os **planos da oferta** para ancorar o preço:", promise,
      `Para DIY (faça você mesmo), DWY (faça com você, o recomendado) e DFY (feito para você), forneça: nome do plano, modelo de entrega, setup (R$), mensalidade (R$), headline em 1 linha e 3 a 5 itens incluídos.`,
      "- Cada plano compacto.")],
  ];
}

export const OFFER_TEST = [
  "Estou em um mercado grande o suficiente?", "Existe crescimento e dinheiro nesse mercado?", "Meu ICP tem capacidade real de pagamento?",
  "É fácil encontrar essas empresas?", "Consigo gerar reuniões com esse público?", "Resolvo um problema específico?",
  "Esse problema tem impacto financeiro?", 'Entendi claramente o "Old Way"?', "Mapeei as consequências do problema?", "Existe evidência real da dor?",
  "Minha IA fecha um gap de negócio?", "O resultado pode ser mensurado?", "Minha infraestrutura é replicável?", "O mecanismo possui identidade própria?",
  "Minha solução foge da commoditização?", "Meu setup é justificável pelo valor criado?", "Existe lógica clara de ROI?",
  "Consigo explicar minha oferta em uma frase?", "A matemática permite chegar a R$100K/mês?",
];

// ── Prova de fogo ──────────────────────────────────────────────────────────

export const PROOF_EXAMPLE = [{ n: 1, ok: false, motivo: "a evidência que comprova, ou o que falta validar, em 1 frase curta" }];

export function proofRules() {
  return `PROVA DE FOGO (chave "prova")
Avalie a oferta nas ${OFFER_TEST.length} perguntas abaixo. Devolva um item para CADA uma, com o número em "n".
- "ok": true só quando os dados fornecidos acima comprovam a resposta. Estimativa, suposição ou algo que você mesmo propôs agora é false.
- "motivo": se true, a evidência; se false, o que falta validar. Uma frase curta.
${OFFER_TEST.map((q, i) => `${i + 1}. ${q}`).join("\n")}
`;
}

export type Proof = { checklist: Record<string, boolean>; notes: Record<string, string> };

export function parseProof(raw: unknown): Proof {
  const proof: Proof = { checklist: {}, notes: {} };
  for (const item of list(raw)) {
    const question = OFFER_TEST[Number(item.n) - 1];
    if (!question) continue;
    proof.checklist[question] = item.ok === true || item.ok === "true";
    proof.notes[question] = cleanText(item.motivo).slice(0, 240);
  }
  return proof;
}

/** Sem "substituir", só acrescenta marcas: nunca desmarca o que foi marcado na mão. */
export function mergeProof(aiFirst: Obj, proof: Proof, replace: boolean): Obj {
  if (!filled(proof.checklist)) return aiFirst;
  const current = obj(aiFirst.checklist);
  const checklist = Object.fromEntries(Object.entries(proof.checklist).map(([q, ok]) => [q, replace ? ok : current[q] === true || ok]));
  return { ...aiFirst, checklist: { ...current, ...checklist }, checklist_notes: { ...obj(aiFirst.checklist_notes), ...proof.notes } };
}

export function proofPrompt(a: { offer: Obj; fields: [string, string][]; mechanism: unknown; market: Market | null | undefined; persona: Obj | undefined }) {
  const o = a.offer;
  const offer = toMarkdown({
    nome: o.name, promessa: o.headline, promessa_detalhada: o.expanded_promise, descricao: o.description, posicionamento: o.positioning,
    preco: o.price, garantia: o.guarantee, entregaveis: o.deliverables, bonus: o.bonuses, planos: o.plans,
    detalhes: { ...obj(o.one_sentence_offer), ai_first: undefined },
  }).trim();
  const example = { pilares: Object.fromEntries(a.fields.map(([k, label]) => [k, `${label}, em 1 linha`])), prova: PROOF_EXAMPLE };
  return `Você é um estrategista de ofertas especializado em SaaS de IA para o ${SECTOR.marketAnalyst}.

Consolide o negócio AI-First (chave "pilares") e submeta a oferta abaixo à prova de fogo. Seja um avaliador cético: o objetivo é achar o que ainda não está comprovado.

${researchContext(a.market, a.persona)}
OFERTA ATUAL
${offer || "A oferta ainda está vazia."}

MECANISMO
${toMarkdown(a.mechanism).trim() || "O mecanismo ainda não foi definido."}

${proofRules()}
${RULES}
${pretty(example)}
`;
}

export function parseAiFirst(text: string, fields: [string, string][]) {
  const json = extractAiJson(text);
  const pillars = textsOf(json.pilares, fields.map(([k]) => k));
  const proof = parseProof(json.prova);
  if (!filled(pillars) && !filled(proof.checklist)) throw new Error('O JSON não tem "pilares" nem "prova". Confira se a IA seguiu o formato do prompt.');
  return { pillars, proof };
}
