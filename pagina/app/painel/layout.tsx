import type { Metadata } from "next";
import { Providers } from "@/components/imobgrowth/app/Providers";
import { getBrand, type Brand } from "@/lib/imob-app/brand";

export async function generateMetadata(): Promise<Metadata> {
  const brand = await getBrand();
  return {
    title: brand.appName,
    manifest: "/painel/manifest.webmanifest",
    robots: { index: false, follow: false },
    ...(brand.logoUrl && { icons: { icon: brand.logoUrl, apple: brand.logoUrl } }),
  };
}

/** Texto legível sobre a cor da marca. */
function onColor(hex: string) {
  const [r, g, b] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.55 ? "#0B0F17" : "#FFFFFF";
}

const DARK = "--background:#0b0d12;--foreground:#eef1f6;--card:#14171f;--card-foreground:#eef1f6;--popover:#14171f;--popover-foreground:#eef1f6;--muted:#1d212b;--muted-foreground:#9aa3b2;--accent:#232834;--accent-foreground:#eef1f6;--secondary:#1d212b;--secondary-foreground:#eef1f6;--border:#272c38;--input:#272c38;color-scheme:dark;";
const LIGHT = "--background:#f6f7f9;--foreground:#111827;--card:#ffffff;--card-foreground:#111827;--popover:#ffffff;--popover-foreground:#111827;--muted:#eef0f4;--muted-foreground:#5b6473;--accent:#e9ecf2;--accent-foreground:#111827;--secondary:#eef0f4;--secondary-foreground:#111827;--border:#e1e4ea;--input:#e1e4ea;color-scheme:light;";

/** Variáveis no :root para valerem também nos diálogos (renderizados fora da árvore). Cores já validadas em brand.ts. */
function themeCss(b: Brand) {
  return [
    `:root{--primary:${b.primary};--primary-foreground:${onColor(b.primary)};--ring:${b.primary};--destructive:#ef4444;--destructive-foreground:#fff;${b.themeMode === "light" ? LIGHT : DARK}}`,
    `:root[data-imob-theme="dark"]{${DARK}}`,
    `:root[data-imob-theme="light"]{${LIGHT}}`,
    "body{background:var(--background);color:var(--foreground)}",
  ].join("");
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
