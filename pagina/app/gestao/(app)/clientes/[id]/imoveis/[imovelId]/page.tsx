import { ClientProperties } from "@/components/imobgrowth/gestao/ClientProperties";

export const metadata = { title: "Imóvel do cliente · ImobGrowth" };

export default async function Page({ params }: { params: Promise<{ id: string; imovelId: string }> }) {
  const { id, imovelId } = await params;
  return <ClientProperties clientId={id} propertyId={imovelId} />;
}
