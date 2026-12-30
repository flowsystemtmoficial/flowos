import type { Metadata, Viewport } from "next";
import { HomePage } from "@/components/fightgrowth/HomePage";
import { loadContent } from "@/components/fightgrowth/content";

const title = "FightGrowth · A infraestrutura de IA da sua academia de luta";
const description =
  "Alunos, turmas, faixas, mensalidades, app com a sua marca e a Fight IA para academias de artes marciais.";

export const metadata: Metadata = {
  metadataBase: new URL("https://fightgrowth.fgaos.com.br"),
  title,
  description,
  applicationName: "FightGrowth",
  alternates: { canonical: "/" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "FightGrowth", title, description, url: "/" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#08090B" };

/**
 * O app FitFlow (hash routing) mora em /app. Este script roda antes da pintura e leva para lá os links
 * diretos (fightgrowth.fgaos.com.br/#/login) e o PWA já instalado (start_url "/").
 */
const appRedirect = `(function(){try{var h=location.hash;var pwa=window.matchMedia&&window.matchMedia('(display-mode: standalone)').matches;if((h&&h.indexOf('#/')===0)||pwa){location.replace('/app'+(h&&h.indexOf('#/')===0?h:'#/login'));}}catch(e){}})();`;

export default async function FightGrowthPage({ searchParams }: { searchParams: Promise<{ preview?: string }> }) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return (
    <>
      <script dangerouslySetInnerHTML={{ __html: appRedirect }} />
      <HomePage content={content} />
    </>
  );
}
