"use client";

// Missão da Semana: um alvo, um veredito e o ano inteiro em 52 quadrados.
import { Flame } from "lucide-react";
import { currentWeek, clockOf, MONTHS, monthOfWeek, reviewOf, streakOf, weeksOfMonth } from "@/lib/imob-gestao/ciclos";
import { str } from "@/lib/imob-gestao/mapping";
import { cn } from "@/lib/utils";
import { MentorButton } from "./MentorButton";
import { DefineLink, Notes, Pick, SaveBar, statusOptions, useReview, type ScreenProps } from "./parts";

const HEAT: Record<string, string> = { feito: "bg-emerald-500", parcial: "bg-amber-500", nao: "bg-rose-500" };

export function WeekReview(props: ScreenProps & { numero: number }) {
  const { numero, ano, temas, open } = props;
  const review = useReview(props, "semana", numero);
  const alvo = str(temas[`sem_${numero}_alvo`]);
  const mes = monthOfWeek(numero);
  const role = weeksOfMonth(mes).indexOf(numero);
  const streak = streakOf(temas, ano);
  const today = clockOf(ano).started ? currentWeek(ano) : 0;

  return (
    <div className="space-y-4">
      <div className="relative overflow-hidden rounded-3xl border border-emerald-500/30 bg-gradient-to-br from-emerald-600/20 via-card to-card p-6 text-center md:p-10">
        <p className="text-[11px] font-bold uppercase tracking-[0.2em] text-emerald-500">
          Semana {numero} · {MONTHS[mes - 1]}{role === 3 ? " · Revisão mensal" : role === 4 ? " · Realinhamento" : ""}
        </p>
        <h2 className="mx-auto mt-3 max-w-3xl break-words text-3xl font-black tracking-tight md:text-5xl">{alvo || "Semana sem missão"}</h2>
        {!alvo && <p className="mt-2 text-sm text-muted-foreground">Sem alvo, a semana é decidida pela urgência dos outros. <DefineLink /></p>}
        <div className="mt-6 flex justify-center">
          <Pick big options={statusOptions(["Cumpri", "Parcial", "Não cumpri"])} value={review.draft.veredito} onPick={review.verdict} />
        </div>
        <div className="mt-4">
          <MentorButton ciclo="semana" numero={numero} produto={props.produto} ano={ano} unsaved={review.changed} />
        </div>
      </div>

      <Notes draft={review.draft} onChange={review.note} fields={[
        ["vitoria", "Vitória", "O que avançou de verdade?"],
        ["trava", "Trava", "O que segurou o resultado?"],
        ["proximo", "Próximo passo", "A primeira ação da semana que vem"],
      ]} />

      <div className="rounded-2xl border border-border bg-card p-4">
        <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
          <p className="text-[11px] font-bold uppercase tracking-wider text-muted-foreground">O ano em semanas</p>
          <p className="flex items-center gap-1.5 text-sm font-bold">
            <Flame className={cn("size-4", streak ? "text-orange-500" : "text-muted-foreground")} aria-hidden />
            {streak} {streak === 1 ? "semana cumprida" : "semanas cumpridas"} em sequência
          </p>
        </div>
        <div className="space-y-1.5">
          {[1, 2, 3, 4].map((q) => (
            <div key={q} className="flex items-center gap-2">
              <span className="w-6 text-[11px] font-bold text-muted-foreground">T{q}</span>
              <div className="grid flex-1 grid-cols-[repeat(13,minmax(0,1fr))] gap-1">
                {Array.from({ length: 13 }, (_, i) => (q - 1) * 13 + i + 1).map((s) => {
                  const veredito = reviewOf(temas, "semana", s).veredito;
                  const target = str(temas[`sem_${s}_alvo`]);
                  return (
                    <button key={s} type="button" aria-label={`Semana ${s}`} title={`Semana ${s}${target ? `: ${target}` : ""}`} onClick={() => open("semana", s)}
                      className={cn("h-7 cursor-pointer rounded-md text-[10px] tabular-nums transition hover:ring-2 hover:ring-violet-500",
                        HEAT[veredito] ? `${HEAT[veredito]} font-bold text-white` : target ? "bg-muted" : "border border-dashed border-border text-muted-foreground",
                        s === today && "outline outline-2 outline-violet-500",
                        s === numero && "ring-2 ring-foreground")}>
                      {s}
                    </button>
                  );
                })}
              </div>
            </div>
          ))}
        </div>
      </div>

      <SaveBar changed={review.changed} busy={review.busy} savedAt={review.savedAt} onSave={() => void review.submit()} />
    </div>
  );
}
