"use client";

// Funil vivo: quantos leads em cada etapa e quanto passa de uma para a outra. Clicar filtra.
import { cn } from "@/lib/utils";
import { DISCARDED, PIPELINE, STATUS, STATUS_COLOR, type Status } from "./rules";

export function Pipeline({ counts, value, onChange }: { counts: Record<string, number>; value: Status | ""; onChange: (v: Status | "") => void }) {
  // Quem está numa etapa adiante já passou pelas anteriores.
  const reached = PIPELINE.map((_, i) => PIPELINE.slice(i).reduce((sum, s) => sum + (counts[s] ?? 0), 0));
  const toggle = (s: Status) => onChange(value === s ? "" : s);

  return (
    <div className="space-y-2">
      <div className="grid grid-cols-2 gap-2 sm:grid-cols-5">
        {PIPELINE.map((s, i) => {
          const rate = i && reached[i - 1] ? Math.round((reached[i] / reached[i - 1]) * 100) : null;
          return (
            <button key={s} type="button" aria-pressed={value === s} onClick={() => toggle(s)}
              className={cn("relative cursor-pointer overflow-hidden rounded-xl border bg-card p-3 text-left transition hover:-translate-y-0.5 motion-reduce:transform-none",
                value === s ? "border-primary ring-1 ring-primary" : "border-border")}>
              <span className="flex items-center justify-between gap-2 text-xs text-muted-foreground">
                {STATUS[s]}
                {rate != null && <span title="Passagem desde a etapa anterior">{rate}%</span>}
              </span>
              <span className="mt-1 block text-3xl font-black tabular-nums" style={{ color: STATUS_COLOR[s] }}>{counts[s] ?? 0}</span>
              <span aria-hidden className="absolute inset-x-0 bottom-0 h-1 bg-muted">
                <span className="block h-full transition-all" style={{ width: `${reached[0] ? (reached[i] / reached[0]) * 100 : 0}%`, backgroundColor: STATUS_COLOR[s] }} />
              </span>
            </button>
          );
        })}
      </div>
      <div className="flex flex-wrap justify-end gap-3 text-xs text-muted-foreground">
        {value && <button type="button" onClick={() => onChange("")} className="mr-auto cursor-pointer text-primary hover:underline">Limpar filtro</button>}
        {DISCARDED.map((s) => (
          <button key={s} type="button" aria-pressed={value === s} onClick={() => toggle(s)} className={cn("cursor-pointer hover:underline", value === s && "text-primary")}>
            {STATUS[s]}: {counts[s] ?? 0}
          </button>
        ))}
      </div>
    </div>
  );
}
