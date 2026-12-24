// ImobGrowth — catálogo público de imóveis (dados vêm da API em /api/imobgrowth/public/*).

import type { PlanCatalog } from "@/components/imobgrowth/landing/plans";

export const IMOB_API_URL =
  process.env.FLOWOS_API_URL || process.env.NEXT_PUBLIC_FLOWOS_API_URL || "https://api.fgaos.com.br";

export type ImobTenant = {
  id: string;
  slug: string;
  name: string;
  ownerName?: string | null;
  whatsapp?: string | null;
  creci?: string | null;
  creciState?: string | null;
  city?: string | null;
  logoUrl?: string | null;
  primaryColor?: string | null;
  about?: string | null;
  customDomain?: string | null;
  gaId?: string | null;
  pixelId?: string | null;
  bannerUrl?: string | null;
  bannerLink?: string | null;
  teamOnSite?: boolean;
};

export type ImobPost = {
  slug: string;
  kind: "post" | "launch";
  title: string;
  excerpt?: string | null;
  body: string;
  coverUrl?: string | null;
  publishedAt?: string | null;
  updatedAt?: string | null;
};

export type ImobProperty = {
  id: string;
  slug: string;
  title: string;
  purpose: "sale" | "rent" | "season";
  seasonUnit?: "day" | "week" | "month" | null;
  propertyType: string;
  status: string;
  price: number;
  condoFee: number;
  iptu: number;
  areaM2: number;
  bedrooms: number;
  suites: number;
  bathrooms: number;
  parkingSpots: number;
  neighborhood?: string | null;
  city?: string | null;
  state?: string | null;
  address?: string | null;
  description?: string | null;
  photoUrls: string[];
  featured: boolean;
  createdAt?: string;
  updatedAt?: string;
  priceReducedAt?: string | null;
};

export const PURPOSE_LABEL: Record<string, string> = { sale: "Venda", rent: "Aluguel", season: "Temporada" };
export const TYPE_LABEL: Record<string, string> = {
  apartment: "Apartamento",
  house: "Casa",
  condo_house: "Casa em condomínio",
  studio: "Studio / Flat",
  land: "Terreno",
  commercial: "Comercial",
  farm: "Sítio / Fazenda",
  other: "Outro",
};
export const STATUS_LABEL: Record<string, string> = {
  available: "Disponível",
  reserved: "Reservado",
  sold: "Vendido",
  rented: "Alugado",
};

function normalizeProperty(p: ImobProperty): ImobProperty {
  return {
    ...p,
    photoUrls: Array.isArray(p.photoUrls) ? p.photoUrls : [],
    price: Number(p.price) || 0,
    condoFee: Number(p.condoFee) || 0,
    iptu: Number(p.iptu) || 0,
    areaM2: Number(p.areaM2) || 0,
  };
}

async function getJson<T>(path: string): Promise<T | null> {
  try {
    const res = await fetch(`${IMOB_API_URL}/api/imobgrowth/public${path}`, { cache: "no-store" });
    if (!res.ok) return null;
    return (await res.json()) as T;
  } catch {
    return null;
  }
}

export async function fetchImobSite(slug: string) {
  const data = await getJson<{ tenant: ImobTenant; properties: ImobProperty[] }>(
    `/site/${encodeURIComponent(slug)}`,
  );
  if (!data?.tenant) return null;
  return { tenant: data.tenant, properties: (data.properties || []).map(normalizeProperty) };
}

export async function fetchImobProperty(slug: string, propertySlug: string) {
  const data = await getJson<{ tenant: ImobTenant; property: ImobProperty }>(
    `/site/${encodeURIComponent(slug)}/imovel/${encodeURIComponent(propertySlug)}`,
  );
  if (!data?.tenant || !data.property) return null;
  return { tenant: data.tenant, property: normalizeProperty(data.property) };
}

export async function fetchImobTeam(slug: string) {
  const data = await getJson<{ team: { name: string }[] }>(`/site/${encodeURIComponent(slug)}/team`);
  return data?.team || [];
}

export async function fetchImobPosts(slug: string) {
  const data = await getJson<{ posts: ImobPost[] }>(`/site/${encodeURIComponent(slug)}/posts`);
  return data?.posts || [];
}

export async function fetchImobPost(slug: string, post: string) {
  const data = await getJson<{ post: ImobPost }>(`/site/${encodeURIComponent(slug)}/posts/${encodeURIComponent(post)}`);
  return data?.post || null;
}

