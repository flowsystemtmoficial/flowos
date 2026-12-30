"use client";

// Mesa de Comando do Mapeamento: a aposta, a próxima jogada, a rota, as três frentes e o veredito.
import { ArrowRight, Check, Flag, Zap } from "lucide-react";
import { MotionConfig, motion } from "motion/react";
import Link from "next/link";
import { Card, Pill } from "@/components/imobgrowth/app/ui";
import { useWorkspace, type Market } from "@/lib/gestao/business";
import { focusNiche, monthlyLoss, nichePersonas, str, type Obj } from "@/lib/gestao/mapping";
import { P } from "@/lib/gestao/product";
import { dossier } from "@/lib/gestao/prompts/mapping";
import { FULL_SCOPES } from "@/lib/gestao/prompts/mentor-geral";
import { visaoPrompt } from "@/lib/gestao/prompts/mentor-visao";
import { INFRA_KEY, useAln } from "@/lib/gestao/queries";
import { money } from "@/lib/gestao/tenants";
import type { BuMetrics } from "@/lib/gestao/types";
import { cn } from "@/lib/utils";
import { AiButton, ExportButton } from "../AiTools";
import { Kicker } from "../market/parts";
import { useScopeYears } from "../OdisseiaScreen";
import type { Team } from "../team/model";
import { Fronts } from "./Fronts";
import { MentorNotes } from "./MentorNotes";
import { readOverview, type Overview, type Step } from "./model";
import { Verdict } from "./Verdict";

export function OverviewRoom({ market }: { market: Market }) {
  const infra = useWorkspace().data?.infra;
  const personas = useAln<{ personas?: Obj[] }>("listBusiness").data?.personas;
  const persona = nichePersonas(personas, infra?.id, focusNiche(market))[0];
  const allPersonas = nichePersonas(personas, infra?.id, undefined);
  const view = readOverview(market, persona);
  const doc = dossier(market, P.name, allPersonas);
  const filled = view.steps.some((s) => s.done);
  const team = useAln<Team>("getEquipe");
  const metrics = useAln<BuMetrics>("getBuMetrics", { key: INFRA_KEY });
  // FULL_SCOPES é fixo por página: a ordem dos hooks não muda.
  // eslint-disable-next-line react-hooks/rules-of-hooks
  const scopes = FULL_SCOPES.map((s) => useScopeYears(s.produto));
  const goals = scopes.flat();
  const goalsFailed = goals.some((q) => q.error);
  const hint = [
    !filled && "Preencha o mapeamento antes de pedir a mentoria.",
    team.error && "Não deu para carregar a equipe: o briefing sai sem ela.",
    goalsFailed && "Não deu para carregar as metas: o briefing sai sem elas.",
  ].filter(Boolean).join(" ");
  const mentor = team.isLoading || metrics.isLoading || goals.some((q) => q.isLoading)
    ? <span className="text-sm text-muted-foreground">Preparando o mentor…</span>
    : <AiButton label="Mentor IA" title="Mentor IA · Visão" hint={hint || undefined}
        prompt={() => visaoPrompt({
          market, personas: allPersonas, team: team.data, kpis: metrics.data?.kpis,
          plans: goals.every((q) => q.data) ? scopes.map((scope) => scope.map((q) => q.data!)) : undefined,
        })} />;
  return (
    <MotionConfig reducedMotion="user">
      <Command view={view} persona={persona}
        actions={
          <div className="flex flex-wrap items-center gap-2">
            {mentor}
            <MentorNotes market={market} />
            <ExportButton title={doc.title} name={`${P.name}_dossie_de_mercado`} body={filled ? doc.body : ""} json={doc.data} />
          </div>
        } />
      <Route steps={view.steps} />
      <Fronts view={view} persona={persona} />
      <Verdict market={market} view={view} content={doc.body} ready={filled} />
    </MotionConfig>
  );
}

function Command({ view, persona, actions }: { view: Overview; persona: Obj | undefined; actions: React.ReactNode }) {
  const { map, focus, pains, steps, last, due, overdue, move } = view;
  const thesis = str(map.tese_uma_linha);
  const loss = monthlyLoss(focus);
  const mark = (value: string, empty: string) =>
    value ? <b className="text-foreground">{value}</b> : <span className="italic">{empty}</span>;
  return (
    <Card className="relative overflow-hidden border-primary/30 bg-linear-to-br from-primary/20 via-card to-card p-5 md:p-8">
      <div aria-hidden className="pointer-events-none absolute -top-40 -right-24 size-112 rounded-full bg-primary/25 blur-3xl" />
      {/* Grade de mapa de campanha ao fundo. */}
      <div aria-hidden className="pointer-events-none absolute inset-0 opacity-[0.07] [mask-image:radial-gradient(ellipse_at_top_right,black,transparent_70%)]"
        style={{ backgroundImage: "linear-gradient(currentColor 1px, transparent 1px), linear-gradient(90deg, currentColor 1px, transparent 1px)", backgroundSize: "32px 32px" }} />
      <div className="relative space-y-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap items-center gap-2">
            <Kicker className="text-primary">Mesa de comando</Kicker>
            {last && <Pill color={overdue ? "#F59E0B" : "#10B981"}>{overdue ? `Revisão venceu em ${due!.toLocaleDateString("pt-BR")}` : `Atualizado em ${last.toLocaleDateString("pt-BR")}`}</Pill>}
          </div>
          {actions}
        </div>

        <div className="grid items-center gap-6 lg:grid-cols-[minmax(0,1fr)_auto]">
          <div className="space-y-4">
            <motion.p initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }}
              className={cn("text-2xl font-black leading-tight tracking-tight text-balance md:text-4xl", !thesis && "text-muted-foreground")}>
              {thesis || "A tese do mercado ainda não foi escrita."}
            </motion.p>
            <p className="max-w-3xl text-sm text-muted-foreground md:text-base">
              Para {mark(str(persona?.name), "persona a definir")}, no nicho {mark(str(focus?.name), "a escolher")}, a dor principal é{" "}
              {mark(str(pains[0]?.title), "a mapear")} e a perda estimada é de {mark(loss > 0 ? `${money(loss)} por mês` : "", "conta a fazer")}.
            </p>
          </div>
          <Readiness steps={steps} />
        </div>

        <Link href={move.href} className="group flex items-center gap-3 rounded-2xl border border-primary/40 bg-background/60 p-3 backdrop-blur transition hover:border-primary md:p-4">
          <span aria-hidden className="flex size-10 shrink-0 items-center justify-center rounded-xl bg-primary text-primary-foreground shadow-[0_0_24px] shadow-primary/50">
            <Zap className="size-5" />
          </span>
          <span className="min-w-0 flex-1">
            <Kicker className="text-primary">Próxima jogada</Kicker>
            <span className="block font-bold">{move.title}</span>
            <span className="block text-xs text-muted-foreground">{move.detail}</span>
          </span>
          <ArrowRight aria-hidden className="size-5 shrink-0 text-primary transition-transform group-hover:translate-x-1" />
        </Link>
      </div>
    </Card>
  );
}

