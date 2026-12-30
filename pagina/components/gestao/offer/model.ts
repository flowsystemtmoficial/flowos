// Sala da Oferta: campos, ficha, prova de fogo e contas dos simuladores.
import { toNumber } from "@/lib/gestao/business";
import { list, obj, str, texts, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { sheet, sheetPrice } from "@/lib/gestao/positioning";
import { P, type ProductId } from "@/lib/gestao/product";

/** Onde o campo mora: a oferta, a frase ou um dos blocos dentro dela. */
export type Target = "offer" | "one" | "client_page" | "value_equation" | "monetization" | "roi_logic" | "meta_math" | "ai_first";
export type Edit = (target: Target, keys?: string[]) => void;

export const FIELDS: Record<Target, { title: string; fields: FieldDef[] }> = {
  offer: {
    title: "A oferta",
    fields: [
      ["name", "Nome"], ["headline", "Promessa", "long"], ["expanded_promise", "Promessa detalhada", "long"], ["description", "Descrição", "long"],
      ["positioning", "Posicionamento", "long"], ["personality", "Personalidade", "long"],
      ["status", "Status", { ativa: "Ativa", rascunho: "Rascunho", pausada: "Pausada", arquivada: "Arquivada" }], ["notes", "Observações", "long"],
      ["deliverables", "O que está incluído (a folha mostra os 5 primeiros)", "lines"], ["bonuses", "Bônus", "lines"],
      ["price", "Preço mensal sem plano (R$)"], ["guarantee", "Garantia", "long"],
    ],
  },
  one: {
    title: "Para quem é e qual problema resolve",
    fields: [
      ["target", "Para quem é", "long"], ["problem", "Qual problema resolve", "long"], ["mechanism", "Mecanismo"], ["result", "Resultado"],
      ["old_method", "Método antigo"], ["sentence", "Oferta em uma frase", "long"],
    ],
  },
  client_page: {
    title: `Folha do ${P.customer}`,
    fields: [
      ["plan_name", "Plano que vai na folha"], ["differentiator", "Diferencial", "long"], ["usage_limit", "Limite de uso", "long"],
      ["one_sale_math", "A conta de uma venda", "long"], ["how_to_start", "Como começar (um passo por linha)", "long"],
      ["assumptions", "Premissas internas (uma por linha)", "long"],
    ],
  },
  value_equation: {
    title: "Equação de valor",
    fields: [["problem_eliminated", "Problema eliminado", "long"], ["result_created", "Resultado criado", "long"], ["financial_impact", "Impacto financeiro", "long"], ["why_now", "Por que agora", "long"]],
  },
  monetization: {
    title: "Monetização",
    fields: [["setup_fee", "Taxa de implementação"], ["management_retainer", "Mensalidade de gestão"], ["fulfillment_cost", "Custo de entrega"], ["target_cac", "CAC alvo"], ["gross_margin", "Margem bruta"]],
  },
  roi_logic: {
    title: "Lógica de retorno",
    fields: [["results_to_breakeven", "Resultados para empatar"], ["new_client_value", "Valor de um novo cliente"], ["problem_value", "Valor do problema"], ["why_obvious", "Por que é óbvio", "long"]],
  },
  meta_math: {
    title: "Metas",
    fields: [["setup_medio", "Setup médio por cliente (R$)"], ["mrr_medio", "Mensalidade média (R$)"], ["novos_clientes", "Novos clientes por mês"], ["clientes_recorrentes", "Clientes recorrentes ativos"]],
  },
  ai_first: {
    title: "AI-First: os 9 pilares",
    fields: [
      ["meu_nicho", "Meu nicho"], ["meu_icp", "Meu ICP"], ["meu_problema_1", "Meu problema Nº 1", "long"], ["minha_infraestrutura", "Minha infraestrutura"],
      ["meu_mecanismo", "Meu mecanismo"], ["minha_promessa", "Minha promessa", "long"], ["meu_setup", "Meu setup"], ["meu_mrr", "Meu MRR"], ["meta_clientes", "Meta de clientes"],
    ],
  },
};

export const PLAN_FIELDS: FieldDef[] = [
  ["name", "Nome do plano"], ["model", "Modelo de entrega", { DIY: "DIY", DWY: "DWY", DFY: "DFY" }], ["setup_price", "Implementação (R$)"], ["monthly_price", "Mensalidade (R$)"],
  ["headline", "Headline do plano", "long"], ["bullets", "O que está incluído", "lines"],
];

export const MODEL_NAMES: Record<string, string> = { DIY: "Você faz", DWY: "Feito junto", DFY: "Feito por nós" };

export const labelOf = (target: Target, key: string) => FIELDS[target].fields.find(([k]) => k === key)?.[1] ?? key;

/** O plano que vai na folha, pela mesma regra de `sheetPrice`. */
export function sheetPlan(offer: Obj): Obj | undefined {
  const plans = list(offer.plans);
  const name = (str(sheet(offer).plan_name) || "Parceiro").toLowerCase();
  return plans.find((p) => str(p.name).toLowerCase() === name) ?? (plans.length === 1 ? plans[0] : undefined);
}

export type Gap = { label: string; done: boolean; target: Target | "plans"; key: string };

/** O essencial para vender, na ordem em que deve ser resolvido. */
export function essentials(offer: Obj): Gap[] {
  const one = obj(offer.one_sentence_offer);
  const gap = (label: string, value: unknown, target: Gap["target"], key: string): Gap => ({ label, done: !!str(value), target, key });
  return [
    gap("Escrever a promessa", offer.headline, "offer", "headline"),
    gap("Dizer para quem é", one.target, "one", "target"),
    gap("Nomear o problema", one.problem, "one", "problem"),
    gap("Definir o resultado", one.result, "one", "result"),
    gap("Nomear o mecanismo", one.mechanism, "one", "mechanism"),
    { label: "Listar o que está incluído", done: !!texts(offer.deliverables).length, target: "offer", key: "deliverables" },
    gap("Colocar preço", sheetPrice(offer), "offer", "price"),
    gap("Oferecer uma garantia", offer.guarantee, "offer", "guarantee"),
    { label: "Montar os planos", done: !!list(offer.plans).length, target: "plans", key: "plans" },
    gap("Descrever o problema eliminado", obj(one.value_equation).problem_eliminated, "value_equation", "problem_eliminated"),
    gap("Explicar por que o retorno é óbvio", obj(one.roi_logic).why_obvious, "roi_logic", "why_obvious"),
    gap("Fazer a conta de uma venda", obj(one.client_page).one_sale_math, "client_page", "one_sale_math"),
  ];
}

export const FRONTS: { name: string; from: number; to: number }[] = [
  { name: "Mercado", from: 0, to: 5 },
  { name: "Dor", from: 5, to: 10 },
  { name: "Mecanismo", from: 10, to: 15 },
  { name: "Retorno", from: 15, to: 19 },
];

export const verdict = (validated: number) =>
  validated >= 16 ? { text: "Pronta para escalar", tone: "text-emerald-500" }
    : validated >= 10 ? { text: "Testar no piloto", tone: "text-amber-500" }
      : { text: "Ainda não vender", tone: "text-red-500" };

/** Faixa do simulador do cliente: quanto sobra para ele em cada venda. */
const GAINS: Record<ProductId, { value: number; min: number; max: number; step: number; sale: string; how: string }> = {
  imobgrowth: { value: 3000, min: 200, max: 30000, step: 100, sale: "venda", how: "Quantas" },
  chefgrowth: { value: 24, min: 5, max: 200, step: 1, sale: "pedido", how: "Quantos" },
  fightgrowth: { value: 90, min: 30, max: 600, step: 10, sale: "aluno", how: "Quantos" },
};
export const GAIN = GAINS[P.id];

export const GOAL = 100_000;

const count = (v: unknown) => Number(str(v).replace(/,\d+\s*$/, "").replace(/\D/g, ""));

/** Meta salva; sem ela, um exemplo com o preço do plano da folha. */
export function goalOf(offer: Obj) {
  const meta = obj(obj(offer.one_sentence_offer).meta_math);
  const plan = sheetPlan(offer);
  const saved = FIELDS.meta_math.fields.some(([k]) => str(meta[k]));
  const n = (key: string, fallback: number) => (str(meta[key]) ? count(meta[key]) : fallback);
  return {
    saved,
    setup: n("setup_medio", plan ? toNumber(plan.setup_price) : 3000),
    mrr: n("mrr_medio", toNumber(plan?.monthly_price) || toNumber(offer.price) || 1200),
    novos: n("novos_clientes", 2),
    ativos: n("clientes_recorrentes", 15),
  };
}
