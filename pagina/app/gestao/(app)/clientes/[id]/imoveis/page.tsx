import { notFound } from "next/navigation";
import { ClientProperties } from "@/components/gestao/ClientProperties";
import { serverProduct } from "@/lib/gestao/server-product";

export const metadata = { title: "Imóveis do cliente" };

export default async function Page({ params }: { params: Promise<{ id: string }> }) {
  // Imóveis só existem no ImobGrowth.
  if ((await serverProduct()).id !== "imobgrowth") notFound();
  const { id } = await params;
  return <ClientProperties clientId={id} />;
}
