"use client";

// Visão do posicionamento: a bandeira no topo e os cinco atos.
import { ArrowRight, Check, Gem, Gift, ShieldAlert, ShieldCheck, Swords, Trophy } from "lucide-react";
import { MotionConfig, motion } from "motion/react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import type { ReactNode } from "react";
import { competitorMap, list, obj, str, texts } from "@/lib/gestao/mapping";
import { included, sheet, sheetPrice, usePositioning } from "@/lib/gestao/positioning";
import { P } from "@/lib/gestao/product";
import { cn } from "@/lib/utils";
import { Card } from "@/components/imobgrowth/app/ui";
import { ExportButton } from "../AiTools";
import { CopyButton } from "../brand/parts";
import { Battlefield } from "../competitors/Battlefield";
import { byThreat, ourArsenal, toRival, toRow, type Row } from "../competitors/model";
import { Act, ActNav, Kicker } from "../market/parts";
import { verdict } from "../offer/model";
import { PositioningPage } from "../PositioningScreens";
import { useVisualIdentity } from "../VisualIdentity";
import { Hero } from "./Hero";
import { declaration, declarationText, exportData, fronts, power, promiseOf, proofScore, review, type Front } from "./model";

const ACTS = [["declaracao", "Declaração"], ["frentes", "Frentes"], ["campo", "Campo de batalha"], ["arsenal", "Arsenal"], ["ofensiva", "Ofensiva"]] as const;

export function VisionScreen() {
  return (
    <PositioningPage title="Posicionamento" subtitle="O mapa de guerra: o que prometemos, quão forte está e qual é a próxima jogada">
      {(data) => <Vision {...data} />}
    </PositioningPage>
  );
}

