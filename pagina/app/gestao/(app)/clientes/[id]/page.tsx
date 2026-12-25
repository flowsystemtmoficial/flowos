import { ClientDetailScreen } from "@/components/imobgrowth/gestao/ClientDetailScreen";

export default async function Page({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  return <ClientDetailScreen id={id} />;
}
