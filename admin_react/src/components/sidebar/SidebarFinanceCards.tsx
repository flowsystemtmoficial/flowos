import { Link } from "wouter";
import { useAuth } from "@/hooks/use-auth";
import { formatCurrency } from "@/lib/utils";
import { FINANCE_ROUTES } from "@/lib/financeRoutes";
import { useAdminShell } from "@/providers/AdminShellProvider";
import { DollarSign, AlertCircle } from "lucide-react";

function FinanceCardSkeleton() {
  return (
    <div className="relative overflow-hidden rounded-xl border border-card-border p-2 bg-card shadow-card card-accent-top animate-pulse">
      <div className="flex items-center gap-2 mb-1">
        <div className="w-6 h-6 rounded-lg bg-muted/40 shrink-0" />
        <div className="h-2 w-20 rounded bg-muted/40" />
      </div>
      <div className="h-4 w-24 rounded bg-muted/50" />
    </div>
  );
}

export function SidebarFinanceCards() {
  const { user } = useAuth();
  const adminShell = useAdminShell();

  if (user?.role !== "admin") return null;

  const summary = adminShell.isLoading ? undefined : (adminShell.shell?.financeSummary ?? null);

  if (summary === undefined) {
    return (
      <div className="flex flex-col gap-1.5">
        <FinanceCardSkeleton />
        <FinanceCardSkeleton />
      </div>
    );
  }

  if (summary === null) return null;

  return (
    <div className="flex flex-col gap-1.5">
      <Link href={FINANCE_ROUTES.relatorio} className="block">
        <div className="relative overflow-hidden rounded-xl border border-card-border p-2 transition-all duration-200 cursor-pointer group flex flex-col justify-between bg-card shadow-card card-accent-top card-hover-glow">
          <div className="flex items-center gap-2 mb-1">
            <div className="w-6 h-6 rounded-lg flex items-center justify-center shrink-0 bg-orange-500/10">
              <DollarSign className="w-3 h-3 text-orange-400" />
            </div>
            <p className="text-[8px] font-bold text-muted-foreground uppercase tracking-widest truncate">
              Mensalidades previstas
            </p>
          </div>
          <p className="text-base font-black kpi-value text-card-foreground truncate leading-tight">
            {formatCurrency(summary.expectedRevenue)}
          </p>
        </div>
      </Link>

      <Link href={FINANCE_ROUTES.inadimplentes} className="block">
        <div className="relative overflow-hidden rounded-xl border border-red-500/25 p-2 cursor-pointer group transition-all flex flex-col justify-between bg-card shadow-card card-accent-top bg-linear-to-br from-red-500/5 to-transparent hover:-translate-y-px">
          <div className="flex items-center gap-2 min-w-0 mb-1">
            <div className="w-6 h-6 rounded-lg bg-red-500/10 flex items-center justify-center border border-red-500/20 shrink-0">
              <AlertCircle className="w-3 h-3 text-red-500" />
            </div>
            <p className="text-[8px] font-bold text-red-500 uppercase tracking-[0.05em] truncate">
              Valores em atraso
            </p>
          </div>
          <p className="text-base font-black text-red-500 tracking-tight truncate leading-tight">
            {formatCurrency(summary.lateRevenue)}
          </p>
        </div>
      </Link>
    </div>
  );
}
