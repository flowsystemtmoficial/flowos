import type { Metadata, Viewport } from "next";
import { notFound } from "next/navigation";
import { Providers } from "@/components/imobgrowth/app/Providers";
import { serverProduct } from "@/lib/gestao/server-product";
import { DEFAULT_BRAND, getBrand } from "@/lib/imob-app/brand";
import { THEME_BACKGROUND, themeCss } from "@/lib/imob-app/theme";
import { fetchImobBrandLogo } from "@/lib/imobgrowth";

export const viewport: Viewport = { themeColor: THEME_BACKGROUND.dark };

export async function generateMetadata(): Promise<Metadata> {
  const product = await serverProduct();
  // Logo salvo em Posicionamento › Marca; sem ele, o ícone padrão.
  const imob = product.id === "imobgrowth";
  const logo = await fetchImobBrandLogo(product.ecosystem);
  return {
    title: { default: `${product.name} · Gestão`, template: `%s · ${product.name}` },
    manifest: "/gestao/manifest.webmanifest",
    robots: { index: false, follow: false },
    icons: { icon: logo || (imob ? "/gestao/icon.svg" : "/gestao/pwa-icon/192"), apple: "/gestao/pwa-icon/192" },
  };
}

/** Painel interno dos produtos: não existe nos domínios de clientes. */
export default async function GestaoLayout({ children }: { children: React.ReactNode }) {
  if ((await getBrand()).slug) notFound();
  const product = await serverProduct();
  const logoUrl = (await fetchImobBrandLogo(product.ecosystem)) ?? "";
  const brand = { ...DEFAULT_BRAND, appName: product.name, primary: product.primary, logoUrl };
  return (
    <>
      <style dangerouslySetInnerHTML={{ __html: themeCss(brand) }} />
      <Providers brand={brand} themeKey="imob_gestao_theme">{children}</Providers>
    </>
  );
}
