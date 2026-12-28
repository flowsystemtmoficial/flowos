"use client";

import { Copy } from "lucide-react";
import { toast } from "sonner";
import { copy } from "@/components/imobgrowth/app/ui";
import { cn } from "@/lib/utils";
import { speech, type Line } from "./model";

export type ToolProps = {
  lines: Line[];
  /** Linha que a busca pediu para mostrar. */
  focus: number | null;
  onEdit: (line: Line) => void;
};

export const itemId = (index: number) => `manual-item-${index}`;

export const focusRing = (on: boolean) => on && "ring-2 ring-primary";

export function CopyButton({ text, label = "Copiar", className }: { text: string; label?: string; className?: string }) {
  return (
    <button type="button" onClick={() => void copy(text, (m) => toast.success(m))}
      className={cn("inline-flex cursor-pointer items-center gap-1 rounded-full border border-border px-2.5 py-1 text-[11px] font-bold text-muted-foreground hover:border-primary hover:text-foreground", className)}>
      <Copy className="size-3" /> {label}
    </button>
  );
}

/** Texto do item, com as falas em balões prontos para copiar. */
export function Speech({ body, big }: { body: string; big?: boolean }) {
  return (
    <div className="space-y-2">
      {speech(body).map((p, i) => p.quote ? (
        <div key={i} className="space-y-2 rounded-2xl rounded-tl-sm border border-primary/30 bg-primary/10 p-3">
          <p className={cn("font-semibold leading-relaxed", big ? "text-xl md:text-3xl" : "text-sm")}>“{p.text}”</p>
          <CopyButton text={p.text} label="Copiar fala" />
        </div>
      ) : (
        <p key={i} className={cn("leading-relaxed text-muted-foreground", big ? "text-base md:text-xl" : "text-sm")}>{p.text}</p>
      ))}
    </div>
  );
}