/** Origem pública da requisição (domínio próprio do corretor ou o nosso). */
export function requestOrigin(h: { get(name: string): string | null }) {
  const host = h.get("x-forwarded-host") || h.get("host") || "sites.fgaos.com.br";
  return `${host.startsWith("localhost") ? "http" : "https"}://${host}`;
}

const DAY = 24 * 60 * 60 * 1000;

/** Selo calculado do cadastro: preço baixado nos últimos 30 dias ou imóvel novo (14 dias). */
export function freshnessBadge(p: Pick<ImobProperty, "createdAt" | "priceReducedAt" | "status">) {
  if (p.status !== "available") return null;
  const age = (iso?: string | null) => (iso ? Date.now() - new Date(iso).getTime() : Infinity);
  if (age(p.priceReducedAt) < 30 * DAY) return "Preço reduzido";
  if (age(p.createdAt) < 14 * DAY) return "Novo";
  return null;
}

export function formatBRL(value: number) {
  return new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL", maximumFractionDigits: 0 }).format(
    value || 0,
  );
}

/** Período do preço: aluguel é mensal; temporada, o que o imóvel definir; venda não tem. */
export function pricePeriod(p: Pick<ImobProperty, "purpose" | "seasonUnit">) {
  if (p.purpose === "rent") return "/mês";
  if (p.purpose !== "season") return "";
  return p.seasonUnit === "month" ? "/mês" : p.seasonUnit === "week" ? "/semana" : "/diária";
}

export function priceLabel(p: Pick<ImobProperty, "price" | "purpose" | "seasonUnit">) {
  if (!p.price) return "Consulte";
  return formatBRL(p.price) + pricePeriod(p);
}

export function accentColor(t: ImobTenant) {
  return /^#[0-9a-fA-F]{6}$/.test(t.primaryColor || "") ? (t.primaryColor as string) : "#0EA5E9";
}

/** Link de WhatsApp com mensagem pré-preenchida (sem registrar lead). */
export function whatsappLink(t: ImobTenant, message: string) {
  const digits = (t.whatsapp || "").replace(/\D/g, "");
  if (!digits) return null;
  const phone = digits.startsWith("55") || digits.length > 11 ? digits : `55${digits}`;
  return `https://wa.me/${phone}?text=${encodeURIComponent(message)}`;
}

/**
 * Base dos links do catálogo. No domínio próprio o proxy reescreve "/" → "/imoveis/<slug>"
 * e envia o header x-imob-base vazio; nos demais hosts a base é "/imoveis/<slug>".
 */
export function catalogBase(slug: string, headerBase: string | null) {
  // Só aceita o valor vazio vindo do proxy; qualquer outro valor é ignorado.
  return headerBase === "" ? "" : `/imoveis/${encodeURIComponent(slug)}`;
}

/** Registra o clique no WhatsApp (não bloqueia a abertura do link; falhas são ignoradas). */
export function trackWhatsappClick(slug: string, propertySlug?: string) {
  try {
    void fetch(`${IMOB_API_URL}/api/imobgrowth/public/site/${encodeURIComponent(slug)}/whatsapp-click`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ propertySlug: propertySlug || null }),
      keepalive: true,
    }).catch(() => {});
  } catch {
    // sem rede: o link do WhatsApp abre mesmo assim
  }
}

export type ImobLeadInput = {
  name: string;
  phone?: string;
  email?: string;
  message?: string;
  propertySlug?: string;
  /** Aceite da política de privacidade (LGPD). */
  consent?: boolean;
};

const TRACKING_KEY = "imob_utm";

type Tracking = { utmSource?: string; utmMedium?: string; utmCampaign?: string };

/** Guarda a campanha (utm_*) da visita para enviar junto com o formulário, mesmo depois de navegar. */
export function captureTracking(): Tracking {
  try {
    const sp = new URLSearchParams(window.location.search);
    const found: Tracking = {
      utmSource: sp.get("utm_source") || undefined,
      utmMedium: sp.get("utm_medium") || undefined,
      utmCampaign: sp.get("utm_campaign") || undefined,
    };
    if (found.utmSource || found.utmMedium || found.utmCampaign) {
      sessionStorage.setItem(TRACKING_KEY, JSON.stringify(found));
      return found;
    }
    return JSON.parse(sessionStorage.getItem(TRACKING_KEY) || "{}") as Tracking;
  } catch {
    return {};
  }
}

