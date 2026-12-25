import type { Metadata } from "next";
import { Providers } from "@/components/imobgrowth/app/Providers";
import { getBrand } from "@/lib/imob-app/brand";
import { themeCss } from "@/lib/imob-app/theme";

export async function generateMetadata(): Promise<Metadata> {
  const brand = await getBrand();
  return {
    title: brand.appName,
    manifest: "/painel/manifest.webmanifest",
    robots: { index: false, follow: false },
    ...(brand.logoUrl && { icons: { icon: brand.logoUrl, apple: brand.logoUrl } }),
  };
}

export default async function PainelLayout({ children }: { children: React.ReactNode }) {
  const brand = await getBrand();
  return (
    <>
      <style dangerouslySetInnerHTML={{ __html: themeCss(brand) }} />
      <Providers brand={brand}>{children}</Providers>
    </>
  );
}
