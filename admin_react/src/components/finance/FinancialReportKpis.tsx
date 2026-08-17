import { AlertCircle, DollarSign, Percent, Receipt, Target, TrendingUp, Users } from "lucide-react";
import { displayCurrency, displayPercent } from "@/lib/financialReportDisplay";

type Summary = {
  expectedRevenue: number;
  receivedRevenue: number;
  openRevenue: number;
  realizationRate: number;
  averageTicket: number;
  lateStudentsCount: number;
};

type Props = {
  summary: Summary;
  hideValues: boolean;
};

const cards = [
  {
    key: "expected",
    label: "Receita prevista",
    hint: "Mensalidades ativas",
    icon: Target,
    color: "text-orange-400",
    bg: "bg-orange-500/10 border-orange-500/20",
    getValue: (s: Summary) => s.expectedRevenue,
    format: "currency" as const,
  },
  {
    key: "received",
    label: "Total recebido",
    hint: "Todas as fontes",
    icon: DollarSign,
    color: "text-green-500",
    bg: "bg-green-500/10 border-green-500/20",
    getValue: (s: Summary) => s.receivedRevenue,
    format: "currency" as const,
  },
  {
    key: "open",
    label: "Em aberto",
    hint: "Pendente + atraso",
    icon: Receipt,
    color: "text-yellow-500",
    bg: "bg-yellow-500/10 border-yellow-500/20",
    getValue: (s: Summary) => s.openRevenue,
    format: "currency" as const,
  },
  {
    key: "realization",
    label: "Realização",
    hint: "Mensalidades / previsto",
    icon: Percent,
    color: "text-blue-400",
    bg: "bg-blue-500/10 border-blue-500/20",
    getValue: (s: Summary) => s.realizationRate,
    format: "percent" as const,
  },
  {
    key: "ticket",
    label: "Ticket médio",
    hint: "Por pagamento pago",
    icon: TrendingUp,
    color: "text-card-foreground",
    bg: "bg-muted/30 border-card-border",
    getValue: (s: Summary) => s.averageTicket,
    format: "currency" as const,
  },
  {
    key: "late",
    label: "Inadimplentes",
    hint: "Alunos ativos",
    icon: Users,
    color: "text-red-500",
    bg: "bg-red-500/10 border-red-500/20",
    getValue: (s: Summary) => s.lateStudentsCount,
    format: "count" as const,
  },
];

export function FinancialReportKpis({ summary, hideValues }: Props) {
  return (
    <div className="grid grid-cols-2 md:grid-cols-3 xl:grid-cols-6 gap-3">
      {cards.map((card) => {
        const Icon = card.icon;
        const raw = card.getValue(summary);
        const display =
          card.format === "currency"
            ? displayCurrency(raw, hideValues)
            : card.format === "percent"
              ? displayPercent(raw, hideValues)
              : hideValues
                ? "••"
                : String(raw);

        return (
          <div
            key={card.key}
            className="rounded-2xl border border-card-border p-3 sm:p-4 bg-card shadow-card card-accent-top"
          >
            <div className="flex items-center gap-2 mb-2">
              <div
                className={`w-7 h-7 rounded-lg flex items-center justify-center border shrink-0 ${card.bg}`}
              >
                <Icon className={`w-3.5 h-3.5 ${card.color}`} />
              </div>
              <p className="text-[9px] font-bold text-muted-foreground uppercase tracking-wider truncate">
                {card.label}
              </p>
            </div>
            <p className={`text-lg sm:text-xl font-black leading-none truncate ${card.color}`}>
              {display}
            </p>
            <p className="text-[9px] text-muted-foreground mt-1.5 truncate">{card.hint}</p>
          </div>
        );
      })}
    </div>
  );
}

export function FinancialReportFunnel({
  funnel,
  hideValues,
}: {
  funnel: {
    expected: number;
    pending: number;
    late: number;
    received: number;
  };
  hideValues: boolean;
}) {
  const steps = [
    { label: "Previsto", value: funnel.expected, color: "bg-orange-500" },
    { label: "Pendente", value: funnel.pending, color: "bg-yellow-500" },
    { label: "Em atraso", value: funnel.late, color: "bg-red-500" },
    { label: "Recebido", value: funnel.received, color: "bg-green-500" },
  ];
  const max = Math.max(...steps.map((s) => s.value), 1);

  return (
    <div className="rounded-2xl border border-card-border p-4 sm:p-5 bg-card shadow-card card-accent-top">
      <div className="flex items-center gap-2 mb-4">
        <div className="p-1.5 rounded-lg bg-orange-500/10 border border-orange-500/20">
          <AlertCircle className="w-3.5 h-3.5 text-orange-500" />
        </div>
        <h3 className="text-xs font-black text-card-foreground uppercase tracking-wider">
          Funil de caixa
        </h3>
      </div>
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
        {steps.map((step) => (
          <div key={step.label} className="space-y-2">
            <div className="flex justify-between items-baseline gap-2">
              <span className="text-[10px] font-bold text-muted-foreground uppercase">
                {step.label}
              </span>
              <span className="text-xs font-black text-card-foreground truncate">
                {displayCurrency(step.value, hideValues)}
              </span>
            </div>
            <div className="h-2 rounded-full bg-muted/40 overflow-hidden">
              <div
                className={`h-full rounded-full transition-all ${step.color}`}
                style={{ width: `${Math.max(4, (step.value / max) * 100)}%` }}
              />
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
