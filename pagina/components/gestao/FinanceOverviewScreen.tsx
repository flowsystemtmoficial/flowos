"use client";

// Financeiro › Visão geral ("Rota dos 40%"): onde a operação está, o que falta e qual alavanca puxar.
import { MotionConfig } from "motion/react";
import { INFRA_KEY, useAln } from "@/lib/gestao/queries";
import type { BuMetrics } from "@/lib/gestao/types";
import { toNumber } from "@/lib/gestao/business";
import { Btn, Page, QueryState } from "@/components/imobgrowth/app/ui";
import { totals } from "./costs/model";
import { useCosts, useUnit } from "./costs/useUnit";
import { Campaign } from "./finance/Campaign";
import { Fronts, History } from "./finance/Fronts";
import { Hero } from "./finance/Hero";
import { Levers } from "./finance/Levers";
import { MIN } from "./finance/model";
import { useInventory } from "./investments/model";
import { P } from "@/lib/gestao/product";

export function FinanceOverviewScreen() {
  const q = useAln<BuMetrics>("getBuMetrics", { key: INFRA_KEY });
  const costs = useCosts();
  const inventory = useInventory();
  const { unit, missing, plans, planId, setPlanId } = useUnit();

  // Sem os custos carregados a projeção sairia otimista (fixo zero).
  const fixed = costs.data ? totals(costs.data).monthly : null;
  const capital = toNumber(inventory.data?.summary?.totalInvestido);
  const k = q.data?.kpis;

  const refresh = () => void Promise.all([q.refetch(), costs.refetch(), inventory.refetch()]);

  return (
    <MotionConfig reducedMotion="user">
      <Page title={`${P.name} · Financeiro`} subtitle={`Rota dos ${MIN}%: onde a operação está e o que falta.`}
        actions={<Btn variant="ghost" loading={q.isFetching} onClick={refresh}>Atualizar</Btn>}>
        <QueryState q={q} />
        {k && (
          <>
            <Hero k={k} unit={unit} fixed={fixed} />
            <Campaign unit={unit} missing={missing} fixed={fixed} capital={capital} paying={k.clientesAtivos}
              plans={plans} planId={planId} onPlan={setPlanId} />
            <Levers k={k} unit={unit} fixed={fixed} costs={costs.data ?? []} />
            <Fronts fixed={fixed} unit={unit} summary={inventory.data?.summary} />
            {(q.data?.historico?.length ?? 0) >= 2 && <History points={q.data!.historico!} />}
            <p className="text-xs text-muted-foreground">
              Margem de hoje = (MRR − custo mensal) ÷ MRR; custo anual entra dividido por 12, único e investimentos ficam fora.
              As projeções por cliente (mapa de campanha) somam também o custo por cliente do nicho.
            </p>
          </>
        )}
      </Page>
    </MotionConfig>
  );
}
