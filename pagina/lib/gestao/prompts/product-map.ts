// Mapeamento de produto: dados (`details.products_json` do mercado), prompt e importação.
import { RULES, SECTOR, extractAiJson, pretty, toMarkdown } from "../ai";
import { allNiches, competitorMap, list, obj, saveDetails, str, texts, today, type FieldDef, type Obj } from "../mapping";
import type { Market } from "../business";
import { competitorsContext, marketContext, mergeAi, mergeList, mergeTexts, nicheMapOf, pick, pickAll } from "./mapping";
import {
  brandExample, manualsExample, mergeOffer, mergeProof, offerExample, parseBrand, parseManuals, parseMechanismOffer,
  proofRules, PROOF_EXAMPLE,
} from "./positioning";

export type Product = Obj & { id: string; nome: string };

export const PRIORITIES: Record<string, string> = { essencial: "Essencial", diferencial: "Diferencial", depois: "Pode esperar" };
export const STATUS: Record<string, string> = { sim: "Tem", parcial: "Parcial", nao: "Não tem" };
const REQUIREMENT_TYPES: Record<string, string> = { integracao: "Integração", equipamento: "Equipamento", legal: "Fiscal e legal", tecnico: "Técnico" };
const GAP_TYPES: Record<string, string> = { nosso: "Falta no nosso", mercado: "Ninguém resolve bem" };
const IMPACT: Record<string, string> = { alto: "Alto", medio: "Médio", baixo: "Baixo" };

export const SHEET_FIELDS: FieldDef[] = [
  ["nome", "Nome do produto"], ["categoria", "Categoria"], ["resumo", "O que é", "long"], ["para_quem", "Para quem", "long"],
];
export const STEP_FIELDS: FieldDef[] = [["passo", "Passo"], ["acontece", "O que acontece", "long"], ["atrito", "Onde trava ou dá erro", "long"]];
export const FEATURE_FIELDS: FieldDef[] = [
  ["nome", "Funcionalidade"], ["prioridade", "Prioridade", PRIORITIES], ["situacao", "No nosso", STATUS], ["dor", "Dor que resolve", "long"],
];
export const REQUIREMENT_FIELDS: FieldDef[] = [
  ["nome", "Requisito"], ["tipo", "Tipo", REQUIREMENT_TYPES], ["situacao", "No nosso", STATUS], ["detalhe", "Detalhe", "long"],
];
export const PLAYER_FIELDS: FieldDef[] = [
  ["nome", "Quem vende"], ["preco", "Preço"], ["site", "Site"], ["forca", "Força", "long"], ["fraqueza", "Fraqueza", "long"],
  ["reclamacoes", "Do que os clientes reclamam", "lines"],
];
export const GAP_FIELDS: FieldDef[] = [["titulo", "Lacuna"], ["tipo", "Tipo", GAP_TYPES], ["impacto", "Impacto", IMPACT], ["detalhe", "O que fazer", "long"]];

export const productsOf = (market: Market): Product[] =>
  list(market.details?.products_json).filter((p) => str(p.id)) as Product[];
export const saveProducts = (market: Market, products: Product[]) => saveDetails(market, { products_json: JSON.stringify(products) });

/** Tira o produto e o mapa de mercado dele na mesma gravação. */
export function removeProduct(market: Market, productId: string) {
  const { [productId]: _map, ...maps } = obj(market.details?.product_maps_json);
  return saveDetails(market, {
    products_json: JSON.stringify(productsOf(market).filter((p) => p.id !== productId)), product_maps_json: JSON.stringify(maps),
  });
}

const names = (rows: unknown) => new Set(list(rows).map((r) => str(r.nome).toLowerCase()));

