import type { Metadata, Viewport } from "next";
import { SystemPage } from "@/components/growth-restaurante/SystemPage";
import { loadContent } from "@/components/growth-restaurante/content";

const title = "Painel de Gestão para restaurantes · ChefGrowth";
const description =
  "Painel web do dono: financeiro, relatórios, estoque, cardápio, equipe e loja do seu restaurante.";

export const metadata: Metadata = {
  metadataBase: new URL("https://chefgrowth.fgaos.com.br"),
  title,
  description,
  applicationName: "ChefGrowth",
  alternates: { canonical: "/solucoes/app-de-gestao" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ChefGrowth", title, description, url: "/solucoes/app-de-gestao" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#0A0807" };

export default async function AppDeGestaoPage({
  searchParams,
}: {
  searchParams: Promise<{ preview?: string }>;
}) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return (
    <SystemPage
      content={content}
      system={content.solutions.gestao}
      topic="o Painel de Gestão"
      businessOptions={["Restaurante", "Churrascaria", "Bar", "Lanchonete", "Outro"]}
      mockups={["gestao", "caixa", "faturamento", "caixa"]}
    />
  );
}
