"use client";

import Link from "next/link";
import { useState } from "react";
import { Card, Empty, Page, Pill, QueryState, inputClass } from "@/components/imobgrowth/app/ui";
import { money } from "@/lib/gestao/tenants";
import { Avatar, Chips, Kpi } from "../parts";
import { PLAN_NAMES, SITUATION, day, useRestaurants, type Restaurant } from "./data";

const FILTERS: Record<string, (r: Restaurant) => boolean> = {
  Todos: () => true,
  "Em dia": (r) => r.pagamento === "em_dia" && !r.suspenso,
  Atrasados: (r) => r.pagamento === "atrasado",
  "Em teste": (r) => r.pagamento === "teste",
  "Teste vencido": (r) => r.pagamento === "expirado",
  "Sem vender 30d": (r) => !r.vendas30d,
  Suspensos: (r) => !!r.suspenso,
};

const planName = (plano?: string | null) => PLAN_NAMES[plano === "GrillOsPlan.allAccess" ? "premium" : "basic"];

export function RestaurantsScreen() {
  const q = useRestaurants();
  const [search, setSearch] = useState("");
  const [filter, setFilter] = useState("Todos");
  const all = q.data ?? [];
  const paying = all.filter(FILTERS["Em dia"]);
  const term = search.trim().toLowerCase();
  const list = all.filter((r) => FILTERS[filter](r) && (!term || [r.nome, r.slug, r.appName].some((v) => v?.toLowerCase().includes(term))));

  return (
    <Page title="Clientes" subtitle="Restaurantes que usam o GrillFlow.">
      <QueryState q={q} />
      {q.data && (
        <>
          <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
            <Kpi label="MRR" value={money(paying.reduce((s, r) => s + (r.mensalidade ?? 0), 0))} />
            <Kpi label="Pagantes" value={`${paying.length} de ${all.length}`} />
            <Kpi label="Em teste" value={all.filter(FILTERS["Em teste"]).length} />
            <Kpi label="Sem vender em 30 dias" value={all.filter(FILTERS["Sem vender 30d"]).length} color="#F59E0B" />
          </div>
          <input className={inputClass} placeholder="Buscar por nome ou endereço" value={search} onChange={(e) => setSearch(e.target.value)} />
          <Chips options={Object.fromEntries(Object.entries(FILTERS).map(([k, f]) => [k, `${k} ${all.filter(f).length}`]))} value={filter} onChange={setFilter} />
          {list.length === 0 && <Empty>Nenhum restaurante encontrado.</Empty>}
          <div className="grid gap-3 lg:grid-cols-2">
            {list.map((r) => {
              const situation = SITUATION[r.pagamento ?? "expirado"] ?? SITUATION.expirado;
              return (
                <Link key={r.slug} href={`/gestao/clientes/${r.slug}`} className="block">
                  <Card className="space-y-2 transition hover:border-primary/60">
                    <div className="flex items-center gap-3">
                      <Avatar name={r.nome} />
                      <div className="min-w-0 flex-1">
                        <p className="truncate font-bold">{r.nome}</p>
                        <p className="truncate text-xs text-muted-foreground">{r.slug} · {planName(r.plano)} · {money(r.mensalidade ?? 0)}</p>
                      </div>
                      {r.suspenso ? <Pill color="#94A3B8">Suspenso</Pill> : <Pill color={situation.color}>{situation.label}</Pill>}
                    </div>
                    <p className="text-xs text-muted-foreground">
                      {r.vendas30d ?? 0} vendas em 30 dias · {money(r.receita30d ?? 0)} · última venda {day(r.ultimaVenda)}
                    </p>
                  </Card>
                </Link>
              );
            })}
          </div>
        </>
      )}
    </Page>
  );
}
