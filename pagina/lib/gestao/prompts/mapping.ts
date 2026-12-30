// Prompts e importações do Mapeamento (imob_market_map.dart, imob_niche_io.dart,
// imob_niche_map.dart, infra_competitors.dart e market_dossier.dart).
import { RULES, SECTOR, cleanMoney, cleanText, extractAiJson, pretty, sectorFor, toMarkdown } from "../ai";
import {
  CRITERIA, QUESTIONS, STAGES, THESES, allNiches, competitorMap, list, marketMap, obj, str, texts, today, type NicheObj, type Obj,
} from "../mapping";
import type { Market } from "../business";

export const pick = (mine: unknown, other: unknown, replace: boolean) => (replace ? str(other) || str(mine) : str(mine) || str(other));
const low = (v: unknown) => str(v).toLowerCase();
const has = (o: Obj) => Object.values(o).some((v) => (Array.isArray(v) ? v.length > 0 : !!str(v)));
const checked = <T>(ok: boolean, value: T, message: string): T => {
  if (!ok) throw new Error(message);
  return value;
};
const EMPTY = (what: string) => `O JSON não tem nenhum campo ${what}. Confira se a IA seguiu o formato do prompt.`;

/** Junta duas listas pela chave; `merge` trata o item que existe nas duas. */
function mergeBy(mine: Obj[], other: Obj[], key: (e: Obj) => string, merge: (a: Obj, b: Obj) => Obj = (a) => a) {
  const out = [...mine];
  for (const item of other) {
    const k = key(item).toLowerCase();
    if (!k) continue;
    const at = out.findIndex((e) => key(e).toLowerCase() === k);
    if (at < 0) out.push(item);
    else out[at] = merge(out[at], item);
  }
  return out;
}
/** Com "substituir", a lista nova (se vier) toma o lugar da antiga. */
export const mergeList = (mine: Obj[], other: Obj[], key: (e: Obj) => string, replace: boolean) => (replace && other.length ? other : mergeBy(mine, other, key));
export const mergeTexts = (mine: unknown, other: unknown, replace: boolean) => {
  const a = texts(mine), b = texts(other);
  if (replace && b.length) return b;
  const seen = new Set(a.map(low));
  return [...a, ...b.filter((t) => !seen.has(t.toLowerCase()))];
};
export const pickAll = (mine: unknown, other: unknown, keys: string[], replace: boolean): Obj => {
  const a = obj(mine), b = obj(other);
  return { ...a, ...Object.fromEntries(keys.map((k) => [k, pick(a[k], b[k], replace)])) };
};

const intensity = (v: unknown) => {
  const s = low(v).replace("é", "e");
  return ["baixa", "media", "alta"].includes(s) ? s : "";
};

function journeyOf(raw: unknown): Obj[] {
  const stages = list(raw);
  return STAGES.map(([etapa]) => {
    const s = stages.find((e) => low(e.etapa) === etapa) ?? {};
    return {
      etapa, hoje: str(s.hoje), perda: str(s.perda), kpi: str(s.kpi), intensidade_ia: intensity(s.intensidade_ia),
      pontos_de_contato: texts(s.pontos_de_contato), ia_entra: texts(s.ia_entra),
    };
  });
}

const STAGE_TEXTS = ["hoje", "perda", "kpi", "intensidade_ia"];
function mergeJourney(mine: unknown, other: Obj[], replace: boolean) {
  const current = list(mine);
  return STAGES.map(([etapa], i) => {
    const a = current.find((e) => low(e.etapa) === etapa) ?? { etapa };
    const b = other[i];
    const filled = STAGE_TEXTS.some((k) => str(b[k])) || texts(b.pontos_de_contato).length || texts(b.ia_entra).length;
    return {
      ...pickAll(a, b, STAGE_TEXTS, replace), etapa,
      pontos_de_contato: mergeTexts(a.pontos_de_contato, b.pontos_de_contato, replace),
      ia_entra: replace && filled ? texts(b.ia_entra) : mergeTexts(a.ia_entra, b.ia_entra, replace),
    };
  });
}

const named = (v: unknown, key: string) => list(v).filter((e) => str(e[key]));
const sources = (v: unknown) => list(v).filter((e) => str(e.titulo) || str(e.url));
const sourceKey = (e: Obj) => str(e.url) || str(e.titulo);

const EXAMPLE_SOURCES = [{ titulo: "...", url: "https://...", ano: "2024" }];
const THESES_EXAMPLE = Object.fromEntries(THESES.map(([k]) => [k, "..."]));

function journeyExample(today_: string, ai: string) {
  return [{ etapa: "atrai", hoje: today_, perda: "onde perde dinheiro ou tempo", pontos_de_contato: SECTOR.touchpoints, ia_entra: [ai], kpi: "métrica impactada", intensidade_ia: "baixa | media | alta" }];
}

// ── Mercado ────────────────────────────────────────────────────────────────

export function marketPrompt(market?: Market) {
  const sector = sectorFor(market);
  const size = { valor: "R$ ...", conta: "..." };
  const example = {
    resumo: "Panorama do mercado em 3 a 5 frases.",
    tese_uma_linha: "Uma frase com a oportunidade.",
    contexto_setor: [{ valor: "+400 mil", rotulo: sector.exampleStatLabel, fonte: "nome da fonte", ano: "2024" }],
    tamanho: { tam: { valor: "R$ ...", conta: "como chegou no número" }, sam: size, som: size },
    segmentos: [{ nome: sector.exampleSegment, quantidade: "...", ticket: "R$ .../mês", dor_principal: "...", canal: "..." }],
    jornada: journeyExample("como funciona hoje", "sugestão concreta de onde a IA poderia entrar"),
    players: [{ nome: "...", tipo: sector.playerKinds, preco: "...", forca: "...", fraqueza: "...", brecha: "oportunidade para nós" }],
    tendencias: ["..."],
    regulacao: ["..."],
    teses: THESES_EXAMPLE,
    perguntas: Object.fromEntries(QUESTIONS.map(([k]) => [k, "..."])),
    fontes: EXAMPLE_SOURCES,
  };
  return `Você é um analista de mercado sênior especializado no ${sector.marketAnalyst}.

Faça o MAPEAMENTO COMPLETO DO MERCADO ${sector.marketScope}. ${market?.product
    ? "É o mercado desta categoria de produto: quem compra, quanto já gasta com ela, quem vende, a que preço e o que está mudando. TAM, SAM e SOM são a receita possível com a venda da categoria, não o faturamento de quem compra. Não avalie o nosso produto."
    : "Foque exclusivamente no mercado em visão ampla: tamanho, estrutura, quem compra, quem concorre e o que está mudando. Não avalie nenhum produto ou solução específica: as sugestões de IA devem ser gerais, valendo para o mercado como um todo."}

O QUE ENTREGAR
1. Contexto do setor: 4 a 6 números estruturais (${sector.statExamples} etc.), com fonte e ano.
2. Tamanho do mercado: TAM, SAM e SOM em reais por ano, mostrando a conta.
3. Segmentos do mercado: quantidade, quanto gastam hoje com ferramentas e marketing, dor principal e canal para alcançá-los.
4. Jornada do ${sector.journeyOwner} nas 5 etapas, exatamente com estas chaves em "etapa": atrai, captura, converte, entrega, fideliza. Para cada uma: como funciona hoje, onde se perde dinheiro/tempo, pontos de contato, SUGESTÕES de onde a IA poderia entrar (ações concretas, não genéricas), KPI impactado e intensidade da IA (baixa, media ou alta).
5. Players e concorrentes no Brasil (${sector.competitors}): preço, força, fraqueza e brecha de mercado.
6. Tendências do setor e regulação (${sector.regulation}).
7. As 5 teses do mercado e as 4 perguntas-chave.
8. Fontes usadas.

REGRAS
- Seja enxuto: é um mapa para decidir o produto, não um relatório nem uma lista de funcionalidades.
- Macroeconomia (juros, crédito, lançamentos, programas de governo) cabe em um único parágrafo do "resumo".
- Cada número aparece em uma única seção; não repita o mesmo dado no resumo, nos cartões, na jornada e nas teses.
- Segmentos fora do foco principal: preencha só "nome" e "dor_principal", em uma linha.
- Em "regulacao", só o que afeta o dia a dia de quem vende e atende (inclua LGPD); deixe de fora norma distante ou suspensa.
- Em "ia_entra", no máximo 5 sugestões somando as 5 etapas, ligadas à dor principal. Etapa sem prioridade fica com a lista vazia.
- Dados do Brasil. Sempre cite fonte e ano. Se não tiver como comprovar um número, escreva "estimativa" na fonte.
- Escreva em português do Brasil, direto e específico.
- Responda SOMENTE com um JSON válido, sem texto antes ou depois, exatamente neste formato (mesmas chaves):

${pretty(example)}
`;
}

