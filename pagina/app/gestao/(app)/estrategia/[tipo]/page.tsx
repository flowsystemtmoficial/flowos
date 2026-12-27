import { StrategyScreen } from "@/components/gestao/StrategyScreen";

export const metadata = { title: "Estratégia" };

export default async function Page({ params }: { params: Promise<{ tipo: string }> }) {
  const { tipo } = await params;
  return <StrategyScreen type={tipo} />;
}