/** Anel com quanto do dossiê está mapeado. */
function Readiness({ steps }: { steps: Step[] }) {
  const done = steps.filter((s) => s.done).length;
  const R = 52, LENGTH = 2 * Math.PI * R;
  return (
    <div role="img" aria-label={`${done} de ${steps.length} blocos mapeados`} className="relative mx-auto size-36 md:size-40">
      <svg viewBox="0 0 120 120" className="size-full -rotate-90">
        <circle cx="60" cy="60" r={R} fill="none" strokeWidth="10" className="stroke-muted" />
        {done > 0 && (
          <motion.circle cx="60" cy="60" r={R} fill="none" strokeWidth="10" strokeLinecap="round" className="stroke-primary drop-shadow-[0_0_6px_var(--primary)]"
            strokeDasharray={LENGTH} initial={{ strokeDashoffset: LENGTH }} animate={{ strokeDashoffset: LENGTH * (1 - done / steps.length) }}
            transition={{ duration: 1.2, ease: "easeOut" }} />
        )}
      </svg>
      <div aria-hidden className="absolute inset-0 flex flex-col items-center justify-center">
        <span className="text-3xl font-black tabular-nums">{done}/{steps.length}</span>
        <span className="text-[10px] font-black uppercase tracking-[0.2em] text-muted-foreground">Dossiê</span>
      </div>
    </div>
  );
}

/** Os cinco blocos como uma rota: horizontal no computador, vertical no celular. */
function Route({ steps }: { steps: Step[] }) {
  const current = steps.findIndex((s) => !s.done);
  const complete = current < 0;
  return (
    <Card className="space-y-4 p-5">
      <Kicker>Rota de ataque</Kicker>
      <ol className="grid gap-0 md:grid-cols-6">
        {steps.map((step, i) => (
          <li key={step.href} className="relative">
            <span aria-hidden className="absolute top-10 bottom-0 left-5 w-0.5 bg-muted md:top-5 md:bottom-auto md:left-1/2 md:h-0.5 md:w-full" />
            {step.done && (
              <motion.span aria-hidden className="absolute top-10 bottom-0 left-5 w-0.5 origin-top-left bg-primary md:top-5 md:bottom-auto md:left-1/2 md:h-0.5 md:w-full"
                initial={{ opacity: 0 }} animate={{ opacity: 1 }} transition={{ delay: i * 0.18, duration: 0.4 }} />
            )}
            <Link href={step.href} className="group relative flex items-start gap-3 pb-5 md:flex-col md:items-center md:gap-2 md:pb-0 md:text-center">
              <motion.span aria-hidden initial={{ scale: 0.4, opacity: 0 }} animate={{ scale: 1, opacity: 1 }} transition={{ delay: i * 0.18 }}
                className={cn("relative flex size-10 shrink-0 items-center justify-center rounded-full border-2 text-sm font-black transition group-hover:scale-110",
                  step.done ? "border-primary bg-primary text-primary-foreground shadow-[0_0_20px] shadow-primary/60" : "border-border bg-card text-muted-foreground",
                  i === current && "border-primary text-primary")}>
                {i === current && <span className="absolute inset-0 animate-ping rounded-full border-2 border-primary motion-reduce:hidden" />}
                {step.done ? <Check className="size-5" /> : i + 1}
              </motion.span>
              <span className="min-w-0 md:px-1">
                <span className="block text-sm font-bold group-hover:text-primary">{step.title}</span>
                <span className="block text-xs text-muted-foreground">{step.done ? step.text : step.todo}</span>
              </span>
            </Link>
          </li>
        ))}
        <li className="relative flex items-start gap-3 md:flex-col md:items-center md:gap-2 md:text-center">
          <span aria-hidden className={cn("relative flex size-10 shrink-0 items-center justify-center rounded-xl border-2",
            complete ? "border-primary bg-primary/20 text-primary" : "border-dashed border-border bg-card text-muted-foreground")}>
            <Flag className="size-5" />
          </span>
          <span className="md:px-1">
            <span className="block text-sm font-bold">Ataque</span>
            <span className="block text-xs text-muted-foreground">{complete ? "Dossiê pronto" : "Complete a rota"}</span>
          </span>
        </li>
      </ol>
    </Card>
  );
}