/** Junta a resposta da IA com o mapa atual (o `marketMap` já completado). */
export function importMarket(current: Obj, text: string, replace: boolean): Obj {
  const j = extractAiJson(text);
  const sizes = obj(j.tamanho);
  const stats = named(j.contexto_setor, "rotulo");
  const segments = named(j.segmentos, "nome");
  const players = named(j.players, "nome");
  const journey = journeyOf(j.jornada);
  const ok = [j.resumo, j.tese_uma_linha].some(str) || stats.length || segments.length || players.length
    || ["tam", "sam", "som"].some((k) => has(obj(sizes[k]))) || journey.some((s) => texts(s.ia_entra).length)
    || texts(j.tendencias).length || texts(j.regulacao).length || has(obj(j.teses)) || sources(j.fontes).length;
  checked(!!ok, null, EMPTY("do mapeamento"));
  const currentSizes = obj(current.tamanho);
  return {
    ...current,
    resumo: pick(current.resumo, j.resumo, replace),
    tese_uma_linha: pick(current.tese_uma_linha, j.tese_uma_linha, replace),
    atualizado_em: today(),
    contexto_setor: mergeList(list(current.contexto_setor).filter((e) => str(e.valor) && str(e.valor) !== "—"), stats, (e) => str(e.rotulo), replace),
    tamanho: Object.fromEntries(["tam", "sam", "som"].map((k) => [k, pickAll(currentSizes[k], sizes[k], ["valor", "conta"], replace)])),
    segmentos: mergeList(list(current.segmentos), segments, (e) => str(e.nome), replace),
    jornada: mergeJourney(current.jornada, journey, replace),
    players: mergeList(list(current.players), players, (e) => str(e.nome), replace),
    tendencias: mergeTexts(current.tendencias, j.tendencias, replace),
    regulacao: mergeTexts(current.regulacao, j.regulacao, replace),
    teses: pickAll(current.teses, j.teses, THESES.map(([k]) => k), replace),
    perguntas: pickAll(current.perguntas, j.perguntas, QUESTIONS.map(([k]) => k), replace),
    fontes: mergeList(list(current.fontes), sources(j.fontes), sourceKey, replace),
  };
}

// ── Concorrentes ───────────────────────────────────────────────────────────

export function competitorsPrompt(market: Market, persona: Obj | undefined, known: string[]) {
  const sector = sectorFor(market);
  const example = {
    funcionalidades: [{ nome: "nome curto da funcionalidade", nos: "" }],
    concorrentes: [{
      nome: "...", site: "https://...", tipo: sector.playerKinds, forca: "...", fraqueza: "...", brecha: "dor do nicho que ele não resolve bem",
      copiar: "o que vale copiar do site, da oferta ou do produto",
      canais: { instagram: "@...", anuncios: "...", promessa: "frase principal do site", captacao: "..." },
      planos: [{ nome: "...", preco: "R$ .../mês", setup: "R$ ...", contrato: "mensal | anual", inclui: "...", url: "https://... (página do preço)" }],
      reclamacoes: [{ texto: "o que o cliente reclama", fonte: "Reclame Aqui | loja de app | avaliação", url: "https://..." }],
      funcionalidades: { "nome curto da funcionalidade": "sim | parcial | nao" },
    }],
  };
  const already = known.length ? `\nJá cadastrados (complete os dados deles com o mesmo nome e traga também outros): ${known.join(", ")}.\n` : "";
  const context = mappingContext(market, persona);
  return `Você é um analista de inteligência competitiva especializado no ${sector.marketAnalyst}.

Mapeie os CONCORRENTES no Brasil: empresas que atendem o nicho e a persona abaixo e resolvem as dores deles. ${NO_PRODUCT}
Considere concorrentes diretos e indiretos (${sector.competitors}) e ${sector.nicheTools}.
${already}
${context}
O QUE ENTREGAR
1. De 5 a 10 concorrentes, os diretos primeiro (não complete a cota com quem não disputa essas dores), com site oficial, tipo, força, fraqueza, brecha (dor do nicho que não resolve bem) e o que vale copiar.
2. Planos e preços de cada um: valor, setup, contrato, o que inclui e o link da página do preço em "url".
3. Canais e marketing: Instagram, anúncios ativos (Biblioteca de Anúncios da Meta), promessa principal e como captam clientes.
4. Reclamações reais de clientes, com fonte e link.
5. As alternativas grátis ou embutidas que o cliente já tem à mão (Meta, iFood ou a plataforma que ele já usa, planilha), como concorrentes.
6. De 10 a 20 funcionalidades comparáveis, tiradas das dores mapeadas (pelo menos uma por dor), para mostrar qual dor ninguém resolve. Para cada concorrente, se ele tem (sim, parcial ou nao). Deixe "nos" vazio.

REGRAS
- Pesquise na web. Use apenas empresas e informações que você conseguiu verificar. Sem informação, deixe o campo vazio; não invente preço, link nem reclamação.
- Use em "funcionalidades" de cada concorrente exatamente os mesmos nomes da lista geral.
- Escreva em português do Brasil, direto e específico.
- Responda SOMENTE com um JSON válido, sem texto antes ou depois, exatamente neste formato (mesmas chaves):

${pretty(example)}
`;
}

