"use client";

// Ato 5: as objeções em cartas e o modo treino. O placar vale só para a sessão.
import { Shield, Swords } from "lucide-react";
import { AnimatePresence, motion } from "motion/react";
import { useEffect, useState } from "react";
import type { Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Dialog, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { Act, EditButton, Kicker } from "../market/parts";
import { care, identity, lines, type Edit } from "./model";
import { Blank, Reveal } from "./parts";

type Mark = "sei" | "travei";
type Marks = Record<string, Mark>;

const MARKS: { mark: Mark; label: string; key: string; on: string; off: string }[] = [
  { mark: "sei", label: "Sei responder", key: "1", on: "border-emerald-500 bg-emerald-500/15 text-emerald-500", off: "hover:border-emerald-500/60" },
  { mark: "travei", label: "Travei", key: "2", on: "border-red-500 bg-red-500/15 text-red-500", off: "hover:border-red-500/60" },
];

/** Sorteia entre as não respondidas; depois, entre as que travaram. */
function draw(all: string[], marks: Marks, last: string | null) {
  const fresh = all.filter((o) => !marks[o]);
  const pool = fresh.length ? fresh : all.filter((o) => marks[o] === "travei");
  const others = pool.filter((o) => o !== last);
  const from = others.length ? others : pool;
  return from[Math.floor(Math.random() * from.length)] ?? null;
}

export function Arena({ persona, onEdit }: { persona: Obj; onEdit: Edit }) {
  const objections = lines(persona.objections);
  const [marks, setMarks] = useState<Marks>({});
  const [training, setTraining] = useState(false);
  const [card, setCard] = useState<string | null>(null);
  const known = objections.filter((o) => marks[o] === "sei").length;
  const stuck = objections.filter((o) => marks[o] === "travei").length;

  const start = () => {
    // Placar fechado: começa uma rodada nova.
    const base = known === objections.length ? {} : marks;
    setMarks(base);
    setCard(draw(objections, base, null));
    setTraining(true);
  };
  const answer = (mark: Mark) => {
    if (!card) return;
    const next = { ...marks, [card]: mark };
    setMarks(next);
    setCard(draw(objections, next, card));
  };

  return (
    <Act id="arena" step={5} title="Arena de objeções" question="Você sabe responder o que vai ser dito na hora de fechar?"
      action={
        <div className="flex items-center gap-1">
          <EditButton label="Editar objeções" onClick={() => onEdit(["objections"])} />
          {!!objections.length && <Btn onClick={start}><Swords className="size-4" /> Modo treino</Btn>}
        </div>
      }>
      {objections.length ? (
        <>
          <Score known={known} stuck={stuck} total={objections.length} />
          <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
            {objections.map((o, i) => (
              <Reveal key={i} i={i}>
                <Card className={cn("flex h-full flex-col gap-3", marks[o] === "sei" && "border-emerald-500/60", marks[o] === "travei" && "border-red-500/60")}>
                  <Shield aria-hidden className="size-5 text-primary" />
                  <p className="text-base font-black leading-snug">“{o}”</p>
                  <Answers current={marks[o]} onAnswer={(mark) => setMarks({ ...marks, [o]: mark })} />
                </Card>
              </Reveal>
            ))}
          </div>
        </>
      ) : <Blank field="objections" onEdit={onEdit} />}

      {training && (
        <Training persona={persona} card={card} known={known} stuck={stuck} total={objections.length}
          onAnswer={answer} onSkip={() => setCard(draw(objections, marks, card))} onClose={() => setTraining(false)} />
      )}
    </Act>
  );
}

function Score({ known, stuck, total }: { known: number; stuck: number; total: number }) {
  return (
    <div className="space-y-1">
      <div className="flex h-2.5 overflow-hidden rounded-full bg-muted">
        <motion.div className="bg-emerald-500" initial={false} animate={{ width: `${(known / total) * 100}%` }} />
        <motion.div className="bg-red-500" initial={false} animate={{ width: `${(stuck / total) * 100}%` }} />
      </div>
      <p className="text-xs text-muted-foreground">
        Domina {known} de {total}{stuck ? ` · travou em ${stuck}` : ""}
      </p>
    </div>
  );
}

function Answers({ current, keys, onAnswer }: { current?: Mark; keys?: boolean; onAnswer: (mark: Mark) => void }) {
  return (
    <div className="mt-auto grid grid-cols-2 gap-2">
      {MARKS.map((m) => (
        <button key={m.mark} type="button" aria-pressed={current === m.mark} onClick={() => onAnswer(m.mark)}
          className={cn("cursor-pointer rounded-xl border py-2 text-xs font-black transition", current === m.mark ? m.on : cn("border-border", m.off))}>
          {m.label}
          {keys && <span className="block text-[10px] font-normal text-muted-foreground">tecla {m.key}</span>}
        </button>
      ))}
    </div>
  );
}

function Training({ persona, card, known, stuck, total, onAnswer, onSkip, onClose }: {
  persona: Obj; card: string | null; known: number; stuck: number; total: number;
  onAnswer: (mark: Mark) => void; onSkip: () => void; onClose: () => void;
}) {
  useEffect(() => {
    const listen = (e: KeyboardEvent) => {
      if (e.repeat || e.ctrlKey || e.metaKey || e.altKey) return;
      const hit = MARKS.find((m) => m.key === e.key);
      if (hit) onAnswer(hit.mark);
    };
    window.addEventListener("keydown", listen);
    return () => window.removeEventListener("keydown", listen);
  });
  const { always, never } = care(persona.communication_care);
  const hints = [["Gatilhos para puxar", lines(persona.triggers)], ["Faça", always], ["Nunca", never]] as const;

  return (
    <Dialog open onOpenChange={(v) => !v && onClose()}>
      <DialogContent className="max-h-[92dvh] overflow-y-auto sm:max-w-4xl" aria-describedby={undefined}>
        <DialogHeader>
          <DialogTitle>Modo treino · {identity(persona).name}</DialogTitle>
        </DialogHeader>
        <Score known={known} stuck={stuck} total={total} />
        <div className="grid gap-4 md:grid-cols-[1fr_16rem]">
          <AnimatePresence mode="wait" initial={false}>
            <motion.div key={card ?? "fim"} initial={{ opacity: 0, x: 24 }} animate={{ opacity: 1, x: 0 }} exit={{ opacity: 0, x: -24 }}
              transition={{ duration: 0.15 }} className="flex min-h-72 flex-col gap-4 rounded-2xl border border-primary/40 bg-gradient-to-br from-primary/20 to-card p-6">
              {card ? (
                <>
                  <Kicker className="text-primary">A pessoa diz</Kicker>
                  <p className="text-2xl font-black leading-tight md:text-3xl">“{card}”</p>
                  <p className="text-sm text-muted-foreground">Responda em voz alta e depois marque como foi.</p>
                  <Answers keys onAnswer={onAnswer} />
                  <button type="button" onClick={onSkip} className="cursor-pointer text-xs text-muted-foreground hover:text-foreground">Pular esta</button>
                </>
              ) : (
                <div className="m-auto space-y-3 text-center">
                  <Swords aria-hidden className="mx-auto size-10 text-primary" />
                  <p className="text-2xl font-black">Todas as objeções dominadas.</p>
                  <Btn onClick={onClose}>Voltar à sala</Btn>
                </div>
              )}
            </motion.div>
          </AnimatePresence>
          <aside className="space-y-3 text-xs">
            {hints.map(([title, items]) => !!items.length && (
              <div key={title}>
                <Kicker>{title}</Kicker>
                <ul className="mt-1 list-disc space-y-1 pl-4 text-muted-foreground">
                  {items.map((t, i) => <li key={i}>{t}</li>)}
                </ul>
              </div>
            ))}
          </aside>
        </div>
      </DialogContent>
    </Dialog>
  );
}
