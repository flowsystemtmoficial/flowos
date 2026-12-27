"use client";

// Operação (fichas clicáveis) e economia: caixa realizado dos últimos 6 meses.
import Link from "next/link";
import { Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import type { BuMetrics } from "@/lib/gestao/types";
import { cn } from "@/lib/utils";
import { Card } from "@/components/imobgrowth/app/ui";
import { brl, month } from "./rules";

function Tile({ label, value, hint, href, alert }: { label: string; value: number; hint?: string; href?: string; alert?: boolean }) {
  const box = cn("block rounded-2xl border bg-card p-4", alert ? "border-red-500/40" : "border-border", href && "transition hover:-translate-y-0.5 hover:border-primary motion-reduce:transform-none");
  const body = (
    <>
      <span className="block text-xs text-muted-foreground">{label}</span>
      <span className={cn("mt-1 block text-3xl font-black tabular-nums", alert && "text-red-500")}>{value}</span>
      {hint && <span className="block text-xs text-muted-foreground">{hint}</span>}
    </>
  );
  return href ? <Link href={href} className={box}>{body}</Link> : <div className={box}>{body}</div>;
}

export function Tiles({ k }: { k: BuMetrics["kpis"] }) {
  return (
    <div className="grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-5">
      <Tile label="Clientes ativos" value={k.clientesAtivos} hint={`de ${k.clientesTotal} cadastrados`} href="/gestao/clientes" />
      {k.emTeste !== null && <Tile label="Em teste" value={k.emTeste} href="/gestao/clientes" />}
      <Tile label="Inadimplentes" value={k.inadimplentes} href="/gestao/clientes" alert={k.inadimplentes > 0} />
      {k.leads30d !== null && <Tile label="Leads (30 dias)" value={k.leads30d} />}
      <Tile label="Tarefas abertas" value={k.tarefasAbertas} hint={k.tarefasAtrasadas > 0 ? `${k.tarefasAtrasadas} atrasadas` : "nenhuma atrasada"} href="/gestao/tarefas" alert={k.tarefasAtrasadas > 0} />
    </div>
  );
}

export function Economy({ rows, note }: { rows: BuMetrics["dre"]; note: string }) {
  const empty = rows.every((r) => !r.receita && !r.custo);
  const data = rows.map((r) => ({ mes: month(r.mes), Receita: r.receita, Custo: r.custo }));
  return (
    <Card className="space-y-4 p-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="font-bold">Caixa realizado · 6 meses</h2>
        <Link href="/gestao/financeiro/visao-geral" className="text-sm font-semibold text-primary hover:underline">Abrir financeiro</Link>
      </div>

      {empty ? (
        <p className="rounded-xl border border-dashed border-border p-6 text-center text-sm text-muted-foreground">
          Nenhuma entrada ou saída realizada nos últimos 6 meses.
        </p>
      ) : (
        <div className="h-52" role="img" aria-label="Receita e custo realizados por mês; valores na tabela abaixo">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart data={data} margin={{ top: 8, right: 8, left: 0, bottom: 0 }}>
              <CartesianGrid vertical={false} stroke="var(--border)" />
              <XAxis dataKey="mes" tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "var(--muted-foreground)" }} />
              <YAxis width={56} tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "var(--muted-foreground)" }} tickFormatter={(v: number) => v.toLocaleString("pt-BR", { notation: "compact" })} />
              <Tooltip formatter={(v) => brl(Number(v))} cursor={{ fill: "var(--muted)" }} contentStyle={{ background: "var(--card)", border: "1px solid var(--border)", borderRadius: 8, fontSize: 12 }} />
              <Bar dataKey="Receita" fill="#10b981" radius={[4, 4, 0, 0]} maxBarSize={28} />
              <Bar dataKey="Custo" fill="#f59e0b" radius={[4, 4, 0, 0]} maxBarSize={28} />
            </BarChart>
          </ResponsiveContainer>
        </div>
      )}

      <details>
        <summary className="cursor-pointer text-sm text-muted-foreground hover:text-foreground">Ver tabela</summary>
        <div className="mt-2 overflow-x-auto">
          <table className="w-full text-right text-sm tabular-nums">
            <thead className="text-xs text-muted-foreground">
              <tr className="border-b border-border">
                <th className="pb-2 text-left font-normal">Mês</th>
                <th className="pb-2 font-normal">Receita</th>
                <th className="pb-2 font-normal">Custo</th>
                <th className="pb-2 font-normal">Resultado</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((r) => (
                <tr key={r.mes}>
                  <td className="py-1.5 text-left">{month(r.mes)}</td>
                  <td>{brl(r.receita)}</td>
                  <td>{brl(r.custo)}</td>
                  <td className={cn("font-bold", r.resultado < 0 ? "text-red-500" : r.resultado > 0 ? "text-emerald-500" : "text-muted-foreground")}>{brl(r.resultado)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </details>
      <p className="text-xs text-muted-foreground">{note}</p>
    </Card>
  );
}
