import type { Metadata, Viewport } from "next";
import { SiteErrorListener } from "@/components/imobgrowth/SiteErrorListener";
import { Providers } from "@/components/restaurante/Providers";

export const viewport: Viewport = { themeColor: "#0b0d12" };

export const metadata: Metadata = {
  title: "ChefGrowth · Painel do restaurante",
  manifest: "/app/manifest.webmanifest",
  icons: { apple: "/app/pwa-icon/192" },
  robots: { index: false, follow: false },
};

// No :root para valer também nos diálogos, desenhados fora da árvore.
const theme =
  ":root{--primary:#FF6B00;--primary-foreground:#fff;--ring:#FF6B00;--destructive:#ef4444;--destructive-foreground:#fff;--background:#0b0d12;--foreground:#eef1f6;--card:#14171f;--card-foreground:#eef1f6;--popover:#14171f;--popover-foreground:#eef1f6;--muted:#1d212b;--muted-foreground:#9aa3b2;--accent:#232834;--accent-foreground:#eef1f6;--secondary:#1d212b;--secondary-foreground:#eef1f6;--border:#272c38;--input:#272c38;color-scheme:dark}body{background:var(--background);color:var(--foreground)}";

// Favorito antigo do app (Flutter, hash routing), que saiu de /app para /garcom. "#/login" puro fica aqui.
const waiterRedirect = `(function(){try{var h=location.hash;if(h.indexOf('#/grillflow')===0){location.replace('/garcom'+h);}}catch(e){}})();`;

export default function RestauranteLayout({ children }: { children: React.ReactNode }) {
  return (
    <>
      <script dangerouslySetInnerHTML={{ __html: waiterRedirect }} />
      <style dangerouslySetInnerHTML={{ __html: theme }} />
      <SiteErrorListener source="grillflow" />
      <Providers>{children}</Providers>
    </>
  );
}