const featureState = (v: unknown) => {
  const s = low(v).replace("ã", "a");
  return ["sim", "parcial", "nao"].includes(s) ? s : "";
};
const states = (v: unknown) =>
  Object.fromEntries(Object.entries(obj(v)).map(([k, s]) => [k.trim().toLowerCase(), featureState(s)]).filter(([, s]) => s));

const COMPETITOR_TEXTS = ["site", "tipo", "forca", "fraqueza", "brecha", "copiar"];
function mergeCompetitor(a: Obj, b: Obj, replace: boolean): Obj {
  return {
    ...pickAll(a, b, COMPETITOR_TEXTS, replace),
    canais: pickAll(a.canais, b.canais, ["instagram", "anuncios", "promessa", "captacao"], replace),
    planos: mergeBy(list(a.planos), list(b.planos), (e) => str(e.nome) || str(e.preco), (x, y) => pickAll(x, y, ["preco", "setup", "contrato", "inclui", "url"], replace)),
    reclamacoes: mergeBy(list(a.reclamacoes), list(b.reclamacoes), (e) => str(e.texto)),
    funcionalidades: replace ? { ...obj(a.funcionalidades), ...obj(b.funcionalidades) } : { ...obj(b.funcionalidades), ...states(a.funcionalidades) },
  };
}

function mergeCompetitorMaps(map: Obj, concorrentes: Obj[], features: Obj[], replace: boolean): Obj {
  return {
    ...map,
    concorrentes: mergeBy(list(map.concorrentes), concorrentes, (e) => str(e.nome), (a, b) => mergeCompetitor(a, b, replace)),
    funcionalidades: mergeBy(list(map.funcionalidades), features, (e) => str(e.nome), (a, b) => ({ ...a, nos: pick(a.nos, b.nos, replace) })),
  };
}

export function importCompetitors(map: Obj, text: string, replace: boolean): Obj {
  const j = extractAiJson(text);
  const found = named(j.concorrentes, "nome").map((c) => ({ ...c, images: [], mapeado: false, funcionalidades: states(c.funcionalidades) }) as Obj);
  checked(found.length > 0, null, "O JSON não trouxe nenhum concorrente. Confira se a IA seguiu o formato do prompt.");
  return mergeCompetitorMaps(map, found, named(j.funcionalidades, "nome").map((f) => ({ nome: str(f.nome), nos: featureState(f.nos) })), replace);
}

/** Os players do relatório de Mercado viram fichas de concorrente. */
export const addPlayers = (map: Obj, players: Obj[]) =>
  mergeCompetitorMaps(map, players.filter((p) => str(p.nome)).map((p) => ({
    nome: str(p.nome), tipo: str(p.tipo), forca: str(p.forca), fraqueza: str(p.fraqueza), brecha: str(p.brecha),
    planos: str(p.preco) ? [{ nome: "Preço divulgado", preco: str(p.preco) }] : [],
  })), [], false);

// ── Nichos ─────────────────────────────────────────────────────────────────

/** Régua única do "Entrar": filtra os nichos e decide o veredito. */
const ENTRY_CRITERIA = `1. Fontes: quantidade de negócios, faturamento típico e a dor principal têm fonte com nome, ano e link.
2. Concorrência: fraca ou média, ou existe uma brecha concreta que os concorrentes não cobrem.
3. Bolso: a mensalidade é de até 1% do faturamento mensal típico (faturamento anual / 12).
4. Retorno: o ganho que o software entrega sozinho é pelo menos 3x a mensalidade, com a conta feita a partir de números com fonte. Não conte perda que dependa de disciplina, preço de insumo, obra ou contratação.`;

/** Porte que interessa: PME. Vale para os dois produtos. */
const SIZE_TARGET = `PORTE ALVO (obrigatório)
- Só entram empresas com faturamento anual de R$ 1 milhão a R$ 10 milhões.
- Em "market_data", num_empresas, receita, capacidade, tickets e ltv se referem apenas às empresas dessa faixa, não ao nicho inteiro.
- A quantidade de empresas na faixa precisa de fonte; sem prova, marque como "estimativa".
`;

const EVIDENCE_HELP = `PROVAS E CONCORRÊNCIA (dentro de "market_data"):
- evidencias: uma por afirmação que sustenta o nicho (quantidade de negócios, faturamento, dor principal, ganho), com valor, fonte, ano e link da página exata
- concorrencia_nivel: fraca (ninguém resolve a dor central), media (há quem resolva, com brecha clara) ou forte (vários resolvem bem e barato)
- concorrencia_quem: quem já resolve essa dor, com o preço de cada um
- brecha: o que eles não resolvem; vazio se não houver
- Pesquise na web antes de responder. Nunca invente número, fonte nem link: sem prova, escreva "estimativa" em "fonte" e deixe "url" vazio.
`;

const nicheExample = (name: string): Obj => ({
  name,
  description: "O problema central do nicho em 1 a 2 frases.",
  why_market: "Por que este nicho vale a pena.",
  why_now: "Por que agora, em no máximo 2 frases.",
  market_data: {
    cidade_foco: "Brasil (ou cidade/região)", num_empresas_min: "10000", num_empresas_max: "15000", crescimento_min: "3", crescimento_max: "6",
    capacidade_min: "20", capacidade_max: "60", receita_min: "1500000", receita_max: "6000000", ltv_min: "1500", ltv_max: "6000",
    tickets: [{ label: "Solução para a dor principal", type: "Mensal", min: "99", max: "299" }],
    facilidade_encontrar: "Onde e como achar esses negócios.", facilidade_reunioes: "Como chegar no decisor.",
    potencial_economico: "Quanto UM cliente do nicho ganha, em R$.",
    evidencias: [{ afirmacao: "o que este dado prova", valor: "...", fonte: "nome da fonte, ou estimativa", ano: "2025", url: "https://..." }],
    concorrencia_nivel: "fraca | media | forte", concorrencia_quem: "Nome e preço de quem já resolve.", brecha: "O que eles não resolvem.",
  },
  score: Object.fromEntries(CRITERIA.map(([k]) => [k, "0 a 5"])),
});

const MARKET_DATA_HELP = `MARKET DATA (só números nas faixas, sem "R$" nem "%"):
- num_empresas_min/max: quantidade de negócios do nicho no Brasil ou na região
- crescimento_min/max: crescimento anual em % a.a.
- capacidade_min/max: clientes/atendimentos que um negócio atende por mês
- receita_min/max: faturamento anual típico de um negócio do nicho
- ltv_min/max: valor que um cliente deste nicho gera para um fornecedor ao longo da retenção
- tickets: quanto o nicho aceitaria pagar por uma solução para a dor, com base no que já gasta (type: Único, Mensal ou Anual)
- potencial_economico: só o ganho do cliente, sem projeção de faturamento de fornecedor
- why_now: no máximo 2 frases, sem macroeconomia (juros, crédito, portais), que já está no relatório de mercado
`;

