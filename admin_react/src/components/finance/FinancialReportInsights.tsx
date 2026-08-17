import { Lightbulb } from "lucide-react";

export function FinancialReportInsights({ insights }: { insights: string[] }) {
  if (!insights.length) return null;

  return (
    <div className="rounded-2xl border border-card-border p-4 sm:p-5 bg-card shadow-card card-accent-top">
      <div className="flex items-center gap-2 mb-4">
        <div className="p-1.5 rounded-lg bg-amber-500/10 border border-amber-500/20">
          <Lightbulb className="w-3.5 h-3.5 text-amber-500" />
        </div>
        <h3 className="text-xs font-black text-card-foreground uppercase tracking-wider">
          Insights do mês
        </h3>
      </div>
      <ul className="space-y-3">
        {insights.map((text, i) => (
          <li
            key={i}
            className="text-sm text-muted-foreground leading-relaxed pl-3 border-l-2 border-amber-500/40"
          >
            {text}
          </li>
        ))}
      </ul>
    </div>
  );
}
