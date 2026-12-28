// Mapeamento de produto: dados (`details.products_json` do mercado), prompt e importação.
import { RULES, SECTOR, extractAiJson, pretty, toMarkdown } from "../ai";
import { allNiches, competitorMap, list, marketMap, obj, saveDetails, str, texts, today, type FieldDef, type Obj } from "../mapping";
import type { Market } from "../business";
import { mergeList, mergeTexts, pick, pickAll } from "./mapping";

export type Product = Obj & { id: string; nome: string };

export const PRIORITIES: Record<string, string> = { essencial: "Essencial", diferencial: "Diferencial", depois: "Pode esperar" };
export const STATUS: Record<string, string> = { sim: "Tem", parcial: "Parcial", nao: "Não tem" };
const REQUIREMENT_TYPES: Record<string, string> = { integracao: "Integração", equipamento: "Equipamento", legal: "Fiscal e legal", tecnico: "Técnico" };
const GAP_TYPES: Record<string, string> = { nosso: "Falta no nosso", mercado: "Ninguém resolve bem" };
const IMPACT: Record<string, string> = { alto: "Alto", medio: "Médio", baixo: "Baixo" };

export const SHEET_FIELDS: FieldDef[] = [
  ["nome", "Nome do produto"], ["categoria", "Categoria"], ["resumo", "O que é", "long"], ["para_quem", "Para quem", "long"],
  ["problema", "Que problema resolve", "long"], ["modelo_cobranca", "Como cobra"], ["preco", "Nosso preço"],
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

/** O que o Mapeamento já sabe e ajuda a pesquisar o produto. */
function knownContext(market: Market) {
  const details = market.details ?? {};
  const niche = allNiches(market).find((n) => n.status === "foco");
  const body = toMarkdown({
    resumo_do_mercado: marketMap(details).resumo,
    nicho_em_foco: niche?.name,
    dores_do_nicho: list(obj(niche?.pain_map).pains).map((p) => str(p.title)),
    concorrentes_ja_mapeados: list(competitorMap(details).concorrentes).map((c) => str(c.nome)),
  }).trim();
  return body ? `O QUE JÁ SEI DO MERCADO (use só o que tiver relação com este produto)\n${body}\n` : "";
}

export function productPrompt(market: Market, product: Product) {
  const example = {
    ficha: { categoria: "...", resumo: "O que é, em 2 a 3 frases.", para_quem: "...", problema: "...", modelo_cobranca: "mensal | único | por transação" },
    como_funciona: [{ passo: "nome curto do passo", acontece: "o que o usuário e o sistema fazem", atrito: "onde costuma travar ou dar erro" }],
    funcionalidades: [{ nome: "nome curto", prioridade: "essencial | diferencial | depois", dor: "a dor que resolve" }],
    requisitos: [{ nome: "...", tipo: "integracao | equipamento | legal | tecnico", detalhe: "o que exige, custo quando houver e fonte" }],
    mercado: [{ nome: "...", site: "https://...", preco: "R$ .../mês", forca: "...", fraqueza: "...", reclamacoes: ["reclamação real, com o link"] }],
    lacunas: [{ titulo: "o que ninguém resolve bem", tipo: "mercado", impacto: "alto | medio | baixo", detalhe: "como o nosso pode resolver" }],
    fontes: [{ titulo: "...", url: "https://...", ano: "2025" }],
  };
  const sheet = toMarkdown(Object.fromEntries(SHEET_FIELDS.map(([k]) => [k, product[k]]))).trim();
  const features = list(product.funcionalidades).map((f) => str(f.nome)).filter(Boolean);
  return `Você é um gerente de produto sênior especializado no ${SECTOR.sectorBr}.

Faça o MAPEAMENTO COMPLETO DO PRODUTO "${product.nome}" como categoria no mercado brasileiro: o que é, como funciona, o que precisa ter, o que é exigido para operar, quem vende e onde há espaço.

O QUE JÁ SEI DO PRODUTO
${sheet}
${features.length ? `\nFuncionalidades já listadas (use os mesmos nomes e traga as que faltam): ${features.join(", ")}.\n` : ""}
${knownContext(market)}
O QUE ENTREGAR
1. Ficha: categoria, o que é, para quem, que problema resolve e como costuma ser cobrado.
2. Como funciona: o fluxo de uso do começo ao fim, em 4 a 10 passos, com o ponto de atrito de cada um.
3. Funcionalidades: de 15 a 30. "essencial" é o que todo concorrente tem e sem isso não se vende; "diferencial" é o que faz escolher um; "depois" pode esperar.
4. Requisitos: integrações, equipamentos, obrigações fiscais e legais e exigências técnicas (ex.: funcionar sem internet).
5. No mercado: de 5 a 10 produtos vendidos no Brasil, com preço, força, fraqueza e reclamações reais.
6. Lacunas: de 3 a 6 problemas que os produtos do mercado não resolvem bem.
7. Fontes usadas.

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
  if (!Object.values(incoming).some((v) => v.length) && !Object.values(sheet).some(str)) {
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
    ...Object.fromEntries(["categoria", "resumo", "para_quem", "problema", "modelo_cobranca"].map((k) => [k, pick(current[k], sheet[k], replace)])),
    como_funciona: merge("como_funciona", "passo", ["acontece", "atrito"]),
    funcionalidades: merge("funcionalidades", "nome", ["prioridade", "dor"]),
    requisitos: merge("requisitos", "nome", ["tipo", "detalhe"]),
    mercado: merge("mercado", "nome", ["site", "preco", "forca", "fraqueza"]),
    lacunas: merge("lacunas", "titulo", ["tipo", "impacto", "detalhe"]),
    fontes: mergeList(list(current.fontes), incoming.fontes, (e) => str(e.url) || str(e.titulo), replace),
    atualizado_em: today(),
  };
}
