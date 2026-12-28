"use client";

// Modo Conversa: o roteiro em tela cheia, um passo por vez, para usar na frente do cliente.
import { ChevronLeft, ChevronRight } from "lucide-react";
import { motion } from "motion/react";
import { useRef, useState } from "react";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { Btn } from "@/components/imobgrowth/app/ui";
import { cn } from "@/lib/utils";
import { isObjection, isRedLine, type Line } from "./model";
import { Speech } from "./parts";

export function FieldMode({ lines, onClose }: { lines: Line[]; onClose: () => void }) {
  const [at, setAt] = useState(0);
  const touch = useRef(0);
  const last = lines.length - 1;
  const step = Math.min(at, last);
  const line = lines[step];
  const go = (delta: number) => setAt(Math.max(0, Math.min(last, step + delta)));
  const tone = isRedLine(line) ? "text-red-500" : isObjection(line) ? "text-amber-500" : "text-primary";

  return (
    <Dialog open onOpenChange={(v) => !v && onClose()}>
      <DialogContent aria-describedby={undefined}
        className="top-0 left-0 flex h-dvh w-screen max-w-none translate-x-0 translate-y-0 flex-col gap-4 rounded-none p-5 sm:max-w-none md:p-10"
        onKeyDown={(e) => {
          if (e.key === "ArrowRight") go(1);
          if (e.key === "ArrowLeft") go(-1);
        }}
        onTouchStart={(e) => { touch.current = e.touches[0].clientX; }}
        onTouchEnd={(e) => {
          const moved = e.changedTouches[0].clientX - touch.current;
          if (Math.abs(moved) > 60) go(moved < 0 ? 1 : -1);
        }}>
        <DialogTitle className="text-xs font-black uppercase tracking-[0.2em] text-muted-foreground">
          Modo Conversa · {step + 1} de {lines.length}
        </DialogTitle>
        <div className="flex gap-1">
          {lines.map((l, i) => (
            <button key={l.index} type="button" aria-label={`Passo ${i + 1}`} onClick={() => setAt(i)}
              className={cn("h-1.5 flex-1 cursor-pointer rounded-full", i <= step ? "bg-primary" : "bg-muted")} />
          ))}
        </div>
        <motion.div key={line.index} initial={{ opacity: 0, x: 24 }} animate={{ opacity: 1, x: 0 }}
          className="mx-auto w-full max-w-3xl flex-1 space-y-5 overflow-y-auto py-4">
          {line.title && <h2 className={cn("text-3xl font-black tracking-tight md:text-5xl", tone)}>{line.title}</h2>}
          <Speech body={line.body} big />
        </motion.div>
        <div className="mx-auto grid w-full max-w-3xl grid-cols-2 gap-3">
          <Btn variant="ghost" className="py-3" disabled={step === 0} onClick={() => go(-1)}><ChevronLeft className="size-4" /> Voltar</Btn>
          {step === last
            ? <Btn className="py-3" onClick={onClose}>Encerrar</Btn>
            : <Btn className="py-3" onClick={() => go(1)}>Próximo <ChevronRight className="size-4" /></Btn>}
        </div>
      </DialogContent>
    </Dialog>
  );
}
