import type { Metadata, Viewport } from "next";
import { GrowthSite } from "@/components/growth-restaurante/GrowthSite";
import { loadContent } from "@/components/growth-restaurante/content";

const title = "ChefGrowth · A infraestrutura de IA do seu restaurante";
const description =
  "Dados, inteligência, orquestração, interface e governança conectados: PDV, app do garçom e painel do dono numa só operação.";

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

/**
 * O app do garçom (GrillFlow, hash routing) mora em /garcom. Este script roda antes da pintura e leva para
 * lá os links antigos (chefgrowth.fgaos.com.br/#/login) e o PWA já instalado (start_url "/").
 */
const appRedirect = `(function(){try{var h=location.hash;var pwa=window.matchMedia&&window.matchMedia('(display-mode: standalone)').matches;if((h&&h.indexOf('#/')===0)||pwa){location.replace('/garcom'+(h&&h.indexOf('#/')===0?h:'#/login'));}}catch(e){}})();`;

export default async function GrowthRestaurantePage({
  searchParams,
}: {
  searchParams: Promise<{ preview?: string }>;
}) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return (
    <>
      <script dangerouslySetInnerHTML={{ __html: appRedirect }} />
      <GrowthSite content={content} />
    </>
  );
}
