import { useMemo } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { FinanceTab } from "@/lib/financeRoutes";
import { useFinanceShellKpis } from "@/components/finance/useFinanceShellKpis";

function shouldLoadPlans(activeTab: FinanceTab) {
  return activeTab === "relatorio" || activeTab === "planos" || activeTab === "cupons";
}

function shouldLoadCoupons(activeTab: FinanceTab) {
  return activeTab === "relatorio" || activeTab === "cupons";
}

function shouldLoadBank(activeTab: FinanceTab) {
  return activeTab === "relatorio" || activeTab === "banco";
}

export function useFinanceOverview(token: string | null, activeTab: FinanceTab = "relatorio") {
  const kpis = useFinanceShellKpis(token, activeTab);

  const plans = useQuery(
    api.plans.getPlans,
    token && shouldLoadPlans(activeTab) ? { token } : "skip",
  );

  const coupons = useQuery(
    api.discountCoupons.listByCT,
    token && shouldLoadCoupons(activeTab) ? { token } : "skip",
  );

  const bankSettings = useQuery(
    api.ctBank.getCtPixSettings,
    token && shouldLoadBank(activeTab) ? { token } : "skip",
  );

  const extrasLoading =
    (shouldLoadPlans(activeTab) && plans === undefined) ||
    (shouldLoadCoupons(activeTab) && coupons === undefined) ||
    (shouldLoadBank(activeTab) && bankSettings === undefined);

  const activePlans = useMemo(() => (plans ?? []).filter((p) => p.active !== false), [plans]);

  const activeCoupons = useMemo(() => (coupons ?? []).filter((c) => c.active), [coupons]);

  const pixConfigured = Boolean(bankSettings?.hasDynamicPix || bankSettings?.pixKey?.trim());

  return {
    isLoading: kpis.isLoading || extrasLoading,
    shellLoading: kpis.shellLoading || extrasLoading,
    loadReport: kpis.loadReport,
    referenceMonth: kpis.referenceMonth,
    expectedRevenue: kpis.expectedRevenue,
    lateRevenue: kpis.lateRevenue,
    receivedRevenue: kpis.receivedRevenue,
    openRevenue: kpis.openRevenue,
    trendPercent: kpis.trendPercent,
    lateStudentsCount: kpis.lateStudentsCount,
    funnel: kpis.funnel,
    activePlansCount: activePlans.length,
    monthlyPlansCount: activePlans.filter((p) => p.type !== "daily").length,
    activeCouponsCount: activeCoupons.length,
    pixConfigured,
    hasDynamicPix: bankSettings?.hasDynamicPix ?? false,
  };
}