const SCORE_HELP = `NICHE SCORE: nota inteira de 0 a 5 em cada critério (0 = não sei):
- mercado_grande: há muitos negócios nesse nicho?
- mercado_crescendo: o nicho está crescendo?
- capacidade_financeira: tem caixa para setup + assinatura?
- dor_frequente: o problema aparece toda semana?
- dor_relevante: resolver gera ou economiza dinheiro de verdade?
- facil_encontrar: dá para listar e achar esses negócios?
- facil_reunioes: chega no decisor com facilidade?
- valor_mensuravel: o ganho aparece em números?
- ia_fecha_gap: a IA resolve o problema central?
- potencial_recorrencia: vira assinatura mensal?
Régua: 5 = provado por fonte com link; 4 = fonte indireta; 3 = estimativa bem fundamentada; 2 = indício fraco; 1 = evidência contrária. Sem prova em "evidencias", a nota máxima é 3. Use a escala inteira e não repita a mesma nota por comodidade.
`;

const analystOf = (sector: typeof SECTOR) => `Você é um analista de mercado sênior do ${sector.sectorBr} e especialista em IA aplicada a vendas.`;
// Sem o "Problema central" salvo, para a IA levantar o problema sem partir dele.
const describe = (n: NicheObj) => `"${str(n.name)}"`;

/** O que a tela de Mercado tem preenchido: a única base dos prompts de Nichos. */
export function marketContext(market: Market) {
  const map = marketMap(market.details ?? {});
  const journey = list(map.jornada).filter((s) => str(s.hoje) || str(s.perda) || texts(s.ia_entra).length);
  const body = toMarkdown({ ...map, jornada: journey }).trim();
  return `DADOS DO MERCADO (sua única base sobre o mercado)
${body || "O mercado ainda não foi mapeado. Use dados públicos e marque o que for estimativa."}
`;
}

const NO_PRODUCT = "Não cite nem presuma nenhum produto ou oferta nossa.";

/** Resumo curto dos concorrentes, para os nichos fugirem do que já está lotado. */
function knownCompetitors(market: Market) {
  const rows = list(competitorMap(market.details ?? {}).concorrentes).filter((c) => str(c.nome)).map((c) => {
    const prices = list(c.planos).map((p) => str(p.preco)).filter(Boolean).join(", ");
    return `- ${str(c.nome)}${prices ? ` (${prices})` : ""}${str(c.brecha) ? `: brecha: ${str(c.brecha)}` : ""}`;
  });
  return rows.length ? `CONCORRENTES JÁ MAPEADOS (podem valer só para parte dos nichos)\n${rows.join("\n")}\n` : "";
}

export function nichesPrompt(market: Market, existing: string[]) {
  const sector = sectorFor(market);
  const known = existing.length ? `Nichos que já mapeei (atualize-os pelo mesmo nome e sugira novos):\n${existing.map((n) => `- ${n}`).join("\n")}\n\n` : "";
  return `${analystOf(sector)}

Encontre os NICHOS dentro do ${sector.sectorBr} em que vale a pena ENTRAR agora com um software por assinatura, e dê o Market Data e o Niche Score de cada um. Foque exclusivamente nos nichos (quem são, quantos são, quanto faturam e quanto pagariam). ${NO_PRODUCT}

COMO ESCOLHER
- Avalie pelo menos 12 candidatos recortados (tipo de negócio + porte + canal ou região). Categoria ampla, sem recorte, não vale.
- Devolva só os 3 a 5 que passam nos 4 critérios abaixo. Não afrouxe o critério nem maquie número para completar a lista.
- Se nenhum passar, devolva os 3 mais próximos.
- Em "why_market", diga quais critérios passam e quais falham, com os números.
- Nicho sem uma base relevante de empresas no porte alvo fica de fora.

${SIZE_TARGET}
CRITÉRIOS DE ENTRADA
${ENTRY_CRITERIA}

${marketContext(market)}
${knownCompetitors(market)}
${known}${MARKET_DATA_HELP}
${EVIDENCE_HELP}
${SCORE_HELP}
${RULES}
${pretty({ nichos: [nicheExample(sector.nicheExample)] })}
`;
}

export function nicheDataPrompt(niche: NicheObj, market: Market) {
  const sector = sectorFor(market);
  return `${analystOf(sector)}

Levante o MARKET DATA e o NICHE SCORE do nicho ${describe(niche)}. ${NO_PRODUCT}

Teste o nicho nos critérios abaixo e diga em "why_market" quais passam e quais falham, com os números. Não maquie número para o nicho passar.
${ENTRY_CRITERIA}

${SIZE_TARGET}- Se o nicho não tiver uma base relevante de empresas nessa faixa, diga isso em "why_market".

${marketContext(market)}
${knownCompetitors(market)}
${MARKET_DATA_HELP}
${EVIDENCE_HELP}
${SCORE_HELP}
${RULES}
${pretty(nicheExample(str(niche.name)))}
`;
}

/** O nicho em foco (dados e mapa), sem os outros nichos. */
function nicheContext(niche: NicheObj, market: Market, withProblem = false) {
  const map = nicheMapOf(market, niche.id);
  const journey = list(map.jornada).filter((s) => str(s.hoje) || str(s.perda) || texts(s.ia_entra).length);
  const body = toMarkdown({
    nome: niche.name, descricao: withProblem ? niche.description : undefined, por_que_este_mercado: niche.why_market, por_que_agora: niche.why_now,
    dados: niche.market_data, score: niche.score, mapa: { ...map, jornada: journey },
  }).trim();
  return `DADOS DO NICHO EM FOCO
${body}
`;
}

export function painsPrompt(niche: NicheObj, market: Market) {
  const sector = sectorFor(market);
  const example = {
    pain_map: {
      pains: [{ title: "a dor, em poucas palavras", moment: "quando ela acontece", today: `como o ${sector.customer} resolve hoje`, loss: "o que se perde", frequency: "alta | media | baixa", evidence: "dado ou reclamação real que prova, com fonte, ano e link; ou estimativa" }],
      premises: 'de onde vem cada número da conta, um por linha (fonte, ano e link, ou "estimativa")',
    },
    account: { monthly_opportunities: "número", conversion_improvement_percent: "número", contribution_margin_per_sale: "número" },
    opportunity: { stakeholders: [{ role: "quem decide a compra", perception: "o que essa pessoa percebe" }] },
    solution: { first_conversation_questions: ["pergunta para a primeira conversa"] },
  };
  return `Você é um consultor sênior de vendas e operação no ${sector.sectorBr}.

Mapeie as DORES do nicho ${describe(niche)}: o que dói na operação dele, quanto isso custa por mês e o que perguntar na primeira conversa. ${NO_PRODUCT}

${marketContext(market)}
${nicheContext(niche, market)}
${knownCompetitors(market)}
O QUE ENTRA
- Só dores DESTE nicho, na rotina dele. Parta das dores e da jornada do mapa do nicho. Nada de dor geral do setor ou de outros nichos.
- De 3 a 6 dores, da mais cara para a menos cara. Cada dor aparece UMA vez, em um item de "pains". Não repita a mesma dor com outras palavras.
- Cada dor tem "frequency" (alta = toda semana, media = todo mês, baixa = eventual) e "evidence".
- Se um concorrente já resolve bem a dor, diga isso em "today".
- "account" é a conta da perda por mês: monthly_opportunities = ${sector.opportunityUnit} que UM ${sector.customer} recebe por mês; conversion_improvement_percent = percentual desses que vira venda perdida por causa das dores; contribution_margin_per_sale = quanto ele ganha (${sector.saleMarginHint}) por venda, em R$. Só números, sem "R$", "%" nem separador de milhar. Seja conservador.
- A conta só inclui a perda que um software recupera sozinho. Perda que dependa de disciplina, preço de insumo, obra ou contratação fica fora da conta (pode ficar em "pains").
- Essa conta decide o critério de retorno (ganho de pelo menos 3x a mensalidade que o nicho pagaria). Calcule com o que os dados sustentam e não infle para passar.
- Pesquise na web e não invente fonte nem link.
- "stakeholders": só quem decide a compra, ou seja, o próprio ${sector.customer} e, se ele for associado a uma empresa, o dono dela.

O QUE NÃO ENTRA
- Solução, etapas, ideias de IA, piloto ou métricas.
- Banco, proprietário, comprador ou outros que não decidem a compra.
- Caso de concorrente como prova: mostra que há concorrência, não que o ${sector.customer} sente a dor.

${RULES}
${pretty(example)}
`;
}

