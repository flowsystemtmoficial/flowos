"use client";

import { Plus } from "lucide-react";
import { motion } from "motion/react";
import type { ReactNode } from "react";
import { cn } from "@/lib/utils";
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

/** Entra subindo quando aparece na tela. */
export function Reveal({ i = 0, className, children }: { i?: number; className?: string; children: ReactNode }) {
  return (
    <motion.div className={className} initial={{ opacity: 0, y: 16 }} whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, margin: "-40px" }} transition={{ duration: 0.3, delay: Math.min(i, 8) * 0.05 }}>
      {children}
    </motion.div>
  );
}
