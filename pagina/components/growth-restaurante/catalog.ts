// Planos publicados no painel (Precificação) por cima do conteúdo do site. Sem publicação, o site não muda.
import type { PricingPlan, SiteContent } from "./content";

type Catalog = {
  yearlyDiscount?: number;
  rows?: { id: string; label: string }[];
  plans?: {
    name: string; audience?: string; monthlyPrice?: number; setupPrice?: number; setupNote?: string; popular?: boolean;
    items?: Record<string, boolean | string>;
  }[];
  addons?: { label: string; description?: string; price?: number; billing?: string }[];
};

const API = process.env.GRILL_PLANS_API_URL || "https://api.fgaos.com.br/api/grillflow/public/plans";

const amount = (n: number) => (Number.isInteger(n) ? String(n) : n.toFixed(2).replace(".", ","));

function apply(content: SiteContent, catalog: Catalog): SiteContent {
  const rows = catalog.rows ?? [];
  const discount = catalog.yearlyDiscount ?? 0;
  const plans: PricingPlan[] = (catalog.plans ?? []).map((p) => {
    const price = p.monthlyPrice ?? 0;
    const setup = p.setupPrice ?? 0;
    return {
      name: p.name,
      tagline: p.audience ?? "",
      price: price > 0 ? amount(price) : "Sob consulta",
      period: price > 0 ? "/mês" : "",
      annualPrice: price > 0 && discount > 0 ? amount(Math.round(price * (1 - discount) * 100) / 100) : "",
      annualNote: "Cobrado por ano",
      lead: "Inclui:",
      features: rows.filter((r) => p.items?.[r.id]).map((r) => {
        const note = p.items?.[r.id];
        return typeof note === "string" ? `${r.label} (${note})` : r.label;
      }),
      badge: p.popular ? "Mais escolhido" : "",
      highlight: p.popular === true,
      ctaLabel: price > 0 ? `Quero o ${p.name}` : "Falar com a gente",
      note: [setup > 0 ? `Implantação R$ ${amount(setup)}.` : "", p.setupNote ?? ""].filter(Boolean).join(" "),
    };
  });
  if (!plans.length) return content;

  const addons = catalog.addons ?? [];
  const { pricing } = content;
  return {
    ...content,
    pricing: {
      ...pricing,
      plans,
      comparison: {
        ...pricing.comparison,
        groups: rows.length
          ? [{
              title: "Recursos",
              rows: rows.map((r) => [r.label, ...(catalog.plans ?? []).map((p) => {
                const v = p.items?.[r.id];
                return typeof v === "string" ? v : v ? "sim" : "não";
              })].join(" | ")),
            }]
          : [],
      },
      builder: addons.length
        ? {
            ...pricing.builder,
            modules: addons.map((a) => ({
              title: a.label,
              text: a.description ?? "",
              price: a.billing === "mensal" && (a.price ?? 0) > 0 ? amount(a.price!) : "",
            })),
          }
        : pricing.builder,
    },
  };
}

/** Troca o "R$ 70" escrito nos textos pelo menor preço publicado. */
function replaceEntryPrice<T>(value: T, price: string): T {
  if (typeof value === "string") return value.replace(/R\$ ?70(,00)?(?![\d,.])/g, `R$ ${price}`) as T;
  if (Array.isArray(value)) return value.map((v) => replaceEntryPrice(v, price)) as T;
  if (value && typeof value === "object") {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, replaceEntryPrice(v, price)])) as T;
  }
  return value;
}

export async function withPublishedPlans(content: SiteContent): Promise<SiteContent> {
  try {
    const res = await fetch(API, { signal: AbortSignal.timeout(2500), next: { revalidate: 60 } });
    if (!res.ok) return content;
    const { catalog } = (await res.json()) as { catalog?: Catalog | null };
    if (!catalog) return content;
    const prices = (catalog.plans ?? []).map((p) => p.monthlyPrice ?? 0).filter((n) => n > 0);
    const published = apply(content, catalog);
    return prices.length ? replaceEntryPrice(published, amount(Math.min(...prices))) : published;
  } catch {
    return content;
  }
}
