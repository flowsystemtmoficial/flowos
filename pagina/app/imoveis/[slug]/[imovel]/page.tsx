import type { Metadata, Viewport } from "next";
import { headers } from "next/headers";
import { notFound } from "next/navigation";
import { ImobPropertyView } from "@/components/imobgrowth/ImobPropertyView";
import { catalogBase, fetchImobProperty, priceLabel } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string; imovel: string }> };

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { slug, imovel } = await params;
  const data = await fetchImobProperty(slug, imovel);
  if (!data) return { title: "Imóvel", robots: { index: false } };
  const { tenant, property: p } = data;
  const h = await headers();
  const host = h.get("x-forwarded-host") || h.get("host") || "sites.fgaos.com.br";
  const origin = `${host.startsWith("localhost") ? "http" : "https"}://${host}`;
  const url = `${origin}${catalogBase(slug, h.get("x-imob-base"))}/${p.slug}`;
  const place = [p.neighborhood, p.city].filter(Boolean).join(", ");
  const specs = [
    p.areaM2 > 0 && `${Math.round(p.areaM2)} m²`,
    p.bedrooms > 0 && `${p.bedrooms} quarto${p.bedrooms > 1 ? "s" : ""}`,
    p.bathrooms > 0 && `${p.bathrooms} banheiro${p.bathrooms > 1 ? "s" : ""}`,
    p.parkingSpots > 0 && `${p.parkingSpots} vaga${p.parkingSpots > 1 ? "s" : ""}`,
  ].filter(Boolean);
  const text = p.description?.replace(/\s+/g, " ").trim().slice(0, 130);
  const description = [priceLabel(p), place, specs.join(" · "), text].filter(Boolean).join(" — ");
  const title = `${p.title} · ${priceLabel(p)}`;
  return {
    metadataBase: new URL(origin),
    title: `${title} · ${tenant.name}`,
    description,
    applicationName: tenant.name,
    alternates: { canonical: url },
    robots: p.status === "available" ? undefined : { index: false, follow: true },
    openGraph: { type: "website", locale: "pt_BR", siteName: tenant.name, title, description, url },
    twitter: { card: "summary_large_image", title, description },
  };
}

export async function generateViewport(): Promise<Viewport> {
  return { themeColor: "#070b14" };
}

export default async function ImobPropertyPage({ params }: Params) {
  const { slug, imovel } = await params;
  const data = await fetchImobProperty(slug, imovel);
  if (!data) notFound();
  const h = await headers();
  const base = catalogBase(slug, h.get("x-imob-base"));
  const host = h.get("x-forwarded-host") || h.get("host") || "sites.fgaos.com.br";
  const proto = host.startsWith("localhost") ? "http" : "https";
  const pageUrl = `${proto}://${host}${base}/${data.property.slug}`;
  return <ImobPropertyView tenant={data.tenant} property={data.property} base={base} pageUrl={pageUrl} />;
}
