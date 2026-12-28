"use client";

// As três frentes: o prêmio (quanto vale), o campo (contra quem) e o alvo (para quem).
import { ArrowRight, Crosshair, Swords, Trophy, type LucideIcon } from "lucide-react";
import { motion } from "motion/react";
import Link from "next/link";
import type { ReactNode } from "react";
import { Card } from "@/components/imobgrowth/app/ui";
import { monthlyLoss, obj, str, totalScore, type Obj } from "@/lib/gestao/mapping";
import { money } from "@/lib/gestao/tenants";
import { ZONES, countZones, pickTarget, toRival, toRow } from "../competitors/model";
import { LEVELS } from "../market/model";
import { Kicker } from "../market/parts";
import { lines, type Overview } from "./model";

export function Fronts({ view, persona }: { view: Overview; persona: Obj | undefined }) {
  return (
    <div className="grid gap-4 lg:grid-cols-3">
      <Prize view={view} />
      <Field view={view} />
      <Target view={view} persona={persona} />
    </div>
  );
}

function Front({ icon: Icon, title, question, href, cta, delay, children }: {
  icon: LucideIcon; title: string; question: string; href: string; cta: string; delay: number; children: ReactNode;
}) {
  return (
    <motion.div initial={{ opacity: 0, y: 16 }} animate={{ opacity: 1, y: 0 }} transition={{ delay }} className="h-full">
      <Card className="flex h-full flex-col gap-4 p-5">
        <div className="flex items-center gap-3">
          <span aria-hidden className="flex size-10 shrink-0 items-center justify-center rounded-xl bg-primary/15 text-primary">
            <Icon className="size-5" />
          </span>
          <div>
            <h2 className="font-black tracking-tight">{title}</h2>
            <p className="text-xs text-muted-foreground">{question}</p>
          </div>
        </div>
        <div className="flex-1 space-y-3">{children}</div>
        <Link href={href} className="group flex items-center gap-1 text-xs font-bold text-primary">
          {cta}
          <ArrowRight aria-hidden className="size-3.5 transition-transform group-hover:translate-x-1" />
        </Link>
      </Card>
    </motion.div>
  );
}

const Empty = ({ children }: { children: ReactNode }) => (
  <p className="rounded-xl border border-dashed border-border p-3 text-sm text-muted-foreground">{children}</p>
);

function Prize({ view }: { view: Overview }) {
  const sizes = obj(view.map.tamanho);
  const loss = monthlyLoss(view.focus);
  const score = view.focus ? totalScore(view.focus) : 0;
  const hasSize = LEVELS.some((l) => str(obj(sizes[l.key]).valor));
  return (
    <Front icon={Trophy} title="O prêmio" question="Quanto vale ganhar esta briga?" href="/gestao/mercado" cta="Ver o mercado" delay={0.1}>
      {hasSize ? (
        <ul className="space-y-1.5">
          {LEVELS.map((l, i) => (
            <li key={l.key} className="mx-auto rounded-lg border px-3 py-1.5 text-center"
              style={{ width: `${100 - i * 12}%`, borderColor: `${l.color}66`, backgroundColor: `${l.color}1a` }}>
              <span className="text-[10px] font-black tracking-widest" style={{ color: l.color }}>{l.name}</span>
              <span className="block text-sm font-black break-words">{str(obj(sizes[l.key]).valor) || "—"}</span>
            </li>
          ))}
        </ul>
      ) : <Empty>Preencha TAM, SAM e SOM no Mercado.</Empty>}
      {loss > 0 ? (
        <div>
          <Kicker>Cada cliente perde</Kicker>
          <p className="text-3xl font-black tracking-tight tabular-nums text-red-500">{money(loss)}<span className="text-sm font-semibold text-muted-foreground"> /mês</span></p>
          <p className="text-xs text-muted-foreground">{money(loss * 12)} por ano</p>
        </div>
      ) : <Empty>Faça a conta da perda em Dores.</Empty>}
      {score > 0 && (
        <div className="space-y-1">
          <div className="flex justify-between text-xs">
            <span className="font-semibold text-muted-foreground">Niche score</span>
            <span className="font-black tabular-nums">{score}/50</span>
          </div>
          <div aria-hidden className="h-2 overflow-hidden rounded-full bg-muted">
            <motion.div className="h-full rounded-full bg-primary" initial={{ width: 0 }} animate={{ width: `${score * 2}%` }} transition={{ duration: 1 }} />
          </div>
        </div>
      )}
    </Front>
  );
}

