"use client";

// Sala de Controle do produto Site: os sites dos clientes e os endereços do app de cada restaurante.
import { useQuery } from "@tanstack/react-query";
import Link from "next/link";
import { useState } from "react";
import { toast } from "sonner";
import { query } from "@/lib/imob-app/api";
import { Btn, Card, Empty, Pill, QueryState, copy, inputClass } from "@/components/imobgrowth/app/ui";
import { RESTAURANT_SITES, SITES_BASE } from "@/lib/gestao/restaurant-sites";
import { AppProfileCard } from "../AppProfileCard";
import { Chips, Kpi } from "../parts";
import { Hero, Section } from "../product";

type Site = { slug: string; name: string; status: string; url: string; online: boolean };

/** Caminhos desligados na tela de sites do Triforce; é a mesma lista que o `proxy.ts` consulta. */
const useDisabledPaths = () =>
  useQuery({
    queryKey: ["pagina:sites"],
    queryFn: async () => {
      const res = await fetch("https://api.fgaos.com.br/api/pagina/sites", { cache: "no-store" });
      if (!res.ok) throw new Error("Não deu para ler a situação dos sites.");
      return ((await res.json()) as { disabledPaths?: string[] }).disabledPaths ?? [];
    },
  });

/** Miniatura do site publicado: a página quatro vezes maior que o quadro, reduzida a 25%; sem clique nem rolagem. */
function Preview({ url, name }: { url: string; name: string }) {
  return (
    <div className="relative aspect-[16/10] overflow-hidden rounded-lg border border-border bg-muted">
      <iframe src={url} title={`Prévia de ${name}`} loading="lazy" tabIndex={-1} aria-hidden scrolling="no"
        sandbox="allow-scripts allow-same-origin"
        className="pointer-events-none absolute left-0 top-0 h-[400%] w-[400%] origin-top-left scale-25" />
    </div>
  );
}

const open = (url: string) => window.open(url, "_blank", "noopener");

export function RestaurantSitesScreen() {
  const disabled = useDisabledPaths();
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
    <Hero title="Site" subtitle="Os sites dos clientes e o endereço do app de cada restaurante" health={health}>
      <AppProfileCard app="sites" />

      <Section n="01" title="Sites dos clientes" subtitle={`${RESTAURANT_SITES.length} sites publicados em ${SITES_BASE.replace("https://", "")}`}>
        <QueryState q={disabled} />
        <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
          {RESTAURANT_SITES.map((s) => {
            const url = `${SITES_BASE}/${s.slug}`;
            const off = disabled.data?.includes(`/${s.slug}`);
            return (
              <Card key={s.slug} className="space-y-3">
                <Preview url={url} name={s.name} />
                <div className="flex items-start justify-between gap-2">
                  <div className="min-w-0">
                    <div className="truncate font-bold">{s.name}</div>
                    <div className="truncate text-xs text-muted-foreground">{url.replace("https://", "")}</div>
                  </div>
                  {off && <Pill color="#EF4444">Desligado</Pill>}
                </div>
                <div className="flex gap-2">
                  <Btn variant="ghost" className="flex-1" onClick={() => open(url)}>Abrir</Btn>
                  {s.menuPath && <Btn variant="ghost" className="flex-1" onClick={() => open(`${SITES_BASE}${s.menuPath}`)}>Cardápio</Btn>}
                  <Btn variant="ghost" className="flex-1" onClick={() => void copy(url, (m) => toast.success(m))}>Copiar link</Btn>
                </div>
              </Card>
            );
          })}
        </div>
      </Section>

      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        <Kpi label="Restaurantes" value={q.data ? sites.length : "—"} />
        <Kpi label="No ar" value={q.data ? sites.filter((s) => s.online).length : "—"} />
        <Kpi label="Sem resposta" value={q.data ? offline.length : "—"} color={offline.length ? "#F59E0B" : undefined} />
        <Kpi label="Suspensos" value={q.data ? sites.length - active.length : "—"} />
      </div>

      <Section n="02" title="Endereços do app" subtitle="Cada domínio é cadastrado um a um na Vercel: sem resposta costuma ser domínio ainda não criado">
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
                <Btn variant="ghost" className="flex-1" onClick={() => open(s.url)}>Abrir</Btn>
                <Btn variant="ghost" className="flex-1" onClick={() => void copy(s.url, (m) => toast.success(m))}>Copiar link</Btn>
              </div>
            </Card>
          ))}
        </div>
      </Section>
    </Hero>
  );
}
