import { pwaManifestIcons } from "@/lib/imob-app/pwaIcon";
import { fetchImobBrandLogo } from "@/lib/imobgrowth";

export async function GET() {
  const logo = await fetchImobBrandLogo("growth_restaurante");
  return Response.json(
    {
      id: "/app",
      name: "ChefGrowth",
      short_name: "ChefGrowth",
      start_url: "/app",
      scope: "/app",
      display: "standalone",
      background_color: "#0b0d12",
      theme_color: "#0b0d12",
      icons: pwaManifestIcons("/app", logo),
    },
    { headers: { "Content-Type": "application/manifest+json" } },
  );
}
