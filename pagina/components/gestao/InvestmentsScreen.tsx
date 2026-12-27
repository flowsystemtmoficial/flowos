"use client";

// Financeiro › Investimentos: quanto está em campo, quando volta e o que foi comprado.
import { Plus } from "lucide-react";
import { MotionConfig } from "motion/react";
import { useState } from "react";
import { toNumber } from "@/lib/gestao/business";
import { Btn, Page, QueryState } from "@/components/imobgrowth/app/ui";
import { PurchaseWizard } from "./copilot/PurchaseWizard";
import { totals } from "./costs/model";
import { useCosts, useUnit } from "./costs/useUnit";
import { Arsenal } from "./investments/Arsenal";
import { Payback } from "./investments/Payback";
import { FieldKit, Timeline } from "./investments/Timeline";
import { Vault } from "./investments/Vault";
import { useInventory } from "./investments/model";
import { P } from "@/lib/gestao/product";

export function InvestmentsScreen() {
  const q = useInventory();
  const costs = useCosts();
  const { unit, missing, paying, plans, planId, setPlanId } = useUnit();
  const [buying, setBuying] = useState(false);

  const list = q.data?.investments ?? [];
  const summary = q.data?.summary ?? {};
  const total = toNumber(summary.totalInvestido);
  // Sem os custos carregados a conta sairia otimista (fixo zero).
  const fixed = costs.data ? totals(costs.data).monthly : null;

  return (
    <MotionConfig reducedMotion="user">
      <Page title={`${P.name} · Sala de Capital`} subtitle="Cada real investido, o que ele comprou e quando ele volta."
        actions={<Btn onClick={() => setBuying(true)}><Plus className="size-4" /> Nova compra</Btn>}>
        {buying && <div className="max-w-md"><PurchaseWizard onClose={() => setBuying(false)} /></div>}
        <QueryState q={q} />
        {q.data && (
          <>
            <Vault total={total} list={list} unit={unit} fixed={fixed} paying={paying} />
            <Payback capital={total} unit={unit} fixed={fixed} missing={missing} paying={paying} plans={plans} planId={planId} onPlan={setPlanId} />
            <div className="grid items-start gap-4 lg:grid-cols-[minmax(0,1fr)_20rem]">
              <Arsenal list={list} total={total} onNew={() => setBuying(true)} />
              <div className="space-y-4">
                <Timeline list={list} />
                <FieldKit items={q.data.items ?? []} summary={summary} />
              </div>
            </div>
          </>
        )}
      </Page>
    </MotionConfig>
  );
}