/** Traz as funcionalidades (com a coluna "nós") e as fichas da tela de Concorrentes; nada do que já existe muda. */
export function fromCompetitors(market: Market, product: Product): Product {
  const map = competitorMap(market.details ?? {});
  const hasFeature = names(product.funcionalidades), hasPlayer = names(product.mercado);
  const features = list(map.funcionalidades).filter((f) => str(f.nome) && !hasFeature.has(str(f.nome).toLowerCase()))
    .map((f) => ({ nome: str(f.nome), situacao: str(f.nos) }));
  const players = list(map.concorrentes).filter((c) => str(c.nome) && !hasPlayer.has(str(c.nome).toLowerCase())).map((c) => ({
    nome: str(c.nome), site: str(c.site), forca: str(c.forca), fraqueza: str(c.fraqueza),
    preco: list(c.planos).map((p) => str(p.preco)).filter(Boolean).join(", "),
    reclamacoes: list(c.reclamacoes).map((r) => str(r.texto)).filter(Boolean),
  }));
  return { ...product, funcionalidades: [...list(product.funcionalidades), ...features], mercado: [...list(product.mercado), ...players] };
}

/** Campos internos do registro, que não dizem nada à IA. */
const INTERNAL = /^(id|_id|entity|status|infrastructure_id|niche_id|owner_email|revision|created_at|updated_at)$|image|photo|avatar/i;

/** O que o produto enxerga da Empresa: os nichos, as personas e os concorrentes que valem hoje. */
export function companyData(market: Market, personas: Obj[] | undefined, infraId: string) {
  const niches = allNiches(market).filter((n) => n.status !== "arquivado");
  const ids = new Set(niches.map((n) => n.id));
  return {
    niches,
    personas: (personas ?? []).filter((p) => p.status !== "arquivada" && (str(p.infrastructure_id) === infraId || ids.has(str(p.niche_id)))),
    competitors: list(competitorMap(market.details ?? {}).concorrentes).filter((c) => str(c.nome)),
  };
}

/** Mercado, todos os nichos com as suas dores, todas as personas e os concorrentes, sem nicho em foco. */
export function companyContext(market: Market, allPersonas: Obj[] | undefined, infraId: string, product: Product) {
  const sheet = SHEET_FIELDS.flatMap(([key, label]) => (str(product[key]) ? [`- ${label}: ${str(product[key])}`] : []));
  const { niches, personas } = companyData(market, allPersonas, infraId);
  const nicheBlocks = niches.map((n) => {
    const map = nicheMapOf(market, n.id);
    return toMarkdown({
      nome: n.name, descricao: n.description, por_que_este_mercado: n.why_market, por_que_agora: n.why_now, dados: n.market_data, score: n.score,
      mapa: { ...map, jornada: list(map.jornada).filter((s) => str(s.hoje) || str(s.perda) || texts(s.ia_entra).length) },
      dores: { ...obj(n.pain_map), conta: n.account, decisores: obj(n.opportunity).stakeholders, perguntas_da_primeira_conversa: obj(n.solution).first_conversation_questions },
    }).trim();
  });
  const personaBlocks = personas.map((p) => toMarkdown({
    ...Object.fromEntries(Object.entries(p).filter(([k]) => !INTERNAL.test(k))),
    nicho: niches.find((n) => n.id === str(p.niche_id))?.name,
  }).trim());
  const blocks = (title: string, rows: string[], empty: string) =>
    `${title} (${rows.length})\n${rows.length ? rows.map((body, i) => `--- ${i + 1} ---\n${body}`).join("\n\n") : empty}\n`;

  return [
    `PRODUTO
${sheet.join("\n")}
`,
    `CONTEXTO DA EMPRESA
É o mercado em que o produto está e para quem ele é. Considere TODOS os nichos, dores e personas juntos: não escolha um nicho em foco nem escreva para um só deles.
`,
    marketContext(market),
    blocks("NICHOS E SUAS DORES", nicheBlocks, "Nenhum nicho mapeado."),
    blocks("PERSONAS", personaBlocks, "Nenhuma persona definida."),
    competitorsContext(market),
    "---\n\n",
  ].join("\n");
}

/** Base de uma oferta nova, no mesmo formato dos registros da tela Oferta. */
export const EMPTY_OFFER: Obj = { category: "Oferta", status: "ativa", pricing_model: "setup_mais_mensal", price: 0, plans: [] };

