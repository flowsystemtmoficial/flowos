// Botões para escolher os SaaS de um custo, investimento ou tarefa. `locked` não sai, e a lista nunca fica vazia.
import { cn } from "@/lib/utils";
import { SAAS } from "./model";

export function SaasChips({ value, onChange, locked, options = SAAS }: {
  value: string[]; onChange: (value: string[]) => void; locked?: string; options?: Record<string, string>;
}) {
  return (
    <div className="flex flex-wrap gap-2">
      {Object.entries(options).map(([slug, label]) => {
        const on = value.includes(slug);
        return (
          <button key={slug} type="button" aria-pressed={on} disabled={slug === locked}
            onClick={() => onChange(!on ? [...value, slug] : value.length > 1 ? value.filter((p) => p !== slug) : value)}
            className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs disabled:cursor-default", on ? "border-primary bg-primary/15 font-semibold" : "border-border text-muted-foreground")}>
            {label}
          </button>
        );
      })}
    </div>
  );
}
