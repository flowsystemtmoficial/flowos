import { imobIcon } from "@/lib/imob-og";

export const size = { width: 180, height: 180 };
export const contentType = "image/png";

export default async function AppleIcon({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  return imobIcon(slug, size.width);
}
