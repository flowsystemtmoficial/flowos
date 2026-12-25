import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { Providers } from "@/components/imobgrowth/app/Providers";
import { DEFAULT_BRAND, getBrand } from "@/lib/imob-app/brand";
import { themeCss } from "@/lib/imob-app/theme";
import { fetchImobBrandLogo } from "@/lib/imobgrowth";

export async function generateMetadata(): Promise<Metadata> {
  // Logo salvo em Posicionamento › Marca; sem ele, o ícone padrão.
  const logo = await fetchImobBrandLogo();
  return {
    title: "ImobGrowth · Gestão",
    manifest: "/gestao/manifest.webmanifest",
    robots: { index: false, follow: false },
    icons: logo ? { icon: logo, apple: logo } : { icon: "/gestao/icon.svg" },
  };
}

/** Painel interno do ImobGrowth: não existe nos domínios de clientes. */
export default async function GestaoLayout({ children }: { children: React.ReactNode }) {
  if ((await getBrand()).slug) notFound();
  return (
    <>
      <style dangerouslySetInnerHTML={{ __html: themeCss(DEFAULT_BRAND) }} />
      <Providers brand={DEFAULT_BRAND} themeKey="imob_gestao_theme">{children}</Providers>
    </>
  );
}
