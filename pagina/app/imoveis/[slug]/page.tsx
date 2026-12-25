import type { Metadata, Viewport } from "next";
import { headers } from "next/headers";
import { notFound } from "next/navigation";
import { ImobCatalog } from "@/components/imobgrowth/ImobCatalog";
import { JsonLd } from "@/components/imobgrowth/ImobSeo";
import { catalogBase, fetchImobSite, requestOrigin } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string }> };

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { slug } = await params;
  const data = await fetchImobSite(slug);
  if (!data) return { title: "Catálogo de imóveis", robots: { index: false } };
  const { tenant, properties } = data;
  const h = await headers();
  const host = h.get("x-forwarded-host") || h.get("host") || "imobgrowthos.com.br";
  const origin = `${host.startsWith("localhost") ? "http" : "https"}://${host}`;
  const base = catalogBase(slug, h.get("x-imob-base"));
  const url = `${origin}${base || "/"}`;
  const n = properties.length;
  const where = tenant.city ? ` em ${tenant.city}` : "";
  const title = `${tenant.name} · Imóveis${where}`;
  const description =
    tenant.about?.slice(0, 200) ||
    `${n} ${n === 1 ? "imóvel" : "imóveis"}${where} com fotos, valores e atendimento direto no WhatsApp${
      tenant.creci ? ` · CRECI ${tenant.creci}${tenant.creciState ? `/${tenant.creciState}` : ""}` : ""
    }.`;
  return {
    metadataBase: new URL(origin),
    title,
    description,
    applicationName: tenant.name,
    alternates: { canonical: url },
    openGraph: { type: "website", locale: "pt_BR", siteName: tenant.name, title, description, url },
    twitter: { card: "summary_large_image", title, description },
  };
}

export async function generateViewport(): Promise<Viewport> {
  return { themeColor: "#070b14" };
}

export default async function ImobCatalogPage({ params }: Params) {
  const { slug } = await params;
  const data = await fetchImobSite(slug);
  if (!data) notFound();
  const h = await headers();
  const base = catalogBase(slug, h.get("x-imob-base"));
  const t = data.tenant;
  return (
    <>
      <JsonLd
        data={{
          "@context": "https://schema.org",
          "@type": "RealEstateAgent",
          name: t.name,
          url: `${requestOrigin(h)}${base || "/"}`,
          image: t.logoUrl || undefined,
          telephone: t.whatsapp || undefined,
          description: t.about || undefined,
          address: t.city ? { "@type": "PostalAddress", addressLocality: t.city, addressCountry: "BR" } : undefined,
        }}
      />
      <ImobCatalog tenant={t} properties={data.properties} base={base} />
    </>
  );
}
