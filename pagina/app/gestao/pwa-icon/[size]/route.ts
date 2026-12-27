import { serverProduct } from "@/lib/gestao/server-product";
import { pwaIcon } from "@/lib/imob-app/pwaIcon";
import { fetchImobBrandLogo } from "@/lib/imobgrowth";

export async function GET(_req: Request, { params }: { params: Promise<{ size: string }> }) {
  const [{ size }, product] = await Promise.all([params, serverProduct()]);
  const logo = product.id === "imobgrowth" ? await fetchImobBrandLogo() : null;
  return pwaIcon(size, { logo, name: product.name, primary: product.primary });
}
