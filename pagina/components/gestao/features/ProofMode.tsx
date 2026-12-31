"use client";

// Modo Prova: uma funcionalidade por vez, em tela cheia. Grava tudo de uma vez ao sair.
import { Check, ChevronLeft, Flame, SkipForward, TriangleAlert } from "lucide-react";
import { motion } from "motion/react";
import { useState } from "react";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { Btn, inputClass } from "@/components/imobgrowth/app/ui";
import { GREEN, RED } from "@/lib/gestao/product-insights";
import { CopyButton } from "../manuals/parts";
import { promptOf, STATUS, verdict, type Board, type Changes, type Get, type Item } from "./model";

export function ProofMode({ board, queue, get, busy, onSave, onClose }: {
  board: Board; queue: Item[]; get: Get; busy: boolean; onSave: (changes: Changes) => Promise<boolean>; onClose: () => void;
}) {
  // A fila é congelada na abertura: gravar não pode reordenar a prova no meio.
  const [items] = useState(queue);
  const [at, setAt] = useState(0);
  const [answers, setAnswers] = useState<Changes>({});
  const [note, setNote] = useState<string | null>(null);

  const item = items[at] as Item | undefined;
  const now: Get = (id) => ({ ...get(id), ...answers[id] });
  const marked = Object.values(answers);
  const passed = marked.filter((a) => a.status === "funciona").length;
  const failed = items.filter((i) => answers[i.id]?.status === "problema");

  let streak = 0;
  for (let i = at - 1; i >= 0 && answers[items[i].id]?.status === "funciona"; i--) streak++;

  const go = (next: number) => {
    setNote(null);
    setAt(Math.max(0, Math.min(items.length, next)));
  };
  const answer = (status: "funciona" | "problema", nota: string) => {
    if (!item) return;
    setAnswers({ ...answers, [item.id]: { status, nota, em: new Date().toLocaleDateString("sv-SE") } });
    go(at + 1);
  };
  const broke = () => item && setNote(now(item.id).nota);

  const finish = async () => {
    if (busy) return;
    if (marked.length && !(await onSave(answers))) return;
    onClose();
  };

  const result = verdict(board, now);
  const current = item && now(item.id);

  return (
    <Dialog open onOpenChange={(v) => { if (!v) void finish(); }}>
      <DialogContent aria-describedby={undefined}
        className="top-0 left-0 flex h-dvh w-screen max-w-none translate-x-0 translate-y-0 flex-col gap-4 overflow-hidden rounded-none p-5 sm:max-w-none sm:rounded-none md:p-10"
        onKeyDown={(e) => {
          if (e.target instanceof HTMLTextAreaElement || e.repeat) return;
          if (e.key === "1") answer("funciona", "");
          // Sem o preventDefault, o "2" cairia dentro da observação que acabou de ganhar o foco.
          if (e.key === "2") { e.preventDefault(); broke(); }
          if (e.key === "ArrowRight") go(at + 1);
          if (e.key === "ArrowLeft") go(at - 1);
        }}>
        <div aria-hidden className="pointer-events-none absolute -top-40 left-1/2 size-[36rem] -translate-x-1/2 rounded-full opacity-20 blur-3xl"
          style={{ backgroundColor: current ? STATUS[current.status].color : result.color }} />

        <div className="relative flex flex-wrap items-center gap-3 pr-8">
          <DialogTitle className="text-xs font-black tracking-[0.2em] text-muted-foreground uppercase">
            Modo Prova · {Math.min(at + 1, items.length)} de {items.length}
          </DialogTitle>
          {streak >= 3 && (
            <span className="inline-flex items-center gap-1 rounded-full bg-amber-500/15 px-2 py-0.5 text-xs font-bold text-amber-500">
              <Flame className="size-3.5" />{streak} seguidas
            </span>
          )}
        </div>
        <div className="relative h-2 overflow-hidden rounded-full bg-muted">
          <div className="h-full rounded-full bg-primary transition-[width] duration-500 motion-reduce:transition-none" style={{ width: `${(at / items.length) * 100}%` }} />
        </div>

        {item && current ? (
          <>
            <motion.div key={item.id} initial={{ opacity: 0, x: 32 }} animate={{ opacity: 1, x: 0 }}
              className="relative mx-auto flex w-full max-w-3xl flex-1 flex-col items-center justify-center gap-4 overflow-y-auto text-center">
              <p className="text-xs font-bold tracking-[0.25em] text-primary uppercase">{item.station} · {item.module}</p>
              {item.critical && <span className="rounded-full border border-amber-500/50 px-3 py-1 text-xs font-bold text-amber-500">Essencial para vender</span>}
              <h2 className="text-3xl font-black tracking-tight text-balance md:text-5xl">{item.name}</h2>
              <p className="text-base text-muted-foreground">No {board.surface}: <strong className="text-foreground">{item.where}</strong></p>
              <CopyButton text={promptOf(board.surface, item, current)} label="Copiar prompt" className="shrink-0 px-3 py-1.5 text-xs" />
              {current.status !== "nao_testado" && (
                <p className="text-sm font-semibold" style={{ color: STATUS[current.status].color }}>
                  Marcado: {STATUS[current.status].label}{current.nota ? ` — ${current.nota}` : ""}
                </p>
              )}
            </motion.div>

            <div className="relative mx-auto w-full max-w-3xl space-y-3">
              {note === null ? (
                <div className="grid grid-cols-2 gap-3">
                  <Big color={GREEN} icon={Check} label="Funciona" hint="tecla 1" onClick={() => answer("funciona", "")} />
                  <Big color={RED} icon={TriangleAlert} label="Problema" hint="tecla 2" onClick={broke} />
                </div>
              ) : (
                <form className="space-y-2" onSubmit={(e) => { e.preventDefault(); answer("problema", note.trim()); }}>
                  <textarea autoFocus rows={3} maxLength={200} value={note} onChange={(e) => setNote(e.target.value)} className={inputClass}
                    aria-label="O que deu errado" placeholder="O que deu errado? (opcional, Enter confirma)"
                    onKeyDown={(e) => { if (e.key === "Enter" && !e.shiftKey) { e.preventDefault(); e.currentTarget.form?.requestSubmit(); } }} />
                  <div className="grid grid-cols-2 gap-3">
                    <Btn variant="ghost" className="py-3" onClick={() => setNote(null)}>Cancelar</Btn>
                    <Btn type="submit" variant="danger" className="py-3">Registrar problema</Btn>
                  </div>
                </form>
              )}
              <div className="flex justify-between gap-2">
                <Btn variant="ghost" disabled={at === 0} onClick={() => go(at - 1)}><ChevronLeft className="size-4" />Voltar</Btn>
                <Btn variant="ghost" loading={busy} onClick={() => void finish()}>Salvar e sair</Btn>
                <Btn variant="ghost" onClick={() => go(at + 1)}>Pular<SkipForward className="size-4" /></Btn>
              </div>
            </div>
          </>
        ) : (
          <motion.div initial={{ opacity: 0, scale: 0.96 }} animate={{ opacity: 1, scale: 1 }}
            className="relative mx-auto flex w-full max-w-2xl flex-1 flex-col items-center justify-center gap-5 overflow-y-auto text-center">
            <p className="text-xs font-bold tracking-[0.25em] text-primary uppercase">Fim da prova</p>
            <p className="text-4xl font-black tracking-tight text-balance md:text-6xl" style={{ color: result.color }}>{result.title}</p>
            <p className="text-sm text-muted-foreground">{result.detail}</p>
            <p className="text-lg font-bold tabular-nums">
              <span style={{ color: GREEN }}>{passed} passaram</span> · <span style={{ color: RED }}>{failed.length} com problema</span> · <span className="text-muted-foreground">{items.length - marked.length} sem resposta</span>
            </p>
            {failed.length > 0 && (
              <ul className="w-full space-y-1 text-left text-sm">
                {failed.map((i) => (
                  <li key={i.id} className="rounded-lg border border-red-500/30 bg-red-500/5 px-3 py-2">
                    <span className="font-semibold">{i.name}</span>
                    {answers[i.id]?.nota && <span className="block text-xs text-muted-foreground">{answers[i.id].nota}</span>}
                  </li>
                ))}
              </ul>
            )}
            <div className="grid w-full grid-cols-2 gap-3">
              <Btn variant="ghost" className="py-3" onClick={() => go(at - 1)}><ChevronLeft className="size-4" />Voltar</Btn>
              <Btn className="py-3" loading={busy} onClick={() => void finish()}>Salvar e encerrar</Btn>
            </div>
          </motion.div>
        )}
      </DialogContent>
    </Dialog>
  );
}

function Big({ color, icon: Icon, label, hint, onClick }: { color: string; icon: typeof Check; label: string; hint: string; onClick: () => void }) {
  return (
    <button type="button" onClick={onClick}
      className="flex cursor-pointer flex-col items-center gap-1 rounded-2xl border-2 py-6 transition-transform hover:scale-[1.02] active:scale-95 motion-reduce:transition-none"
      style={{ color, borderColor: `${color}66`, backgroundColor: `${color}1a` }}>
      <Icon className="size-8" />
      <span className="text-xl font-black">{label}</span>
      <span className="text-xs text-muted-foreground">{hint}</span>
    </button>
  );
}
