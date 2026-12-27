import { LayerScreen } from "@/components/gestao/InfraScreens";

export const metadata = { title: "Camada" };

export default async function Page({ params }: { params: Promise<{ camada: string }> }) {
  const { camada } = await params;
  return <LayerScreen layerId={camada} />;
}
