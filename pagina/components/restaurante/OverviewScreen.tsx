"use client";

import Link from "next/link";
import { Card, Page, Pill, QueryState } from "@/components/imobgrowth/app/ui";
import { dateTime, money, today } from "@/lib/restaurante/format";
import { Stats, Table, useGrill } from "./kit";

type Table_ = { status?: string };
type Sales = { summary: { count: number; total: number; cancelledCount: number; ticketTable: number; serviceFees: number } };
type Caixa = { _id: string; openedBy?: string; openedAt?: number; currentBalance?: number | string };
type Payable = { description: string; remaining: number };

export default function OverviewScreen() {
  const now = today();
  const sales = useGrill<Sales>("grill:reports:salesPeriod", { from: now, to: now });
  const tables = useGrill<Table_[]>("grill:getTables");
  const open = useGrill<Caixa[]>("grill:caixa:listOpen");
  const overdue = useGrill<Payable[]>("grill:payables:list", { status: "vencido" });
  const s = sales.data?.summary;
  const busyTables = (tables.data ?? []).filter((t) => t.status && t.status !== "livre").length;

  return (
    <Page title="Visão geral" subtitle="Como está o restaurante hoje">
      <QueryState q={sales} />
      {s && (
        <Stats items={[
          ["Vendido hoje", money(s.total)],
          ["Vendas", s.count],
          ["Mesas ocupadas", `${busyTables} de ${tables.data?.length ?? 0}`],
          ["Taxa de serviço", money(s.serviceFees)],
        ]} />
      )}
      {!!s?.cancelledCount && <p className="text-sm text-muted-foreground">{s.cancelledCount} venda(s) cancelada(s) hoje.</p>}

      <h2 className="text-lg font-semibold">Caixas abertos</h2>
      <QueryState q={open} />
      {open.data && (
        <Table rows={open.data} empty="Nenhum caixa aberto." columns={[
          { label: "Operador", render: (c) => c.openedBy ?? "—" },
          { label: "Aberto em", render: (c) => dateTime(c.openedAt) },
          { label: "Saldo", right: true, render: (c) => money(c.currentBalance) },
        ]} />
      )}

      {!!overdue.data?.length && (
        <Card className="flex flex-wrap items-center justify-between gap-2">
          <p className="text-sm">
            <Pill color="#ef4444">Atenção</Pill> {overdue.data.length} conta(s) vencida(s), {money(overdue.data.reduce((a, p) => a + p.remaining, 0))}.
          </p>
          <Link href="/restaurante/financeiro" className="text-sm font-semibold text-primary">Ver contas</Link>
        </Card>
      )}
    </Page>
  );
}
