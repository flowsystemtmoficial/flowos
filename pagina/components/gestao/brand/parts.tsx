"use client";

import { Copy, Plus } from "lucide-react";
import { toast } from "sonner";
import { cn } from "@/lib/utils";
import { copy } from "@/components/imobgrowth/app/ui";
import { labelOf, type Edit } from "./model";

/** Espaço de um campo vazio: clicar abre o editor só daquele campo. */
export function Blank({ field, onEdit, className }: { field: string; onEdit: Edit; className?: string }) {
  return (
    <button type="button" onClick={() => onEdit([field])}
      className={cn("flex w-full cursor-pointer items-center justify-center gap-2 rounded-2xl border border-dashed border-border p-6 text-sm text-muted-foreground transition hover:border-primary hover:text-foreground", className)}>
      <Plus className="size-4" /> Preencher: {labelOf(field)}
    </button>
  );
}

export function CopyButton({ text, label }: { text: string; label: string }) {
  return (
    <button type="button" aria-label={label} title={label} onClick={() => void copy(text, (m) => toast.success(m))}
      className="shrink-0 cursor-pointer rounded-md p-1.5 text-muted-foreground hover:bg-muted hover:text-foreground">
      <Copy className="size-3.5" />
    </button>
  );
}
