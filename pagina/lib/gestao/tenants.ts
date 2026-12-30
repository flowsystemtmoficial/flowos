"use client";

// Clientes ImobGrowth vistos pelo admin (mesmas regras de ImobTenant e ImobTenantHealth do app Flutter).
import { useQuery } from "@tanstack/react-query";
import { query } from "@/lib/imob-app/api";
import { P, type ProductId } from "@/lib/gestao/product";
import { academyAsTenant, listAcademies } from "@/components/gestao/academies/data";

export const APP_URL = "https://imobgrowthos.com.br";
export const CATALOG_BASE = "https://imobgrowthos.com.br/imoveis";

/** A API manda datas em milissegundos (toConvex); texto só em valores antigos ou locais. */
export type ApiDate = number | string | null;
/** "AAAA-MM-DD" para campos de data; vazio sem data. */
export const isoDate = (v?: ApiDate) => (v ? new Date(v).toISOString().slice(0, 10) : "");

export type AdminTenant = {
  id: string; _id?: string; slug: string; name: string; loginEmail?: string | null; city?: string | null;
  whatsapp?: string | null; creci?: string | null; creciState?: string | null; about?: string | null;
  logoUrl?: string | null; customDomain?: string | null; appDomain?: string | null; appName?: string | null;
  primaryColor?: string | null; secondaryColor?: string | null; loginVideoUrl?: string | null; themeMode?: string | null;
  status?: string | null; propertyCount?: number; publishedCount?: number; recentPropertyCount?: number;
  planName?: string | null; planId?: string | null; monthlyFee?: number | string | null; setupFee?: number | string | null;
  billingDay?: number | null; startedAt?: ApiDate; trialEndsAt?: ApiDate; paymentStatus?: string | null;
  canceledAt?: ApiDate; billingNotes?: string | null; lastSeenAt?: ApiDate;
  leadsMonth?: number; whatsappClicksMonth?: number; leadsTotal?: number; onboardingDone?: string[] | null;
  // Uso do piloto nos últimos 30 dias: só vem na ficha (adminGetTenant).
  pilotNewProperties?: number; pilotContacts?: number; pilotAnswered?: number; pilotResponseMinutes?: number | null;
};

const withId = (t: AdminTenant): AdminTenant => ({ ...t, id: String(t._id ?? t.id) });

/** Restaurante como vem de `grill:adminListRestaurants` (servidor/src/mentor/grill-operation.js). */
type Restaurant = {
  slug: string; nome: string; appName?: string | null; criadoEm?: string | null; mensalidade?: number; suspenso?: boolean;
  pagamento?: "em_dia" | "atrasado" | "teste" | "expirado"; ultimaVenda?: string | null; pdvVistoEm?: string | null;
};

// Em teste não conta no MRR (cortesia); teste vencido sem nunca pagar conta como cancelado.
const RESTAURANT_PAYMENT = { em_dia: "em_dia", atrasado: "atrasado", teste: "cortesia", expirado: "cancelado" } as const;

const asTenant = (r: Restaurant): AdminTenant => ({
  id: r.slug,
  slug: r.slug,
  name: r.nome,
  appName: r.appName,
  status: r.suspenso ? "suspended" : "active",
  paymentStatus: RESTAURANT_PAYMENT[r.pagamento ?? "expirado"],
  monthlyFee: r.mensalidade ?? 0,
  startedAt: r.criadoEm,
  lastSeenAt: [r.ultimaVenda, r.pdvVistoEm].filter((d): d is string => !!d).sort((a, b) => new Date(b).getTime() - new Date(a).getTime())[0] ?? null,
});

const LIST: Record<ProductId, () => Promise<AdminTenant[]>> = {
  imobgrowth: async () => ((await query<AdminTenant[]>("imob:adminListTenants")) ?? []).map(withId),
  chefgrowth: async () => ((await query<{ restaurantes?: Restaurant[] }>("grill:adminListRestaurants"))?.restaurantes ?? []).map(asTenant),
  fightgrowth: async () => (await listAcademies()).map(academyAsTenant),
};
const listTenants = () => LIST[P.id]();

