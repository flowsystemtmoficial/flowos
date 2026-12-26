import { DEFAULT_BRAND } from "@/lib/imob-app/brand";
import { pwaIcon } from "@/lib/imob-app/pwaIcon";
import { fetchImobBrandLogo } from "@/lib/imobgrowth";

export async function GET(_req: Request, { params }: { params: Promise<{ size: string }> }) {
  const [{ size }, logo] = await Promise.all([params, fetchImobBrandLogo()]);
  return pwaIcon(size, { logo, name: DEFAULT_BRAND.appName, primary: DEFAULT_BRAND.primary });
}
