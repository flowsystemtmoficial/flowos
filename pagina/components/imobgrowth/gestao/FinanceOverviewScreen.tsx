"use client";

import Link from "next/link";
import { useAln, INFRA_KEY } from "@/lib/imob-gestao/queries";
import { money } from "@/lib/imob-gestao/tenants";
import type { BuMetrics } from "@/lib/imob-gestao/types";
import { Btn, Card, Page, QueryState } from "../app/ui";
import { Kpi } from "./parts";

/** Margem de lucro mínima, em % do MRR. */
const MIN = 40;

export function FinanceOverviewScreen() {
  const q = useAln<BuMetrics>("getBuMetrics", { key: INFRA_KEY });
  return (
    <Page title="ImobGrowth · Financeiro" actions={<Btn variant="ghost" loading={q.isFetching} onClick={() => void q.refetch()}>Atualizar</Btn>}>
      <QueryState q={q} />
      {q.data && <Content k={q.data.kpis} />}
    </Page>
  );
}

function Content({ k }: { k: BuMetrics["kpis"] }) {
  const pct = k.margemPct;
  const [status, color] =
    pct == null ? ["Sem receita ainda", "#94A3B8"]
    : pct < 0 ? ["Prejuízo", "#EF4444"]
    : pct < MIN ? ["Abaixo do mínimo", "#F59E0B"]
    : ["Acima do mínimo", "#22C55E"];
  const factor = 1 - MIN / 100;
  const needed = k.custoMensal / factor;
  const maxCost = k.mrr * factor;
  const missing = needed - k.mrr;
  const slack = maxCost - k.custoMensal;
  // Tolerância de meio centavo: exatamente no mínimo não pode virar "falta R$ 0,00".
  const onTarget = missing < 0.005;
  const rows: [string, string, string, boolean][] = [
    ["MRR necessário", money(needed), onTarget ? "Receita suficiente para o custo atual" : `Faltam ${money(missing)} por mês`, onTarget],
    ["Custo mensal máximo", money(maxCost), slack > -0.005 ? `Folga de ${money(Math.abs(slack))} por mês` : `Cortar ${money(-slack)} por mês`, slack > -0.005],
  ];

  return (
    <>
      <Card className="space-y-2">
        <div className="text-xs text-muted-foreground">Margem de lucro atual</div>
        <div className="flex flex-wrap items-baseline gap-3" style={{ color }}>
          <span className="text-4xl font-extrabold">{pct == null ? "—" : `${pct.toFixed(1).replace(".", ",")}%`}</span>
          <span className="text-sm font-bold">{status}</span>
        </div>
        {/* Barra de 0 a 100%, com o marcador no mínimo. */}
        <div className="relative h-4">
          <div className="absolute inset-x-0 top-1 h-2 overflow-hidden rounded bg-muted">
            <div className="h-full" style={{ width: `${Math.min(100, Math.max(0, pct ?? 0))}%`, backgroundColor: color }} />
          </div>
          <div className="absolute inset-y-0 w-0.5 bg-foreground" style={{ left: `${MIN}%` }} />
        </div>
        <div className="text-xs text-muted-foreground">Mínimo: {MIN}% do MRR</div>
      </Card>
      <Card className="space-y-2">
        <h2 className="font-bold">Para {k.mrr > 0 && onTarget ? "se manter" : "chegar"} nos {MIN}%</h2>
        {rows.map(([label, value, detail, ok]) => (
          <div key={label} className="flex items-start justify-between gap-3">
            <div>
              <div className="text-sm">{label}</div>
              <div className={ok ? "text-xs text-emerald-500" : "text-xs text-amber-500"}>{detail}</div>
            </div>
            <div className="font-bold">{value}</div>
          </div>
        ))}
      </Card>
      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        <Kpi label="MRR" value={money(k.mrr)} />
        <Kpi label="Custo mensal" value={money(k.custoMensal)} />
        <Kpi label="Lucro mensal" value={money(k.margemMensal)} color={k.margemMensal < 0 ? "#EF4444" : "#22C55E"} />
        <Kpi label="Clientes pagantes" value={k.clientesAtivos} />
      </div>
      <Link href="/gestao/financeiro" className="text-sm text-primary">Ver custos</Link>
      <p className="text-xs text-muted-foreground">
        Margem = (MRR − custo mensal) ÷ MRR. Custo anual entra dividido por 12; custo único, investimentos e custo por cliente do nicho ficam fora.
      </p>
    </>
  );
}