export const NICHE_DATA_SECTIONS = ["description", "why_market", "why_now", "market_data", "score"];
export const PAIN_SECTIONS = ["pain_map", "account", "opportunity", "solution"];

const blank = (v: unknown): boolean => {
  if (v == null) return true;
  if (typeof v === "string") return !v.trim();
  if (typeof v === "number") return v === 0;
  if (typeof v === "boolean") return !v;
  return Object.values(v).every(blank);
};

/** Junta a resposta sem apagar o que já existe (vazio na resposta nunca sobrescreve). */
export function mergeAi(mine: unknown, incoming: unknown, replace: boolean): unknown {
  if (blank(incoming)) return mine;
  // Etapas com "code" (operação da solução): junta uma a uma, sem trocar o código.
  if (Array.isArray(mine) && Array.isArray(incoming) && mine.length && mine.every((e) => obj(e).code)) {
    return mine.map((e, i) => (incoming[i] ? mergeAi(e, { ...obj(incoming[i]), code: undefined }, replace) : e));
  }
  if (mine && typeof mine === "object" && !Array.isArray(mine) && incoming && typeof incoming === "object" && !Array.isArray(incoming)) {
    const a = mine as Obj;
    return { ...a, ...Object.fromEntries(Object.entries(incoming).map(([k, v]) => [k, mergeAi(a[k], v, replace)])) };
  }
  return replace || blank(mine) ? incoming : mine;
}

export function applyNiche(niche: NicheObj, incoming: Obj, sections: string[], replace: boolean): NicheObj {
  const out: Obj = { ...niche };
  for (const key of sections) if (key in incoming) out[key] = mergeAi(out[key], incoming[key], replace);
  return out as NicheObj;
}

/** Resposta sobre um nicho só (dados do nicho ou dores). */
export function parseNiche(text: string, sections: string[]): Obj {
  let json = extractAiJson(text);
  if (json.nicho && typeof json.nicho === "object") json = obj(json.nicho);
  if (json.account && typeof json.account === "object") {
    const a = { ...obj(json.account) };
    for (const k of ["monthly_opportunities", "contribution_margin_per_sale", "conversion_improvement_percent"]) {
      if (k in a) a[k] = cleanMoney(a[k]);
    }
    if (Number(a.conversion_improvement_percent) > 100) a.conversion_improvement_percent = 100;
    json = { ...json, account: a };
  }
  return checked(sections.some((s) => !blank(json[s])), json, EMPTY("esperado"));
}

/** Vários nichos: atualiza os de mesmo nome e cria os demais. */
export function importNiches(market: Market, text: string, replace: boolean) {
  const j = extractAiJson(text);
  const items = list(j.nichos ?? j.niches).filter((n) => str(n.name));
  checked(items.length > 0, null, 'Não encontrei a lista "nichos" com pelo menos um nicho com "name".');
  const out = allNiches(market);
  let added = 0;
  items.forEach((item, i) => {
    const name = str(item.name);
    const at = out.findIndex((n) => low(n.name) === name.toLowerCase());
    if (at >= 0) out[at] = applyNiche(out[at], item, NICHE_DATA_SECTIONS, replace);
    else {
      added++;
      out.push(applyNiche({ id: `niche_${Date.now()}_${i}`, name, status: "ativo" }, item, NICHE_DATA_SECTIONS, true));
    }
  });
  return { niches: out, message: `${added} nichos novos, ${items.length - added} atualizados.` };
}

// ── Mapa do nicho ──────────────────────────────────────────────────────────

