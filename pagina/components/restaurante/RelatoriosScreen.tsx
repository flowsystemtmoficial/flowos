"use client";

// Relatórios do restaurante, os mesmos cálculos do PDV.
import { useState } from "react";
import { Field, inputClass, Page, QueryState, Select } from "@/components/imobgrowth/app/ui";
import { dateTime, day, money, pct, qty, today } from "@/lib/restaurante/format";
import { cn } from "@/lib/utils";
import { Period, Stats, Table, Tabs, useGrill, type Range } from "./kit";

type Order = { id: string; number: string | number; soldAt: string | null; consumer: string; payment: string; originLabel: string; status: string; total: number };
type SalesPeriod = {
  orders: Order[];
  summary: { count: number; total: number; cancelledCount: number; cancelledTotal: number; serviceFees: number; discounts: number; ticketTable: number; ticketCounter: number };
};

function Sales({ range }: { range: Range }) {
  const q = useGrill<SalesPeriod>("grill:reports:salesPeriod", range);
  const s = q.data?.summary;
  return (
    <div className="space-y-3">
      <QueryState q={q} />
      {s && (
        <>
          <Stats items={[
            ["Vendido", money(s.total)], ["Vendas", s.count], ["Ticket médio", money(s.count ? s.total / s.count : 0)], ["Taxa de serviço", money(s.serviceFees)],
            ["Descontos", money(s.discounts)], ["Canceladas", `${s.cancelledCount} · ${money(s.cancelledTotal)}`], ["Ticket salão", money(s.ticketTable)], ["Ticket balcão", money(s.ticketCounter)],
          ]} />
          <Table rows={q.data!.orders.slice(0, 300)} empty="Sem vendas no período." columns={[
            { label: "Quando", render: (o) => (o.soldAt ? `${day(o.soldAt)} ${o.soldAt.slice(11, 16)}` : "—") },
            { label: "Venda", render: (o) => o.number },
            { label: "Origem", render: (o) => o.originLabel },
            { label: "Cliente", render: (o) => o.consumer },
            { label: "Pagamento", render: (o) => o.payment || "—" },
            { label: "Total", right: true, render: (o) => <span className={cn(o.status === "cancelled" && "text-muted-foreground line-through")}>{money(o.total)}</span> },
          ]} />
        </>
      )}
    </div>
  );
}

function Payments({ range }: { range: Range }) {
  const q = useGrill<{ rows: { method: string; count: number; total: number; percent: number }[]; salesCount: number; salesTotal: number }>("grill:reports:paymentsPeriod", range);
  return (
    <div className="space-y-3">
      <QueryState q={q} />
      {q.data && (
        <>
          <Stats items={[["Vendido", money(q.data.salesTotal)], ["Vendas", q.data.salesCount]]} />
          <Table rows={q.data.rows} empty="Sem recebimentos no período." columns={[
            { label: "Forma", render: (r) => r.method },
            { label: "Vendas", right: true, render: (r) => r.count },
            { label: "Recebido", right: true, render: (r) => money(r.total) },
            { label: "%", right: true, render: (r) => pct(r.percent) },
          ]} />
        </>
      )}
    </div>
  );
}

function SoldItems({ range }: { range: Range }) {
  const q = useGrill<{ items: { category: string; name: string; qty: number; revenue: number; percent: number }[]; totals: { qty: number; revenue: number } }>("grill:reports:soldItems", range);
  return (
    <div className="space-y-3">
      <QueryState q={q} />
      {q.data && (
        <>
          <Stats items={[["Itens vendidos", qty(q.data.totals.qty)], ["Faturamento", money(q.data.totals.revenue)]]} />
          <Table rows={q.data.items} empty="Sem itens no período." columns={[
            { label: "Item", render: (i) => i.name },
            { label: "Categoria", render: (i) => i.category || "—" },
            { label: "Qtd.", right: true, render: (i) => qty(i.qty) },
            { label: "Faturamento", right: true, render: (i) => money(i.revenue) },
            { label: "%", right: true, render: (i) => pct(i.percent) },
          ]} />
        </>
      )}
    </div>
  );
}

type MatrixRow = { key: string; label: string; values: number[]; total: number; kind?: string; parent?: string | null; isParent?: boolean };