/** Do produto vai só o nome: o resto sai do mapeamento do mercado. */
export function productPrompt(product: Product) {
  const example = {
    ficha: { categoria: "...", resumo: "O que é, em 2 a 3 frases.", para_quem: "...", problema: "..." },
    como_funciona: [{ passo: "nome curto do passo", acontece: "o que o usuário e o sistema fazem", atrito: "onde costuma travar ou dar erro" }],
    funcionalidades: [{ nome: "nome curto", prioridade: "essencial | diferencial | depois", dor: "a dor que resolve" }],
    requisitos: [{ nome: "...", tipo: "integracao | equipamento | legal | tecnico", detalhe: "o que exige, custo quando houver e fonte" }],
    mercado: [{ nome: "...", site: "https://...", preco: "R$ .../mês", forca: "...", fraqueza: "...", reclamacoes: ["reclamação real, com o link"] }],
    lacunas: [{ titulo: "o que ninguém resolve bem", tipo: "mercado", impacto: "alto | medio | baixo", detalhe: "como o nosso pode resolver" }],
    fontes: [{ titulo: "...", url: "https://...", ano: "2025" }],
    oferta: offerExample(product.nome),
    prova: PROOF_EXAMPLE,
    marca: brandExample(product.nome),
    manuais: manualsExample(),
  };
  return `Você é um gerente de produto sênior especializado no ${SECTOR.sectorBr}.

Monte a OFERTA COMPLETA do produto "${product.nome}": primeiro o mapeamento como categoria no mercado brasileiro (o que é, como funciona, o que precisa ter, o que é exigido para operar, quem vende e onde há espaço) e, a partir dele, a oferta, a marca e os manuais para vender e operar.

USE O CONTEXTO DA EMPRESA acima como única base sobre o nosso mercado e os nossos clientes.

O QUE ENTREGAR
1. Ficha: categoria, o que é, para quem e que problema resolve.
2. Como funciona: o fluxo de uso do começo ao fim, em 4 a 10 passos, com o ponto de atrito de cada um.
3. Funcionalidades: de 15 a 30. "essencial" é o que todo concorrente tem e sem isso não se vende; "diferencial" é o que faz escolher um; "depois" pode esperar.
4. Requisitos: integrações, equipamentos, obrigações fiscais e legais e exigências técnicas (ex.: funcionar sem internet).
5. No mercado: de 5 a 10 produtos vendidos no Brasil, com preço, força, fraqueza e reclamações reais.
6. Lacunas: de 3 a 6 problemas que os produtos do mercado não resolvem bem.
7. Fontes usadas.
8. "oferta": promessa única (headline), para quem, problema, mecanismo (o próprio "${product.nome}"), resultado, método antigo, equação de valor, monetização, lógica de ROI, garantia, no máximo 5 entregáveis e 1 bônus, e 2 a 3 planos (DIY faz sozinho, DWY feito junto, DFY feito para o cliente; valores só em número). Parta das dores mapeadas e das brechas dos concorrentes, com preço realista em R$. "client_page" é a folha que o cliente lê: sem custo, margem ou CAC, que ficam só em "monetization".
9. "marca": nome exatamente "${product.nome}", cor primária em hex sem "#" legível em fundo escuro, tom de voz, 3 traços de personalidade, palavras que usa e que evita, mensagem-mestra e mensagem comercial.
10. "manuais": 5 a 12 itens por manual, cada um no formato "Título: instrução". No roteiro, objeções como 'Objeção "a fala do cliente": resposta' e o limite como "Não prometer: ..."; no onboarding, "Antes do dia 1: ..." e "Dia N (dia da semana): ..."; no suporte, "Quando X: ..."; no jurídico, o que depender de advogado termina com "(validar)" e nenhuma lei é inventada. Só afirme o que está na oferta.

${proofRules()}
REGRAS
- Pesquise na web. Nunca invente preço, reclamação, número nem link: sem informação, deixe o campo vazio.
- Obrigações fiscais e legais mudam por estado: diga onde vale cada uma.
${RULES}
${pretty(example)}
`;
}

