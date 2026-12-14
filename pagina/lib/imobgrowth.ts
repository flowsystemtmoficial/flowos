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
};

export type ImobProperty = {
  id: string;
  slug: string;
  title: string;
  purpose: "sale" | "rent";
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
};

export const PURPOSE_LABEL: Record<string, string> = { sale: "Venda", rent: "Aluguel" };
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

export function formatBRL(value: number) {
  return new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL", maximumFractionDigits: 0 }).format(
    value || 0,
  );
}

export function priceLabel(p: Pick<ImobProperty, "price" | "purpose">) {
  if (!p.price) return "Consulte";
  return p.purpose === "rent" ? `${formatBRL(p.price)}/mês` : formatBRL(p.price);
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

export type ImobLeadInput = { name: string; phone?: string; email?: string; message?: string; propertySlug?: string };

/** Envia o formulário "Tenho interesse" do site do corretor. */
export async function sendImobLead(slug: string, lead: ImobLeadInput): Promise<{ ok: boolean; error?: string }> {
  try {
    const res = await fetch(`${IMOB_API_URL}/api/imobgrowth/public/site/${encodeURIComponent(slug)}/lead`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(lead),
    });
    if (res.ok) return { ok: true };
    const data = (await res.json().catch(() => null)) as { error?: string } | null;
    return { ok: false, error: data?.error || "Não foi possível enviar. Tente pelo WhatsApp." };
  } catch {
    return { ok: false, error: "Sem conexão. Tente novamente ou chame no WhatsApp." };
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
