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
  /** Chaves de AMENITY_LABEL; ausente em resposta antiga da API. */
  amenities?: string[];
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

/** Mesmas chaves do servidor (core.js) e do app. */
export const AMENITY_LABEL: Record<string, string> = {
  pool: "Piscina",
  barbecue: "Churrasqueira",
  gym: "Academia",
  playground: "Playground",
  party_room: "Salão de festas",
  gourmet: "Espaço gourmet",
  balcony: "Varanda",
  yard: "Quintal",
  elevator: "Elevador",
  doorman: "Portaria 24h",
  furnished: "Mobiliado",
  pets: "Aceita pets",
  air: "Ar-condicionado",
  gated: "Condomínio fechado",
  sea_view: "Vista para o mar",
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

/** Texto vigente do termo de adesão (o texto mora na API). */
export const fetchImobTerms = () => getJson<{ version: string; title: string; text: string }>("/terms");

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

export type ImobReaction = "interest" | "info" | "visit" | "discard";

export type ImobSelection = {
  tenant: ImobTenant;
  firstName: string | null;
  message: string | null;
  items: { reaction: ImobReaction | null; property: ImobProperty }[];
};

const selectionPath = (slug: string, token: string) =>
  `/site/${encodeURIComponent(slug)}/selection/${encodeURIComponent(token)}`;

/** Página do cliente: a seleção de imóveis que o corretor montou para um atendimento. */
export async function fetchImobSelection(slug: string, token: string) {
  const data = await getJson<ImobSelection>(selectionPath(slug, token));
  if (!data?.tenant) return null;
  return { ...data, items: data.items.map((i) => ({ ...i, property: normalizeProperty(i.property) })) };
}

async function postSelection(slug: string, token: string, action: "view" | "reaction", body: object) {
  try {
    const res = await fetch(`${IMOB_API_URL}/api/imobgrowth/public${selectionPath(slug, token)}/${action}`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
      keepalive: true,
    });
    return res.ok;
  } catch {
    return false;
  }
}

/** Chamada pelo navegador (a prévia de link do WhatsApp não executa isto). */
export const trackSelectionView = (slug: string, token: string) => postSelection(slug, token, "view", {});

export const sendSelectionReaction = (slug: string, token: string, propertyId: string, reaction: ImobReaction | null) =>
  postSelection(slug, token, "reaction", { propertyId, reaction });

export type ImobContract = {
  tenant: ImobTenant;
  title: string;
  status: "sent" | "accepted" | "canceled";
  body: string | null;
  hash: string;
  me: {
    role: string | null;
    name: string;
    acceptedAt: string | null;
    acceptedName: string | null;
    acceptedDocument: string | null;
  };
  signers: { role: string | null; name: string; acceptedAt: string | null }[];
};

const contractPath = (slug: string, token: string) =>
  `/site/${encodeURIComponent(slug)}/contract/${encodeURIComponent(token)}`;

/** Contrato digital aberto pelo link individual de quem vai confirmar. */
export async function fetchImobContract(slug: string, token: string) {
  const data = await getJson<ImobContract>(contractPath(slug, token));
  return data?.tenant ? data : null;
}

export async function trackImobContractView(slug: string, token: string) {
  try {
    await fetch(`${IMOB_API_URL}/api/imobgrowth/public${contractPath(slug, token)}/view`, { method: "POST", keepalive: true });
  } catch {
    // a contagem de abertura nunca atrapalha a leitura
  }
}

/** Sai do navegador do signatário, para o IP registrado ser o dele. */
export async function acceptImobContract(
  slug: string,
  token: string,
  body: { name: string; document: string; accepted: boolean },
): Promise<{ data: ImobContract } | { error: string }> {
  try {
    const res = await fetch(`${IMOB_API_URL}/api/imobgrowth/public${contractPath(slug, token)}/accept`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
    });
    const json = await res.json();
    return res.ok ? { data: json as ImobContract } : { error: json.error || "Não foi possível confirmar." };
  } catch {
    return { error: "Sem conexão. Tente de novo." };
  }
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
  const host = h.get("x-forwarded-host") || h.get("host") || "imobgrowthos.com.br";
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
      body: JSON.stringify({ propertySlug: propertySlug || null, sessionId: sessionId() }),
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

const SESSION_KEY = "imob_sid";
const SECONDS_KEY = "imob_secs";
const GEO_KEY = "imob_geo";

/** Id sorteado, só desta aba; liga as páginas de uma mesma visita. Vazio sem sessionStorage. */
function sessionId() {
  try {
    let id = sessionStorage.getItem(SESSION_KEY);
    if (!id) {
      id = crypto.randomUUID?.() ?? `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 12)}`;
      sessionStorage.setItem(SESSION_KEY, id);
    }
    return id;
  } catch {
    return "";
  }
}