/** Só a categoria do aparelho, para a tela Estatísticas. */
function deviceType(): "mobile" | "tablet" | "desktop" {
  const ua = navigator.userAgent;
  // O iPad se apresenta como Macintosh; o toque é o que o diferencia.
  if (/iPad|Tablet|PlayBook|Silk/i.test(ua) || (/Android/i.test(ua) && !/Mobile/i.test(ua))
    || (/Macintosh/i.test(ua) && navigator.maxTouchPoints > 1)) return "tablet";
  return /Mobi|iPhone|iPod|Android/i.test(ua) ? "mobile" : "desktop";
}

/**
 * Conta uma visualização da página (inicial ou de imóvel) para os Indicadores, uma vez por sessão.
 * Nada identifica o visitante. A prévia do editor não conta; falhas são ignoradas.
 */
export function trackVisit(slug: string, propertySlug?: string) {
  try {
    if (new URLSearchParams(window.location.search).has("previa")) return;
    const key = `imob_visit_${slug}_${propertySlug || ""}`;
    if (sessionStorage.getItem(key)) return;
    sessionStorage.setItem(key, "1");
    void fetch(`${IMOB_API_URL}/api/imobgrowth/public/site/${encodeURIComponent(slug)}/visit`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ propertySlug: propertySlug || null, device: deviceType(), ...captureTracking() }),
      keepalive: true,
    }).catch(() => {});
  } catch {
    // sem sessionStorage (navegação restrita): a visita não é contada
  }
}

/** Envia o formulário "Tenho interesse" do site do corretor. */
export async function sendImobLead(slug: string, lead: ImobLeadInput): Promise<{ ok: boolean; error?: string }> {
  try {
    const res = await fetch(`${IMOB_API_URL}/api/imobgrowth/public/site/${encodeURIComponent(slug)}/lead`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ ...lead, ...captureTracking() }),
    });
    if (res.ok) {
      // Só existem quando o visitante aceitou os cookies (ImobTracking).
      const w = window as unknown as { gtag?: (...a: unknown[]) => void; fbq?: (...a: unknown[]) => void };
      w.gtag?.("event", "generate_lead");
      w.fbq?.("track", "Lead");
      return { ok: true };
    }
    const data = (await res.json().catch(() => null)) as { error?: string } | null;
    return { ok: false, error: data?.error || "Não foi possível enviar. Tente pelo WhatsApp." };
  } catch {
    return { ok: false, error: "Sem conexão. Tente novamente ou chame no WhatsApp." };
  }
}

/** Grava o contato do chat do site comercial no funil de vendas. `message` leva o resumo da conversa. */
export async function sendImobSalesLead(lead: { name: string; phone: string; message: string }): Promise<boolean> {
  try {
    const res = await fetch(`${IMOB_API_URL}/api/imobgrowth/public/sales-lead`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(lead),
      keepalive: true,
    });
    return res.ok;
  } catch {
    return false;
  }
}

/**
 * Planos publicados no Triforce (ImobGrowth › Precificação › Planos do site).
 * Revalida a cada 60s; null se a API falhar ou nada tiver sido publicado (a página usa o fallback).
 */
export async function fetchImobPlans(): Promise<PlanCatalog | null> {
  try {
    const res = await fetch(`${IMOB_API_URL}/api/imobgrowth/public/plans`, { next: { revalidate: 60 } });
    if (!res.ok) return null;
    const data = (await res.json()) as { catalog?: PlanCatalog | null };
    return data.catalog ?? null;
  } catch {
    return null;
  }
}

/**
 * Logo salva no Triforce (ImobGrowth › Posicionamento › Marca).
 * Revalida a cada 60s; null se a API falhar ou não houver logo (o site usa o ícone padrão).
 */
export async function fetchImobBrandLogo(): Promise<string | null> {
  try {
    const res = await fetch(`${IMOB_API_URL}/api/query`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ path: "system:getConfigByEcosystem", args: { ecosystem: "imobgrowth" } }),
      next: { revalidate: 60 },
    });
    if (!res.ok) return null;
    const data = (await res.json()) as { value?: { logoUrl?: string | null } | null };
    const logo = data.value?.logoUrl?.trim();
    return logo ? new URL(logo, IMOB_API_URL).toString() : null;
  } catch {
    return null;
  }
}
