"use client";

// Marco do Mês: o entregável de cada Odisseia, a pergunta da revisão e as semanas que levaram até ele.
import { Milestone } from "lucide-react";
import { MONTHS, quarterOfMonth, reviewOf, targetsIn, weeksOfMonth } from "@/lib/imob-gestao/ciclos";
import { str } from "@/lib/imob-gestao/mapping";
import { cn } from "@/lib/utils";
import { MentorButton } from "./MentorButton";
import { DefineLink, Notes, Pick, SaveBar, ScopeName, statusOptions, STATUS_STYLE, useReviews, type ScreenProps } from "./parts";

export function MonthReview(props: ScreenProps & { numero: number }) {
  const { numero: m, ano, scopes, open } = props;
  const review = useReviews(props, "mes", m);
  const q = quarterOfMonth(m);

  return (
    <div className="space-y-4">
      <div className="space-y-4 rounded-3xl border border-sky-500/30 bg-gradient-to-br from-sky-600/20 via-card to-card p-6 md:p-8">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <p className="flex items-center gap-2 text-[11px] font-bold uppercase tracking-[0.2em] text-sky-500">
            <Milestone className="size-3.5" aria-hidden />Marcos de {MONTHS[m - 1]} de {ano}
          </p>
          <MentorButton ciclo="mes" numero={m} ano={ano} unsaved={review.changed} />
        </div>
        <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
          {scopes.map((s, i) => {
            const marco = str(s.temas[`mes_${m}_marco`]);
            const tema = str(s.temas[`mes_${m}_tema`]);
            return (
              <div key={s.produto} className="flex min-w-0 flex-col gap-3 rounded-2xl border border-border bg-card p-4">
                <ScopeName index={i} label={tema ? `${s.label} · ${tema}` : s.label} />
                <h2 className="break-words text-xl font-black tracking-tight">{marco || "Mês sem entregável"}</h2>
                {!marco && <DefineLink />}
                <p className="flex-1 border-l-2 border-sky-500 pl-3 text-sm italic">
                  {str(s.temas[`mes_${m}_revisao`]) || "O que este mês provou sobre a sua aposta?"}
                </p>
                <Pick options={statusOptions(["Entregue", "Parcial", "Não saiu"])} value={review.drafts[i].veredito} onPick={(v) => review.verdict(i, v)} />
              </div>
            );
          })}
        </div>
      </div>

      <ol className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
        {weeksOfMonth(m).map((w) => (
          <li key={w}>
            <button type="button" onClick={() => open("semana", w)}
              className="h-full w-full cursor-pointer space-y-2 rounded-2xl border border-border bg-card p-3 text-left transition hover:border-violet-500/60">
              <span className="text-[11px] font-bold uppercase tracking-wider">Semana {w}</span>
              {scopes.map((s, i) => {
                const veredito = reviewOf(s.temas, "semana", w).veredito;
                return (
                  <span key={s.produto} className="block">
                    <ScopeName index={i} label={s.label} />
                    <span className="block break-words text-sm">{str(s.temas[`sem_${w}_alvo`]) || "Sem alvo"}</span>
                    <span className={cn("mt-1 inline-block rounded-full border px-2 text-[11px]",
                      veredito in STATUS_STYLE ? STATUS_STYLE[veredito as keyof typeof STATUS_STYLE] : "border-border text-muted-foreground")}>
                      {{ feito: "Cumprida", parcial: "Parcial", nao: "Não cumprida" }[veredito] ?? "Sem revisão"}
                    </span>
                  </span>
                );
              })}
            </button>
          </li>
        ))}
      </ol>

      <Notes draft={review.drafts[0]} onChange={review.note} fields={[
        ["funcionou", "Funcionou", "O que repetir?"],
        ["travou", "Travou", "Onde o mês perdeu força?"],
        ["muda", "Muda", "O que será diferente no próximo?"],
      ]} />

      <details className="rounded-2xl border border-border bg-card p-4">
        <summary className="cursor-pointer text-sm font-semibold">Alvos do {q}º trimestre que este mês serve</summary>
        <div className="mt-3 grid gap-3 md:grid-cols-2 xl:grid-cols-4">
          {scopes.map((s, i) => {
            const targets = targetsIn(s.temas, q);
            return (
              <div key={s.produto}>
                <ScopeName index={i} label={s.label} />
                <ul className="mt-1 list-disc space-y-1 pl-5 text-sm">
                  {targets.map((t, n) => <li key={n} className="break-words">{t.texto}</li>)}
                </ul>
                {!targets.length && <p className="text-sm text-muted-foreground">Nenhum alvo. <DefineLink /></p>}
              </div>
            );
          })}
        </div>
      </details>

      <SaveBar changed={review.changed} busy={review.busy} savedAt={review.savedAt} onSave={() => void review.submit()} />
    </div>
  );
}