export function nicheMapPrompt(niche: NicheObj, market: Market) {
  const sector = sectorFor(market);
  const example = {
    resumo: "Panorama do nicho em 3 a 5 frases.",
    tese_uma_linha: "Uma frase com a oportunidade deste nicho.",
    ...nicheExample(""),
    name: undefined,
    justificativas: Object.fromEntries(CRITERIA.map(([k]) => [k, "uma frase explicando a nota"])),
    gastos_hoje: [{ item: "ferramenta ou serviço que já paga", valor: "R$ .../mês", fonte: "fonte e ano, ou estimativa" }],
    perfil: {
      quem: "Quem é o cliente típico deste nicho, em 2 a 3 frases.", decisor: "Quem decide a compra.",
      porte: `Tamanho típico: equipe, faturamento, volume de ${sector.volumeUnit}.`, rotina: "Como é o dia a dia dele, onde o tempo escapa.",
      ferramentas: [sector.nicheTools], como_falam: ["frase que ele diria sobre o próprio problema"],
    },
    dores: [{ titulo: "Nome curto da dor", onde: "Em que momento da rotina ela aparece", custo: "Quanto custa, com estimativa em R$", frequencia: "alta | media | baixa", evidencia: "Dado ou caso que prova, com fonte, ano e link; ou estimativa" }],
    jornada: journeyExample("como o cliente deste nicho faz hoje", "sugestão concreta de onde a IA entra para este nicho"),
    players: [{ nome: "...", tipo: sector.nichePlayerKinds, preco: "...", forca: "...", fraqueza: "...", brecha: "lacuna que ele deixa" }],
    abordagem: {
      gancho: "A frase que abre a conversa com este nicho.", primeira_mensagem: "Texto curto de primeira abordagem (WhatsApp ou LinkedIn).",
      canais: ["onde alcançar esse público"], objecoes: [{ objecao: "o que costumam dizer", resposta: "como responder" }],
    },
    tendencias: ["o que está mudando neste nicho"],
    teses: THESES_EXAMPLE,
    fontes: EXAMPLE_SOURCES,
  };
  return `${analystOf(sector)}

Faça o MAPEAMENTO COMPLETO do nicho ${describe(niche)}. Foque só neste nicho: quem é o cliente, o que dói, como ele opera, quem já o atende, quanto gasta hoje, quanto dá para cobrar e como abordá-lo. Não fale do ${sector.sectorBr} em geral: use os dados do mercado como base, sem repeti-los. ${NO_PRODUCT}

${marketContext(market)}
${SIZE_TARGET}- Se o nicho não tiver uma base relevante de empresas nessa faixa, diga isso em "why_market".

O QUE ENTREGAR
1. Resumo e tese do nicho, descrição do problema central, por que este nicho e por que agora.
2. Market Data: quantidade de negócios, crescimento, capacidade, faturamento, LTV, tickets e como achar/abordar (só números nas faixas, sem "R$" nem "%"). "tickets" é quanto o nicho aceitaria pagar por uma solução para a dor; o que o cliente já paga vai em "gastos_hoje". Em "potencial_economico", só o ganho do cliente, sem projeção de faturamento de fornecedor.
3. Niche Score: nota inteira de 0 a 5 em cada um dos 10 critérios (0 = não sei), com uma frase em "justificativas" para cada nota.
4. Perfil do cliente: quem é, quem decide, porte, rotina, ferramentas que já usa e como ele fala.
5. As dores: de 4 a 8, com onde aparecem, quanto custam e com que frequência (alta = toda semana, media = todo mês, baixa = eventual).
6. Jornada do cliente deste nicho nas 5 etapas, exatamente com estas chaves em "etapa": atrai, captura, converte, entrega, fideliza. Em cada uma: como funciona hoje, onde se perde dinheiro/tempo, pontos de contato, SUGESTÕES concretas de onde a IA pode entrar, KPI e intensidade da IA (baixa, media ou alta).
7. Players que já atendem este nicho (${sector.nichePlayersLine}): preço, força, fraqueza e brecha.
8. Abordagem: primeira conversa sobre a dor, sem apresentar produto nem oferta: gancho, primeira mensagem, canais e as objeções mais comuns com a resposta.
9. Tendências do nicho, as 5 teses e as fontes usadas.

REGRAS
- Pesquise na web. Nunca invente número, fonte nem link. Cada dor leva a prova em "evidencia".
- Em "market_data", preencha "evidencias" (afirmação, valor, fonte, ano, link), "concorrencia_nivel" (fraca, media ou forte), "concorrencia_quem" (com preços) e "brecha".
- "why_now" tem no máximo 2 frases e não repete macroeconomia (juros, crédito, portais): isso está no relatório de mercado.
- Dados do Brasil. Sempre cite fonte e ano quando houver número. Se não tiver como comprovar, escreva "estimativa".
- Escreva em português do Brasil, direto e específico para este nicho.
- Responda SOMENTE com um JSON válido, sem texto antes ou depois, exatamente neste formato (mesmas chaves):

${pretty(example)}
`;
}

export const nicheMapOf = (market: Market, nicheId: string) => obj(obj(market.details?.niche_maps_json)[nicheId]);

/** Devolve o mapa do nicho já juntado e o nicho com os dados que vieram junto. */
export function importNicheMap(current: Obj, niche: NicheObj, text: string, replace: boolean) {
  let j = extractAiJson(text);
  if (j.nicho && typeof j.nicho === "object") j = obj(j.nicho);
  const pains = named(j.dores, "titulo");
  const players = named(j.players, "nome");
  const spends = named(j.gastos_hoje, "item");
  const journey = journeyOf(j.jornada);
  const sections = NICHE_DATA_SECTIONS.filter((k) => k in j);
  const ok = sections.length || [j.resumo, j.tese_uma_linha].some(str) || pains.length || players.length || spends.length
    || has(obj(j.perfil)) || has(obj(j.abordagem)) || has(obj(j.teses)) || has(obj(j.justificativas)) || texts(j.tendencias).length
    || sources(j.fontes).length || journey.some((s) => texts(s.ia_entra).length || s.hoje);
  checked(!!ok, null, EMPTY("do mapeamento"));

  const profile = obj(j.perfil), approach = obj(j.abordagem), oldProfile = obj(current.perfil), oldApproach = obj(current.abordagem);
  const map: Obj = {
    ...current,
    resumo: pick(current.resumo, j.resumo, replace),
    tese_uma_linha: pick(current.tese_uma_linha, j.tese_uma_linha, replace),
    atualizado_em: today(),
    perfil: {
      ...pickAll(oldProfile, profile, ["quem", "decisor", "porte", "rotina"], replace),
      ferramentas: mergeTexts(oldProfile.ferramentas, profile.ferramentas, replace),
      como_falam: mergeTexts(oldProfile.como_falam, profile.como_falam, replace),
    },
    dores: mergeList(list(current.dores), pains, (e) => str(e.titulo), replace),
    jornada: mergeJourney(current.jornada, journey, replace),
    players: mergeList(list(current.players), players, (e) => str(e.nome), replace),
    abordagem: {
      ...pickAll(oldApproach, approach, ["gancho", "primeira_mensagem"], replace),
      canais: mergeTexts(oldApproach.canais, approach.canais, replace),
      objecoes: mergeList(list(oldApproach.objecoes), named(approach.objecoes, "objecao"), (e) => str(e.objecao), replace),
    },
    tendencias: mergeTexts(current.tendencias, j.tendencias, replace),
    teses: pickAll(current.teses, j.teses, THESES.map(([k]) => k), replace),
    fontes: mergeList(list(current.fontes), sources(j.fontes), sourceKey, replace),
    justificativas: pickAll(current.justificativas, j.justificativas, CRITERIA.map(([k]) => k), replace),
    gastos_hoje: mergeList(list(current.gastos_hoje), spends, (e) => str(e.item), replace),
  };
  return { map, niche: applyNiche(niche, j, sections, replace) };
}

// ── Dossiê e veredito ──────────────────────────────────────────────────────

export const VERDICTS: Record<string, string> = { entrar: "Entrar", testar: "Testar antes", nao_entrar: "Não entrar" };

