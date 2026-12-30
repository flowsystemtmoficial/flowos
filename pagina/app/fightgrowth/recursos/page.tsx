import type { Metadata, Viewport } from "next";
import { ResourcesPage } from "@/components/fightgrowth/ResourcesPage";
import { loadContent } from "@/components/fightgrowth/content";

const title = "Recursos · FightGrowth";
const description =
  "Alunos, presença, mensalidades, eventos, placar de luta, comercial no WhatsApp e app do aluno: veja o que o FightGrowth oferece.";

export const metadata: Metadata = {
  metadataBase: new URL("https://fightgrowth.fgaos.com.br"),
  title,
  description,
  applicationName: "FightGrowth",
  alternates: { canonical: "/recursos" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "FightGrowth", title, description, url: "/recursos" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#08090B" };

export default async function RecursosPage({ searchParams }: { searchParams: Promise<{ preview?: string }> }) {
  const { preview } = await searchParams;
  const content = await loadContent(preview === "1");
  return <ResourcesPage content={content} />;
}