const isPreview = () => new URLSearchParams(window.location.search).has("previa");

/** Envio em andamento da visualização: os eventos esperam a sessão existir no servidor. */
let visitSent: Promise<unknown> = Promise.resolve();

function postSite(slug: string, path: "visit" | "event", body: object) {
  return fetch(`${IMOB_API_URL}/api/imobgrowth/public/site/${encodeURIComponent(slug)}/${path}`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
    keepalive: true,
  }).catch(() => {});
}

export type ImobSiteEvent =
  | { type: "form_view" | "form_start" }
  | {
      type: "search";
      purpose: string;
      propertyType: string;
      bedrooms: number;
      bathrooms: number;
      parking: number;
      query: string;
      amenities: string[];
      results: number;
    };

/** Busca ou passo do formulário, para as Estatísticas. Falhas são ignoradas. */
export function trackImobEvent(slug: string, event: ImobSiteEvent) {
  try {
    if (isPreview()) return;
    void Promise.resolve()
      .then(() => visitSent)
      .then(() => postSite(slug, "event", { ...event, sessionId: sessionId() }));
  } catch {
    // navegação restrita: o evento não é contado
  }
}

let timing = false;

/** Soma o tempo com a aba visível e envia quando ela é escondida ou fechada. */
function trackDuration(slug: string) {
  if (timing) return;
  timing = true;
  let since = document.visibilityState === "visible" ? Date.now() : 0;
  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "visible") {
      since = Date.now();
      return;
    }
    if (!since) return;
    try {
      const seconds = Number(sessionStorage.getItem(SECONDS_KEY) || 0) + Math.round((Date.now() - since) / 1000);
      sessionStorage.setItem(SECONDS_KEY, String(seconds));
      void postSite(slug, "event", { type: "ping", seconds, sessionId: sessionId() });
    } catch {
      // sem sessionStorage: o tempo não é contado
    }
    since = 0;
  });
}

/** Cidade e UF, uma consulta por aba. Demora ou erro não seguram a contagem. */
async function visitorPlace(): Promise<{ city?: string; region?: string }> {
  try {
    const saved = sessionStorage.getItem(GEO_KEY);
    if (saved) return JSON.parse(saved);
    const res = await fetch("/api/imob-geo", { signal: AbortSignal.timeout(1500) });
    if (!res.ok) return {};
    const place = await res.json();
    sessionStorage.setItem(GEO_KEY, JSON.stringify(place));
    return place;
  } catch {
    return {};
  }
}

/** Só o site de fora que trouxe a visita; navegação dentro do próprio site não conta. */
function externalReferrer() {
  try {
    return new URL(document.referrer).host === window.location.host ? "" : document.referrer;
  } catch {
    return "";
  }
}

/**
 * Conta uma visualização da página (inicial ou de imóvel) para os Indicadores, uma vez por sessão.
 * Nada identifica o visitante. A prévia do editor não conta; falhas são ignoradas.
 */
export function trackVisit(slug: string, propertySlug?: string) {
  try {
    if (isPreview()) return;
    trackDuration(slug);
    const key = `imob_visit_${slug}_${propertySlug || ""}`;
    if (sessionStorage.getItem(key)) return;
    sessionStorage.setItem(key, "1");
    const visit = {
      propertySlug: propertySlug || null,
      device: deviceType(),
      sessionId: sessionId(),
      referrer: externalReferrer(),
      ...captureTracking(),
    };
    visitSent = visitorPlace().then((place) => postSite(slug, "visit", { ...visit, ...place }));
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
      body: JSON.stringify({ ...lead, ...captureTracking(), sessionId: sessionId() }),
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
export async function sendImobSalesLead(lead: { name: string; phone: string; message: string; ref?: string }): Promise<boolean> {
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
 * Logo salva em Posicionamento › Marca do produto (`ecosystem_configs`).
 * Revalida a cada 60s; null se a API falhar ou não houver logo (o site usa o ícone padrão).
 */
export async function fetchImobBrandLogo(ecosystem = "imobgrowth"): Promise<string | null> {
  try {
    const res = await fetch(`${IMOB_API_URL}/api/query`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ path: "system:getConfigByEcosystem", args: { ecosystem } }),
      next: { revalidate: 60 },
      signal: AbortSignal.timeout(1500),
    });
    if (!res.ok) return null;
    const data = (await res.json()) as { value?: { logoUrl?: string | null } | null };
    const logo = data.value?.logoUrl?.trim();
    return logo ? new URL(logo, IMOB_API_URL).toString() : null;
  } catch {
    return null;
  }
}
