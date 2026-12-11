import type { Metadata } from "next";
import { headers } from "next/headers";
import { notFound } from "next/navigation";
import { ImobPropertyView } from "@/components/imobgrowth/ImobPropertyView";
import { catalogBase, fetchImobProperty, priceLabel } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string; imovel: string }> };

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { slug, imovel } = await params;
  const data = await fetchImobProperty(slug, imovel);
  if (!data) return { title: "Imóvel" };
  const { tenant, property: p } = data;
  const description = [priceLabel(p), [p.neighborhood, p.city].filter(Boolean).join(", "), p.description?.slice(0, 140)]
    .filter(Boolean)
    .join(" · ");
  return {
    title: `${p.title} · ${tenant.name}`,
    description,
    openGraph: {
      title: `${p.title} — ${priceLabel(p)}`,
      description,
      images: p.photoUrls[0] ? [p.photoUrls[0]] : undefined,
    },
  };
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
