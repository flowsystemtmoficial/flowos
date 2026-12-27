"use client";

// Projetos Alvo do ano: os quatro trimestres das quatro Odisseias, com o mesmo status do Placar do Trimestre.
import { useEffect, useRef, useState, type RefObject } from "react";
import { phaseOf, scoreOf, statusOf, targetsIn } from "@/lib/imob-gestao/ciclos";
import { str, texts } from "@/lib/imob-gestao/mapping";
import { cn } from "@/lib/utils";
import { Page, QueryState } from "../../app/ui";
import { SCOPES, YearChips, defaultYear, useOdisseia } from "../OdisseiaScreen";
import { DefineLink, Pick, Ring, SaveBar, ScopeName, statusOptions, useReviews, type Scope } from "./parts";
import { memory } from "./ReviewScreen";

const QUARTERS = [1, 2, 3, 4];

export function ProjectsScreen() {
  const dirty = useRef(false);
  const [ano, setAno] = useState(() => memory.ano ?? defaultYear());
  // SCOPES tem tamanho fixo: a ordem dos hooks não muda.
  const geral = useOdisseia("", ano), app = useOdisseia("app", ano), web = useOdisseia("web", ano), sites = useOdisseia("sites", ano);
  const loaded = [geral, app, web, sites];
  const pending = loaded.find((l) => !l.q.data);
  const scopes = loaded.map(({ temas, palavra }, i) => ({ produto: SCOPES[i][0], label: SCOPES[i][1], temas, palavra }));

  const change = (value: number) => {
    if (dirty.current && !window.confirm("Descartar a revisão não salva?")) return;
    dirty.current = false;
    memory.ano = value;
    setAno(value);
  };

  return (
    <Page title="Projetos Alvo" subtitle="O que saiu do papel no ano?">
      <YearChips value={ano} onChange={change} />
      {pending ? <QueryState q={pending.q} /> : <Board key={ano} ano={ano} scopes={scopes} dirty={dirty} />}
    </Page>
  );
}

function Board({ ano, scopes, dirty }: { ano: number; scopes: Scope[]; dirty: RefObject<boolean> }) {
  // Uma revisão por trimestre. Cada uma tem o seu `dirty`, para uma não apagar o aviso da outra.
  const d1 = useRef(false), d2 = useRef(false), d3 = useRef(false), d4 = useRef(false);
  const q1 = useReviews({ ano, scopes, dirty: d1 }, "trimestre", 1);
  const q2 = useReviews({ ano, scopes, dirty: d2 }, "trimestre", 2);
  const q3 = useReviews({ ano, scopes, dirty: d3 }, "trimestre", 3);
  const q4 = useReviews({ ano, scopes, dirty: d4 }, "trimestre", 4);
  const reviews = [q1, q2, q3, q4];
  const changed = reviews.some((r) => r.changed);
  useEffect(() => {
    dirty.current = changed;
    return () => {
      dirty.current = false;
    };
  }, [dirty, changed]);

  /** Um trimestre de cada vez; para no primeiro erro. */
  const save = async () => {
    for (const [i, review] of reviews.entries()) {
      if (review.changed && !(await review.submit((s) => targetsIn(scopes[s].temas, i + 1)))) return;
    }
  };

  return (
    <div className="space-y-4">
      {scopes.map((scope, s) => {
        const quarters = QUARTERS.map((q) => {
          const itens = reviews[q - 1].drafts[s].itens;
          const list = texts(scope.temas[`projetos_q${q}`]).map((texto) => ({ tipo: "projetos", texto }));
          return { q, list, itens, score: scoreOf(list, itens) };
        });
        const total = quarters.reduce((sum, x) => sum + x.score.total, 0);
        const points = quarters.reduce((sum, x) => sum + x.score.points, 0);
        const reviewed = quarters.reduce((sum, x) => sum + x.score.reviewed, 0);
        return (
          <section key={scope.produto} className="space-y-3 rounded-2xl border border-border bg-card p-4">
            <div className="flex items-center gap-4">
              <Ring pct={total ? Math.round((points / total) * 100) : null} size={72} />
              <div className="min-w-0 flex-1">
                <ScopeName index={s} label={scope.label} />
                <h3 className="break-words text-xl font-black">{scope.palavra || "Sem tema"}</h3>
                <p className="text-sm text-muted-foreground">{reviewed} de {total} projetos revisados em {ano}</p>
              </div>
            </div>
            <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
              {quarters.map(({ q, list, itens }) => {
                const now = phaseOf(ano, q) === "agora";
                return (
                  <div key={q} className={cn("min-w-0 space-y-2 rounded-xl border p-2", now ? "border-violet-500/60 bg-violet-500/5" : "border-border")}>
                    <p className="break-words text-[11px] font-bold uppercase tracking-wider text-muted-foreground">
                      <span className={now ? "text-violet-500" : undefined}>{q}º tri{now && " · agora"}</span>
                      {" · "}{str(scope.temas[String(q)]) || "Sem tema"}
                    </p>
                    {list.map((t, n) => (
                      <div key={`${t.texto}-${n}`} className="space-y-2 rounded-xl bg-muted/50 p-3">
                        <p className="break-words text-sm">{t.texto}</p>
                        <Pick options={statusOptions(["Feito", "Parcial", "Não"])} value={statusOf(itens, t.tipo, t.texto)}
                          onPick={(status) => reviews[q - 1].mark(s, t.tipo, t.texto, status as "feito")} />
                      </div>
                    ))}
                    {!list.length && <p className="text-sm text-muted-foreground">Nada definido. <DefineLink /></p>}
                  </div>
                );
              })}
            </div>
          </section>
        );
      })}

      <SaveBar changed={changed} busy={reviews.some((r) => r.busy)}
        savedAt={reviews.map((r) => r.savedAt).sort().reverse()[0]} onSave={() => void save()} />
    </div>
  );
}
