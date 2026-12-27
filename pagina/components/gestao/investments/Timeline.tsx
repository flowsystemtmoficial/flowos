"use client";

// Coluna lateral: gasto por mês e a situação do kit de campo.
import { motion } from "motion/react";
import { Boxes } from "lucide-react";
import Link from "next/link";
import { toNumber } from "@/lib/gestao/business";
import { money } from "@/lib/gestao/tenants";
import { Card } from "@/components/imobgrowth/app/ui";
import { monthlyFlow, type Investment, type Item, type Overview } from "./model";

export function Timeline({ list }: { list: Investment[] }) {
  const months = monthlyFlow(list);
  const top = Math.max(...months.map((m) => m.value), 1);

  return (
    <Card className="space-y-3 p-5">
      <div>
        <h2 className="text-lg font-black">Linha do tempo</h2>
        <p className="text-xs text-muted-foreground">Quanto entrou em campo nos últimos {months.length} meses.</p>
      </div>
      <div className="flex h-32 items-end gap-2">
        {months.map((m) => (
          <div key={m.key} title={`${money(m.value)} no mês · ${money(m.total)} acumulado`} className="flex h-full flex-1 flex-col items-center gap-1">
            <div className="flex w-full flex-1 items-end overflow-hidden rounded-md bg-muted/60">
              <motion.div className="w-full bg-primary" initial={{ height: 0 }} animate={{ height: `${(m.value / top) * 100}%` }} />
            </div>
            <span className="text-xs text-muted-foreground">{m.label}</span>
          </div>
        ))}
      </div>
      <div className="flex justify-between border-t border-border pt-2 text-sm">
        <span className="text-muted-foreground">Este mês</span>
        <b className="tabular-nums">{money(months[months.length - 1].value)}</b>
      </div>
    </Card>
  );
}

export function FieldKit({ items, summary }: { items: Item[]; summary: NonNullable<Overview["summary"]> }) {
  const kit = items.filter((i) => i.essencial !== false && toNumber(i.kitPorProduto) > 0);
  const capacity = (i: Item) => Math.floor(toNumber(i.quantidadeAtual) / toNumber(i.kitPorProduto));
  const bottleneck = [...kit].sort((a, b) => capacity(a) - capacity(b))[0];

  return (
    <Card className="space-y-3 p-5">
      <h2 className="flex items-center gap-2 text-lg font-black"><Boxes className="size-5 text-primary" /> Kit de campo</h2>
      {!bottleneck ? (
        <p className="text-sm text-muted-foreground">Nenhum insumo de kit cadastrado.</p>
      ) : (
        <>
          <div className="flex items-end gap-2">
            <span className="text-4xl font-black leading-none tabular-nums">{summary.kitsDisponiveis ?? 0}</span>
            <span className="text-sm text-muted-foreground">kit(s) prontos para entregar</span>
          </div>
          <dl className="space-y-1 text-sm">
            {([
              ["Gargalo", bottleneck.nome || "-"],
              ["Custo por kit", money(toNumber(summary.custoUnitarioKit))],
              ["Parado em estoque", money(toNumber(summary.valorEmEstoque))],
            ] as const).map(([label, value]) => (
              <div key={label} className="flex justify-between gap-3">
                <dt className="text-muted-foreground">{label}</dt>
                <dd className="truncate font-bold">{value}</dd>
              </div>
            ))}
          </dl>
        </>
      )}
      <Link href="/gestao/financeiro/estoque" className="text-sm font-semibold text-primary">Abrir Estoque</Link>
    </Card>
  );
}
