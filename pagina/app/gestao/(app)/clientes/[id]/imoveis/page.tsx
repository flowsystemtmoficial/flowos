import { ClientProperties } from "@/components/imobgrowth/gestao/ClientProperties";

export const metadata = { title: "Imóveis do cliente · ImobGrowth" };

export default async function Page({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  return <ClientProperties clientId={id} />;
}
