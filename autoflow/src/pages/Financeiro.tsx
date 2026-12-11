import { Redirect, useRoute } from "wouter";
import { FinanceLayout } from "@/components/finance/FinanceLayout";
import { FinanceOverviewSection } from "@/components/finance/FinanceOverviewSection";
import { InstallmentsSection } from "@/components/finance/InstallmentsSection";
import { ContractsSection } from "@/components/finance/ContractsSection";
import { CashFlowSection } from "@/components/finance/CashFlowSection";
import { AgingSection } from "@/components/finance/AgingSection";
import { financeRoutes, isFinanceSection } from "@/lib/financeRoutes";

export default function Financeiro() {
  const [, params] = useRoute("/financeiro/:section");
  const sectionParam = params?.section ?? "";

  if (!sectionParam || !isFinanceSection(sectionParam)) {
    return <Redirect to={financeRoutes.visaoGeral} />;
  }

  return (
    <FinanceLayout activeSection={sectionParam}>
      {sectionParam === "visao-geral" && <FinanceOverviewSection />}
      {sectionParam === "parcelas" && <InstallmentsSection />}
      {sectionParam === "contratos" && <ContractsSection />}
      {sectionParam === "fluxo-caixa" && <CashFlowSection />}
      {sectionParam === "inadimplencia" && <AgingSection />}
    </FinanceLayout>
  );
}
