"use client";

// Revisão de Ciclos: o plano da Odisseia confrontado com o que aconteceu (ano, trimestre, mês e semana).
import { ChevronLeft, ChevronRight } from "lucide-react";
import { useRouter } from "next/navigation";
import { Fragment, useRef, useState } from "react";
import { clockOf, currentWeek, MONTHS, monthOfWeek, quarterOfMonth, type Ciclo } from "@/lib/imob-gestao/ciclos";
import { str, type Obj } from "@/lib/imob-gestao/mapping";
import { YEARS } from "@/lib/imob-gestao/prompts/odisseia";
import { Btn, Page, QueryState } from "../../app/ui";
import { SCOPES, YearChips, Chips, defaultYear, useOdisseia } from "../OdisseiaScreen";
import { MonthReview } from "./MonthReview";
import { QuarterReview } from "./QuarterReview";
import { WeekReview } from "./WeekReview";
import { YearReview } from "./YearReview";

const TITLES: Record<Ciclo, [string, string]> = {
  ano: ["Conselho Anual", "O ano está no rumo?"],
  trimestre: ["Placar do Trimestre", "O que entregamos?"],
  mes: ["Marco do Mês", "O entregável saiu?"],
  semana: ["Missão da Semana", "Cumpri a missão?"],
};
const SCREENS = { ano: YearReview, trimestre: QuarterReview, mes: MonthReview, semana: WeekReview };

/** Escolhas que sobrevivem à troca de tela (só mudam por clique). Período nulo = o de hoje. */
export const memory: { ano: number | null; trimestre: number | null; mes: number | null; semana: number | null } = {
  ano: null, trimestre: null, mes: null, semana: null,
};

export function ReviewScreen({ ciclo }: { ciclo: Ciclo }) {
  const router = useRouter();
  const dirty = useRef(false);
  const [choice, setChoice] = useState(() => ({ ...memory }));
  const ano = choice.ano ?? defaultYear();
  const week = currentWeek(ano);
  const period = {
    ano: 0,
    trimestre: choice.trimestre ?? quarterOfMonth(monthOfWeek(week)),
    mes: choice.mes ?? monthOfWeek(week),
    semana: choice.semana ?? week,
  };
  const numero = period[ciclo];
  // SCOPES tem tamanho fixo: a ordem dos hooks não muda.
  const geral = useOdisseia("", ano), app = useOdisseia("app", ano), web = useOdisseia("web", ano), sites = useOdisseia("sites", ano);
  const loaded = [geral, app, web, sites];
  const pending = loaded.find((l) => !l.q.data);
  const scopes = loaded.map(({ temas, palavra }, i) => ({ produto: SCOPES[i][0], label: SCOPES[i][1], temas, palavra }));

  const discard = () => !dirty.current || window.confirm("Descartar a revisão não salva?");
  const change = (next: Partial<typeof memory>) => {
    if (!discard()) return;
    dirty.current = false;
    Object.assign(memory, next);
    setChoice({ ...memory });
  };
  const open = (target: Ciclo, value?: number) => {
    if (!discard()) return;
    dirty.current = false;
    if (target !== "ano" && value) memory[target] = value;
    router.push(`/gestao/revisao/${target}`);
  };

  const [title, question] = TITLES[ciclo];
  const clock = clockOf(YEARS[0]);
  const Screen = SCREENS[ciclo];
  return (
    <Page title={title} subtitle={question}>
      <YearChips value={ano} onChange={(value) => change({ ano: value })} />
      {ciclo === "trimestre" && (
        <Chips options={[1, 2, 3, 4].map((q) => [q, `${q}º tri`] as [number, string])} value={numero} onChange={(trimestre) => change({ trimestre })} />
      )}
      {ciclo === "mes" && (
        <Chips options={MONTHS.map((name, i) => [i + 1, name.slice(0, 3)] as [number, string])} value={numero} onChange={(mes) => change({ mes })} />
      )}
      {ciclo === "semana" && (
        <div className="flex items-center gap-2">
          <Btn variant="ghost" aria-label="Semana anterior" disabled={numero <= 1} onClick={() => change({ semana: numero - 1 })}><ChevronLeft className="size-4" /></Btn>
          <span className="min-w-28 text-center text-sm font-bold">Semana {numero}</span>
          <Btn variant="ghost" aria-label="Próxima semana" disabled={numero >= 52} onClick={() => change({ semana: numero + 1 })}><ChevronRight className="size-4" /></Btn>
          {numero !== week && <Btn variant="ghost" onClick={() => change({ semana: null })}>Hoje</Btn>}
        </div>
      )}
      {!clock.started && (
        <p className="rounded-xl border border-dashed border-violet-500/40 bg-violet-500/10 px-4 py-2 text-sm">
          <strong>Pré-temporada.</strong> Faltam {clock.big} {clock.label}. Use este tempo para deixar o plano sem buracos.
        </p>
      )}
      {pending ? (
        <QueryState q={pending.q} />
      ) : (
        <>
          <Why ciclo={ciclo} numero={numero} ano={ano} palavra={geral.palavra} temas={geral.temas} />
          <Screen key={`${ano}-${numero}`} numero={numero} ano={ano} scopes={scopes} dirty={dirty} open={open} />
        </>
      )}
    </Page>
  );
}

/** A trilha do porquê na Odisseia Geral: do tema do ano até o alvo do período. */
function Why({ ciclo, numero, ano, palavra, temas }: { ciclo: Ciclo; numero: number; ano: number; palavra: string; temas: Obj }) {
  const mes = ciclo === "semana" ? monthOfWeek(numero) : numero;
  const tri = ciclo === "trimestre" ? numero : quarterOfMonth(mes);
  const steps: [string, string][] = [[String(ano), palavra]];
  if (ciclo !== "ano") steps.push([`${tri}º tri`, str(temas[String(tri)])]);
  if (ciclo === "mes" || ciclo === "semana") steps.push([MONTHS[mes - 1], str(temas[`mes_${mes}_marco`]) || str(temas[`mes_${mes}_tema`])]);
  if (ciclo === "semana") steps.push([`Semana ${numero}`, str(temas[`sem_${numero}_alvo`])]);
  return (
    <ol aria-label="Por que este ciclo importa" className="flex flex-wrap items-center gap-1.5 text-xs">
      {steps.map(([label, text], i) => (
        <Fragment key={label}>
          {i > 0 && <ChevronRight aria-hidden className="size-3.5 text-muted-foreground" />}
          <li className="max-w-64 truncate rounded-full border border-border bg-card px-3 py-1" title={text}>
            <span className="font-bold text-violet-500">{label}</span> {text || <span className="text-muted-foreground">sem definição</span>}
          </li>
        </Fragment>
      ))}
    </ol>
  );
}
