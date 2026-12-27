"use client";

// Duas alavancas para os 40%: vender mais ou cortar custo (com os maiores alvos).
import { ArrowRight, Megaphone, Scissors } from "lucide-react";
import Link from "next/link";
import type { ReactNode } from "react";
import { money } from "@/lib/gestao/tenants";
import type { BuMetrics } from "@/lib/gestao/types";
import { Card } from "@/components/imobgrowth/app/ui";
import { categoryColor, idOf, monthlyOf, type Cost, type Unit } from "../costs/model";
import { clientsForMargin, clientsLabel, MIN, neededMrr } from "./model";

export function Levers({ k, unit, fixed, costs }: { k: BuMetrics["kpis"]; unit: Unit | null; fixed: number | null; costs: Cost[] }) {
  const gap = Math.max(0, neededMrr(k.custoMensal) - k.mrr);
  const need = unit && fixed != null ? clientsForMargin(fixed, unit) : null;
  const toSell = need == null ? 0 : Math.max(0, need - k.clientesAtivos);
  const slack = k.mrr * (1 - MIN / 100) - k.custoMensal;
  // Tolerância de meio centavo: exatamente no mínimo não vira "falta R$ 0,00".
  const onTarget = k.mrr > 0 && gap < 0.005;
  const targets = costs.map((c) => ({ c, value: monthlyOf(c) })).filter((t) => t.value > 0).sort((a, b) => b.value - a.value).slice(0, 3);

  return (
    <div className="grid gap-4 lg:grid-cols-2">
      <Lever icon={<Megaphone aria-hidden className="size-5" />} tone="text-emerald-500" name="Alavanca 1 · Vender"
        href="/gestao/prospeccao" cta="Atacar o CRM">
        <p className="text-3xl font-black tabular-nums">
          {onTarget ? "Meta batida" : toSell > 0 ? `+${clientsLabel(toSell)}` : `+${money(gap)}`}
        </p>
        <p className="text-sm text-muted-foreground">
          {onTarget ? "A receita já sustenta a margem. Cada venda nova reforça o caixa."
            : toSell > 0 ? `Somam ${money(toSell * unit!.price)} de MRR no plano ${unit!.planName}.`
            : k.custoMensal > 0 ? `de MRR por mês, para chegar a ${money(neededMrr(k.custoMensal))}.`
            : "Sem custo cadastrado: a primeira venda já entra com margem."}
        </p>
      </Lever>

      <Lever icon={<Scissors aria-hidden className="size-5" />} tone="text-amber-500" name="Alavanca 2 · Cortar"
        href="/gestao/financeiro" cta="Abrir custos">
        <p className="text-3xl font-black tabular-nums">
          {onTarget ? `Folga de ${money(Math.max(0, slack))}` : k.mrr > 0 ? `−${money(-slack)}` : "Sozinha não basta"}
        </p>
        <p className="text-sm text-muted-foreground">
          {onTarget ? "Quanto o custo mensal ainda pode subir sem furar o mínimo."
            : k.mrr > 0 ? `por mês, deixando o custo em no máximo ${money(k.mrr * (1 - MIN / 100))}.`
            : "Sem receita não há margem para proteger. Cortar só reduz a queima."}
        </p>
        {targets.length > 0 && (
          <ul className="space-y-1.5 border-t border-border pt-3">
            {targets.map(({ c, value }) => (
              <li key={idOf(c)} className="flex items-center gap-2 text-sm">
                <span aria-hidden className="size-2 shrink-0 rounded-full" style={{ background: categoryColor(c.categoria || "Outros") }} />
                <span className="min-w-0 flex-1 truncate">{c.nome || c.categoria || "Custo"}</span>
                <span className="font-bold tabular-nums">{money(value)}</span>
              </li>
            ))}
          </ul>
        )}
      </Lever>
    </div>
  );
}

function Lever({ icon, tone, name, href, cta, children }: {
  icon: ReactNode; tone: string; name: string; href: string; cta: string; children: ReactNode;
}) {
  return (
    <Card className="flex flex-col gap-3 p-5">
      <span className={`flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] ${tone}`}>{icon} {name}</span>
      {children}
      <Link href={href} className="mt-auto inline-flex items-center gap-1.5 text-sm font-semibold text-primary hover:underline">
        {cta} <ArrowRight aria-hidden className="size-4" />
      </Link>
    </Card>
  );
}
