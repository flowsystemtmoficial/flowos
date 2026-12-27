"use client";

// Estratégia ("Sala de Guerra"): objetivos, metas e projetos da Odisseia, um produto e um ano por vez.
import Link from "next/link";
import { useState } from "react";
import { str, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Page, QueryState } from "@/components/imobgrowth/app/ui";
import { FieldsModal, useSave } from "./mapping-parts";
import { Chips, SCOPES, TARGETS, YearChips, defaultYear, saveOdisseia, targetFields, targetsOf, useOdisseia } from "./OdisseiaScreen";
import { BattleMap, Climb, QuarterFocus, Trail, YearNorth } from "./strategy-parts";

export function StrategyScreen({ type }: { type?: string }) {
  const [produto, setProduto] = useState("");
  const [ano, setAno] = useState(defaultYear);
  const [quarter, setQuarter] = useState(0);
  const targets = type ? TARGETS.filter(([k]) => k === type) : TARGETS;
  const tabs = [["", "Visão geral"], ...TARGETS];
  return (
    <Page title={type ? (targets[0]?.[1] ?? "Estratégia") : "Estratégia"} subtitle="Os mesmos dados da Odisseia"
      actions={
        <nav className="flex flex-wrap gap-1 rounded-xl border border-border bg-card p-1 text-sm">
          {tabs.map(([k, label]) => (
            <Link key={k} href={k ? `/gestao/estrategia/${k}` : "/gestao/estrategia"}
              className={cn("rounded-lg px-3 py-1.5", k === (type ?? "") ? "bg-violet-500/15 font-semibold" : "text-muted-foreground hover:text-foreground")}>
              {label}
            </Link>
          ))}
        </nav>
      }>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <Chips options={SCOPES} value={produto} onChange={setProduto} />
        <YearChips value={ano} onChange={setAno} />
      </div>
      <Board key={`${produto}-${ano}`} produto={produto} ano={ano} targets={targets} quarter={quarter} onQuarter={setQuarter} />
    </Page>
  );
}

type Edit = { title: string; fields: FieldDef[]; value: Obj; action: string; extra?: Obj };

function Board({ produto, ano, targets, quarter, onQuarter }: {
  produto: string; ano: number; targets: [string, string][]; quarter: number; onQuarter: (q: number) => void;
}) {
  const { q: query, temas, palavra } = useOdisseia(produto, ano);
  const { save } = useSave();
  const [editing, setEditing] = useState<Edit | null>(null);

  const editYear = () => setEditing({
    title: `Tema de ${ano}`, action: "salvarAnoRegistro",
    fields: [["palavra", "Tema do ano"], ["direcionamentoCentral", "Direcionamento central", "long"]],
    value: { palavra, direcionamentoCentral: str(temas.dir_ano) },
  });
  const editTheme = (t: number) => setEditing({
    title: `${t}º trimestre de ${ano}`, action: "salvarTemaTrimestre", extra: { trimestre: t },
    fields: [["tema", "Tema (obrigatório)"], ["papelEstrategico", "Papel estratégico", "long"], ["focoDominante", "Foco dominante", "long"]],
    value: { tema: str(temas[String(t)]), papelEstrategico: str(temas[`papel_${t}`]), focoDominante: str(temas[`foco_${t}`]) },
  });
  // Só os tipos mostrados são enviados; os outros ficam como estão.
  const editTargets = (t: number) => {
    const shown = new Set(targets.map(([k]) => k));
    setEditing({
      title: `Alvos · ${t}º tri de ${ano}`, action: "salvarEstrategiaTrimestre", extra: { trimestre: t },
      fields: targetFields.filter(([k]) => shown.has(k)),
      value: Object.fromEntries(Object.entries(targetsOf(temas, t)).filter(([k]) => shown.has(k))),
    });
  };

  if (!query.data) return <QueryState q={query} />;
  return (
    <div className="space-y-4">
      <YearNorth ano={ano} palavra={palavra} temas={temas} targets={targets} onEdit={editYear} />
      {targets.some(([k]) => k === "metas") && <Climb temas={temas} />}
      <Trail ano={ano} temas={temas} value={quarter} onChange={onQuarter} />
      {quarter ? (
        <QuarterFocus ano={ano} q={quarter} temas={temas} targets={targets}
          onEditTheme={() => editTheme(quarter)} onEditTargets={() => editTargets(quarter)} />
      ) : (
        <BattleMap ano={ano} temas={temas} targets={targets} onEdit={editTargets} />
      )}
      {editing && (
        <FieldsModal title={editing.title} fields={editing.fields} value={editing.value} onClose={() => setEditing(null)}
          onSave={(v) => save(() => saveOdisseia(produto, ano, editing.action, { ...editing.extra, ...v }))} />
      )}
    </div>
  );
}
