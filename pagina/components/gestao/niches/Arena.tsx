"use client";

// Arena de ataque: o alvo travado, o veredito, a matriz Dor x Dinheiro e o ranking dos nichos.
import { ArrowRight, Crosshair, Plus, Swords } from "lucide-react";
import { MotionConfig, motion } from "motion/react";
import Link from "next/link";
import { useState } from "react";
import { toast } from "sonner";
import { Btn, Card, Pill, inputClass } from "@/components/imobgrowth/app/ui";
import type { Market } from "@/lib/gestao/business";
import { CRITERIA, allNiches, putNiche, saveNiches, sortNiches, str, totalScore, type NicheObj } from "@/lib/gestao/mapping";
import { importNiches, nicheMapOf, nichesPrompt } from "@/lib/gestao/prompts/mapping";
import { cn } from "@/lib/utils";
import { AiButton } from "../AiTools";
import { useNicheHref } from "../map-scope";
import { useSave } from "../mapping-parts";
import { Kicker } from "../market/parts";
import { AXES, MIN_RATED, accessTone, axis, extremes, intel, ratedCount, verdict } from "./model";

const nameOf = (n: NicheObj) => str(n.name) || "Sem nome";

export function ScoreRing({ niche, className }: { niche: NicheObj; className?: string }) {
  const score = totalScore(niche), rated = ratedCount(niche);
  const length = 2 * Math.PI * 52;
  return (
    <div className={cn("relative size-36 shrink-0", className)} role="img" aria-label={`Score ${score} de 50, ${rated} de ${CRITERIA.length} critérios avaliados`}>
      <svg viewBox="0 0 120 120" className="size-full -rotate-90">
        <circle cx="60" cy="60" r="52" fill="none" strokeWidth="10" className="stroke-muted" />
        <motion.circle cx="60" cy="60" r="52" fill="none" strokeWidth="10" strokeLinecap="round" className="stroke-primary"
          strokeDasharray={length} initial={{ strokeDashoffset: length }} animate={{ strokeDashoffset: length * (1 - score / 50) }} transition={{ duration: 0.9 }} />
      </svg>
      <div className="absolute inset-0 flex flex-col items-center justify-center">
        <span className="text-4xl font-black leading-none tabular-nums">{score}</span>
        <span className="text-xs font-bold text-muted-foreground">de 50</span>
      </div>
    </div>
  );
}

export function Arena({ market }: { market: Market }) {
  const nicheHref = useNicheHref();
  const { busy, save } = useSave();
  const niches = sortNiches(allNiches(market));
  const live = niches.filter((n) => n.status !== "arquivado");
  const archived = niches.filter((n) => n.status === "arquivado");
  const { focus, best, blind } = verdict(niches);
  const setStatus = (n: NicheObj, status: string, ok: string) => void save(() => putNiche(market, { ...n, status }, false), ok);
  const lock = (n: NicheObj) => setStatus(n, "foco", `"${nameOf(n)}" agora é o alvo.`);

  return (
    <MotionConfig reducedMotion="user">
      <Hero market={market} focus={focus} actions={
        <AiButton title="Prompt dos nichos" allowReplace prompt={() => nichesPrompt(market, niches.map((n) => str(n.name)))}
          onImport={async (text, replace) => {
            const result = importNiches(market, text, replace);
            await saveNiches(market, result.niches);
            return result.message;
          }} />
      } />

      {!!live.length && (
        <Verdict focus={focus} best={best} blind={blind} busy={busy} onLock={lock}
          unmapped={[focus, best].find((n) => n && !Object.keys(nicheMapOf(market, n.id)).length)} />
      )}

      {!!live.length && (
        <div className="grid items-start gap-4 xl:grid-cols-[minmax(0,1.2fr)_minmax(0,1fr)]">
          <Matrix niches={live} />
          <Ranking niches={live} busy={busy} onLock={lock} />
        </div>
      )}

      <NewTarget market={market} niches={niches} hasFocus={!!focus} />

      {!niches.length && <p className="text-sm text-muted-foreground">Nenhum nicho na arena. Crie o primeiro acima ou gere pelo prompt.</p>}

      {!!archived.length && (
        <details className="rounded-2xl border border-dashed border-border p-4">
          <summary className="cursor-pointer text-sm font-bold text-muted-foreground">Arquivados ({archived.length})</summary>
          <ul className="mt-3 grid gap-2 md:grid-cols-2 xl:grid-cols-3">
            {archived.map((n) => (
              <li key={n.id} className="flex items-center justify-between gap-2 rounded-xl bg-muted/40 px-3 py-2">
                <Link href={nicheHref(n)} className="min-w-0 truncate text-sm font-semibold hover:underline">{nameOf(n)}</Link>
                <Btn variant="ghost" className="px-2.5 py-1 text-xs" disabled={busy} onClick={() => setStatus(n, "ativo", `"${nameOf(n)}" voltou para a arena.`)}>Reativar</Btn>
              </li>
            ))}
          </ul>
        </details>
      )}
    </MotionConfig>
  );
}

