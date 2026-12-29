"use client";

// Infraestrutura e mercado do ImobGrowth dentro do Business do Triforce (workspace criado pelo servidor).
import { useQuery } from "@tanstack/react-query";
import { mutate, query } from "@/lib/imob-app/api";
import { P } from "@/lib/gestao/product";

export type InfraRow = {
  id: string; name: string; description?: string; client?: string; environment?: string; status?: string; revenue?: number | string;
  market?: string; niche?: string; pains?: string; mechanism?: string; offer_definition?: string;
  commercial?: Record<string, unknown> | null;
  monthly_cost?: number | string; margin?: number | string; primary_kpi?: Record<string, unknown> | null;
  readiness?: { state?: string; provides?: string[]; open_needs?: string[]; active_count?: number; total_count?: number };
};
export type ModuleRow = { id: string; name: string; status?: string; description?: string };

export type CostItem = { id?: string; category?: string; name?: string; amount?: number | string; recurrence?: string };
export type Niche = {
  id?: string; name?: string; status?: string; costs?: CostItem[];
  account?: Record<string, unknown>; market_data?: Record<string, unknown>;
};
export type Market = {
  id: string; revision?: number; name: string; status?: string; details?: Record<string, unknown>;
  /** Só no mercado virtual de um produto: grava em outro lugar que não os `details` deste registro. */
  persist?: (patch: Record<string, unknown>) => Promise<unknown>;
  /** Ficha do produto, para os prompts falarem do mercado dele. */
  product?: Record<string, unknown>;
};

async function load() {
  const ws = await mutate<{ infrastructure_id?: string; market_id?: string }>("alinhamento:ensureInfraWorkspace", { key: P.key });
  const [business, markets] = await Promise.all([
    query<{ infrastructures?: InfraRow[]; modules?: ModuleRow[] }>("alinhamento:listBusiness"),
    query<{ markets?: Market[] }>("alinhamento:listBusinessMarkets"),
  ]);
  return {
    infra: business.infrastructures?.find((i) => i.id === ws.infrastructure_id) ?? null,
    modules: business.modules ?? [],
    market: markets.markets?.find((m) => String(m.id) === String(ws.market_id)) ?? null,
  };
}

export const useWorkspace = () => useQuery({ queryKey: ["imobWorkspace"], queryFn: load, refetchInterval: 30_000 });

/** Nichos estruturados do mercado, como estão gravados (nada é reescrito além do que se editar). */
export function nichesOf(market: Market | null | undefined): Niche[] {
  try {
    const list = JSON.parse(String(market?.details?.niches_json ?? "[]")) as unknown;
    return Array.isArray(list) ? (list as Niche[]) : [];
  } catch {
    return [];
  }
}

/** O nicho cujos números valem: o em foco, ou o primeiro não arquivado. */
export function currentNiche(niches: Niche[]) {
  const live = niches.filter((n) => n.status !== "arquivado");
  return live.find((n) => n.status === "foco") ?? [...live].sort((a, b) => (a.name ?? "").localeCompare(b.name ?? "", "pt-BR"))[0];
}

/** Troca só o nicho editado; o resto do mercado vai como veio. */
export function saveNiche(market: Market, niche: Niche, patch: Partial<Niche>) {
  const niches = nichesOf(market).map((n) => (n.id === niche.id && n.name === niche.name ? { ...n, ...patch } : n));
  return mutate("alinhamento:saveBusinessMarket", {
    id: market.id, revision: market.revision ?? 0, name: market.name, status: market.status ?? "ativo",
    details: { ...market.details, niches_json: JSON.stringify(niches) },
  });
}

/** Categorias dos custos por cliente de um nicho. */
export const NICHE_CATEGORIES = ["Equipe", "Aluguel / estrutura", "Equipamentos", "Marketing", "Outros"];

/** "1.234,56", "97,90" e "97.9" → número (vazio ou inválido = 0). */
export function toNumber(v: unknown) {
  if (typeof v === "number") return v;
  const t = String(v ?? "").replace(/R\$|\s/g, "");
  return Number(t.includes(",") ? t.replace(/\./g, "").replace(",", ".") : t) || 0;
}

/** Número para campo de texto; zero vira vazio. */
export const toField = (v: unknown) => {
  const n = toNumber(v);
  return n ? String(Math.round(n * 100) / 100).replace(".", ",") : "";
};

export const costsTotal = (n: Niche | undefined, recurring: boolean) =>
  (n?.costs ?? []).filter((c) => (c.recurrence !== "unico") === recurring).reduce((s, c) => s + toNumber(c.amount), 0);
