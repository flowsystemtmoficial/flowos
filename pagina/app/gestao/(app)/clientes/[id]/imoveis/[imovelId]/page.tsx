import { notFound } from "next/navigation";
import { ClientProperties } from "@/components/gestao/ClientProperties";
import { serverProduct } from "@/lib/gestao/server-product";

export const metadata = { title: "Imóvel do cliente" };

export default async function Page({ params }: { params: Promise<{ id: string; imovelId: string }> }) {
  // Imóveis só existem no ImobGrowth.
  if ((await serverProduct()).id !== "imobgrowth") notFound();
  const { id, imovelId } = await params;
  return <ClientProperties clientId={id} propertyId={imovelId} />;
}
