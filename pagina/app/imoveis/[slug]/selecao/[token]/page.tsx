import type { Metadata, Viewport } from "next";
import { headers } from "next/headers";
import { notFound } from "next/navigation";
import { ImobSelectionView } from "@/components/imobgrowth/ImobSelectionView";
import { catalogBase, fetchImobSelection } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string; token: string }> };

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { slug, token } = await params;
  const data = await fetchImobSelection(slug, token);
  // Link secreto: fora dos buscadores e sem vazar o endereço como origem para outros sites.
  return {
    title: data ? `Imóveis selecionados para você · ${data.tenant.name}` : "Imóveis selecionados",
    description: data ? `Seleção preparada por ${data.tenant.name}.` : undefined,
    robots: { index: false, follow: false },
    referrer: "no-referrer",
  };
}

export async function generateViewport(): Promise<Viewport> {
  return { themeColor: "#070b14" };
}

export default async function ImobSelectionPage({ params }: Params) {
  const { slug, token } = await params;
  const data = await fetchImobSelection(slug, token);
  if (!data) notFound();
  const base = catalogBase(slug, (await headers()).get("x-imob-base"));
  return <ImobSelectionView data={data} token={token} base={base} />;
}
