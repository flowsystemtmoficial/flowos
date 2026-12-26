import type { Metadata, Viewport } from "next";
import { Providers } from "@/components/imobgrowth/app/Providers";
import { SiteErrorListener } from "@/components/imobgrowth/SiteErrorListener";
import { getAppLogo, getBrand, getPanelBase } from "@/lib/imob-app/brand";
import { THEME_BACKGROUND, themeCss } from "@/lib/imob-app/theme";

export async function generateViewport(): Promise<Viewport> {
  return { themeColor: THEME_BACKGROUND[(await getBrand()).themeMode] };
}

export async function generateMetadata(): Promise<Metadata> {
  const [brand, base] = await Promise.all([getBrand(), getPanelBase()]);
  const logo = await getAppLogo(brand);
  return {
    title: brand.appName,
    manifest: "/painel/manifest.webmanifest",
    robots: { index: false, follow: false },
    icons: { ...(logo && { icon: logo }), apple: `${base}/pwa-icon/192` },
  };
}

export default async function PainelLayout({ children }: { children: React.ReactNode }) {
  const brand = await getBrand();
  return (
    <>
      <style dangerouslySetInnerHTML={{ __html: themeCss(brand) }} />
      <SiteErrorListener source="imobgrowth_web" />
      <Providers brand={brand}>{children}</Providers>
    </>
  );
}
