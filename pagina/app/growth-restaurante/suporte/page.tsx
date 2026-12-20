import type { Metadata, Viewport } from "next";
import { SupportPage } from "@/components/growth-restaurante/SupportPage";
import { loadContent } from "@/components/growth-restaurante/content";

const title = "Suporte · ChefGrowth";
const description = "Central de ajuda da ChefGrowth: respostas sobre mesas, caixa, apps e assinatura, e canais para falar com a nossa equipe.";

export const metadata: Metadata = {
  metadataBase: new URL("https://chefgrowth.fgaos.com.br"),
  title,
  description,
  applicationName: "ChefGrowth",
  alternates: { canonical: "/suporte" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ChefGrowth", title, description, url: "/suporte" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#0A0807" };

export default async function SuportePage({ searchParams }: { searchParams: Promise<{ preview?: string }> }) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return <SupportPage content={content} />;
}