export const useTenants = () =>
  useQuery({ queryKey: ["adminListTenants"], queryFn: listTenants, refetchInterval: 30_000 });

export const useAdminTenant = (id: string) =>
  useQuery({
    queryKey: ["adminGetTenant", id],
    queryFn: async () => withId(await query<AdminTenant>("imob:adminGetTenant", { id })),
  });

export const PAYMENT: Record<string, string> = { em_dia: "Em dia", atrasado: "Atrasado", cortesia: "Cortesia", cancelado: "Cancelado" };
export const PAYMENT_COLOR: Record<string, string> = { em_dia: "#10B981", atrasado: "#EF4444", cortesia: "#A78BFA", cancelado: "#94A3B8" };

export const money = (v: number) => v.toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
export const fee = (t: AdminTenant) => Number(t.monthlyFee ?? 0) || 0;
export const paymentOf = (t: AdminTenant) => t.paymentStatus || "em_dia";
export const isActive = (t: AdminTenant) => (t.status || "active") === "active";
export const isCanceled = (t: AdminTenant) => paymentOf(t) === "cancelado";
/** Conta de demonstração (seed-imobgrowth-demo.mjs): não é cliente. Mesmo valor de DEMO_SLUG na API. */
export const DEMO_SLUG = "demo-imobiliaria";
export const isDemo = (t: AdminTenant) => t.slug === DEMO_SLUG;
/** Cliente piloto: não paga nada (cortesia sem mensalidade), mas tem os recursos do plano. */
export const isPilot = (t: AdminTenant) => !!t.planId && paymentOf(t) === "cortesia" && !fee(t);
/** Conta para o MRR: ativo, não cancelado, não cortesia e não demo. */
export const isPaying = (t: AdminTenant) => !isDemo(t) && isActive(t) && !isCanceled(t) && paymentOf(t) !== "cortesia";

export const siteUrl = (t: AdminTenant) => (t.customDomain ? `https://${t.customDomain}` : `${CATALOG_BASE}/${t.slug}`);

export const onboarding = (t: AdminTenant): [string, boolean][] => [
  ["Perfil completo", !!(t.whatsapp && t.city && t.about)],
  ["Logo", !!t.logoUrl],
  ["5+ imóveis no site", (t.publishedCount ?? 0) >= 5],
  ["Domínio próprio", !!t.customDomain],
  ["Primeiro lead", (t.leadsTotal ?? 0) > 0],
];

export const signals = (t: AdminTenant): [string, boolean][] => [
  ["Atualizou imóveis nos últimos 30 dias", (t.recentPropertyCount ?? 0) > 0],
  ["Recebeu leads ou cliques no mês", (t.leadsMonth ?? 0) + (t.whatsappClicksMonth ?? 0) > 0],
  ["Usou o app nos últimos 14 dias", !!t.lastSeenAt && Date.now() - new Date(t.lastSeenAt).getTime() < 15 * 86_400_000],
];

export function health(t: AdminTenant) {
  if (!isActive(t) || isCanceled(t)) return { key: "inativo", label: "Inativo", color: "#94A3B8" };
  const ok = signals(t).filter(([, v]) => v).length;
  if (ok === 3) return { key: "verde", label: "Saudável", color: "#10B981" };
  if (ok === 2) return { key: "amarelo", label: "Atenção", color: "#F59E0B" };
  return { key: "vermelho", label: "Em risco", color: "#EF4444" };
}

export function lastSeenLabel(t: AdminTenant) {
  if (!t.lastSeenAt) return "nunca usou o app";
  const hours = (Date.now() - new Date(t.lastSeenAt).getTime()) / 3_600_000;
  return hours < 24 ? "usou o app hoje" : `último uso há ${Math.floor(hours / 24)} d`;
}

/** Link wa.me; número sem DDI ganha o 55. */
export function whatsappUrl(phone?: string | null) {
  const d = (phone ?? "").replace(/\D/g, "");
  return d ? `https://wa.me/${d.length <= 11 ? "55" : ""}${d}` : null;
}