function Hero({ market, focus, actions }: { market: Market; focus?: NicheObj; actions: React.ReactNode }) {
  const nicheHref = useNicheHref();
  const map = focus ? nicheMapOf(market, focus.id) : {};
  const blocks = focus ? intel(focus, map) : [];
  const done = blocks.filter((b) => b.done).length;
  const ends = focus ? extremes(focus) : null;
  const thesis = str(map.tese_uma_linha) || str(focus?.description);
  return (
    <Card className="relative overflow-hidden border-primary/30 bg-linear-to-br from-primary/20 via-card to-card p-5 md:p-8">
      <div aria-hidden className="pointer-events-none absolute -top-32 -right-20 size-96 rounded-full bg-primary/25 blur-3xl" />
      <div className="relative space-y-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <Kicker className="flex items-center gap-2 text-primary"><Crosshair className="size-4" /> {focus ? "Alvo travado" : "Sem alvo"}</Kicker>
          {actions}
        </div>

        {focus ? (
          <>
            <div className="flex flex-col-reverse gap-6 md:flex-row md:items-center md:justify-between">
              <div className="min-w-0 space-y-3">
                <h2 className="text-3xl font-black tracking-tight text-balance md:text-5xl">{nameOf(focus)}</h2>
                <p className="line-clamp-3 max-w-2xl text-sm text-muted-foreground md:text-base">{thesis || "A tese deste nicho ainda não foi escrita."}</p>
                <div className="flex flex-wrap items-center gap-2">
                  {ends && <Pill color="#10B981">Força: {ends.best.label} {ends.best.value}/5</Pill>}
                  {ends && ends.worst.value < ends.best.value && <Pill color="#EF4444">Fraqueza: {ends.worst.label} {ends.worst.value}/5</Pill>}
                  <Pill color="#F59E0B">{ratedCount(focus)}/{CRITERIA.length} critérios avaliados</Pill>
                </div>
                <Link href={nicheHref(focus)} className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2.5 text-sm font-bold text-primary-foreground hover:opacity-90">
                  Abrir dossiê <ArrowRight className="size-4" />
                </Link>
              </div>
              <ScoreRing niche={focus} className="size-40 self-center md:size-48" />
            </div>

            <div className="space-y-2">
              <div className="flex items-baseline justify-between gap-3 text-xs">
                <span className="font-semibold text-muted-foreground">Inteligência mapeada</span>
                <span className="font-black tabular-nums">{done} de {blocks.length}</span>
              </div>
              <div className="flex gap-1">
                {blocks.map((b, i) => (
                  <motion.span key={b.label} aria-hidden initial={{ opacity: 0 }} animate={{ opacity: 1 }} transition={{ delay: i * 0.05 }}
                    className={cn("h-2 flex-1 rounded-full", b.done ? "bg-primary shadow-[0_0_8px] shadow-primary/60" : "bg-muted")} />
                ))}
              </div>
              {done < blocks.length && (
                <div className="flex flex-wrap items-center gap-2 pt-1">
                  <span className="text-xs text-muted-foreground">Pontos cegos:</span>
                  {blocks.filter((b) => !b.done).map((b) => (
                    <Link key={b.label} href={nicheHref(focus, b.act)}
                      className="flex items-center gap-1 rounded-full border border-dashed border-border px-3 py-1.5 text-xs font-semibold text-muted-foreground hover:border-primary hover:text-foreground">
                      <Plus className="size-3.5" /> {b.label}
                    </Link>
                  ))}
                </div>
              )}
            </div>
          </>
        ) : (
          <p className="max-w-3xl text-2xl font-black leading-tight tracking-tight text-balance md:text-3xl">
            Nenhum nicho em foco. Escolha no ranking onde concentrar a energia.
          </p>
        )}
      </div>
    </Card>
  );
}

