import type { Metadata, Viewport } from "next";
import { ReferralForm } from "@/components/imobgrowth/landing/ReferralForm";

// Link pessoal de indicação: não vai para o Google.
export const metadata: Metadata = {
  title: "Você foi indicado · ImobGrowth",
  description: "Seus imóveis com a sua marca, num link só para mandar no WhatsApp.",
  robots: { index: false, follow: false },
};

export const viewport: Viewport = { themeColor: "#070A14" };

export default async function Page({ params }: { params: Promise<{ codigo: string }> }) {
  const { codigo } = await params;
  return <ReferralForm code={decodeURIComponent(codigo)} />;
}
