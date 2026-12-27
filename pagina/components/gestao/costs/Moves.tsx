"use client";

// Até três alertas calculados a partir dos números da tela.
import { ArrowRight, Zap } from "lucide-react";
import Link from "next/link";
import { money } from "@/lib/gestao/tenants";
import { Card } from "@/components/imobgrowth/app/ui";
import { contribution, monthlyOf, type Cost, type Unit } from "./model";

type Move = { title: string; detail: string; href?: string; cta?: string };

function moves(costs: Cost[], monthly: number, unit: Unit | null): Move[] {
  const list: Move[] = [];
  const pricing = { href: "/gestao/precificacao", cta: "Ir para Precificação" };
  if (unit && contribution(unit) <= 0) {
    list.push({ title: "Cada cliente dá prejuízo", detail: `Ele paga ${money(unit.price)} e custa ${money(unit.variable)} por mês.`, ...pricing });
  }
  if (unit && unit.once > unit.setup) {
    list.push({ title: "A ativação sai do seu bolso", detail: `Custa ${money(unit.once)} e o setup cobra ${money(unit.setup)}.`, ...pricing });
  }
  const top = [...costs].sort((a, b) => monthlyOf(b) - monthlyOf(a))[0];
  if (top && monthly > 0 && monthlyOf(top) / monthly >= 0.4) {
    list.push({
      title: `${top.nome} é ${Math.round((monthlyOf(top) / monthly) * 100)}% da queima`,
      detail: `Trocar de plano ou dividir com mais um SaaS é o corte que mais pesa. Hoje custa ${money(monthlyOf(top) * 12)} em 12 meses.`,
    });
  }
  list.push({
    title: "Confira a margem real",
    detail: "A Visão geral compara o MRR de hoje com o custo fixo.",
    href: "/gestao/financeiro/visao-geral", cta: "Ver margem",
  });
  return list.slice(0, 3);
}

export function Moves({ costs, monthly, unit }: { costs: Cost[]; monthly: number; unit: Unit | null }) {
  return (
    <div className="grid gap-3 md:grid-cols-3">
      {moves(costs, monthly, unit).map((m) => (
        <Card key={m.title} className="space-y-1">
          <div className="flex items-center gap-2 text-sm font-bold"><Zap className="size-4 shrink-0 text-amber-400" /> {m.title}</div>
          <p className="text-xs text-muted-foreground">{m.detail}</p>
          {m.href && (
            <Link href={m.href} className="inline-flex items-center gap-1 pt-1 text-xs font-semibold text-primary">
              {m.cta} <ArrowRight className="size-3" />
            </Link>
          )}
        </Card>
      ))}
    </div>
  );
}
