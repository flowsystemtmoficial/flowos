import type { Metadata, Viewport } from "next";
import { GrowthSite } from "@/components/growth-restaurante/GrowthSite";
import { loadContent } from "@/components/growth-restaurante/content";

const title = "ChefGrowth · A infraestrutura de IA do seu restaurante";
const description =
  "Dados, inteligência, orquestração, interface e governança conectados: app, PDV e cozinha numa só operação.";

export const metadata: Metadata = {
  metadataBase: new URL("https://chefgrowth.fgaos.com.br"),
  title,
  description,
  applicationName: "ChefGrowth",
  alternates: { canonical: "/" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ChefGrowth", title, description, url: "/" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#0A0807" };

export default async function GrowthRestaurantePage({
  searchParams,
}: {
  searchParams: Promise<{ preview?: string }>;
}) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return <GrowthSite content={content} />;
}
