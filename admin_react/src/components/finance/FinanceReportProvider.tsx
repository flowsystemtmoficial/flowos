import { createContext, useContext, useState, type ReactNode } from "react";
import { useQuery } from "convex/react";
import type { FunctionReturnType } from "convex/server";
import { api } from "@convex/_generated/api";
import { getCurrentReferenceMonth } from "@/lib/referenceMonth";
import type { FinanceTab } from "@/lib/financeRoutes";

export type FinancialReport = NonNullable<
  FunctionReturnType<typeof api.payments.getFinancialReport>
>;

type FinanceReportContextValue = {
  referenceMonth: string;
  setReferenceMonth: (month: string) => void;
  report: FinancialReport | null | undefined;
  isLoading: boolean;
};

const FinanceReportContext = createContext<FinanceReportContextValue | undefined>(undefined);

type FinanceReportProviderProps = {
  token: string | null;
  activeTab: FinanceTab;
  children: ReactNode;
};

export function FinanceReportProvider({ token, activeTab, children }: FinanceReportProviderProps) {
  const defaultMonth = getCurrentReferenceMonth();
  const [referenceMonth, setReferenceMonth] = useState(defaultMonth);
  const loadReport = activeTab === "relatorio";

  const report = useQuery(
    api.payments.getFinancialReport,
    token && loadReport ? { token, referenceMonth, historyMonths: 12 } : "skip",
  );

  return (
    <FinanceReportContext.Provider
      value={{
        referenceMonth,
        setReferenceMonth,
        report,
        isLoading: loadReport && report === undefined,
      }}
    >
      {children}
    </FinanceReportContext.Provider>
  );
}

export function useFinanceReport() {
  const context = useContext(FinanceReportContext);
  if (context === undefined) {
    throw new Error("useFinanceReport deve ser usado dentro de FinanceReportProvider");
  }
  return context;
}

export function useFinanceReportOptional() {
  return useContext(FinanceReportContext);
}
