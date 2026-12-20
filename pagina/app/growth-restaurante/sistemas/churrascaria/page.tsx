import type { Metadata, Viewport } from "next";
import { SystemPage } from "@/components/growth-restaurante/SystemPage";
import { loadContent } from "@/components/growth-restaurante/content";

const title = "Sistema para churrascaria · ChefGrowth";
const description =
  "Controle mesas, comandas, cozinha e faturamento da sua churrascaria num só sistema. Do rodízio ao delivery.";

export const metadata: Metadata = {
  metadataBase: new URL("https://chefgrowth.fgaos.com.br"),
  title,
  description,
  applicationName: "ChefGrowth",
  alternates: { canonical: "/sistemas/churrascaria" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ChefGrowth", title, description, url: "/sistemas/churrascaria" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#0A0807" };

export default async function ChurrascariaPage({
  searchParams,
}: {
  searchParams: Promise<{ preview?: string }>;
}) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return (
    <SystemPage
      content={content}
      system={content.systems.churrascaria}
      topic="a ChefGrowth para a minha churrascaria"
      businessOptions={["Churrascaria", "Rodízio", "Espetaria", "Steakhouse", "Outro"]}
      mockups={["salao", "pedido", "faturamento"]}
    />
  );
}
