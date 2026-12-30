"use client";

// Custos cadastrados e o que cada cliente paga/custa: usado em Custos e em Investimentos.
import { useQuery } from "@tanstack/react-query";
import Link from "next/link";
import { useState, type ReactNode } from "react";
import { query } from "@/lib/imob-app/api";
import { costsTotal, currentNiche, nichesOf, useWorkspace } from "@/lib/gestao/business";
import { mainPlan, normalize, type CatalogState } from "@/lib/gestao/plans";
import { INFRA_KEY, useAln } from "@/lib/gestao/queries";
import type { BuMetrics } from "@/lib/gestao/types";
import type { Cost, Unit } from "./model";
import { P } from "@/lib/gestao/product";

export const useCosts = () =>
  useQuery({
    queryKey: ["platform_costs", INFRA_KEY],
    queryFn: async () => (await query<Cost[]>("platform_costs:list", { platform: INFRA_KEY })) ?? [],
    refetchInterval: 15_000,
  });

export function useUnit() {
  const catalog = useQuery({ queryKey: ["adminGetPlanCatalog:state"], queryFn: () => query<CatalogState>(`${P.ns}:adminGetPlanCatalog`) });
  const metrics = useAln<BuMetrics>("getBuMetrics", { key: INFRA_KEY });
  const ws = useWorkspace();
  const [picked, setPlanId] = useState("");

  const niche = currentNiche(nichesOf(ws.data?.market));
  // No ChefGrowth e no FightGrowth, antes da primeira publicação vale o rascunho: são os preços que o site já mostra.
  const source = catalog.data?.published ?? (P.id === "imobgrowth" ? null : catalog.data?.draft);
  const live = source ? normalize(source) : null;
  const plan = live?.plans.find((p) => p.id === picked) ?? mainPlan(live);
  const unit: Unit | null = niche && plan && plan.monthlyPrice > 0
    ? { price: plan.monthlyPrice, setup: plan.setupPrice, variable: costsTotal(niche, true), once: costsTotal(niche, false), planName: plan.name }
    : null;

  const missing: ReactNode =
    catalog.isLoading || ws.isLoading ? "Carregando preço e nicho…"
    : catalog.error || ws.error ? "Não foi possível carregar o preço ou o nicho."
    : !unit && !niche ? <>Falta um nicho. <Link href="/gestao/precificacao" className="text-primary">Ver Precificação</Link></>
    : <>Falta publicar um plano com mensalidade. <Link href="/gestao/precificacao" className="text-primary">Publicar preço</Link></>;

  return {
    unit,
    missing,
    niche,
    ws,
    paying: metrics.data?.kpis.clientesAtivos ?? null,
    plans: Object.fromEntries((live?.plans ?? []).filter((p) => p.monthlyPrice > 0).map((p) => [p.id, p.name])),
    planId: plan?.id ?? "",
    setPlanId,
  };
}