function Vision(data: ReturnType<typeof usePositioning>) {
  const identity = useVisualIdentity();
  const router = useRouter();
  const offer = data.offers[0];
  const logo = str(identity.data?.logoUrl) || str(data.brand?.logo_url);

  const all = fronts(data, logo);
  const value = power(all);
  const gaps = all.flatMap((f) => f.gaps);
  const lowest = Math.min(...all.map((f) => f.percent));
  const weakest = lowest < 100 ? all.find((f) => f.percent === lowest)?.key : undefined;

  const slots = declaration(data);
  const manifesto = declarationText(slots);
  const { due, overdue } = review(data);
  const { json, body } = exportData(data);

  const map = competitorMap(data.ws.data?.market?.details ?? {});
  const features = list(map.funcionalidades);
  const competitors = list(map.concorrentes);
  const rivals = competitors.map((c) => toRival(c, features)).sort(byThreat);
  const rows = features.map((f) => toRow(f, competitors));

  return (
    <MotionConfig reducedMotion="user">
      {overdue && (
        <Card className="border-amber-500 text-sm">
          <b>Posicionamento com mais de 6 meses</b>
          <p>Venceu em {due!.toLocaleDateString("pt-BR")}. Revise marca, manuais e oferta.</p>
        </Card>
      )}

      <Hero promise={promiseOf(data)} price={sheetPrice(offer)} guarantee={str(offer?.guarantee)} logo={logo}
        fronts={all} value={value} next={gaps[0]} manifesto={manifesto}
        tools={<ExportButton title={`${P.name} · Posicionamento`} name="imobgrowth_posicionamento" body={body} json={json} />} />

      <ActNav acts={ACTS} label="Atos do posicionamento" />

      <Act id="declaracao" step={1} title="Declaração" question="Cabe em uma frase? Toque em um trecho para ajustar."
        action={<CopyButton text={manifesto} label="Copiar declaração" />}>
        <Card className="p-6 text-lg font-semibold leading-[2.4] md:p-8 md:text-2xl md:leading-[2.2]">
          {slots.map((s) => (
            <span key={s.before + s.gap}>
              {s.before.startsWith(",") ? "" : " "}{s.before}{" "}
              <Link href={s.href}
                className={cn("rounded-lg border px-2 py-0.5 transition [box-decoration-break:clone]",
                  s.value ? "border-primary/30 bg-primary/10 hover:border-primary" : "border-dashed border-red-500/70 text-red-500 hover:bg-red-500/10")}>
                {s.value || s.gap}
              </Link>
            </span>
          ))}
          .
        </Card>
      </Act>

      <Act id="frentes" step={2} title="Frentes" question="Onde a posição aguenta e onde ela cede?">
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
          {all.map((f, i) => <FrontCard key={f.key} front={f} delay={i * 0.06} weak={f.key === weakest} />)}
        </div>
      </Act>

      <Act id="campo" step={3} title="Campo de batalha" question="Contra quem lutamos e onde temos vantagem?"
        action={<More href="/gestao/concorrentes">Abrir concorrentes</More>}>
        {rivals.length ? (
          <>
            <Battlefield rivals={rivals} ours={ourArsenal(features)} onOpen={() => router.push("/gestao/concorrentes")} />
            <div className="grid gap-3 md:grid-cols-2">
              <Zone title="Nossas armas" hint="Temos e o mercado quase não tem. Venda isso." icon={<Swords className="size-5" />}
                rows={rows.filter((r) => r.zone === "vantagem")} total={rivals.length} tone="border-emerald-500/40 text-emerald-500" empty="Nenhuma vantagem marcada ainda." />
              <Zone title="Flancos expostos" hint="O mercado tem e nós não. Construa ou contorne." icon={<ShieldAlert className="size-5" />}
                rows={rows.filter((r) => r.zone === "cego")} total={rivals.length} tone="border-red-500/40 text-red-500" empty="Nenhum ponto cego conhecido." />
            </div>
          </>
        ) : (
          <Card className="space-y-2 border-dashed p-8 text-center">
            <Swords aria-hidden className="mx-auto size-10 text-primary" />
            <p className="font-black">Campo sem inimigos no mapa</p>
            <p className="text-sm text-muted-foreground">Cadastre os concorrentes para ver onde eles deixam brecha.</p>
          </Card>
        )}
      </Act>

      <Act id="arsenal" step={4} title="Arsenal" question="Com o que vamos para a mesa?" action={<More href="/gestao/oferta">Abrir oferta</More>}>
        <Arsenal data={data} />
      </Act>

      <Act id="ofensiva" step={5} title="Ofensiva" question="O que fazer agora, nesta ordem?">
        {gaps.length ? (
          <ol className="relative space-y-2 before:absolute before:bottom-4 before:left-[1.15rem] before:top-4 before:w-px before:bg-border">
            {gaps.map((g, i) => (
              <li key={g.front + g.label} className="relative">
                <Link href={g.href} className="group flex items-center gap-3">
                  <span className={cn("z-[1] grid size-9 shrink-0 place-items-center rounded-full border bg-background text-xs font-black tabular-nums",
                    i === 0 ? "border-primary bg-primary text-primary-foreground shadow-[0_0_18px_var(--primary)]" : "border-border text-muted-foreground")}>
                    {i + 1}
                  </span>
                  <span className={cn("flex flex-1 items-center justify-between gap-3 rounded-xl border px-4 py-3 text-sm transition group-hover:border-primary", i === 0 ? "border-primary/50 bg-primary/10" : "border-border bg-card")}>
                    <span className="font-bold">{g.label}</span>
                    <span className="shrink-0 text-[11px] font-black uppercase tracking-wider text-muted-foreground">{g.front}</span>
                  </span>
                </Link>
              </li>
            ))}
          </ol>
        ) : (
          <Card className="space-y-2 border-emerald-500/50 p-8 text-center">
            <Trophy aria-hidden className="mx-auto size-10 text-emerald-500" />
            <p className="text-xl font-black">Posição consolidada</p>
            <p className="text-sm text-muted-foreground">
              Nada pendente.{due && !overdue && ` Próxima revisão em ${due.toLocaleDateString("pt-BR")}.`}
            </p>
          </Card>
        )}
        {!!gaps.length && due && !overdue && <p className="text-xs text-muted-foreground">Próxima revisão do posicionamento: {due.toLocaleDateString("pt-BR")}.</p>}
      </Act>
    </MotionConfig>
  );
}

function FrontCard({ front, weak, delay }: { front: Front; weak: boolean; delay: number }) {
  const done = front.percent >= 100;
  const rest = front.gaps.length - 2;
  return (
    <motion.div initial={{ opacity: 0, y: 12 }} whileInView={{ opacity: 1, y: 0 }} viewport={{ once: true }} transition={{ delay }}>
      <Link href={front.href} className="block h-full">
        <Card className={cn("flex h-full flex-col gap-3 transition hover:-translate-y-0.5 hover:border-primary",
          weak && "border-red-500/60 shadow-[0_0_28px_-8px_rgb(239_68_68/0.6)]", done && "border-emerald-500/40")}>
          <div>
            <p className="flex items-center justify-between gap-2 font-black">
              {front.name}
              {done ? <Check aria-label="Completa" className="size-4 text-emerald-500" /> : <span className="text-sm tabular-nums text-primary">{front.percent}%</span>}
            </p>
            <p className="text-xs text-muted-foreground">{front.question}</p>
          </div>
          <div className="h-1.5 overflow-hidden rounded-full bg-muted">
            <motion.div className={cn("h-full rounded-full", done ? "bg-emerald-500" : weak ? "bg-red-500" : "bg-primary")}
              initial={{ width: 0 }} whileInView={{ width: `${front.percent}%` }} viewport={{ once: true }} transition={{ duration: 0.8, delay }} />
          </div>
          <ul className="flex-1 space-y-1 text-xs text-muted-foreground">
            {front.gaps.slice(0, 2).map((g) => <li key={g.label}>○ {g.label}</li>)}
            {rest > 0 && <li>+ {rest} {rest === 1 ? "pendência" : "pendências"}</li>}
          </ul>
          {weak && <Kicker className="text-red-500">Flanco aberto</Kicker>}
        </Card>
      </Link>
    </motion.div>
  );
}

