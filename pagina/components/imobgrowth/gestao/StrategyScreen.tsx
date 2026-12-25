"use client";

// Estratégia: objetivos, metas e projetos da Odisseia, lado a lado por produto.
import Link from "next/link";
import { useState } from "react";
import { texts, type Obj } from "@/lib/imob-gestao/mapping";
import { Page, QueryState } from "../app/ui";
import { FieldsSection, useSave } from "./mapping-parts";
import { Chips, SCOPES, TARGETS, YearChips, defaultYear, saveOdisseia, useOdisseia } from "./OdisseiaScreen";

export function StrategyScreen({ type }: { type?: string }) {
  const [ano, setAno] = useState(defaultYear);
  const [quarter, setQuarter] = useState(0);
  const targets = type ? TARGETS.filter(([k]) => k === type) : TARGETS;
  return (
    <Page title={type ? (targets[0]?.[1] ?? "Estratégia") : "Estratégia"} subtitle="Os mesmos dados da Odisseia">
      <div className="flex gap-3 text-sm">
        <Link href="/gestao/estrategia" className={type ? "text-muted-foreground" : "font-semibold"}>Visão geral</Link>
        {TARGETS.map(([k, l]) => (
          <Link key={k} href={`/gestao/estrategia/${k}`} className={type === k ? "font-semibold" : "text-muted-foreground"}>{l}</Link>
        ))}
      </div>
      <YearChips value={ano} onChange={setAno} />
      <Chips options={[[0, "Ano todo"], [1, "T1"], [2, "T2"], [3, "T3"], [4, "T4"]]} value={quarter} onChange={setQuarter} />
      {SCOPES.map(([produto, name]) => (
        <Scope key={`${produto}-${ano}`} name={name} produto={produto} ano={ano} quarters={quarter ? [quarter] : [1, 2, 3, 4]} targets={targets} />
      ))}
    </Page>
  );
}

function Scope({ name, produto, ano, quarters, targets }: { name: string; produto: string; ano: number; quarters: number[]; targets: [string, string][] }) {
  const { q, temas } = useOdisseia(produto, ano);
  const { save } = useSave();
  return (
    <section className="space-y-2">
      <h2 className="font-bold">{name}</h2>
      <QueryState q={q} />
      {q.data && (
        <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
          {quarters.map((t) => (
            <FieldsSection key={t} title={`T${t}${temas[String(t)] ? ` · ${String(temas[String(t)])}` : ""}`}
              fields={targets.map(([k, l]) => [k, l, "lines"])}
              value={Object.fromEntries(targets.map(([k]) => [k, texts(temas[`${k}_q${t}`])]))}
              // Só os tipos mostrados são enviados; os outros ficam como estão.
              onSave={(v: Obj) => save(() => saveOdisseia(produto, ano, "salvarEstrategiaTrimestre", { ...v, trimestre: t }))} />
          ))}
        </div>
      )}
    </section>
  );
}