export function importProduct(current: Product, text: string, replace: boolean): Product {
  const j = extractAiJson(text);
  const named = (v: unknown, key: string) => list(v).filter((e) => str(e[key]));
  const sheet = obj(j.ficha);
  const incoming = {
    como_funciona: named(j.como_funciona, "passo"),
    funcionalidades: named(j.funcionalidades, "nome"),
    requisitos: named(j.requisitos, "nome"),
    mercado: named(j.mercado, "nome"),
    lacunas: named(j.lacunas, "titulo"),
    fontes: list(j.fontes).filter((e) => str(e.titulo) || str(e.url)),
  };
  const bundle = importBundle(current, j, text, replace);
  if (!Object.values(incoming).some((v) => v.length) && !Object.values(sheet).some(str) && !Object.keys(bundle).length) {
    throw new Error("O JSON não tem nenhum campo do produto. Confira se a IA seguiu o formato do prompt.");
  }
  // "situacao" (o que o nosso tem) é preenchida por nós: a resposta da IA nunca a altera.
  const merge = (key: keyof typeof incoming, id: string, fields: string[]) =>
    mergeList(list(current[key]), incoming[key].map((e) => ({ ...e, situacao: "" })), (e) => str(e[id]), replace)
      .map((row) => {
        const mine = list(current[key]).find((e) => str(e[id]).toLowerCase() === str(row[id]).toLowerCase());
        const other = incoming[key].find((e) => str(e[id]).toLowerCase() === str(row[id]).toLowerCase());
        if (!mine) return row;
        const out = pickAll(mine, other, fields, replace);
        if (key === "mercado") out.reclamacoes = mergeTexts(mine.reclamacoes, texts(other?.reclamacoes), replace);
        return out;
      });
  return {
    ...current,
    ...bundle,
    ...Object.fromEntries(["categoria", "resumo", "para_quem", "problema"].map((k) => [k, pick(current[k], sheet[k], replace)])),
    como_funciona: merge("como_funciona", "passo", ["acontece", "atrito"]),
    funcionalidades: merge("funcionalidades", "nome", ["prioridade", "dor"]),
    requisitos: merge("requisitos", "nome", ["tipo", "detalhe"]),
    mercado: merge("mercado", "nome", ["site", "preco", "forca", "fraqueza"]),
    lacunas: merge("lacunas", "titulo", ["tipo", "impacto", "detalhe"]),
    fontes: mergeList(list(current.fontes), incoming.fontes, (e) => str(e.url) || str(e.titulo), replace),
    atualizado_em: today(),
  };
}

/** Oferta, marca e manuais da resposta: só o que veio preenchido entra. */
function importBundle(current: Product, j: Obj, text: string, replace: boolean): Obj {
  const came = (v: unknown) => Object.values(obj(v)).some((x) => (Array.isArray(x) ? x.length : str(x)));
  const out: Obj = {};
  if (came(j.oferta)) {
    const result = parseMechanismOffer(text);
    const merged = mergeOffer(current.oferta ? obj(current.oferta) : EMPTY_OFFER, result.offer, replace);
    if (Object.keys(result.proof.checklist).length) {
      const one = obj(merged.one_sentence_offer);
      merged.one_sentence_offer = { ...one, ai_first: mergeProof(obj(one.ai_first), result.proof, replace) };
    }
    out.oferta = { ...merged, name: str(merged.name) || `${current.nome} · Oferta` };
  }
  if (came(j.marca)) {
    const mine = obj(current.marca);
    const { values, color } = parseBrand(mine, text, replace);
    out.marca = mergeAi(mine, { ...values, primary_color: color }, true) as Obj;
    if (!replace && str(mine.primary_color)) (out.marca as Obj).primary_color = mine.primary_color;
  }
  if (came(j.manuais)) out.manuais = parseManuals(obj(current.manuais), text, replace);
  return out;
}
