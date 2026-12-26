"use client";

// Missão da Semana: a missão de cada Odisseia, um veredito para cada e o ano inteiro em 52 quadrados.
import { Flame } from "lucide-react";
import { currentWeek, clockOf, MONTHS, monthOfWeek, reviewOf, streakBy, weeksOfMonth } from "@/lib/imob-gestao/ciclos";
import { str } from "@/lib/imob-gestao/mapping";
import { cn } from "@/lib/utils";
import { MentorButton } from "./MentorButton";
import { DefineLink, Notes, Pick, SaveBar, ScopeName, statusOptions, useReviews, type Scope, type ScreenProps } from "./parts";

const HEAT: Record<string, string> = { feito: "bg-emerald-500", parcial: "bg-amber-500", nao: "bg-rose-500" };

/** A semana no conjunto: cumprida só quando toda Odisseia com missão foi cumprida. */
function weekVerdict(scopes: Scope[], week: number) {
  const list = scopes
    .map((s) => ({ alvo: str(s.temas[`sem_${week}_alvo`]), veredito: reviewOf(s.temas, "semana", week).veredito }))
    .filter((x) => x.alvo || x.veredito);
  if (!list.some((x) => x.veredito)) return "";
  if (list.every((x) => x.veredito === "feito")) return "feito";
  return list.every((x) => x.veredito === "nao") ? "nao" : "parcial";
}

export function WeekReview(props: ScreenProps & { numero: number }) {
  const { numero, ano, scopes, open } = props;
  const review = useReviews(props, "semana", numero);
  const mes = monthOfWeek(numero);
  const role = weeksOfMonth(mes).indexOf(numero);
  const streak = streakBy((w) => weekVerdict(scopes, w), ano);
  const today = clockOf(ano).started ? currentWeek(ano) : 0;

  return (
    <div className="space-y-4">
      <div className="space-y-4 rounded-3xl border border-emerald-500/30 bg-gradient-to-br from-emerald-600/20 via-card to-card p-6 md:p-8">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <p className="text-[11px] font-bold uppercase tracking-[0.2em] text-emerald-500">
            Semana {numero} · {MONTHS[mes - 1]}{role === 3 ? " · Revisão mensal" : role === 4 ? " · Realinhamento" : ""}
          </p>
          <MentorButton ciclo="semana" numero={numero} ano={ano} unsaved={review.changed} />
        </div>
        <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
          {scopes.map((s, i) => {
            const alvo = str(s.temas[`sem_${numero}_alvo`]);
            return (
              <div key={s.produto} className="flex min-w-0 flex-col gap-3 rounded-2xl border border-border bg-card p-4">
                <ScopeName index={i} label={s.label} />
                <h2 className="flex-1 break-words text-xl font-black tracking-tight">{alvo || "Semana sem missão"}</h2>
                {!alvo && <DefineLink />}
                <Pick options={statusOptions(["Cumpri", "Parcial", "Não cumpri"])} value={review.drafts[i].veredito} onPick={(v) => review.verdict(i, v)} />
              </div>
            );
          })}
        </div>
      </div>

      <Notes draft={review.drafts[0]} onChange={review.note} fields={[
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
                {Array.from({ length: 13 }, (_, i) => (q - 1) * 13 + i + 1).map((w) => {
                  const veredito = weekVerdict(scopes, w);
                  const goals = scopes.map((s) => [s.label, str(s.temas[`sem_${w}_alvo`])]).filter(([, alvo]) => alvo);
                  return (
                    <button key={w} type="button" aria-label={`Semana ${w}`} onClick={() => open("semana", w)}
                      title={[`Semana ${w}`, ...goals.map(([label, alvo]) => `${label}: ${alvo}`)].join("\n")}
                      className={cn("h-7 cursor-pointer rounded-md text-[10px] tabular-nums transition hover:ring-2 hover:ring-violet-500",
                        HEAT[veredito] ? `${HEAT[veredito]} font-bold text-white` : goals.length ? "bg-muted" : "border border-dashed border-border text-muted-foreground",
                        w === today && "outline outline-2 outline-violet-500",
                        w === numero && "ring-2 ring-foreground")}>
                      {w}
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
