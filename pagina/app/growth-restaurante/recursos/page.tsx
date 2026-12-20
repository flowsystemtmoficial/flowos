import type { Metadata, Viewport } from "next";
import { ResourcesPage } from "@/components/growth-restaurante/ResourcesPage";
import { loadContent } from "@/components/growth-restaurante/content";

const title = "Recursos · ChefGrowth";
const description = "Mesas, comandas, caixa, financeiro, cardápio, equipe e apps do garçom e da gestão: veja tudo o que a ChefGrowth oferece.";

export const metadata: Metadata = {
  metadataBase: new URL("https://chefgrowth.fgaos.com.br"),
  title,
  description,
  applicationName: "ChefGrowth",
  alternates: { canonical: "/recursos" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ChefGrowth", title, description, url: "/recursos" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#0A0807" };

export default async function RecursosPage({ searchParams }: { searchParams: Promise<{ preview?: string }> }) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return <ResourcesPage content={content} />;
}
