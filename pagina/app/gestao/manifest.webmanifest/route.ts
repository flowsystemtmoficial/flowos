import { pwaManifestIcons } from "@/lib/imob-app/pwaIcon";
import { THEME_BACKGROUND } from "@/lib/imob-app/theme";
import { fetchImobBrandLogo } from "@/lib/imobgrowth";

export async function GET() {
  const logo = await fetchImobBrandLogo();
  return Response.json(
    {
      name: "ImobGrowth Gestão",
      short_name: "ImobGrowth",
      start_url: "/gestao",
      scope: "/gestao",
      display: "standalone",
      background_color: THEME_BACKGROUND.dark,
      theme_color: THEME_BACKGROUND.dark,
      icons: pwaManifestIcons("/gestao", logo),
    },
    { headers: { "Content-Type": "application/manifest+json" } },
  );
}
