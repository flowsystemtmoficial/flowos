"use client";

// Sites do ChefGrowth: o endereço web de cada restaurante e se ele está respondendo.
import { useQuery } from "@tanstack/react-query";
import Link from "next/link";
import { useState } from "react";
import { toast } from "sonner";
import { query } from "@/lib/imob-app/api";
import { Btn, Card, Empty, Pill, QueryState, copy, inputClass } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";
import { AppProfileCard } from "../AppProfileCard";
import { Chips, Kpi } from "../parts";
import { Hero, Section } from "../product";

type Site = { slug: string; name: string; status: string; url: string; online: boolean };

export function RestaurantSitesScreen() {
  const q = useQuery({
    queryKey: ["grill:adminSitesOverview"],
    queryFn: async () => (await query<Site[]>("grill:adminSitesOverview")) ?? [],
    refetchInterval: 5 * 60_000,
  });
  const [search, setSearch] = useState("");
  const [filter, setFilter] = useState("all");

  const sites = q.data ?? [];
  const active = sites.filter((s) => s.status !== "suspended");
  const offline = active.filter((s) => !s.online);
  const health =
    !q.data ? { label: "Verificando…", color: "#94A3B8" }
    : offline.length ? { label: `${offline.length} sem resposta`, color: "#F59E0B" }
    : { label: "Saudável", color: "#10B981" };

  const term = search.trim().toLowerCase();
  const shown = sites.filter(
    (s) => (filter === "all" || s.online === (filter === "online")) && (!term || `${s.name} ${s.slug}`.toLowerCase().includes(term)),
  );

  return (
    <Hero title={`${P.name} Sites`} subtitle="O endereço web de cada restaurante: cardápio, pedidos e sistema" health={health}>
      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        <Kpi label="Restaurantes" value={q.data ? sites.length : "—"} />
        <Kpi label="No ar" value={q.data ? sites.filter((s) => s.online).length : "—"} />
        <Kpi label="Sem resposta" value={q.data ? offline.length : "—"} color={offline.length ? "#F59E0B" : undefined} />
        <Kpi label="Suspensos" value={q.data ? sites.length - active.length : "—"} />
      </div>
      <AppProfileCard app="sites" />

      <Section n="01" title="Sites dos restaurantes" subtitle="Cada domínio é cadastrado um a um na Vercel: sem resposta costuma ser domínio ainda não criado">
        <input className={inputClass} placeholder="Buscar restaurante" aria-label="Buscar restaurante" value={search} onChange={(e) => setSearch(e.target.value)} />
        <Chips options={{ all: "Todos", online: "No ar", offline: "Sem resposta" }} value={filter} onChange={setFilter} />
        <QueryState q={q} />
        {q.data && shown.length === 0 && <Empty>Nenhum site.</Empty>}
        <div className="grid gap-3 md:grid-cols-2">
          {shown.map((s) => (
            <Card key={s.slug} className="space-y-3">
              <div className="flex items-start justify-between gap-2">
                <div className="min-w-0">
                  <Link href={`/gestao/clientes/${s.slug}`} className="block truncate font-bold hover:underline">{s.name}</Link>
                  <div className="truncate text-xs text-muted-foreground">{s.url.replace("https://", "")}</div>
                </div>
                <div className="flex gap-1">
                  {s.status === "suspended" && <Pill color="#EF4444">Suspenso</Pill>}
                  <Pill color={s.online ? "#10B981" : "#F59E0B"}>{s.online ? "No ar" : "Sem resposta"}</Pill>
                </div>
              </div>
              <div className="flex gap-2">
                <Btn variant="ghost" className="flex-1" onClick={() => window.open(s.url, "_blank", "noopener")}>Abrir</Btn>
                <Btn variant="ghost" className="flex-1" onClick={() => void copy(s.url, (m) => toast.success(m))}>Copiar link</Btn>
              </div>
            </Card>
          ))}
        </div>
      </Section>
    </Hero>
  );
}