function Field({ view }: { view: Overview }) {
  const { competitors, features } = view;
  const count = countZones(features.map((f) => toRow(f, competitors)));
  const target = pickTarget(competitors.map((c) => toRival(c, features)));
  return (
    <Front icon={Swords} title="O campo" question="Contra quem e onde vencemos?" href="/gestao/concorrentes" cta="Abrir a batalha" delay={0.2}>
      {!competitors.length ? <Empty>Nenhum rival cadastrado ainda.</Empty> : (
        <>
          {features.length ? (
            <div className="grid grid-cols-3 gap-2">
              {(["vantagem", "cego", "livre"] as const).map((zone) => (
                <div key={zone} title={ZONES[zone].hint} className="rounded-xl p-2 text-center" style={{ backgroundColor: `${ZONES[zone].color}1a` }}>
                  <span className="block text-2xl font-black tabular-nums" style={{ color: ZONES[zone].color }}>{count[zone]}</span>
                  <span className="block text-[11px] font-semibold text-muted-foreground">{ZONES[zone].label}</span>
                </div>
              ))}
            </div>
          ) : <Empty>Marque as funcionalidades para ver vantagens e pontos cegos.</Empty>}
          {target && (
            <div className="rounded-xl border border-red-500/40 bg-red-500/10 p-3">
              <Kicker className="text-red-500">Atacar primeiro</Kicker>
              <p className="text-xl font-black tracking-tight">{target.rival.name}</p>
              {!!target.reasons.length && <p className="text-xs text-muted-foreground">{target.reasons.join(" · ")}</p>}
              {str(target.rival.raw.brecha) && <p className="mt-1 line-clamp-3 text-sm">{str(target.rival.raw.brecha)}</p>}
            </div>
          )}
          <p className="text-xs text-muted-foreground">{competitors.length} no radar: {competitors.map((c) => str(c.nome)).join(", ")}</p>
        </>
      )}
    </Front>
  );
}

function Target({ view, persona }: { view: Overview; persona: Obj | undefined }) {
  const quote = lines(persona?.language_quotes)[0];
  const objection = lines(persona?.objections)[0];
  const [main, ...others] = view.pains.map((p) => str(p.title)).filter(Boolean);
  return (
    <Front icon={Crosshair} title="O alvo" question="Quem compra e o que dói?" href={persona ? "/gestao/personas" : "/gestao/dores"} cta={persona ? "Ver a persona" : "Ver as dores"} delay={0.3}>
      {persona ? (
        <div>
          <p className="font-black">{str(persona.name)}</p>
          {quote && <blockquote className="mt-2 border-l-4 border-primary pl-3 text-sm italic">“{quote.replace(/^["“]|["”]$/g, "")}”</blockquote>}
        </div>
      ) : <Empty>Persona ainda não definida.</Empty>}
      {main ? (
        <div>
          <Kicker>Dor número 1</Kicker>
          <p className="text-lg font-black leading-tight">{main}</p>
          {!!others.length && (
            <ol start={2} className="mt-2 space-y-1">
              {others.slice(0, 3).map((t, i) => (
                <li key={i} className="flex gap-2 text-xs text-muted-foreground">
                  <span className="font-black tabular-nums text-primary">{i + 2}</span>{t}
                </li>
              ))}
            </ol>
          )}
        </div>
      ) : <Empty>Mapeie as dores do nicho em foco.</Empty>}
      {objection && (
        <div className="rounded-xl bg-muted/50 p-3">
          <Kicker>Vai objetar</Kicker>
          <p className="text-sm">{objection}</p>
        </div>
      )}
    </Front>
  );
}
