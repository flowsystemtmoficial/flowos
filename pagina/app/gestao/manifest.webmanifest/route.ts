import { serverProduct } from "@/lib/gestao/server-product";
import { pwaManifestIcons } from "@/lib/imob-app/pwaIcon";
import { THEME_BACKGROUND } from "@/lib/imob-app/theme";
import { fetchImobBrandLogo } from "@/lib/imobgrowth";

export async function GET() {
  const product = await serverProduct();
  const logo = product.id === "imobgrowth" ? await fetchImobBrandLogo() : null;
  return Response.json(
    {
      name: `${product.name} Gestão`,
      short_name: product.name,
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
