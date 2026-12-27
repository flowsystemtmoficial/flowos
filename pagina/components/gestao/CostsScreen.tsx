"use client";

// Financeiro › Custos: quantos clientes pagam a estrutura, quanto sobra por cliente e para onde vai o dinheiro.
import { useQuery } from "@tanstack/react-query";
import { MotionConfig } from "motion/react";
import { useState } from "react";
import { query } from "@/lib/imob-app/api";
import { Card, Page, QueryState } from "@/components/imobgrowth/app/ui";
import { CostModal, type Domain } from "./costs/CostModal";
import { Ledger } from "./costs/Ledger";
import { Moves } from "./costs/Moves";
import { Simulator } from "./costs/Simulator";
import { Survival } from "./costs/Survival";
import { UnitEconomics } from "./costs/UnitEconomics";
import { totals, type Cost } from "./costs/model";
import { useCosts, useUnit } from "./costs/useUnit";
import { INFRA_KEY } from "@/lib/gestao/queries";
import { P } from "@/lib/gestao/product";

export { CATEGORIES, SAAS } from "./costs/model";

export function CostsScreen() {
  const q = useCosts();
  const domains = useQuery({
    queryKey: ["operacao:listDomains"],
    queryFn: async () => (await query<Domain[]>("operacao:listDomains")) ?? [],
  });
  const { unit, missing, niche, ws, paying, plans, planId, setPlanId } = useUnit();
  const [editing, setEditing] = useState<Cost | null>(null);

  const costs = q.data ?? [];
  const sum = totals(costs);

  return (
    <MotionConfig reducedMotion="user">
      <Page title={`${P.name} · Custos`} subtitle="Quanto a operação queima e quantos clientes apagam o incêndio.">
        <QueryState q={q} />
        {q.data && (
          <>
            <Survival totals={sum} unit={unit} missing={missing} paying={paying} plans={plans} planId={planId} onPlan={setPlanId} />

            <Moves costs={costs} monthly={sum.monthly} unit={unit} />

            <div className="grid items-start gap-4 lg:grid-cols-2">
              {ws.data?.market && niche
                ? <UnitEconomics market={ws.data.market} niche={niche} unit={unit} />
                : <Card className="text-sm text-muted-foreground">
                    {ws.isLoading ? "Carregando o nicho…" : ws.error ? "Não foi possível carregar o custo por cliente do nicho." : "Nenhum nicho ainda. Crie em Nichos para calcular o custo por cliente."}
                  </Card>}
              {unit
                ? <Simulator fixed={sum.monthly} unit={unit} paying={paying} />
                : <Card className="text-sm text-muted-foreground">O simulador de escala liga quando houver preço e nicho.</Card>}
            </div>

            <Ledger costs={costs} monthly={sum.monthly} onEdit={setEditing} onNew={() => setEditing({ platform: INFRA_KEY })} />
          </>
        )}
        {editing && <CostModal cost={editing} domains={domains.data ?? []} onClose={() => setEditing(null)} />}
      </Page>
    </MotionConfig>
  );
}
