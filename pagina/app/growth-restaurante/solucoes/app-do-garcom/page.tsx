import type { Metadata, Viewport } from "next";
import { SystemPage } from "@/components/growth-restaurante/SystemPage";
import { loadContent } from "@/components/growth-restaurante/content";

const title = "App do Garçom: comanda digital no celular · ChefGrowth";
const description =
  "Lance pedidos direto da mesa, sem papel e sem correria até o caixa. O garçom vê só as mesas.";

export const metadata: Metadata = {
  metadataBase: new URL("https://chefgrowth.fgaos.com.br"),
  title,
  description,
  applicationName: "ChefGrowth",
  alternates: { canonical: "/solucoes/app-do-garcom" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ChefGrowth", title, description, url: "/solucoes/app-do-garcom" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#0A0807" };

export default async function AppDoGarcomPage({
  searchParams,
}: {
  searchParams: Promise<{ preview?: string }>;
}) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return (
    <SystemPage
      content={content}
      system={content.solutions.garcom}
      topic="o App do Garçom"
      businessOptions={["Restaurante", "Churrascaria", "Bar", "Lanchonete", "Outro"]}
      mockups={["garcom", "salao", "pedido", "garcom"]}
    />
  );
}
