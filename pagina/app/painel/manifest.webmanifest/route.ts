import { getAppLogo, getBrand, getPanelBase } from "@/lib/imob-app/brand";
import { pwaManifestIcons } from "@/lib/imob-app/pwaIcon";
import { THEME_BACKGROUND } from "@/lib/imob-app/theme";

export async function GET() {
  const [brand, base] = await Promise.all([getBrand(), getPanelBase()]);
  return Response.json(
    {
      name: brand.appName,
      short_name: brand.appName.slice(0, 12),
      start_url: base,
      scope: base,
      display: "standalone",
      background_color: THEME_BACKGROUND[brand.themeMode],
      theme_color: THEME_BACKGROUND[brand.themeMode],
      icons: pwaManifestIcons(base, await getAppLogo(brand)),
    },
    { headers: { "Content-Type": "application/manifest+json" } },
  );
}
