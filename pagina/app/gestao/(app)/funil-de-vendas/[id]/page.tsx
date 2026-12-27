import { FunnelDetailScreen } from "@/components/gestao/FunnelDetailScreen";

export default async function Page({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  return <FunnelDetailScreen id={id} />;
}
