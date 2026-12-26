import type { Metadata, Viewport } from "next";
import { notFound } from "next/navigation";
import { ImobContractView } from "@/components/imobgrowth/ImobContractView";
import { fetchImobContract } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string; token: string }> };

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { slug, token } = await params;
  const data = await fetchImobContract(slug, token);
  // Link secreto: fora dos buscadores e sem vazar o endereço como origem para outros sites.
  return {
    title: data ? `${data.title} · ${data.tenant.name}` : "Contrato",
    robots: { index: false, follow: false },
    referrer: "no-referrer",
  };
}

export async function generateViewport(): Promise<Viewport> {
  return { themeColor: "#070b14" };
}

export default async function ImobContractPage({ params }: Params) {
  const { slug, token } = await params;
  const data = await fetchImobContract(slug, token);
  if (!data) notFound();
  return <ImobContractView initial={data} token={token} />;
}
