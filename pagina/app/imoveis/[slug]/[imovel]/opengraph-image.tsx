import { imobOgCard } from "@/lib/imob-og";

export const size = { width: 1200, height: 630 };
export const contentType = "image/png";
export const alt = "Imóvel";

export default async function OgImage({ params }: { params: Promise<{ slug: string; imovel: string }> }) {
  const { slug, imovel } = await params;
  return imobOgCard(slug, imovel);
}
