"use client";

// Peças do cockpit de telas: anel de cobertura, cartão de tela e prévia do app.
import { AnimatePresence, motion } from "framer-motion";
import { Check, Lock } from "lucide-react";
import { SCREEN_GROUPS, type Screen } from "@/lib/imob-gestao/screens";
import { cn } from "@/lib/utils";

export function Ring({ value, total }: { value: number; total: number }) {
  const radius = 20;
  const length = 2 * Math.PI * radius;
  return (
    <div className="relative size-14 shrink-0" role="img" aria-label={`${value} de ${total} telas visíveis`}>
      <svg viewBox="0 0 48 48" className="size-full -rotate-90">
        <circle cx="24" cy="24" r={radius} fill="none" strokeWidth="5" className="stroke-muted" />
        <circle cx="24" cy="24" r={radius} fill="none" strokeWidth="5" strokeLinecap="round"
          className="stroke-primary transition-[stroke-dashoffset] duration-500"
          strokeDasharray={length} strokeDashoffset={length * (1 - value / total)} />
      </svg>
      <span className="absolute inset-0 flex flex-col items-center justify-center leading-none">
        <span className="text-sm font-extrabold">{value}</span>
        <span className="text-[10px] text-muted-foreground">de {total}</span>
      </span>
    </div>
  );
}

type CardProps = {
  screen: Screen;
  on: boolean;
  locked: boolean;
  /** Selo de aviso: outra camada desligou ou a tela está fora do plano. */
  badge?: { text: string; tone: "warn" | "upsell" };
  onToggle: () => void;
};

export function ScreenCard({ screen, on, locked, badge, onToggle }: CardProps) {
  const Icon = screen.icon;
  return (
    <button
      type="button"
      aria-pressed={on}
      disabled={locked}
      onClick={onToggle}
      className={cn(
        "flex min-w-0 cursor-pointer items-center gap-3 rounded-xl border p-3 text-left transition disabled:cursor-default disabled:opacity-50",
        on ? "border-primary/60 bg-primary/10" : "border-border bg-card hover:border-primary/40 hover:bg-muted",
      )}
    >
      <span className={cn("flex size-9 shrink-0 items-center justify-center rounded-lg", on ? "bg-primary text-primary-foreground" : "bg-muted text-muted-foreground")}>
        <Icon aria-hidden className="size-4" />
      </span>
      <span className="min-w-0 flex-1">
        <span className="block truncate text-sm font-semibold">{screen.label}</span>
        <span className="block truncate text-xs text-muted-foreground">{screen.hint}</span>
        {badge && (
          <span className={cn("mt-0.5 block truncate text-[11px] font-bold", badge.tone === "warn" ? "text-amber-500" : "text-violet-400")}>
            {badge.text}
          </span>
        )}
      </span>
      <span aria-hidden className={cn("flex size-5 shrink-0 items-center justify-center rounded-full border", on ? "border-primary bg-primary text-primary-foreground" : "border-border")}>
        {locked ? <Lock className="size-3" /> : on && <Check className="size-3" />}
      </span>
    </button>
  );
}

export function PhonePreview({ visible, title }: { visible: Set<string>; title: string }) {
  const groups = SCREEN_GROUPS.map((g) => ({ ...g, screens: g.screens.filter((s) => visible.has(s.key)) })).filter((g) => g.screens.length);
  return (
    <div className="mx-auto flex h-full max-h-[560px] w-full max-w-64 flex-col overflow-hidden rounded-[2rem] border-4 border-muted bg-card">
      <div className="mx-auto mt-2 h-1.5 w-16 shrink-0 rounded-full bg-muted" />
      <div className="shrink-0 border-b border-border px-4 py-2">
        <div className="text-[10px] font-bold uppercase tracking-wide text-primary">{title}</div>
        <div className="text-sm font-bold">Menu</div>
      </div>
      <ul className="min-h-0 flex-1 overflow-y-auto px-3 py-2">
        <AnimatePresence initial={false}>
          {groups.flatMap((g) => [
            <motion.li key={g.name} layout initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }}
              className="px-1 pt-2 pb-1 text-[10px] font-bold uppercase text-muted-foreground">
              {g.name}
            </motion.li>,
            ...g.screens.map((s) => (
              <motion.li key={s.key} layout initial={{ opacity: 0, x: -12 }} animate={{ opacity: 1, x: 0 }} exit={{ opacity: 0, x: 12 }}
                className="flex items-center gap-2 rounded-lg px-1 py-1.5 text-xs font-medium">
                <s.icon aria-hidden className="size-3.5 shrink-0 text-primary" />
                <span className="truncate">{s.label}</span>
              </motion.li>
            )),
          ])}
        </AnimatePresence>
        {!groups.length && <li className="p-4 text-center text-xs text-muted-foreground">Nenhuma tela visível: o app fica vazio.</li>}
      </ul>
    </div>
  );
}
