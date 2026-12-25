import type { Metadata, Viewport } from "next";
import { headers } from "next/headers";
import { notFound } from "next/navigation";
import { ImobPropertyView } from "@/components/imobgrowth/ImobPropertyView";
import { JsonLd } from "@/components/imobgrowth/ImobSeo";
import { catalogBase, fetchImobProperty, fetchImobSite, priceLabel } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string; imovel: string }> };

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { slug, imovel } = await params;
  const data = await fetchImobProperty(slug, imovel);
  if (!data) return { title: "Imóvel", robots: { index: false } };
  const { tenant, property: p } = data;
  const h = await headers();
  const host = h.get("x-forwarded-host") || h.get("host") || "imobgrowthos.com.br";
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
  const host = h.get("x-forwarded-host") || h.get("host") || "imobgrowthos.com.br";
  const proto = host.startsWith("localhost") ? "http" : "https";
  const pageUrl = `${proto}://${host}${base}/${data.property.slug}`;
  const site = await fetchImobSite(slug);
  const similar = (site?.properties || [])
    .filter((x) => x.id !== data.property.id && x.status === "available" && x.photoUrls[0])
    .sort(
      (a, b) =>
        Number(b.purpose === data.property.purpose) - Number(a.purpose === data.property.purpose) ||
        Number(b.propertyType === data.property.propertyType) - Number(a.propertyType === data.property.propertyType),
    )
    .slice(0, 8);
  const p = data.property;
  return (
    <>
      <JsonLd
        data={{
          "@context": "https://schema.org",
          "@type": "RealEstateListing",
          name: p.title,
          url: pageUrl,
          description: p.description || undefined,
          image: p.photoUrls.slice(0, 8),
          datePosted: p.createdAt,
          offers: p.price
            ? {
                "@type": "Offer",
                price: p.price,
                priceCurrency: "BRL",
                businessFunction: p.purpose !== "sale" ? "http://purl.org/goodrelations/v1#LeaseOut" : undefined,
                availability: `https://schema.org/${p.status === "available" ? "InStock" : "SoldOut"}`,
              }
            : undefined,
          contentLocation: p.city
            ? {
                "@type": "Place",
                address: {
                  "@type": "PostalAddress",
                  addressLocality: p.city,
                  addressRegion: p.state || undefined,
                  addressCountry: "BR",
                },
              }
            : undefined,
        }}
      />
      <ImobPropertyView tenant={data.tenant} property={p} base={base} pageUrl={pageUrl} similar={similar} />
    </>
  );
}
