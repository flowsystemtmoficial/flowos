import type { Metadata, Viewport } from "next";
import { SupportPage } from "@/components/fightgrowth/SupportPage";
import { loadContent } from "@/components/fightgrowth/content";

const title = "Suporte · FightGrowth";
const description =
  "Central de ajuda do FightGrowth: dúvidas sobre presença, mensalidades, eventos e placar, e canais para falar com a equipe.";

export const metadata: Metadata = {
  metadataBase: new URL("https://fightgrowth.fgaos.com.br"),
  title,
  description,
  applicationName: "FightGrowth",
  alternates: { canonical: "/suporte" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "FightGrowth", title, description, url: "/suporte" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#08090B" };

export default async function SuportePage({ searchParams }: { searchParams: Promise<{ preview?: string }> }) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return <SupportPage content={content} />;
}