/** Quadro mês a mês (fluxo de caixa e DRE). */
function Matrix({ months, rows }: { months: string[]; rows: MatrixRow[] }) {
  return (
    <div className="overflow-x-auto rounded-2xl border border-border bg-card">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b border-border text-xs text-muted-foreground">
            <th className="px-3 py-2.5 text-left font-medium">Linha</th>
            {months.map((m) => <th key={m} className="px-3 py-2.5 text-right font-medium">{m.split("-").reverse().join("/")}</th>)}
            <th className="px-3 py-2.5 text-right font-medium">Total</th>
          </tr>
        </thead>
        <tbody>
          {rows.map((r) => (
            <tr key={r.key} className={cn("border-b border-border last:border-0", (r.isParent || r.kind === "subtotal") && "font-semibold")}>
              <td className={cn("whitespace-nowrap px-3 py-2", r.parent && "pl-7 text-muted-foreground")}>{r.label}</td>
              {[...r.values, r.total].map((v, i) => <td key={i} className={cn("whitespace-nowrap px-3 py-2 text-right tabular-nums", v < 0 && "text-red-500")}>{money(v)}</td>)}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

const YEAR = Number(today().slice(0, 4));

function CashFlow() {
  const [year, setYear] = useState(YEAR);
  const [includeForecast, setForecast] = useState(false);
  const q = useGrill<{ months: string[]; rows: MatrixRow[] }>("grill:reports:cashFlow", { year, includeForecast });
  return (
    <div className="space-y-3">
      <div className="flex flex-wrap items-center gap-3">
        <Select className="max-w-32" value={year} onChange={(e) => setYear(Number(e.target.value))}
          options={Object.fromEntries([YEAR, YEAR - 1, YEAR - 2].map((y) => [y, String(y)]))} />
        <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={includeForecast} onChange={(e) => setForecast(e.target.checked)} />Incluir contas a pagar</label>
      </div>
      <QueryState q={q} />
      {q.data && <Matrix months={q.data.months} rows={q.data.rows} />}
    </div>
  );
}

function Dre() {
  const q = useGrill<{ months: string[]; rows: MatrixRow[] }>("grill:reports:dre", { months: 3 });
  return (
    <>
      <QueryState q={q} />
      {q.data && <Matrix months={q.data.months} rows={q.data.rows} />}
    </>
  );
}

type Month = { revenue: number; orders: number; ticket: number | null; cancelledCount: number; cancelledTotal: number; cmvPct: number | null; netProfit: number };

function MonthlyResult() {
  const [month, setMonth] = useState(today().slice(0, 7));
  const q = useGrill<{ partial: boolean; current: Month; previous: Month }>("grill:reports:monthlyResult", { month });
  const lines: [string, (m: Month) => string][] = [
    ["Faturamento", (m) => money(m.revenue)],
    ["Vendas", (m) => String(m.orders)],
    ["Ticket médio", (m) => (m.ticket === null ? "—" : money(m.ticket))],
    ["Canceladas", (m) => `${m.cancelledCount} · ${money(m.cancelledTotal)}`],
    ["CMV", (m) => pct(m.cmvPct)],
    ["Lucro líquido", (m) => money(m.netProfit)],
  ];
  return (
    <div className="space-y-3">
      <Field label="Mês"><input type="month" className={`${inputClass} max-w-48`} value={month} onChange={(e) => e.target.value && setMonth(e.target.value)} /></Field>
      <QueryState q={q} />
      {q.data && (
        <Table rows={lines} columns={[
          { label: "Indicador", render: ([label]) => label },
          { label: q.data.partial ? "Mês (parcial)" : "Mês", right: true, render: ([, f]) => f(q.data!.current) },
          { label: "Mês anterior", right: true, render: ([, f]) => f(q.data!.previous) },
        ]} />
      )}
    </div>
  );
}

function Registers({ range }: { range: Range }) {
  const q = useGrill<{ id: string; status: string; openedBy?: string; openedAt?: number; closedAt?: number; initialBalance: number; currentBalance: number; salesTotal: number; salesCount: number }[]>("grill:caixa:list", range);
  return (
    <>
      <QueryState q={q} />
      {q.data && (
        <Table rows={q.data} empty="Nenhum caixa no período." columns={[
          { label: "Operador", render: (c) => c.openedBy ?? "—" },
          { label: "Abertura", render: (c) => dateTime(c.openedAt) },
          { label: "Fechamento", render: (c) => (c.closedAt ? dateTime(c.closedAt) : "Aberto") },
          { label: "Fundo", right: true, render: (c) => money(c.initialBalance) },
          { label: "Vendas", right: true, render: (c) => `${c.salesCount} · ${money(c.salesTotal)}` },
          { label: "Saldo", right: true, render: (c) => money(c.currentBalance) },
        ]} />
      )}
    </>
  );
}

function Cancellations() {
  const q = useGrill<Record<string, unknown>[]>("grill:reports:cancellations");
  return (
    <>
      <QueryState q={q} />
      {q.data && (
        <Table rows={q.data} empty="Nenhum cancelamento." columns={[
          { label: "Quando", render: (c) => dateTime(c.createdAt as number) },
          { label: "Motivo", render: (c) => String(c.reason ?? "—") },
          { label: "Quem cancelou", render: (c) => String(c.cancelledBy ?? "—") },
          { label: "Valor", right: true, render: (c) => money(c.amount) },
        ]} />
      )}
    </>
  );
}

export default function RelatoriosScreen() {
  return (
    <Page title="Relatórios">
      <Tabs tabs={[
        { label: "Vendas", content: () => <Period>{(r) => <Sales range={r} />}</Period> },
        { label: "Pagamentos", content: () => <Period>{(r) => <Payments range={r} />}</Period> },
        { label: "Itens vendidos", content: () => <Period>{(r) => <SoldItems range={r} />}</Period> },
        { label: "Resultado do mês", content: () => <MonthlyResult /> },
        { label: "Fluxo de caixa", content: () => <CashFlow /> },
        { label: "DRE", content: () => <Dre /> },
        { label: "Caixas", content: () => <Period>{(r) => <Registers range={r} />}</Period> },
        { label: "Cancelamentos", content: () => <Cancellations /> },
      ]} />
    </Page>
  );
}
