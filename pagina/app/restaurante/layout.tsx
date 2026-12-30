import type { Metadata, Viewport } from "next";
import { Providers } from "@/components/restaurante/Providers";

export const viewport: Viewport = { themeColor: "#0b0d12" };

export const metadata: Metadata = {
  title: "ChefGrowth · Painel do restaurante",
  robots: { index: false, follow: false },
};

// No :root para valer também nos diálogos, desenhados fora da árvore.
const theme =
  ":root{--primary:#FF6B00;--primary-foreground:#fff;--ring:#FF6B00;--destructive:#ef4444;--destructive-foreground:#fff;--background:#0b0d12;--foreground:#eef1f6;--card:#14171f;--card-foreground:#eef1f6;--popover:#14171f;--popover-foreground:#eef1f6;--muted:#1d212b;--muted-foreground:#9aa3b2;--accent:#232834;--accent-foreground:#eef1f6;--secondary:#1d212b;--secondary-foreground:#eef1f6;--border:#272c38;--input:#272c38;color-scheme:dark}body{background:var(--background);color:var(--foreground)}";

export default function RestauranteLayout({ children }: { children: React.ReactNode }) {
  return (
    <>
      <style dangerouslySetInnerHTML={{ __html: theme }} />
      <Providers>{children}</Providers>
    </>
  );
}