function Zone({ title, hint, icon, rows, total, tone, empty }: {
  title: string; hint: string; icon: ReactNode; rows: Row[]; total: number; tone: string; empty: string;
}) {
  return (
    <Card className={cn("space-y-3", tone.split(" ")[0])}>
      <div className={cn("flex items-center gap-2 font-black", tone.split(" ")[1])}>
        <span aria-hidden>{icon}</span> {title}
        <span className="ml-auto text-2xl tabular-nums">{rows.length}</span>
      </div>
      <p className="text-xs text-muted-foreground">{hint}</p>
      {rows.length ? (
        <ul className="space-y-1.5 text-sm">
          {rows.map((r) => (
            <li key={r.key} className="flex items-center justify-between gap-3 rounded-lg bg-muted/40 px-3 py-2">
              <span className="font-semibold">{r.name}</span>
              <span className="shrink-0 text-xs text-muted-foreground">{r.have} de {total} rivais têm</span>
            </li>
          ))}
        </ul>
      ) : <p className="text-sm text-muted-foreground">{empty}</p>}
    </Card>
  );
}

function Arsenal({ data }: { data: ReturnType<typeof usePositioning> }) {
  const offer = data.offers[0];
  const differentiator = str(sheet(offer).differentiator) || str(obj(offer?.one_sentence_offer).mechanism);
  const items = included(offer);
  const bonuses = texts(offer?.bonuses);
  const { validated, total } = proofScore(offer);
  const { text, tone } = verdict(validated);
  return (
    <div className="grid gap-3 lg:grid-cols-3">
      <Card className="space-y-2 border-primary/40 bg-gradient-to-br from-primary/15 to-card lg:col-span-3">
        <Kicker className="flex items-center gap-2 text-primary"><Gem aria-hidden className="size-4" /> Diferencial</Kicker>
        <p className="text-balance text-xl font-black md:text-2xl">{differentiator || "O diferencial ainda não foi escrito."}</p>
      </Card>

      <Card className="space-y-2">
        <Kicker>O que está incluído</Kicker>
        {items.length ? (
          <ul className="space-y-1.5 text-sm">
            {items.map((i) => <li key={i} className="flex gap-2"><Check aria-hidden className="mt-0.5 size-4 shrink-0 text-primary" /> {i}</li>)}
          </ul>
        ) : <p className="text-sm text-muted-foreground">Nada listado ainda.</p>}
      </Card>

      <Card className="space-y-2">
        <Kicker>Bônus</Kicker>
        {bonuses.length ? (
          <ul className="space-y-1.5 text-sm">
            {bonuses.map((b) => <li key={b} className="flex gap-2"><Gift aria-hidden className="mt-0.5 size-4 shrink-0 text-primary" /> {b}</li>)}
          </ul>
        ) : <p className="text-sm text-muted-foreground">Sem bônus.</p>}
      </Card>

      <Card className="space-y-3">
        <Kicker>Garantia</Kicker>
        <p className="flex gap-2 text-sm">
          <ShieldCheck aria-hidden className="mt-0.5 size-4 shrink-0 text-emerald-500" /> {str(offer?.guarantee) || "Sem garantia definida."}
        </p>
        <div className="border-t border-border pt-3">
          <Kicker>Prova de fogo</Kicker>
          <p className={cn("text-lg font-black", tone)}>{text}</p>
          <p className="text-xs text-muted-foreground">{validated} de {total} perguntas validadas</p>
        </div>
      </Card>
    </div>
  );
}

const More = ({ href, children }: { href: string; children: ReactNode }) => (
  <Link href={href} className="flex items-center gap-1 text-xs font-bold text-primary hover:underline">
    {children} <ArrowRight aria-hidden className="size-3.5" />
  </Link>
);
