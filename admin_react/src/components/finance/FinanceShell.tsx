import type { ReactNode } from "react";
import {
  BarChart3,
  Bell,
  CreditCard,
  DollarSign,
  Landmark,
  Receipt,
  Target,
  Ticket,
  Wallet,
} from "lucide-react";
import { cn, formatCurrency } from "@/lib/utils";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import { FINANCE_ROUTES, type FinanceTab } from "@/lib/financeRoutes";
import { FinanceTabBar } from "@/components/finance/FinanceTabBar";
import { useFinanceOverview } from "@/components/finance/useFinanceOverview";
import { FinancialReportFunnel } from "@/components/finance/FinancialReportKpis";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { ModuleShell } from "@/components/layout/ModuleShell";
import { Link } from "wouter";

interface FinanceShellProps {
  activeTab: FinanceTab;
  children: ReactNode;
}

interface PortalCardProps {
  href: string;
  active: boolean;
  title: string;
  value: string;
  subtitle: string;
  icon: typeof Wallet;
  accent?: "orange" | "green" | "yellow" | "red" | "blue" | "violet";
  pulse?: boolean;
  badges?: ReactNode;
  loading?: boolean;
}

const ACCENT_STYLES = {
  orange: {
    active: "border-orange-500/50 shadow-[0_0_24px_-4px_rgba(249,115,22,0.35)]",
    icon: "icon-gradient-orange border-orange-500/20 text-orange-500",
    value: "text-orange-400",
  },
  green: {
    active: "border-emerald-500/50 shadow-[0_0_24px_-4px_rgba(16,185,129,0.35)]",
    icon: "bg-emerald-500/10 border-emerald-500/20 text-emerald-400",
    value: "text-emerald-400",
  },
  yellow: {
    active: "border-yellow-500/50 shadow-[0_0_24px_-4px_rgba(234,179,8,0.3)]",
    icon: "bg-yellow-500/10 border-yellow-500/20 text-yellow-400",
    value: "text-yellow-400",
  },
  red: {
    active: "border-red-500/50 shadow-[0_0_24px_-4px_rgba(239,68,68,0.35)]",
    icon: "bg-red-500/10 border-red-500/20 text-red-400",
    value: "text-red-400",
  },
  blue: {
    active: "border-blue-500/50 shadow-[0_0_24px_-4px_rgba(59,130,246,0.35)]",
    icon: "bg-blue-500/10 border-blue-500/20 text-blue-400",
    value: "text-blue-400",
  },
  violet: {
    active: "border-violet-500/50 shadow-[0_0_24px_-4px_rgba(139,92,246,0.35)]",
    icon: "bg-violet-500/10 border-violet-500/20 text-violet-400",
    value: "text-violet-400",
  },
};

function PortalCard({
  href,
  active,
  title,
  value,
  subtitle,
  icon: Icon,
  accent = "orange",
  pulse,
  badges,
  loading,
}: PortalCardProps) {
  const styles = ACCENT_STYLES[accent];

  return (
    <Link href={href}>
      <div
        className={cn(
          "relative rounded-2xl border p-3 md:p-4 transition-all duration-300 cursor-pointer card-accent-top",
          "bg-card/60 hover:bg-card/80",
          active ? styles.active : "border-card-border hover:border-primary/25",
          pulse && !active && "animate-pulse border-red-500/30",
        )}
      >
        <div className="flex items-start justify-between gap-3">
          <div className="space-y-1 min-w-0">
            <p className="text-xs font-semibold uppercase tracking-wider text-muted-foreground">
              {title}
            </p>
            {loading ? (
              <Skeleton className="h-8 w-24" />
            ) : (
              <p className={cn("text-2xl font-bold tabular-nums truncate", styles.value)}>
                {value}
              </p>
            )}
            <p className="text-xs text-muted-foreground">{subtitle}</p>
            {badges && <div className="flex flex-wrap gap-1.5 pt-1.5">{badges}</div>}
          </div>
          <div
            className={cn(
              "p-2.5 rounded-xl border shrink-0",
              active ? styles.icon : "bg-muted/30 border-card-border",
            )}
          >
            <Icon className={cn("w-5 h-5", active ? styles.value : "text-muted-foreground")} />
          </div>
        </div>
      </div>
    </Link>
  );
}

