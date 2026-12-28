// Mapeamento: JSONs guardados em `details` do mercado (mesmas chaves do app Flutter).
// Os objetos são editados como vieram: só muda o campo que a tela altera.
import { mutate } from "@/lib/imob-app/api";
import { nichesOf, toNumber, type Market, type Niche } from "./business";

export type Obj = Record<string, unknown>;
export type FieldDef = [key: string, label: string, kind?: "long" | "lines" | Record<string, string>];

export const str = (v: unknown) => (v == null ? "" : String(v).trim());
export function parse(v: unknown): unknown {
  if (typeof v !== "string") return v;
  try {
    return JSON.parse(v) as unknown;
  } catch {
    return null;
  }
}
export const obj = (v: unknown): Obj => {
  const p = parse(v);
  return p && typeof p === "object" && !Array.isArray(p) ? (p as Obj) : {};
};
export const list = (v: unknown): Obj[] => {
  const p = parse(v);
  return Array.isArray(p) ? (p.filter((e) => e && typeof e === "object") as Obj[]) : [];
};
export const texts = (v: unknown): string[] => (Array.isArray(v) ? v.filter((e) => typeof e !== "object").map(str).filter(Boolean) : []);

export const today = () => new Date().toLocaleDateString("pt-BR");

export function saveDetails(market: Market, patch: Obj): Promise<unknown> {
  if (market.persist) return market.persist(patch);
  return mutate("alinhamento:saveBusinessMarket", {
    id: market.id, revision: market.revision ?? 0, name: market.name, status: market.status ?? "ativo",
    details: { ...market.details, ...patch },
  });
}

/** Mapa de um produto, no mesmo formato dos `details` de um mercado. */
export const productMapOf = (market: Market, productId: string) => obj(obj(market.details?.product_maps_json)[productId]);

/** Mercado virtual do produto: as telas de mapeamento leem e gravam nele como no mercado real. */
export const productMarket = (market: Market, productId: string): Market => ({
  ...market,
  details: productMapOf(market, productId),
  persist: (patch) => saveDetails(market, {
    product_maps_json: JSON.stringify({
      ...obj(market.details?.product_maps_json), [productId]: { ...productMapOf(market, productId), ...patch },
    }),
  }),
});

// ── Mercado ────────────────────────────────────────────────────────────────

export const STAGES: [string, string][] = [["atrai", "Atrai"], ["captura", "Captura"], ["converte", "Converte"], ["entrega", "Entrega"], ["fideliza", "Fideliza"]];
export const THESES: [string, string][] = [
  ["mercado", "Mercado — quem já investe"], ["problema", "Problema — o que perdem hoje"], ["causa", "Causa raiz"],
  ["mecanismo", "Mecanismo — infraestrutura/IA"], ["resultado", "Resultado — ganho direto"],
];
export const QUESTIONS: [string, string][] = [
  ["onde_dinheiro_perdido", "Onde o dinheiro está sendo perdido?"], ["como_conseguem_cliente", "Como conseguem cliente hoje?"],
  ["top_player_vs_mediano", "O que o top player faz que o mediano não faz?"], ["ticket_e_fechamento", "Ticket médio e taxa de fechamento"],
];

/** Mapa do mercado, completando com os campos antigos quando o mapa ainda não os tem. */
export function marketMap(details: Obj) {
  const map = { ...obj(details.market_map_json) };
  const raw = parse(details.ai_journey_json);
  const journey = list(Array.isArray(raw) ? raw : map.jornada);
  const chain = obj(details.value_chain_json);
  map.resumo = str(map.resumo) || str(details.description);
  if (!list(map.contexto_setor).length) {
    map.contexto_setor = list(details.sector_context_json).filter((e) => str(e.label)).map((e) => ({ valor: str(e.value), rotulo: str(e.label) }));
  }
  map.teses = Object.fromEntries(THESES.map(([k]) => [k, str(obj(map.teses)[k]) || str(details[`tese_${k}`])]));
  map.perguntas = Object.fromEntries(QUESTIONS.map(([k]) => [k, str(obj(map.perguntas)[k]) || str(details[k])]));
  map.jornada = STAGES.map(([etapa]) => {
    const stage: Obj = journey.find((s) => str(s.etapa).toLowerCase() === etapa) ?? { etapa };
    return texts(stage.pontos_de_contato).length ? stage : { ...stage, pontos_de_contato: texts(chain[etapa]) };
  });
  return map;
}

