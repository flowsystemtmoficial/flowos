"use client";

import Link from "next/link";
import { Card, Page, Pill, QueryState } from "@/components/imobgrowth/app/ui";
import { money, thisMonth } from "@/lib/academia/format";
import { Stats, useFit } from "./kit";
import type { Late, Report } from "./FinanceiroScreen";

type Plan = { usage: { activeStudents: number; maxStudents: number | null } };

export default function OverviewScreen() {
  const report = useFit<Report>("payments:getFinancialReport", { referenceMonth: thisMonth(), historyMonths: 1 });
  const late = useFit<Late[]>("members:listLateWithPayments");
  const plan = useFit<Plan>("platformSubscription:getMyPlan");
  const lateTotal = (late.data ?? []).reduce((a, m) => a + m.latePayment.expectedAmount, 0);

  return (
    <Page title="Visão geral" subtitle="Como está a academia este mês">
      <QueryState q={report} />
      <QueryState q={late} />
      <QueryState q={plan} />
      {report.data && late.data && plan.data && (
        <Stats items={[
          ["Alunos ativos", plan.data.usage.activeStudents],
          ["Recebido no mês", money(report.data.summary.receivedRevenue)],
          ["Ticket médio", money(report.data.summary.averageTicket)],
          ["Em atraso", money(lateTotal)],
        ]} />
      )}
      {!!late.data?.length && (
        <Card className="flex flex-wrap items-center justify-between gap-2">
          <p className="text-sm">
            <Pill color="#E11D48">Atenção</Pill> {late.data.length} cobrança(s) atrasada(s), {money(lateTotal)}.
          </p>
          <Link href="/painel-academia/financeiro" className="text-sm font-semibold text-primary">Ver cobranças</Link>
        </Card>
      )}
    </Page>
  );
}