function Verdict({ focus, best, blind, unmapped, busy, onLock }: {
  focus?: NicheObj; best?: NicheObj; blind: NicheObj[]; unmapped?: NicheObj; busy: boolean; onLock: (n: NicheObj) => void;
}) {
  const nicheHref = useNicheHref();
  const challenger = best && best.id !== focus?.id && (!focus || totalScore(best) > totalScore(focus)) ? best : undefined;
  const next = blind.find((n) => n.id === focus?.id) ?? blind[0];
  const headline = !best
    ? "Ainda não dá para decidir: nenhum nicho tem notas suficientes."
    : challenger
      ? `${nameOf(challenger)} pontua mais${focus ? ` que o foco atual (${totalScore(challenger)} x ${totalScore(focus)})` : ""}.`
      : `Mantenha o ataque em ${nameOf(focus ?? best)}.`;
  return (
    <Card className={cn("flex flex-wrap items-center gap-4 border-l-4 p-4 md:p-5", challenger || !best ? "border-l-amber-500" : "border-l-emerald-500")}>
      <Swords className="size-7 shrink-0 text-primary" />
      <div className="min-w-0 flex-1">
        <Kicker>Veredito</Kicker>
        <p className="text-lg font-black tracking-tight">{headline}</p>
        <p className="text-sm text-muted-foreground">
          {next
            ? <>Próximo passo: <Link href={nicheHref(next, "raio-x")} className="font-semibold text-foreground underline">avaliar {nameOf(next)}</Link> ({ratedCount(next)} de {MIN_RATED} notas mínimas).</>
            : unmapped
              ? <>Próximo passo: <Link href={nicheHref(unmapped)} className="font-semibold text-foreground underline">gerar o mapa completo de {nameOf(unmapped)}</Link>.</>
              : "Todos os nichos ativos têm notas suficientes para a disputa."}
        </p>
      </div>
      {challenger && <Btn disabled={busy} onClick={() => onLock(challenger)}>Travar nele</Btn>}
    </Card>
  );
}

const QUADRANTS = [
  { title: "Validar o bolso", text: "dói, mas paga?", className: "left-3 top-2" },
  { title: "Atacar agora", text: "dói e tem dinheiro", className: "right-3 top-2 text-right" },
  { title: "Deixar para depois", text: "pouca dor, pouco dinheiro", className: "bottom-2 left-3" },
  { title: "Criar urgência", text: "tem dinheiro, falta dor", className: "bottom-2 right-3 text-right" },
];
/** A nota 3 fica no meio do mapa. */
const place = (v: number) => 8 + ((v - 1) / 4) * 84;

function Matrix({ niches }: { niches: NicheObj[] }) {
  const nicheHref = useNicheHref();
  const points = niches.map((n) => ({ niche: n, x: axis(n, "dinheiro"), y: axis(n, "dor") }));
  const placed = points.flatMap((p) => (p.x !== null && p.y !== null ? [{ niche: p.niche, x: p.x, y: p.y }] : []));
  const outside = points.filter((p) => p.x === null || p.y === null);
  return (
    <Card className="space-y-3">
      <div>
        <h2 className="font-bold">Matriz de ataque</h2>
        <p className="text-xs text-muted-foreground">Para a direita, mais dinheiro. Para cima, mais dor. A cor mostra o quão fácil é chegar no cliente.</p>
      </div>
      <div className="relative h-96 overflow-hidden rounded-xl border border-border bg-muted/20">
        <span aria-hidden className="absolute top-0 right-0 h-1/2 w-1/2 bg-primary/10" />
        <span aria-hidden className="absolute inset-y-0 left-1/2 border-l border-dashed border-border" />
        <span aria-hidden className="absolute inset-x-0 top-1/2 border-t border-dashed border-border" />
        {QUADRANTS.map((q) => (
          <div key={q.title} aria-hidden className={cn("pointer-events-none absolute", q.className)}>
            <div className="text-xs font-black uppercase tracking-wider text-muted-foreground/70">{q.title}</div>
            <div className="text-[10px] text-muted-foreground/60">{q.text}</div>
          </div>
        ))}
        {placed.map((p, i) => {
          const tone = accessTone(axis(p.niche, "acesso"));
          const focus = p.niche.status === "foco";
          // Nichos com a mesma nota ficam lado a lado em vez de um sobre o outro.
          const twins = placed.slice(0, i).filter((o) => o.x === p.x && o.y === p.y).length;
          return (
            <motion.div key={p.niche.id} initial={{ opacity: 0, scale: 0 }} animate={{ opacity: 1, scale: 1 }} transition={{ delay: i * 0.06 }}
              className="absolute z-10 -mb-5 -ml-5 size-10 hover:z-30" style={{ left: `calc(${place(p.x)}% + ${twins * 30}px)`, bottom: `${place(p.y)}%` }}>
              <Link href={nicheHref(p.niche)} title={`${nameOf(p.niche)}: score ${totalScore(p.niche)}/50, ${tone.label}`}
                className={cn("flex size-10 items-center justify-center rounded-full border-2 bg-card text-sm font-black", focus && "shadow-[0_0_24px_var(--primary)]")}
                style={{ borderColor: tone.color }}>
                {nameOf(p.niche).charAt(0).toUpperCase()}
                <span className={cn("pointer-events-none absolute top-full left-1/2 mt-0.5 max-w-32 -translate-x-1/2 truncate text-[10px] font-semibold whitespace-nowrap", focus && "text-primary")}>
                  {nameOf(p.niche)}
                </span>
              </Link>
            </motion.div>
          );
        })}
      </div>
      {!!outside.length && (
        <div className="flex flex-wrap items-center gap-2 text-xs">
          <span className="font-bold uppercase tracking-wider text-muted-foreground">Sem leitura</span>
          {outside.map((p) => (
            <Link key={p.niche.id} href={nicheHref(p.niche, "raio-x")} className="rounded-full border border-dashed border-border px-3 py-1 font-semibold hover:border-primary">
              {nameOf(p.niche)}
            </Link>
          ))}
        </div>
      )}
    </Card>
  );
}