function KpiRibbon({
  loading,
  reportLoading,
  expected,
  received,
  open,
  lateCount,
}: {
  loading: boolean;
  reportLoading?: boolean;
  expected: number;
  received: number;
  open: number;
  lateCount: number;
}) {
  const items = [
    {
      label: "Previsto",
      value: expected,
      color: "text-orange-400",
      icon: Target,
      itemLoading: loading,
    },
    {
      label: "Recebido",
      value: received,
      color: "text-emerald-400",
      icon: DollarSign,
      itemLoading: reportLoading ?? loading,
    },
    {
      label: "Em aberto",
      value: open,
      color: "text-yellow-400",
      icon: Receipt,
      itemLoading: reportLoading ?? loading,
    },
    {
      label: "Inadimplentes",
      value: lateCount,
      color: "text-red-400",
      icon: Bell,
      format: "count" as const,
      itemLoading: loading,
    },
  ];

  return (
    <div className="grid grid-cols-2 gap-2 md:flex md:gap-3 md:overflow-x-auto md:scrollbar-none md:pb-1 md:-mx-1 md:px-1">
      {items.map((item) => {
        const Icon = item.icon;
        return (
          <div
            key={item.label}
            className="min-w-0 rounded-xl border border-card-border bg-card/50 px-3 py-2.5 md:flex-shrink-0 md:min-w-[140px] md:px-4 md:py-3 card-accent-top"
          >
            <div className="flex items-center gap-2 mb-1">
              <Icon className={cn("w-3.5 h-3.5", item.color)} />
              <span className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground">
                {item.label}
              </span>
            </div>
            {item.itemLoading ? (
              <Skeleton className="h-6 w-20" />
            ) : (
              <p className={cn("text-base md:text-lg font-black tabular-nums", item.color)}>
                {item.format === "count" ? String(item.value) : formatCurrency(item.value)}
              </p>
            )}
          </div>
        );
      })}
    </div>
  );
}

export function FinanceShell({ activeTab, children }: FinanceShellProps) {
  const { token } = useAuth();
  const { myCT } = useCt();
  const overview = useFinanceOverview(token, activeTab);
  const ribbonLoading = overview.shellLoading;
  const reportLoading = overview.loadReport && overview.isLoading;

  const financeOverview = (
    <>
      <KpiRibbon
        loading={ribbonLoading}
        reportLoading={reportLoading}
        expected={overview.expectedRevenue}
        received={overview.receivedRevenue}
        open={overview.openRevenue}
        lateCount={overview.lateStudentsCount}
      />

      {overview.funnel && (
        <div className="hidden md:block">
          <FinancialReportFunnel funnel={overview.funnel} hideValues={false} />
        </div>
      )}

      <div className="hidden md:grid md:grid-cols-3 gap-3 md:gap-4">
        <PortalCard
          href={FINANCE_ROUTES.relatorio}
          active={activeTab === "relatorio"}
          title="Relatório"
          value={reportLoading ? "—" : formatCurrency(overview.receivedRevenue)}
          subtitle="recebido no mês"
          icon={BarChart3}
          accent="orange"
          loading={reportLoading}
        />
        <PortalCard
          href={FINANCE_ROUTES.inadimplentes}
          active={activeTab === "inadimplentes"}
          title="Inadimplentes"
          value={ribbonLoading ? "—" : String(overview.lateStudentsCount)}
          subtitle={ribbonLoading ? "" : formatCurrency(overview.lateRevenue) + " em atraso"}
          icon={Bell}
          accent="red"
          pulse={!ribbonLoading && overview.lateStudentsCount > 0}
          loading={ribbonLoading}
          badges={
            !ribbonLoading && overview.lateStudentsCount > 0 ? (
              <Badge className="bg-red-500/15 text-red-400 border-red-500/30 text-[10px]">
                Ação necessária
              </Badge>
            ) : undefined
          }
        />
        <PortalCard
          href={FINANCE_ROUTES.banco}
          active={activeTab === "banco"}
          title="Banco"
          value={overview.isLoading ? "—" : overview.pixConfigured ? "Pix ativo" : "Configurar"}
          subtitle={overview.hasDynamicPix ? "Pix dinâmico" : "dados do recebedor"}
          icon={Landmark}
          accent="blue"
          loading={overview.isLoading}
        />
        <PortalCard
          href={FINANCE_ROUTES.planos}
          active={activeTab === "planos"}
          title="Planos"
          value={overview.isLoading ? "—" : String(overview.activePlansCount)}
          subtitle={`${overview.monthlyPlansCount} mensais`}
          icon={CreditCard}
          accent="orange"
          loading={overview.isLoading}
        />
        <PortalCard
          href={FINANCE_ROUTES.cupons}
          active={activeTab === "cupons"}
          title="Cupons"
          value={overview.isLoading ? "—" : String(overview.activeCouponsCount)}
          subtitle="ativos na academia"
          icon={Ticket}
          accent="violet"
          loading={overview.isLoading}
        />
      </div>
    </>
  );

  return (
    <ModuleShell
      title="Financeiro"
      icon={Wallet}
      subtitle={
        myCT ? (
          <>
            Finanças de <span className="font-semibold text-foreground">{myCT.name}</span> —
            mensalidades, relatórios e cobranças em um só lugar.
          </>
        ) : (
          "Mensalidades, relatórios e cobranças em um só lugar."
        )
      }
      hideHeaderOnMobile
      className="[&_h1]:text-lg md:[&_h1]:text-2xl [&_h1]:gap-2"
      overview={financeOverview}
      activeTab={activeTab}
      contentClassName="pb-4 md:pb-0"
    >
      <div className="space-y-2 -mx-4 md:mx-0">
        <FinanceTabBar activeTab={activeTab} />
        {children}
      </div>
    </ModuleShell>
  );
}
