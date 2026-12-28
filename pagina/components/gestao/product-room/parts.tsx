"use client";

// Peças comuns às quatro frentes da tela de Produto.
import { Check, CircleDashed, Minus, Plus } from "lucide-react";
import type { Obj } from "@/lib/gestao/mapping";
import { AMBER, GREEN, RED, type ListKey } from "@/lib/gestao/product-insights";
import { STATUS } from "@/lib/gestao/prompts/product-map";

export type BoardProps = {
  onOpen: (key: ListKey, index: number, preset?: Obj) => void;
  onPatch: (key: ListKey, index: number, patch: Obj) => void;
  busy: boolean;
};

const SEALS = {
  sim: { color: GREEN, icon: Check },
  parcial: { color: AMBER, icon: CircleDashed },
  nao: { color: RED, icon: Minus },
} as const;

/** Um clique alterna Não tem → Parcial → Tem. */
export function StatusSeal({ status, name, disabled, onClick }: { status: unknown; name: string; disabled: boolean; onClick: () => void }) {
  const key = status === "sim" || status === "parcial" ? status : "nao";
  const { color, icon: Icon } = SEALS[key];
  return (
    <button type="button" disabled={disabled} onClick={onClick} title="Clique para mudar a situação"
      aria-label={`${name}: ${STATUS[key]}. Clique para mudar`}
      className="inline-flex shrink-0 cursor-pointer items-center gap-1 rounded-full px-2 py-1 text-xs font-bold transition-transform hover:scale-105 disabled:cursor-wait disabled:opacity-60 motion-reduce:transition-none"
      style={{ color, backgroundColor: `${color}22` }}>
      <Icon className="size-3.5" />{STATUS[key]}
    </button>
  );
}

export function AddButton({ children, onClick }: { children: string; onClick: () => void }) {
  return (
    <button type="button" onClick={onClick}
      className="flex w-full cursor-pointer items-center justify-center gap-1.5 rounded-xl border border-dashed border-border px-3 py-2.5 text-xs font-semibold text-muted-foreground hover:border-primary hover:text-primary">
      <Plus className="size-3.5" />{children}
    </button>
  );
}

export function Bar({ value, color }: { value: number; color: string }) {
  return (
    <div className="h-1.5 overflow-hidden rounded-full bg-muted">
      <div className="h-full rounded-full transition-[width] duration-700 motion-reduce:transition-none" style={{ width: `${value}%`, backgroundColor: color }} />
    </div>
  );
}
