// Catálogo de planos do site (/planos). Contrato validado em servidor/src/imobgrowth/core.js (cleanPlanCatalogInput).
import { toNumber } from "./business";

export type PlanValue = boolean | string;
export type PlanRow = { id: string; moduleId: string | null; label: string };
export type Plan = {
  id: string; name: string; audience: string; monthlyPrice: number; setupPrice: number; setupNote: string; popular: boolean;
  items: Record<string, PlanValue>;
  /** Telas do app que o plano libera (chaves de screens.ts). Só sugere no cockpit de telas: não bloqueia. */
  screens?: string[];
};
export type Addon = {
  id: string; moduleId: string | null; label: string; description: string; price: number; billing: string; icon: string; href: string | null;
};
export type Catalog = { version: 1; yearlyDiscount: number; rows: PlanRow[]; plans: Plan[]; addons: Addon[] };
export type CatalogState = { draft?: Partial<Catalog> | null; published?: Partial<Catalog> | null; publishedAt?: string | null; publishedBy?: string | null };

export const BILLINGS: Record<string, string> = { mensal: "por mês", unico: "pagamento único", consulta: "sob consulta" };
export const ICONS = ["globe", "palette", "rocket", "sparkles", "shield", "chart", "users", "phone"];

const cents = (v: unknown) => Math.round(toNumber(v) * 100) / 100;
const orNull = (v: unknown) => String(v ?? "").trim() || null;

/** Mesma ordem de chaves sempre, para comparar rascunho e publicado. */
export function normalize(c: Partial<Catalog> | null | undefined): Catalog {
  const rows = (c?.rows ?? []).map((r) => ({ id: r.id, moduleId: orNull(r.moduleId), label: r.label ?? "" }));
  return {
    version: 1,
    yearlyDiscount: c?.yearlyDiscount ?? 0.2,
    rows,
    plans: (c?.plans ?? []).map((p) => ({
      id: p.id, name: p.name ?? "", audience: p.audience ?? "", monthlyPrice: cents(p.monthlyPrice), setupPrice: cents(p.setupPrice),
      setupNote: p.setupNote ?? "", popular: p.popular === true,
      // Só grava as linhas que ainda existem.
      items: Object.fromEntries(rows.map((r) => {
        const v = p.items?.[r.id];
        return [r.id, typeof v === "string" && v.trim() ? v.trim() : v === true];
      })),
      ...(p.screens?.length ? { screens: [...p.screens] } : {}),
    })),
    addons: (c?.addons ?? []).map((a) => ({
      id: a.id, moduleId: orNull(a.moduleId), label: a.label ?? "", description: a.description ?? "", price: cents(a.price),
      billing: a.billing in BILLINGS ? a.billing : "consulta", icon: ICONS.includes(a.icon) ? a.icon : "sparkles", href: orNull(a.href),
    })),
  };
}

export function uniqueId(label: string, taken: string[], fallback: string) {
  const base = label.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 50) || fallback;
  let id = base;
  for (let n = 2; taken.includes(id); n++) id = `${base}-${n}`;
  return id;
}

/** Plano que representa o preço: o "Mais popular" ou o primeiro. */
export const mainPlan = (c: Catalog | null) => c?.plans.find((p) => p.popular) ?? c?.plans[0];
