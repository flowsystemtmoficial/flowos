"use client";

// Sites do FightGrowth: o endereço web de cada academia.
import Link from "next/link";
import { useState } from "react";
import { toast } from "sonner";
import { Btn, Card, Empty, Pill, QueryState, copy, inputClass } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";
import { AppProfileCard } from "../AppProfileCard";
import { Hero, Section } from "../product";
import { academyUrl, lifecycleOf, useAcademies } from "./data";

export function AcademySitesScreen() {
  const q = useAcademies();
  const [search, setSearch] = useState("");
  const term = search.trim().toLowerCase();
  const shown = (q.data ?? []).filter((a) => !term || `${a.name} ${a.slug}`.toLowerCase().includes(term));

  return (
    <Hero title={`${P.name} Sites`} subtitle="O endereço web de cada academia"
      health={q.data ? { label: `${q.data.length} academias`, color: "#10B981" } : { label: "Carregando…", color: "#94A3B8" }}>
      <AppProfileCard app="sites" />
      <Section n="01" title="Sites das academias" subtitle="Abra para conferir se o endereço está respondendo">
        <input className={inputClass} placeholder="Buscar academia" aria-label="Buscar academia" value={search} onChange={(e) => setSearch(e.target.value)} />
        <QueryState q={q} />
        {q.data && shown.length === 0 && <Empty>Nenhum site.</Empty>}
        <div className="grid gap-3 md:grid-cols-2">
          {shown.map((a) => (
            <Card key={a.id} className="space-y-3">
              <div className="flex items-start justify-between gap-2">
                <div className="min-w-0">
                  <Link href={`/gestao/clientes/${a.slug}`} className="block truncate font-bold hover:underline">{a.name}</Link>
                  <div className="truncate text-xs text-muted-foreground">{academyUrl(a.slug).replace("https://", "")}</div>
                </div>
                <Pill color={lifecycleOf(a).color}>{lifecycleOf(a).label}</Pill>
              </div>
              <div className="flex gap-2">
                <Btn variant="ghost" className="flex-1" onClick={() => window.open(academyUrl(a.slug), "_blank", "noopener")}>Abrir</Btn>
                <Btn variant="ghost" className="flex-1" onClick={() => void copy(academyUrl(a.slug), (m) => toast.success(m))}>Copiar link</Btn>
              </div>
            </Card>
          ))}
        </div>
      </Section>
    </Hero>
  );
}
