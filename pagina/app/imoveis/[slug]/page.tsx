import type { Metadata } from "next";
import { headers } from "next/headers";
import { notFound } from "next/navigation";
import { ImobCatalog } from "@/components/imobgrowth/ImobCatalog";
import { catalogBase, fetchImobSite } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string }> };

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { slug } = await params;
  const data = await fetchImobSite(slug);
  if (!data) return { title: "Catálogo de imóveis" };
  const { tenant, properties } = data;
  const cover = properties.find((p) => p.featured && p.photoUrls[0])?.photoUrls[0] || properties[0]?.photoUrls[0];
  const description =
    tenant.about || `${properties.length} imóveis disponíveis${tenant.city ? ` em ${tenant.city}` : ""}. Veja fotos, valores e fale no WhatsApp.`;
  return {
    title: `${tenant.name} · Imóveis`,
    description,
    icons: tenant.logoUrl ? { icon: [{ url: tenant.logoUrl }], apple: [{ url: tenant.logoUrl }] } : undefined,
    openGraph: {
      title: `${tenant.name} · Catálogo de imóveis`,
      description,
      images: cover ? [cover] : tenant.logoUrl ? [tenant.logoUrl] : undefined,
    },
  };
}

export default async function ImobCatalogPage({ params }: Params) {
  const { slug } = await params;
  const data = await fetchImobSite(slug);
  if (!data) notFound();
  const base = catalogBase(slug, (await headers()).get("x-imob-base"));
  return <ImobCatalog tenant={data.tenant} properties={data.properties} base={base} />;
}
