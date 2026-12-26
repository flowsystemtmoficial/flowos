"use client";

// Marco do Mês: o entregável, a pergunta da revisão e as semanas que levaram até ele.
import { Milestone } from "lucide-react";
import { MONTHS, quarterOfMonth, reviewOf, targetsIn, weeksOfMonth } from "@/lib/imob-gestao/ciclos";
import { str } from "@/lib/imob-gestao/mapping";
import { cn } from "@/lib/utils";
import { MentorButton } from "./MentorButton";
import { DefineLink, Notes, Pick, SaveBar, statusOptions, STATUS_STYLE, useReview, type ScreenProps } from "./parts";

export function MonthReview(props: ScreenProps & { numero: number }) {
  const { numero: m, ano, temas, open } = props;
  const review = useReview(props, "mes", m);
  const marco = str(temas[`mes_${m}_marco`]);
  const tema = str(temas[`mes_${m}_tema`]);
  const q = quarterOfMonth(m);
  const targets = targetsIn(temas, q);

  return (
    <div className="space-y-4">
      <div className="rounded-3xl border border-sky-500/30 bg-gradient-to-br from-sky-600/20 via-card to-card p-6 md:p-8">
        <p className="flex items-center gap-2 text-[11px] font-bold uppercase tracking-[0.2em] text-sky-500">
          <Milestone className="size-3.5" aria-hidden />Marco de {MONTHS[m - 1]} de {ano}{tema && ` · ${tema}`}
        </p>
        <h2 className="mt-2 max-w-3xl break-words text-2xl font-black tracking-tight md:text-4xl">{marco || "Mês sem entregável"}</h2>
        {!marco && <p className="mt-1 text-sm text-muted-foreground">Sem marco não há como saber se o mês valeu. <DefineLink /></p>}
        <p className="mt-4 border-l-2 border-sky-500 pl-3 text-sm italic">
          {str(temas[`mes_${m}_revisao`]) || "O que este mês provou sobre a sua aposta?"}
        </p>
        <div className="mt-5 flex flex-wrap items-center justify-between gap-3">
          <Pick big options={statusOptions(["Entregue", "Parcial", "Não saiu"])} value={review.draft.veredito} onPick={review.verdict} />
          <MentorButton ciclo="mes" numero={m} produto={props.produto} ano={ano} unsaved={review.changed} />
        </div>
      </div>

      <ol className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
        {weeksOfMonth(m).map((s) => {
          const veredito = reviewOf(temas, "semana", s).veredito;
          return (
            <li key={s}>
              <button type="button" onClick={() => open("semana", s)}
                className={cn("h-full w-full cursor-pointer rounded-2xl border border-t-4 bg-card p-3 text-left transition hover:border-violet-500/60",
                  veredito in STATUS_STYLE ? STATUS_STYLE[veredito as keyof typeof STATUS_STYLE] : "border-border")}>
                <span className="text-[11px] font-bold uppercase tracking-wider">Semana {s}</span>
                <span className="mt-1 block break-words text-sm text-foreground">{str(temas[`sem_${s}_alvo`]) || "Sem alvo"}</span>
                <span className="mt-2 block text-xs text-muted-foreground">
                  {{ feito: "Cumprida", parcial: "Parcial", nao: "Não cumprida" }[veredito] ?? "Sem revisão"}
                </span>
              </button>
            </li>
          );
        })}
      </ol>

      <Notes draft={review.draft} onChange={review.note} fields={[
        ["funcionou", "Funcionou", "O que repetir?"],
        ["travou", "Travou", "Onde o mês perdeu força?"],
        ["muda", "Muda", "O que será diferente no próximo?"],
      ]} />

      <details className="rounded-2xl border border-border bg-card p-4">
        <summary className="cursor-pointer text-sm font-semibold">Alvos do {q}º trimestre que este mês serve ({targets.length})</summary>
        <ul className="mt-3 list-disc space-y-1 pl-5 text-sm">
          {targets.map((t, i) => <li key={i} className="break-words">{t.texto}</li>)}
        </ul>
        {!targets.length && <p className="mt-2 text-sm text-muted-foreground">Nenhum alvo. <DefineLink /></p>}
      </details>

      <SaveBar changed={review.changed} busy={review.busy} savedAt={review.savedAt} onSave={() => void review.submit()} />
    </div>
  );
}
