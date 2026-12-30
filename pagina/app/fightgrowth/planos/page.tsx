import type { Metadata, Viewport } from "next";
import { PricingPage } from "@/components/fightgrowth/PricingPage";
import { loadContent } from "@/components/fightgrowth/content";

const title = "Planos e preços · FightGrowth";
const description =
  "Proposta sob medida para academias de artes marciais: escolha o que precisa e fale com a nossa equipe.";

export const metadata: Metadata = {
  metadataBase: new URL("https://fightgrowth.fgaos.com.br"),
  title,
  description,
  applicationName: "FightGrowth",
  alternates: { canonical: "/planos" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "FightGrowth", title, description, url: "/planos" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#08090B" };

export default async function PlanosPage({ searchParams }: { searchParams: Promise<{ preview?: string }> }) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return <PricingPage content={content} />;
}
