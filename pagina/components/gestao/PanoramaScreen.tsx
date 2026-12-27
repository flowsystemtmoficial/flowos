"use client";

// Odisseia Completa: Geral, App, Web e Sites lado a lado, com os alertas de coerência e um mentor para o conjunto.
import { TriangleAlert, TrendingUp } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { obj, str, texts, type Obj } from "@/lib/gestao/mapping";
import { alertsOf, CLIENT_FLOOR, clientsIn, FULL_SCOPES, fullPrompt, parseFull, type Plans } from "@/lib/gestao/prompts/mentor-geral";
import { YEARS } from "@/lib/gestao/prompts/odisseia";
import { useAln } from "@/lib/gestao/queries";
import { cn } from "@/lib/utils";
import { Page, QueryState } from "@/components/imobgrowth/app/ui";
import { AiButton } from "./AiTools";
import { defaultYear, importScopes, TARGETS, useScopeYears } from "./OdisseiaScreen";
import { QUARTERS } from "./strategy-parts";
import { P } from "@/lib/gestao/product";

const COLORS = ["text-violet-500", "text-sky-500", "text-pink-500", "text-emerald-500"];

export function PanoramaScreen() {
  const [ano, setAno] = useState(defaultYear);
  // FULL_SCOPES é fixo por página: a ordem dos hooks não muda.
  // eslint-disable-next-line react-hooks/rules-of-hooks
  const loaded = FULL_SCOPES.map((s) => useScopeYears(s.produto));
  const context = useAln<{ texto?: string }>("getOdisseiaContexto", { key: P.key, keys: ["imobgrowth", "growth-restaurante", "fightgrowth", "autogrowth"] });
  const queries = loaded.flat();
  const pending = queries.find((q) => !q.data);
  const title = "Odisseia Completa";
  const subtitle = `${FULL_SCOPES.map((s) => s.label.replace(`${P.name} `, "")).join(", ")} em uma visão só`;
  if (pending) return <Page title={title} subtitle={subtitle}><QueryState q={pending} /></Page>;

  const plans: Plans = loaded.map((scope) => scope.map((q) => q.data!));
  const index = YEARS.indexOf(ano);
  const temas = plans.map((years) => obj(years[index].temasTrimestres));
  const alerts = alertsOf(plans, ano);

  return (
    <Page title={title} subtitle={subtitle}
      actions={context.isLoading ? <span className="text-sm text-muted-foreground">Reunindo os dados do sistema…</span> : (
        <AiButton label="Mentor IA (todas)" title="Mentor IA · todas as Odisseias" onImport={(text) => importScopes(parseFull(text))}
          hint={context.error ? "Não deu para carregar os dados do sistema. O prompt saiu sem eles." : undefined}
          prompt={() => fullPrompt(plans, context.data?.texto ?? "")} />
      )}>
      <div className="overflow-x-auto rounded-2xl border border-border bg-card">
        <table className="w-full min-w-[780px] table-fixed text-left text-sm">
          <thead>
            <tr className="text-[11px] uppercase tracking-wider text-muted-foreground">
              <th className="w-20 p-3">Ano</th>
              {FULL_SCOPES.map((s, i) => <th key={s.key} className={cn("p-3", COLORS[i])}>{s.label}</th>)}
            </tr>
          </thead>
          <tbody>
            {YEARS.map((y, i) => (
              <tr key={y} onClick={() => setAno(y)} className={cn("cursor-pointer border-t border-border align-top hover:bg-muted/50", y === ano && "bg-violet-500/10")}>
                <td className="p-3">
                  <button type="button" aria-pressed={y === ano} className="cursor-pointer font-black">{y}</button>
                </td>
                {plans.map((years, s) => (
                  <td key={FULL_SCOPES[s].key} className="p-3">
                    <p className="break-words font-semibold">{str(years[i].palavra) || "—"}</p>
                    <p className="line-clamp-3 text-xs text-muted-foreground">{str(obj(years[i].temasTrimestres).dir_ano)}</p>
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <div className={cn("rounded-2xl border p-4", alerts.length ? "border-amber-500/40 bg-amber-500/10" : "border-emerald-500/40 bg-emerald-500/10")}>
        <p className="flex items-center gap-2 text-sm font-bold">
          <TriangleAlert className="size-4" aria-hidden />
          {alerts.length ? `${alerts.length} ${alerts.length === 1 ? "alerta" : "alertas"} de coerência em ${ano}` : `${ano} sem alertas de coerência`}
        </p>
        {alerts.length > 0 && (
          <ul className="mt-2 list-disc space-y-1 pl-5 text-sm">
            {alerts.map((a) => <li key={a}>{a}</li>)}
          </ul>
        )}
      </div>

      <Ladder plans={plans} />

      {QUARTERS.map((q) => (
        <section key={q} className="space-y-2">
          <h2 className="text-sm font-bold">{q}º trimestre de {ano}</h2>
          <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
            {temas.map((t, s) => <ScopeCard key={FULL_SCOPES[s].key} index={s} temas={t} q={q} />)}
          </div>
        </section>
      ))}

      <p className="text-sm text-muted-foreground">
        Esta tela é de leitura. <Link href="/gestao/odisseia" className="font-semibold text-violet-500 hover:underline">Editar na Odisseia</Link>
      </p>
    </Page>
  );
}

function ScopeCard({ index, temas, q }: { index: number; temas: Obj; q: number }) {
  return (
    <article className="space-y-3 rounded-2xl border border-border bg-card p-4">
      <div>
        <p className={cn("text-[11px] font-bold uppercase tracking-wider", COLORS[index])}>{FULL_SCOPES[index].label}</p>
        <h3 className="break-words font-bold">{str(temas[String(q)]) || "Sem tema"}</h3>
      </div>
      {TARGETS.map(([k, label]) => {
        const items = texts(temas[`${k}_q${q}`]);
        return (
          <div key={k}>
            <p className="text-xs text-muted-foreground">{label}</p>
            {items.length ? (
              <ul className="list-disc space-y-1 pl-4 text-sm">{items.map((item, i) => <li key={i} className="break-words">{item}</li>)}</ul>
            ) : (
              <p className="text-sm text-muted-foreground">—</p>
            )}
          </div>
        );
      })}
    </article>
  );
}

/** Clientes pagantes citados nas metas, trimestre a trimestre. */
function Ladder({ plans }: { plans: Plans }) {
  return (
    <div className="overflow-x-auto rounded-2xl border border-border bg-card p-4">
      <p className="mb-2 flex items-center gap-2 text-[11px] font-bold uppercase tracking-wider text-amber-500">
        <TrendingUp className="size-3.5" aria-hidden />Clientes pagantes nas metas (T1 · T2 · T3 · T4) — piso do Geral: {CLIENT_FLOOR} por ano
      </p>
      <table className="w-full min-w-[520px] text-left text-sm tabular-nums">
        <tbody>
          {YEARS.map((y, i) => (
            <tr key={y} className="border-t border-border">
              <th className="w-20 py-2">{y}</th>
              {plans.map((years, s) => {
                const values = QUARTERS.map((q) => clientsIn(obj(years[i].temasTrimestres), q));
                const low = s === 0 && Math.max(0, ...values.map((v) => v ?? 0)) < CLIENT_FLOOR;
                return (
                  <td key={FULL_SCOPES[s].key} className={cn("py-2", low && "text-amber-500")}>
                    <span className={cn("mr-2 text-xs", COLORS[s])}>{FULL_SCOPES[s].label.replace(`${P.name} `, "")}</span>
                    {values.map((v) => v ?? "—").join(" · ")}
                  </td>
                );
              })}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
