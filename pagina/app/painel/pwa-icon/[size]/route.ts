import { getAppLogo, getBrand } from "@/lib/imob-app/brand";
import { pwaIcon } from "@/lib/imob-app/pwaIcon";

export async function GET(_req: Request, { params }: { params: Promise<{ size: string }> }) {
  const [{ size }, brand] = await Promise.all([params, getBrand()]);
  return pwaIcon(size, { logo: await getAppLogo(brand), name: brand.appName, primary: brand.primary });
}