/** Palavras que não distinguem uma função da outra: "PDV e caixa" e "PDV/frente de caixa" são a mesma. */
const FILLERS = new Set(["a", "o", "as", "os", "e", "ou", "de", "da", "do", "das", "dos", "em", "no", "na", "com", "para", "por", "frente"]);
const featureKey = (name: string) =>
  [...new Set(name.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").split(/[^a-z0-9]+/).filter((w) => w && !FILLERS.has(w)))].sort().join(" ");

/** Uma linha por função, com quem tem, quem tem em parte, quem não tem e a nossa situação. */
function featureComparison(competitors: Obj) {
  const rank = ["nao", "parcial", "sim"];
  const rows = new Map<string, { name: string; ours: string; by: Map<string, string> }>();
  const rowOf = (name: string) => {
    const key = featureKey(name) || name;
    const row = rows.get(key) ?? { name, ours: "", by: new Map<string, string>() };
    rows.set(key, row);
    return row;
  };
  for (const f of list(competitors.funcionalidades)) {
    if (!str(f.nome)) continue;
    const row = rowOf(str(f.nome));
    if (rank.indexOf(str(f.nos)) > rank.indexOf(row.ours)) row.ours = str(f.nos);
  }
  for (const c of list(competitors.concorrentes)) {
    for (const [name, state] of Object.entries(obj(c.funcionalidades))) {
      const { by } = rowOf(name);
      if (rank.indexOf(str(state)) > rank.indexOf(by.get(str(c.nome)) ?? "")) by.set(str(c.nome), str(state));
    }
  }
  return [...rows.values()].map(({ name, ours, by }) => {
    const parts = [["sim", "tem"], ["parcial", "em parte"], ["nao", "não tem"]].map(([state, label]) => {
      const who = [...by].filter(([, v]) => v === state).map(([company]) => company);
      return who.length ? `${label}: ${who.join(", ")}` : "";
    });
    return `${name}: ${[...parts, ours ? `nós: ${ours}` : ""].filter(Boolean).join(" · ")}`;
  });
}

/** Ficha curta: sem links, com até 2 reclamações; as funções vão na comparação. */
const briefCompetitor = (c: Obj) => ({
  nome: c.nome, tipo: c.tipo, forca: c.forca, fraqueza: c.fraqueza, brecha: c.brecha,
  planos: list(c.planos).map((p) => [str(p.nome), str(p.preco), str(p.setup) && `setup ${str(p.setup)}`, str(p.contrato)].filter(Boolean).join(" · ")),
  reclamacoes: list(c.reclamacoes).map((r) => str(r.texto)).filter(Boolean).slice(0, 2),
});

/**
 * `focusOnly` enxuga o `body` para o Mentor IA: só o nicho em foco vai completo, com as personas dele,
 * sem as fontes e com os concorrentes resumidos.
 */
export function dossier(market: Market, label: string, personas: Obj[], { focusOnly = false } = {}) {
  const details = market.details ?? {};
  const map = marketMap(details);
  const competitors = competitorMap(details);
  const niches = allNiches(market).filter((n) => n.status !== "arquivado");
  const nicheMaps = niches.map((n) => nicheMapOf(market, n.id));
  const marketBody: Obj = { ...map, jornada: list(map.jornada).filter((s) => str(s.hoje) || str(s.perda) || texts(s.ia_entra).length), fontes: undefined };
  const nicheBodies = niches.map((n, i) => ({
    nicho: n.name, em_foco: n.status === "foco" ? "sim" : undefined, descricao: n.description, score: n.score,
    por_que_este_mercado: n.why_market, por_que_agora: n.why_now, dados: n.market_data, mapa: { ...nicheMaps[i], fontes: undefined },
    dores: obj(n.pain_map).pains, premissas: obj(n.pain_map).premises, conta: n.account,
  }));
  const personaBodies = personas.map((p) => ({
    nicho: niches.find((n) => n.id === str(p.niche_id))?.name, ...p, id: undefined, infrastructure_id: undefined, niche_id: undefined,
    // O texto vai para IA externa e para exportação: sem o e-mail de quem cadastrou.
    owner_email: undefined, ownerEmail: undefined,
  }));
  // Sem nicho em foco não há o que recortar: vão todos.
  const focus = focusOnly ? niches.findIndex((n) => n.status === "foco") : -1;
  const others = niches.filter((_, i) => i !== focus).map((n) => [str(n.name), str(n.description)].filter(Boolean).join(": "));
  const sections: [string, unknown][] = [
    ["Mercado", marketBody],
    ["Concorrentes", list(competitors.concorrentes).map((c) => (focusOnly ? briefCompetitor(c) : { ...c, images: undefined, mapeado: undefined }))],
    ...(focusOnly ? [["Comparação de funções (concorrentes e nós)", featureComparison(competitors)]] as [string, unknown][] : []),
    ["Nichos, dores e quanto custam", focus < 0 ? nicheBodies : nicheBodies[focus]],
    ...(focus < 0 || !others.length ? [] : [["Outros nichos (fora do foco, só o resumo)", others]] as [string, unknown][]),
    ["Personas", focus < 0 ? personaBodies : personaBodies.filter((_, i) => str(personas[i].niche_id) === niches[focus].id && personas[i].status !== "arquivada")],
    ...(focusOnly ? [] : [["Fontes", [map, ...nicheMaps].flatMap((m) => list(m.fontes))]] as [string, unknown][]),
  ];
  const body = sections.map(([title, value], i) => `## ${i + 1}. ${title}\n\n${toMarkdown(value).trim() || "_Ainda não preenchido._"}`).join("\n\n");
  const data = {
    mercado: map, concorrentes: competitors, nichos: niches,
    mapas_dos_nichos: Object.fromEntries(niches.map((n, i) => [n.id, nicheMaps[i]])), personas,
  };
  return { title: `${label} · Dossiê de mercado`, body, data };
}

/** Critérios de entrada, na ordem de `ENTRY_CRITERIA`. */
export const ENTRY_KEYS = [["fontes", "Fontes"], ["concorrencia", "Concorrência"], ["bolso", "Bolso"], ["retorno", "Retorno"]] as const;

export function verdictPrompt(infraName: string, content: string, product: string) {
  const example = {
    veredito: "entrar | testar | nao_entrar",
    por_que: "Os motivos da decisão em 3 a 5 frases, citando números do dossiê.",
    ranking: [{
      nicho: "nome do nicho, igual ao do dossiê", veredito: "entrar | testar | nao_entrar",
      criterios: Object.fromEntries(ENTRY_KEYS.map(([k]) => [k, "passa | falha"])), motivo: "uma frase com o que decide a posição",
    }],
    riscos: ["o que pode dar errado"],
    a_validar: ["afirmação ou número que precisa ser confirmado em campo, e como confirmar"],
    proximos_passos: ["ação concreta, na ordem em que deve ser feita"],
  };
  return `Você é um sócio de investimentos criterioso. Decida se vale a pena atacar este mercado com o ${infraName}, usando o dossiê abaixo.

REGRAS
- Use só o que está no dossiê. O que faltar vira item de "a_validar", não suposição.
- A decisão é sobre o NICHO EM FOCO (o que tem "Em foco: sim"): "veredito", "por_que", "riscos", "a_validar" e "proximos_passos" são sobre ele, mesmo que outro nicho pareça melhor. Só sem nenhum nicho em foco a decisão é sobre o melhor nicho.
- Julgue CADA nicho pelos 4 CRITÉRIOS DE ENTRADA e marque cada um em "criterios". Os 4 passam: "entrar". Um falha: "testar". Dois ou mais falham: "nao_entrar". Critério sem dado no dossiê conta como falha.
- O mapa do nicho manda: critério que o "Por que este mercado" do nicho dá como reprovado continua reprovado. Só mude com dado novo do dossiê, com fonte, e cite esse dado no "motivo".
- Se houver o bloco "MINHA REGIÃO" acima, o recorte é essa região. Número nacional ou estadual não aprova critério: estime a parte da região, escreva "estimativa" com o cálculo, conte "fontes" como falha e leve o número para "a_validar".
- O que o produto tem está em NOSSO PRODUTO. "riscos" e "proximos_passos" só podem oferecer ou demonstrar o que está nessa lista. Brecha de concorrente é oportunidade de mercado, não funcionalidade nossa; o que faltar no produto entra como risco.
- Em "ranking", liste todos os nichos do dossiê, o em foco primeiro e os demais na ordem em que devem ser atacados.
- A decisão é por pesquisa de mesa: falta de conversa com cliente e persona fictícia não rebaixam o veredito; entram em "a_validar".
- Em "por_que", explique a decisão: quais critérios o nicho decidido passa e falha, com os números.
- De 3 a 6 riscos, de 3 a 8 itens a validar e de 3 a 5 próximos passos que caibam em 30 dias.
- Português do Brasil, direto e específico.
- Responda SOMENTE com um JSON válido, sem texto antes ou depois, exatamente neste formato:

${pretty(example)}

CRITÉRIOS DE ENTRADA
${ENTRY_CRITERIA}

NOSSO PRODUTO

${product}

DOSSIÊ

${content}
`;
}

const verdictKey = (v: unknown) => low(v).replace("ã", "a").replace(/ /g, "_");

/** O veredito sai dos critérios, não da palavra da IA; critério ausente conta como falha. */
export function parseVerdict(text: string, focus?: string) {
  const j = extractAiJson(text);
  const ranking = list(j.ranking).filter((r) => str(r.nicho)).map((r) => {
    const given = obj(r.criterios);
    const criterios = Object.fromEntries(ENTRY_KEYS.map(([k]) => [k, low(given[k]) === "passa" ? "passa" : "falha"]));
    const fails = Object.values(criterios).filter((v) => v === "falha").length;
    return { nicho: str(r.nicho), veredito: fails === 0 ? "entrar" : fails === 1 ? "testar" : "nao_entrar", criterios, motivo: cleanText(r.motivo) };
  });
  checked(ranking.length > 0, null, 'O JSON não trouxe o "ranking" dos nichos.');
  const isFocus = (r: { nicho: string }) => low(r.nicho) === low(focus);
  if (focus) {
    checked(ranking.some(isFocus), null, `O "ranking" não trouxe o nicho em foco (${focus}). Peça à IA para usar o nome igual ao do dossiê.`);
    ranking.sort((a, b) => Number(isFocus(b)) - Number(isFocus(a)));
  }
  // Sem nicho em foco vale o melhor da lista.
  const order = Object.keys(VERDICTS);
  const best = [...ranking].sort((a, b) => order.indexOf(a.veredito) - order.indexOf(b.veredito))[0];
  return {
    veredito: focus ? ranking[0].veredito : best.veredito, por_que: cleanText(j.por_que), riscos: texts(j.riscos), a_validar: texts(j.a_validar),
    proximos_passos: texts(j.proximos_passos), atualizado_em: today(), ranking,
  };
}

// ── Persona ────────────────────────────────────────────────────────────────

function painsContext(niche: NicheObj) {
  const body = toMarkdown({
    ...obj(niche.pain_map), conta: niche.account, decisores: obj(niche.opportunity).stakeholders,
    perguntas_da_primeira_conversa: obj(niche.solution).first_conversation_questions,
  }).trim();
  return `DORES DO NICHO EM FOCO
${body || "As dores ainda não foram mapeadas."}
`;
}

function personaContext(persona: Obj | undefined) {
  const body = persona ? toMarkdown({ ...persona, id: undefined, infrastructure_id: undefined, status: undefined }).trim() : "";
  return `PERSONA
${body || "A persona ainda não foi definida."}
`;
}

/** Mercado, nicho em foco, dores e persona. */
function mappingContext(market: Market, persona: Obj | undefined) {
  const niche = allNiches(market).find((n) => n.status === "foco");
  return `${marketContext(market)}
${niche ? `${nicheContext(niche, market)}\n${painsContext(niche)}` : "Nenhum nicho em foco.\n"}
${personaContext(persona)}`;
}

export function competitorsContext(market: Market) {
  const map = competitorMap(market.details ?? {});
  const body = toMarkdown({ ...map, concorrentes: list(map.concorrentes).map((c) => ({ ...c, images: undefined, mapeado: undefined })) }).trim();
  return `CONCORRENTES
${body || "Os concorrentes ainda não foram mapeados."}
`;
}

/** As cinco telas do Mapeamento, para montar a oferta. */
export function researchContext(market: Market | null | undefined, persona: Obj | undefined) {
  return market ? `${mappingContext(market, persona)}\n${competitorsContext(market)}` : persona ? personaContext(persona) : "";
}

export function personaPrompt(fields: [string, string][], market: Market | null | undefined, nicheId?: string) {
  const sector = sectorFor(market);
  const example = Object.fromEntries(fields);
  const niche = allNiches(market ?? null).find((n) => (nicheId ? n.id === nicheId : n.status === "foco"));
  const context = !market ? "" : `${marketContext(market)}\n${niche ? `${nicheContext(niche, market, true)}\n${painsContext(niche)}`
    : "Nenhum nicho em foco: use só os dados do mercado."}\n${knownCompetitors(market)}`;
  return `Você é um estrategista de marketing especializado no ${sector.marketAnalyst}.

Defina a PERSONA (cliente ideal) do nicho abaixo: uma pessoa só, concreta, com nome fictício, contexto, dores, desejos e o jeito que ela fala. ${NO_PRODUCT}
As dores, o problema central e o custo da inação saem das dores mapeadas abaixo; não invente outras.

${context}
Campos em lista (características, desejos, frases, objeções, gatilhos, canais, cuidados): um item por linha no mesmo texto, ou um array de textos.

PROVAS
- Pesquise na web falas e objeções reais deste público (Reclame Aqui, avaliações de app, fóruns, vídeos) e use as palavras dele.
- Em "notes", liste a fonte de cada fala e número, com link. O que não tiver fonte, marque ali como ilustrativo. Nunca invente link.
- Em "characteristics", diga a ferramenta que a pessoa usa hoje e quanto paga por ela.
- Nas objeções, inclua a de quem já usa um concorrente.

FICHA CURTA
- Exatamente 3 desejos práticos e 1 ambição maior.
- Transformação: duas linhas no mesmo texto, "Antes: ..." e "Depois: ...", sobre esta mesma persona e com o mesmo nome dela.
- Problema central e custo da inação: uma linha cada (o detalhe já está no mapa de dores).
- Descreva a pessoa, não o mercado: nada de estatísticas nacionais (juros, total de profissionais do setor, tempo médio de venda).
- Idade e família só entram se mudarem a mensagem de venda.

${RULES}
${pretty(example)}
`;
}

export function importPersona(fields: string[], current: Obj, text: string, replace: boolean): Obj {
  let j = extractAiJson(text);
  if (j.persona && typeof j.persona === "object") j = obj(j.persona);
  const values = Object.fromEntries(fields.map((k) => [k, cleanText(j[k])]));
  checked(Object.values(values).some(Boolean), null, EMPTY("da persona"));
  return { ...current, ...Object.fromEntries(fields.map((k) => [k, pick(current[k], values[k], replace)])) };
}
