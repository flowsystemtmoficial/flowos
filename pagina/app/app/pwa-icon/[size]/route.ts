import { pwaIcon } from "@/lib/imob-app/pwaIcon";
import { fetchImobBrandLogo } from "@/lib/imobgrowth";

export async function GET(_req: Request, { params }: { params: Promise<{ size: string }> }) {
  const [{ size }, logo] = await Promise.all([params, fetchImobBrandLogo("growth_restaurante")]);
  return pwaIcon(size, { logo, name: "ChefGrowth", primary: "#FF6B00" });
}
