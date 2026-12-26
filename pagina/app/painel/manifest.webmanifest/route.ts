import { getBrand, getPanelBase } from "@/lib/imob-app/brand";

export async function GET() {
  const [brand, base] = await Promise.all([getBrand(), getPanelBase()]);
  return Response.json(
    {
      name: brand.appName,
      short_name: brand.appName.slice(0, 12),
      start_url: base,
      scope: base,
      display: "standalone",
      background_color: brand.secondary,
      theme_color: brand.primary,
      icons: brand.logoUrl ? [{ src: brand.logoUrl, sizes: "512x512", purpose: "any" }] : [],
    },
    { headers: { "Content-Type": "application/manifest+json" } },
  );
}
