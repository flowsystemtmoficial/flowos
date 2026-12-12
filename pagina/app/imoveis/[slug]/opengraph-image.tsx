import { imobOgCard } from "@/lib/imob-og";

export const size = { width: 1200, height: 630 };
export const contentType = "image/png";
export const alt = "Catálogo de imóveis";

export default async function OgImage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  return imobOgCard(slug);
}
