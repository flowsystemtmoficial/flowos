import { StrategyScreen } from "@/components/imobgrowth/gestao/StrategyScreen";

export const metadata = { title: "Estratégia · ImobGrowth" };

export default async function Page({ params }: { params: Promise<{ tipo: string }> }) {
  const { tipo } = await params;
  return <StrategyScreen type={tipo} />;
}
