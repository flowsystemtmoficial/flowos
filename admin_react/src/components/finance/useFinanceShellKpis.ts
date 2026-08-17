import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { getCurrentReferenceMonth } from "@/lib/referenceMonth";
import type { FinanceTab } from "@/lib/financeRoutes";
import { useAdminShellOptional } from "@/providers/AdminShellProvider";
import { useFinanceReportOptional } from "@/components/finance/FinanceReportProvider";

/** KPIs leves usados no header do FinanceShell (sempre carregados). */
export function useFinanceShellKpis(token: string | null, activeTab: FinanceTab = "relatorio") {
  const referenceMonth = getCurrentReferenceMonth();
  const loadReport = activeTab === "relatorio";
  const adminShell = useAdminShellOptional();
  const shell = adminShell?.shell;
  const shellPending = adminShell?.isLoading ?? false;
  const financeReport = useFinanceReportOptional();

  const sidebarSummary = useQuery(
    api.members.getSidebarFinanceSummary,
    token && !shell && !shellPending ? { token } : "skip",
  );

  const lateStats = useQuery(
    api.members.getLateStats,
    token && !shell && !shellPending ? { token } : "skip",
  );

  const report = financeReport?.report;

  const expectedRevenue =
    shell?.financeSummary.expectedRevenue ?? sidebarSummary?.expectedRevenue ?? 0;
  const lateRevenue = shell?.financeSummary.lateRevenue ?? sidebarSummary?.lateRevenue ?? 0;
  const lateStudentsCount = shell?.lateStats.lateStudentsCount ?? lateStats?.lateStudentsCount ?? 0;

  const financeKpisReady = shell != null || (!shellPending && sidebarSummary !== undefined);
  const lateKpisReady = shell != null || (!shellPending && lateStats !== undefined);
  const shellLoading = shellPending || !financeKpisReady || !lateKpisReady;

  const reportLoading =
    loadReport && (financeReport ? financeReport.isLoading : report === undefined);

  const isLoading = shellLoading || reportLoading;

  return {
    isLoading,
    shellLoading,
    loadReport,
    referenceMonth,
    expectedRevenue,
    lateRevenue,
    receivedRevenue: report?.summary.receivedRevenue ?? 0,
    openRevenue: report?.summary.openRevenue ?? 0,
    trendPercent: report?.trendPercent ?? 0,
    lateStudentsCount,
    funnel: report?.funnel ?? null,
  };
}
