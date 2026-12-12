import { imobIcon } from "@/lib/imob-og";

export const size = { width: 256, height: 256 };
export const contentType = "image/png";

export default async function Icon({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  return imobIcon(slug, size.width);
}
