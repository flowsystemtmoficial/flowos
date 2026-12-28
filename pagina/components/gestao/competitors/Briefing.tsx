"use client";

// Herói: o placar da guerra e, ao lado, a calibragem do nosso arsenal ou o alvo da vez.
import { Crosshair, Swords } from "lucide-react";
import { AnimatePresence, motion } from "motion/react";
import { useEffect, useState } from "react";
import { str } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { ZONES, countZones, pickTarget, type Rival, type Row, type State, type Zone } from "./model";

const ANSWERS: { state: State; label: string; key: string; className: string }[] = [
  { state: "sim", label: "Sim", key: "1", className: "border-emerald-500/50 text-emerald-600 hover:bg-emerald-500/15" },
  { state: "parcial", label: "Parcial", key: "2", className: "border-amber-500/50 text-amber-600 hover:bg-amber-500/15" },
  { state: "nao", label: "Não", key: "3", className: "border-red-500/50 text-red-500 hover:bg-red-500/15" },
];

export function Briefing({ rivals, rows, busy, onAnswer, onZone, onOpen }: {
  rivals: Rival[]; rows: Row[]; busy: boolean;
  onAnswer: (row: Row, state: State) => void; onZone: (zone: Zone) => void; onOpen: (name: string) => void;
}) {
  const [skipped, setSkipped] = useState<string[]>([]);
  const [hidden, setHidden] = useState(false);
  const count = countZones(rows);
  const pending = rows.filter((r) => r.zone === "calibrar");
  const question = pending.find((r) => !skipped.includes(r.key)) ?? pending[0];
  const calibrating = !!question && !hidden;
  const target = pickTarget(rivals);

  return (
    <Card className="relative overflow-hidden border-primary/40 bg-gradient-to-br from-primary/20 via-card to-card p-5 md:p-8">
      <div aria-hidden className="pointer-events-none absolute -right-24 -top-24 size-96 rounded-full bg-primary/20 blur-3xl" />
      <div className="relative grid gap-6 lg:grid-cols-[1fr_24rem]">
        <div className="space-y-5">
          <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-primary">
            <Swords className="size-4" /> Sala de Guerra
          </span>
          <div>
            <div className="text-6xl font-black leading-none tracking-tighter tabular-nums md:text-7xl">{rivals.length}</div>
            <p className="mt-1 text-sm text-muted-foreground">{rivals.length === 1 ? "rival mapeado" : "rivais mapeados"}</p>
          </div>
          <div className="grid grid-cols-3 gap-2">
            {(["vantagem", "cego", "livre"] as const).map((z) => (
              <button key={z} type="button" title={ZONES[z].hint} onClick={() => onZone(z)}
                className="cursor-pointer rounded-xl border bg-background/50 p-3 text-left transition hover:-translate-y-0.5"
                style={{ borderColor: `${ZONES[z].color}55` }}>
                <div className="text-3xl font-black tabular-nums md:text-4xl" style={{ color: ZONES[z].color }}>{count[z]}</div>
                <div className="text-xs font-bold">{ZONES[z].label}</div>
                <div className="mt-1 hidden text-[11px] leading-tight text-muted-foreground sm:block">{ZONES[z].hint}</div>
              </button>
            ))}
          </div>
        </div>

        <div className="rounded-2xl border border-border bg-background/60 p-4">
          {calibrating ? (
            <Calibrate row={question} done={rows.length - pending.length} total={rows.length} busy={busy}
              onAnswer={(s) => onAnswer(question, s)}
              onSkip={() => setSkipped((s) => (pending.every((r) => r === question || s.includes(r.key)) ? [] : [...s, question.key]))}
              onHide={() => setHidden(true)} />
          ) : target ? (
            <div className="flex h-full flex-col gap-3">
              <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-red-500">
                <Crosshair className="size-4" /> Alvo da vez
              </span>
              <div className="text-3xl font-black tracking-tight">{target.rival.name}</div>
              <p className="border-l-2 border-red-500 pl-3 text-sm">
                {str(target.rival.raw.brecha) || str(target.rival.raw.fraqueza) || "Abra o dossiê e registre a brecha deste rival."}
              </p>
              {!!target.reasons.length && <p className="text-xs text-muted-foreground">Por que ele: {target.reasons.join(", ")}.</p>}
              <div className="mt-auto flex flex-wrap gap-2">
                <Btn onClick={() => onOpen(target.rival.name)}>Abrir dossiê</Btn>
                {!!question && <Btn variant="ghost" onClick={() => setHidden(false)}>Calibrar ({pending.length})</Btn>}
              </div>
            </div>
          ) : (
            <p className="text-sm text-muted-foreground">Nenhum rival no radar. Use o Prompt IA para mapear o campo de uma vez.</p>
          )}
        </div>
      </div>
    </Card>
  );
}

function Calibrate({ row, done, total, busy, onAnswer, onSkip, onHide }: {
  row: Row; done: number; total: number; busy: boolean;
  onAnswer: (s: State) => void; onSkip: () => void; onHide: () => void;
}) {
  useEffect(() => {
    const listen = (e: KeyboardEvent) => {
      if (busy || e.repeat || e.ctrlKey || e.metaKey || e.altKey) return;
      if ((e.target as HTMLElement).closest("input, textarea, select, [role=dialog]") || document.querySelector("[role=dialog]")) return;
      const answer = ANSWERS.find((a) => a.key === e.key);
      if (answer) onAnswer(answer.state);
    };
    window.addEventListener("keydown", listen);
    return () => window.removeEventListener("keydown", listen);
  });

  return (
    <div className="flex h-full flex-col gap-3">
      <div className="flex items-center justify-between gap-2">
        <span className="text-xs font-bold uppercase tracking-[0.2em] text-amber-500">Calibrar nosso arsenal</span>
        <span className="text-xs tabular-nums text-muted-foreground">{done}/{total}</span>
      </div>
      <div className="h-1.5 overflow-hidden rounded-full bg-muted">
        <motion.div className="h-full rounded-full bg-primary" initial={false} animate={{ width: `${(done / total) * 100}%` }} />
      </div>
      <AnimatePresence mode="wait" initial={false}>
        <motion.div key={row.key} initial={{ opacity: 0, x: 24 }} animate={{ opacity: 1, x: 0 }} exit={{ opacity: 0, x: -24 }} transition={{ duration: 0.15 }}>
          <p className="text-xs text-muted-foreground">Nós entregamos…</p>
          <p className="min-h-14 text-xl font-black leading-tight">{row.name}?</p>
          <p className="text-xs text-muted-foreground">{row.base ? `${row.have} de ${row.base} rivais entregam` : "Sem informação dos rivais"}</p>
        </motion.div>
      </AnimatePresence>
      <div className="mt-auto grid grid-cols-3 gap-2">
        {ANSWERS.map((a) => (
          <button key={a.state} type="button" disabled={busy} onClick={() => onAnswer(a.state)}
            className={cn("cursor-pointer rounded-xl border py-3 text-sm font-black disabled:cursor-default disabled:opacity-50", a.className)}>
            {a.label}
            <span className="block text-[10px] font-normal text-muted-foreground">tecla {a.key}</span>
          </button>
        ))}
      </div>
      <div className="flex justify-between text-xs text-muted-foreground">
        <button type="button" className="cursor-pointer hover:text-foreground" onClick={onSkip}>Pular esta</button>
        <button type="button" className="cursor-pointer hover:text-foreground" onClick={onHide}>Ver alvo da vez</button>
      </div>
    </div>
  );
}
