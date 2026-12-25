import { LayerScreen } from "@/components/imobgrowth/gestao/InfraScreens";

export const metadata = { title: "Camada · ImobGrowth" };

export default async function Page({ params }: { params: Promise<{ camada: string }> }) {
  const { camada } = await params;
  return <LayerScreen layerId={camada} />;
}
