import type { Metadata, Viewport } from "next";
import { notFound } from "next/navigation";
import { ImobFeature } from "@/components/imobgrowth/landing/ImobPages";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";
import { FEATURES, findFeature } from "@/components/imobgrowth/landing/features";

type Params = { params: Promise<{ slug: string }> };

export function generateStaticParams() {
  return FEATURES.map((f) => ({ slug: f.slug }));
}

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const feature = findFeature((await params).slug);
  if (!feature) return {};
  const url = `/recursos/${feature.slug}`;
  const title = `${feature.seoTitle} · ImobGrowth`;
  const { description } = feature;
  return {
    metadataBase: new URL(IMOB_SITE_URL),
    title,
    description,
    applicationName: "ImobGrowth",
    alternates: { canonical: url },
    openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url },
    twitter: { card: "summary_large_image", title, description },
  };
}

export const viewport: Viewport = { themeColor: "#070A14" };

export default async function Page({ params }: Params) {
  const { slug } = await params;
  if (!findFeature(slug)) notFound();
  // Só o slug atravessa para o componente cliente: o ícone é uma função e não serializa.
  return <ImobFeature slug={slug} />;
}