function Ranking({ niches, busy, onLock }: { niches: NicheObj[]; busy: boolean; onLock: (n: NicheObj) => void }) {
  const nicheHref = useNicheHref();
  const ranked = [...niches].sort((a, b) => totalScore(b) - totalScore(a) || ratedCount(b) - ratedCount(a));
  return (
    <Card className="space-y-3">
      <h2 className="font-bold">Ranking da arena</h2>
      <ol className="space-y-2">
        {ranked.map((n, i) => {
          const focus = n.status === "foco";
          return (
            <motion.li key={n.id} layout initial={{ opacity: 0, x: 12 }} animate={{ opacity: 1, x: 0 }} transition={{ delay: i * 0.05 }}
              className={cn("rounded-xl border p-3", focus ? "border-primary/60 bg-primary/10" : "border-border")}>
              <div className="flex items-center gap-3">
                <span aria-hidden className="text-2xl font-black text-primary/40 tabular-nums">{i + 1}</span>
                <div className="min-w-0 flex-1">
                  <Link href={nicheHref(n)} className="block truncate font-bold hover:underline">{nameOf(n)}</Link>
                  <p className="text-xs text-muted-foreground">{ratedCount(n)}/{CRITERIA.length} critérios avaliados</p>
                </div>
                <span className="text-xl font-black tabular-nums">{totalScore(n)}</span>
                {focus
                  ? <Pill color="#10B981">Em foco</Pill>
                  : <Btn variant="ghost" className="px-2.5 py-1 text-xs" disabled={busy} onClick={() => onLock(n)}>Focar</Btn>}
              </div>
              <div className="mt-2 grid grid-cols-3 gap-2">
                {AXES.map((a) => {
                  const value = axis(n, a.key);
                  return (
                    <div key={a.key}>
                      <div className="flex justify-between text-[10px] font-semibold text-muted-foreground">
                        <span>{a.label}</span>
                        <span className="tabular-nums">{value === null ? "?" : value.toLocaleString("pt-BR", { maximumFractionDigits: 1 })}</span>
                      </div>
                      <div className="h-1.5 overflow-hidden rounded-full bg-muted">
                        <motion.div className="h-full rounded-full" style={{ backgroundColor: a.color }} initial={{ width: 0 }} animate={{ width: `${(value ?? 0) * 20}%` }} />
                      </div>
                    </div>
                  );
                })}
              </div>
            </motion.li>
          );
        })}
      </ol>
    </Card>
  );
}

function NewTarget({ market, niches, hasFocus }: { market: Market; niches: NicheObj[]; hasFocus: boolean }) {
  const { busy, save } = useSave();
  const [name, setName] = useState("");
  const [description, setDescription] = useState("");
  const create = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    if (niches.some((n) => str(n.name).toLowerCase() === name.trim().toLowerCase())) return void toast.error("Já existe um nicho com esse nome.");
    const niche: NicheObj = { id: `niche_${Date.now()}`, name: name.trim(), description: description.trim(), status: hasFocus ? "ativo" : "foco" };
    if (await save(() => putNiche(market, niche, false), `Nicho "${niche.name}" entrou na arena.`)) {
      setName("");
      setDescription("");
    }
  };
  return (
    <Card className="space-y-2">
      <Kicker>Novo alvo</Kicker>
      <form className="flex flex-wrap gap-2" onSubmit={create}>
        <input className={`${inputClass} min-w-48 flex-1`} placeholder="Nome do nicho" aria-label="Nome do nicho" value={name} onChange={(e) => setName(e.target.value)} />
        <input className={`${inputClass} min-w-48 flex-[2]`} placeholder="Problema central (opcional)" aria-label="Problema central" value={description} onChange={(e) => setDescription(e.target.value)} />
        <Btn type="submit" loading={busy}>Colocar na arena</Btn>
      </form>
    </Card>
  );
}
