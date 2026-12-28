"use client";

// Silhueta do funil: uma faixa por etapa, cada vez mais estreita.
import { CircleDollarSign, TriangleAlert } from "lucide-react";
import { motion } from "motion/react";
import { cn } from "@/lib/utils";

export type Band = { key: string; label: string; value?: string; hint?: string; sale?: boolean; bad?: boolean };

export function FunnelShape({ bands, color, selected, onSelect }: {
  bands: Band[]; color: string; selected?: number; onSelect?: (i: number) => void;
}) {
  const large = !!onSelect;
  // Quanto cada lado fecha até a base (% da largura).
  const inset = (i: number) => (i / Math.max(1, bands.length)) * (large ? 18 : 30);
  return (
    <ol className={large ? "space-y-1" : "space-y-0.5"}>
      {bands.map((b, i) => {
        const tint = b.bad ? "#EF4444" : color;
        const strong = selected === i || b.sale || b.bad;
        const content = (
          <span
            className={cn("flex items-center justify-center gap-1.5 text-center tabular-nums", large ? "min-h-14 flex-col gap-0 py-1.5" : "h-6 text-[11px] font-semibold")}
            style={{
              clipPath: `polygon(${inset(i)}% 0, ${100 - inset(i)}% 0, ${100 - inset(i + 1)}% 100%, ${inset(i + 1)}% 100%)`,
              backgroundColor: `${tint}${selected === i ? "66" : strong ? "45" : "24"}`,
              paddingInline: `${inset(i + 1) + 3}%`,
            }}
          >
            <span className={cn("flex min-w-0 max-w-full items-center gap-1.5", large && "text-sm font-bold")}>
              {b.bad && <TriangleAlert aria-label="Gargalo" className="size-3 shrink-0 text-red-500" />}
              {b.sale && <CircleDollarSign aria-label="Aqui entra a venda" className="size-3 shrink-0" style={{ color }} />}
              <span className="truncate">{large ? b.label : b.value || b.label}</span>
            </span>
            {large && b.value && <span className="max-w-full truncate text-xs text-muted-foreground">{b.value}</span>}
          </span>
        );
        return (
          <motion.li key={b.key} initial={{ opacity: 0, scaleX: 0.6 }} animate={{ opacity: 1, scaleX: 1 }} transition={{ delay: i * 0.05 }}>
            {large && b.hint && <p className={cn("pb-1 text-center text-[11px] font-bold text-muted-foreground", b.bad && "text-red-500")}>↓ {b.hint}</p>}
            {onSelect
              ? <button type="button" aria-pressed={selected === i} onClick={() => onSelect(i)} className="block w-full cursor-pointer rounded-md hover:brightness-125">{content}</button>
              : <div title={b.label}>{content}</div>}
          </motion.li>
        );
      })}
    </ol>
  );
}
