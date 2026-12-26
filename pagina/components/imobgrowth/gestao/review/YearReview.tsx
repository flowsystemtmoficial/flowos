"use client";

// Conselho Anual: ritmo contra relógio, os quatro trimestres lado a lado, a carta do ano e a ponte para o próximo.
import { ArrowRight, Gauge } from "lucide-react";
import { clockOf, reviewOf, scoreOf, targetsIn } from "@/lib/imob-gestao/ciclos";
import { str } from "@/lib/imob-gestao/mapping";
import { YEARS } from "@/lib/imob-gestao/prompts/odisseia";
import { cn } from "@/lib/utils";
import { useOdisseia } from "../OdisseiaScreen";
import { Climb, QUARTERS } from "../strategy-parts";
import { MentorButton } from "./MentorButton";
import { DefineLink, Notes, Ring, SaveBar, useReview, type ScreenProps } from "./parts";

const VERDICT: Record<string, [string, string]> = {
  manter: ["Manter a rota", "text-emerald-500"],
  ajustar: ["Ajustar", "text-amber-500"],
  cortar: ["Cortar", "text-rose-500"],
};

export function YearReview(props: ScreenProps) {
  const { ano, produto, temas, palavra, open } = props;
  const review = useReview(props, "ano");
  const clock = clockOf(ano);
  const quarters = QUARTERS.map((q) => {
    const saved = reviewOf(temas, "trimestre", q);
    return { q, veredito: saved.veredito, score: scoreOf(targetsIn(temas, q), saved.itens) };
  });
  const total = quarters.reduce((sum, x) => sum + x.score.total, 0);
  const done = total ? Math.round((quarters.reduce((sum, x) => sum + x.score.points, 0) / total) * 100) : null;
  const gap = (done ?? 0) - clock.pct;
  const [pace, tone, advice] = done === null
    ? ["Sem alvos", "text-muted-foreground", "Sem alvos no mapa não há ritmo para medir."]
    : !clock.started
      ? ["Ainda não começou", "text-violet-500", "A corrida não largou. Revise se cada trimestre tem alvos que você defenderia hoje."]
      : gap >= 5
        ? ["Adiantado", "text-emerald-500", "Você está na frente do relógio. Hora de antecipar a aposta do próximo trimestre."]
        : gap > -10
          ? ["No ritmo", "text-amber-500", "Entrega e calendário andam juntos. Proteja o foco."]
          : ["Atrás", "text-rose-500", "O calendário está ganhando. Corte o que não move as metas."];
  const last = ano >= YEARS[YEARS.length - 1];
  const next = useOdisseia(produto, last ? ano : ano + 1);

  return (
    <div className="space-y-4">
      <div className="rounded-3xl border border-amber-500/30 bg-gradient-to-br from-amber-500/20 via-card to-card p-6 md:p-8">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <p className="text-[11px] font-bold uppercase tracking-[0.2em] text-amber-500">Ano de {ano}</p>
          <MentorButton ciclo="ano" produto={produto} ano={ano} unsaved={review.changed} />
        </div>
        <h2 className="break-words text-3xl font-black tracking-tight md:text-5xl">{palavra || "Ano sem tema"}</h2>
        <p className="mt-1 max-w-2xl text-sm text-muted-foreground">{str(temas.dir_ano) || <>Sem direcionamento central. <DefineLink /></>}</p>
      </div>

      <div className="grid gap-4 rounded-2xl border border-border bg-card p-5 md:grid-cols-[1fr_2fr] md:items-center">
        <div>
          <p className="flex items-center gap-2 text-[11px] font-bold uppercase tracking-wider text-muted-foreground">
            <Gauge className="size-3.5" aria-hidden />Ritmo × Relógio
          </p>
          <p className={cn("text-3xl font-black", tone)}>{pace}</p>
          <p className="text-sm text-muted-foreground">{advice}</p>
        </div>
        <div className="space-y-3">
          {([["Alvos entregues", done ?? 0, "bg-emerald-500"], ["Ano percorrido", clock.pct, "bg-violet-500"]] as const).map(([label, pct, bar]) => (
            <div key={label}>
              <p className="flex justify-between text-xs"><span>{label}</span><strong className="tabular-nums">{pct}%</strong></p>
              <div className="mt-1 h-3 overflow-hidden rounded-full bg-muted">
                <div className={cn("h-full rounded-full", bar)} style={{ width: `${pct}%` }} />
              </div>
            </div>
          ))}
        </div>
      </div>

      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        {quarters.map(({ q, veredito, score }) => (
          <button key={q} type="button" onClick={() => open("trimestre", q)}
            className="flex cursor-pointer flex-col items-center gap-2 rounded-2xl border border-border bg-card p-4 text-center transition hover:border-violet-500/60">
            <span className="text-[11px] font-bold uppercase tracking-wider text-violet-500">{q}º tri</span>
            <span className="break-words font-bold">{str(temas[String(q)]) || "Sem tema"}</span>
            <Ring pct={score.pct} />
            <span className="text-xs text-muted-foreground">{str(temas[`papel_${q}`]) || "Papel não definido"}</span>
            <span className={cn("text-xs font-semibold", VERDICT[veredito]?.[1] ?? "text-muted-foreground")}>{VERDICT[veredito]?.[0] ?? "Sem veredito"}</span>
          </button>
        ))}
      </div>

      <Climb temas={temas} />

      <Notes draft={review.draft} onChange={review.note} fields={[
        ["provou", "O que o ano provou", "Que hipótese virou fato?"],
        ["abandonar", "O que abandonar", "O que não entra no próximo ano?"],
        ["aposta", "A próxima aposta", "Em uma frase, onde você dobra a mão?"],
      ]} />

      {!last && (
        <div className="flex flex-wrap items-center gap-3 rounded-2xl border border-dashed border-violet-500/50 p-4 text-sm">
          <span className="font-bold">{ano} · {palavra || "sem tema"}</span>
          <ArrowRight className="size-4 text-violet-500" aria-hidden />
          <span>
            <strong>{ano + 1} · {next.palavra || "sem tema"}</strong>
            {str(next.temas.dir_ano) && <span className="block text-muted-foreground">{str(next.temas.dir_ano)}</span>}
          </span>
        </div>
      )}

      <SaveBar changed={review.changed} busy={review.busy} savedAt={review.savedAt} onSave={() => void review.submit()} />
    </div>
  );
}
