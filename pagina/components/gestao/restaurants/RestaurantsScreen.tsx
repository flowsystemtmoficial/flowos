"use client";

import { Plus } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { Empty, Page, QueryState, inputClass } from "@/components/imobgrowth/app/ui";
import { money } from "@/lib/gestao/tenants";
import { Chips } from "../parts";
import { useRestaurants, type Restaurant } from "./data";
import { SalonPlays, Scoreboard } from "./SalonHero";
import { TEMPERATURES, daysSince, isPaying, summary, temperature, type Temperature } from "./salon";
import { TableCard } from "./TableCard";

const FILTERS: Record<string, (r: Restaurant) => boolean> = {
  Todas: () => true,
  "Em dia": isPaying,
  Atrasadas: (r) => r.pagamento === "atrasado",
  "Em teste": (r) => r.pagamento === "teste",
  "Teste vencido": (r) => r.pagamento === "expirado",
  Suspensas: (r) => !!r.suspenso,
};

export function RestaurantsScreen() {
  const q = useRestaurants();
  const [search, setSearch] = useState("");
  const [filter, setFilter] = useState("Todas");
  const all = q.data ?? [];
  const term = search.trim().toLowerCase();
  const list = all
    .filter((r) => FILTERS[filter](r) && (!term || [r.nome, r.slug, r.appName, r.city].some((v) => v?.toLowerCase().includes(term))))
    // Quem está há mais tempo sem vender aparece primeiro.
    .sort((a, b) => (daysSince(b.ultimaVenda) ?? 999) - (daysSince(a.ultimaVenda) ?? 999));

  return (
    <Page title="Salão de comando" subtitle="Cada restaurante é uma mesa. Mantenha todas quentes.">
      <QueryState q={q} />
      {q.data && (
        <>
          <Scoreboard all={all} />
          <SalonPlays all={all} />
          <input className={inputClass} placeholder="Buscar por nome, endereço ou cidade" value={search} onChange={(e) => setSearch(e.target.value)} />
          <Chips options={Object.fromEntries(Object.entries(FILTERS).map(([k, f]) => [k, `${k} ${all.filter(f).length}`]))} value={filter} onChange={setFilter} />
          {list.length === 0 && <Empty>Nenhum restaurante encontrado.</Empty>}
          <div className="grid items-start gap-4 lg:grid-cols-3">
            {(Object.keys(TEMPERATURES) as Temperature[]).map((key) => (
              <Zone key={key} zone={key} list={list.filter((r) => temperature(r) === key)} />
            ))}
          </div>
          <Link href="/gestao/prospeccao"
            className="flex items-center justify-center gap-3 rounded-2xl border-2 border-dashed border-primary/40 p-6 text-center transition hover:border-primary hover:bg-primary/5">
            <span className="flex size-10 shrink-0 items-center justify-center rounded-full bg-primary/15 text-primary"><Plus className="size-5" /></span>
            <span className="text-left">
              <span className="block font-bold">Próxima mesa: +{money(summary(all).average)}/mês</span>
              <span className="block text-xs text-muted-foreground">Ir para a prospecção e trazer o próximo restaurante</span>
            </span>
          </Link>
        </>
      )}
    </Page>
  );
}

function Zone({ zone, list }: { zone: Temperature; list: Restaurant[] }) {
  const t = TEMPERATURES[zone];
  const mrr = list.filter(isPaying).reduce((s, r) => s + (r.mensalidade ?? 0), 0);
  return (
    <section className="space-y-3">
      <header className="rounded-xl border-t-4 bg-muted/40 px-3 py-2" style={{ borderColor: t.color }}>
        <div className="flex items-baseline justify-between gap-2">
          <h2 className="font-bold">{t.icon} {t.label} <span className="text-muted-foreground">{list.length}</span></h2>
          <span className="text-xs font-semibold" style={{ color: t.color }}>{money(mrr)}/mês</span>
        </div>
        <p className="text-xs text-muted-foreground">{t.hint}</p>
      </header>
      {list.length === 0 ? (
        <p className="rounded-2xl border border-dashed border-border p-6 text-center text-xs text-muted-foreground">{t.empty}</p>
      ) : (
        list.map((r) => <TableCard key={r.slug} r={r} />)
      )}
    </section>
  );
}
