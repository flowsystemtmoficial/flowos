"use client";

import { useState } from "react";
import { plays } from "@/lib/gestao/plays";
import { health, isActive, isDemo, paymentOf, useTenants, type AdminTenant } from "@/lib/gestao/tenants";
import { Empty, Page, QueryState, inputClass } from "@/components/imobgrowth/app/ui";
import { ClientCard } from "./ClientCard";
import { ClientRadar } from "./ClientRadar";
import { Chips } from "./parts";
import { P } from "@/lib/gestao/product";

const FILTERS = { all: "Todos", active: "Ativos", suspended: "Suspensos", atrasado: "Pagamento atrasado", risco: "Em risco", demo: "Demo" };

// A demo só aparece no filtro dela.
const matches = (t: AdminTenant, filter: string) =>
  filter === "demo"
    ? isDemo(t)
    : !isDemo(t) &&
      (filter === "all" ||
        (filter === "active" && isActive(t)) ||
        (filter === "suspended" && !isActive(t)) ||
        (filter === "atrasado" && paymentOf(t) === "atrasado") ||
        (filter === "risco" && health(t).key === "vermelho"));

const HEALTH_ORDER: Record<string, number> = { vermelho: 0, amarelo: 1, verde: 2, inativo: 3 };

/** Mais urgente primeiro: saúde e, no empate, a jogada de maior prioridade. */
const byUrgency = (a: AdminTenant, b: AdminTenant) =>
  HEALTH_ORDER[health(a).key] - HEALTH_ORDER[health(b).key] || (plays(a)[0]?.rank ?? 99) - (plays(b)[0]?.rank ?? 99);

export function ClientsScreen() {
  const q = useTenants();
  const [search, setSearch] = useState("");
  const [filter, setFilter] = useState("all");
  const all = q.data ?? [];

  const options = Object.fromEntries(
    Object.entries(FILTERS).map(([key, label]) => [key, `${label} ${all.filter((t) => matches(t, key)).length}`]),
  );
  const term = search.trim().toLowerCase();
  const list = all
    .filter(
      (t) =>
        matches(t, filter) &&
        (!term || [t.name, t.slug, t.customDomain, t.loginEmail, t.city].some((v) => v?.toLowerCase().includes(term))),
    )
    .sort(byUrgency);

  return (
    <Page>
      <QueryState q={q} />
      {q.data && (
        <>
          <ClientRadar tenants={all} />
          <input className={inputClass} placeholder="Buscar por nome, domínio, e-mail ou cidade" value={search} onChange={(e) => setSearch(e.target.value)} />
          <Chips options={options} value={filter} onChange={setFilter} />
          {list.length === 0 && (
            <Empty>
              {all.length === 0
                ? `Nenhum cliente ${P.name} ainda. Peça ao TRI: "cadastrar cliente imob". Ele recebe login no app e um site-catálogo.`
                : "Nenhum cliente encontrado."}
            </Empty>
          )}
          <div className="grid gap-3 lg:grid-cols-2">
            {list.map((t) => <ClientCard key={t.id} t={t} />)}
          </div>
        </>
      )}
    </Page>
  );
}