/** Grava o mapa e os campos antigos que outras telas ainda leem. */
export function saveMarketMap(market: Market, map: Obj) {
  const { jornada, ...rest } = map;
  const teses = obj(map.teses), perguntas = obj(map.perguntas);
  return saveDetails(market, {
    market_map_json: JSON.stringify(rest),
    ai_journey_json: JSON.stringify(jornada),
    description: str(map.resumo),
    ...Object.fromEntries(THESES.map(([k]) => [`tese_${k}`, str(teses[k])])),
    ...Object.fromEntries(QUESTIONS.map(([k]) => [k, str(perguntas[k])])),
    sector_context_json: JSON.stringify(list(map.contexto_setor).map((e) => ({ value: str(e.valor), label: str(e.rotulo) }))),
    value_chain_json: JSON.stringify(Object.fromEntries(list(jornada).map((s) => [str(s.etapa), texts(s.pontos_de_contato)]))),
  });
}

// ── Concorrentes ───────────────────────────────────────────────────────────

export const FEATURE_STATES: Record<string, string> = { "": "?", sim: "Sim", parcial: "Parcial", nao: "Não" };
export const competitorMap = (details: Obj) => obj(details.competitors_map_json);
export const saveCompetitors = (market: Market, map: Obj) =>
  saveDetails(market, { competitors_map_json: JSON.stringify({ ...map, atualizado_em: today() }) });

// ── Nichos ─────────────────────────────────────────────────────────────────

export type NicheObj = Niche & Obj & { id: string };

/** Nichos com o id que o app usa quando o registro não tem um. */
export const allNiches = (market: Market | null): NicheObj[] =>
  nichesOf(market).map((n, i) => ({ ...(n as Obj), id: str(n.id) || `niche_${i}` }) as NicheObj);

export const focusNiche = (market: Market | null) => allNiches(market).find((n) => n.status === "foco");

/** Personas da infra que valem para o nicho; sem nicho em foco, todas as da infra. */
export const nichePersonas = (personas: Obj[] | undefined, infraId: unknown, niche: NicheObj | undefined) =>
  (personas ?? []).filter((p) =>
    str(p.infrastructure_id) === str(infraId) && p.status !== "arquivada" && (!niche || str(p.niche_id) === niche.id));

/** Veredito do nicho (`market_dossiers_json[id]`); sem nicho em foco, o antigo do mercado. */
export const verdictOf = (details: Obj, niche: NicheObj | undefined) =>
  obj(niche ? obj(details.market_dossiers_json)[niche.id] : details.market_dossier_json);

export const sortNiches = (niches: NicheObj[]) =>
  [...niches].sort((a, b) => Number(b.status === "foco") - Number(a.status === "foco") || str(a.name).localeCompare(str(b.name), "pt-BR"));

export const saveNiches = (market: Market, niches: NicheObj[]) => saveDetails(market, { niches_json: JSON.stringify(niches) });

/** Grava um nicho; se ele virar o foco, o anterior volta a "ativo". */
export function putNiche(market: Market, niche: NicheObj, mapped = true) {
  const next = mapped ? { ...niche, last_mapped_at: new Date().toISOString() } : niche;
  const others = allNiches(market).map((n) =>
    n.id === next.id ? next : next.status === "foco" && n.status === "foco" ? { ...n, status: "ativo" } : n);
  return saveNiches(market, others.some((n) => n.id === next.id) ? others : [...others, next]);
}

export const CRITERIA: [string, string][] = [
  ["mercado_grande", "Mercado grande"], ["mercado_crescendo", "Mercado crescendo"], ["capacidade_financeira", "Capacidade financeira"],
  ["dor_frequente", "Dor frequente"], ["dor_relevante", "Dor relevante"], ["facil_encontrar", "Fácil de encontrar"],
  ["facil_reunioes", "Fácil marcar reunião"], ["valor_mensuravel", "Valor mensurável"], ["ia_fecha_gap", "IA fecha o gap"],
  ["potencial_recorrencia", "Potencial de recorrência"],
];

/** Niche Score de 0 a 50; capacidade financeira e recorrência pesam em dobro. */
export function totalScore(n: Obj) {
  const score = obj(n.score);
  let sum = 0, max = 0;
  for (const [k] of CRITERIA) {
    const weight = k === "capacidade_financeira" || k === "potencial_recorrencia" ? 2 : 1;
    sum += Math.min(5, Math.max(0, toNumber(score[k]))) * weight;
    max += 5 * weight;
  }
  return Math.round((sum * 50) / max);
}

/** Contribuição adicional por mês: oportunidades × melhoria de conversão × margem. */
export function monthlyLoss(n: Obj | undefined) {
  const a = obj(n?.account);
  const positive = (k: string) => Math.max(0, toNumber(a[k]));
  return positive("monthly_opportunities") * (positive("conversion_improvement_percent") / 100) * positive("contribution_margin_per_sale");
}
