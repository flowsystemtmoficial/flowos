import type { Metadata, Viewport } from "next";
import { PricingPage } from "@/components/growth-restaurante/PricingPage";
import { loadContent } from "@/components/growth-restaurante/content";

const title = "Planos e preços · ChefGrowth";
export async function generateMetadata(): Promise<Metadata> {
  // O texto do preço já vem com o publicado.
  const { heroNote } = (await loadContent(false)).home;
  const description = `${heroNote}. Mesas, comandas, caixa, financeiro, relatórios e apps para o seu restaurante.`;
  return {
    metadataBase: new URL("https://chefgrowth.fgaos.com.br"),
    title,
    description,
    applicationName: "ChefGrowth",
    alternates: { canonical: "/planos" },
    openGraph: { type: "website", locale: "pt_BR", siteName: "ChefGrowth", title, description, url: "/planos" },
    twitter: { card: "summary_large_image", title, description },
  };
}

export const viewport: Viewport = { themeColor: "#0A0807" };

export default async function PlanosPage({ searchParams }: { searchParams: Promise<{ preview?: string }> }) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return <PricingPage content={content} />;
}
