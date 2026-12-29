"use client";

// Link da ficha do nicho e a escolha do produto em foco.
import { useSyncExternalStore, type ReactNode } from "react";
import type { Product } from "@/lib/gestao/prompts/product-map";
import { cn } from "@/lib/utils";

export const useNicheHref = () => (n: { id: string }, act?: string) => `/gestao/nichos/${encodeURIComponent(n.id)}${act ? `#${act}` : ""}`;

/** O produto escolhido vale para todas as telas do produto. */
const SELECTED_KEY = "gestao_produto";
const listeners = new Set<() => void>();
const subscribe = (onChange: () => void) => {
  listeners.add(onChange);
  return () => { listeners.delete(onChange); };
};

/** Avisa o menu e a tela aberta ao mesmo tempo. */
export function selectProduct(id: string) {
  window.localStorage.setItem(SELECTED_KEY, id);
  listeners.forEach((notify) => notify());
}

export function useSelectedProduct(products: Product[]) {
  const selected = useSyncExternalStore(subscribe, () => window.localStorage.getItem(SELECTED_KEY) ?? "", () => "");
  return { product: products.find((p) => p.id === selected) ?? products[0], select: selectProduct };
}

export function ProductPicker({ products, current, onSelect, render = (p) => p.nome, children }: {
  products: Product[]; current: string; onSelect: (id: string) => void;
  render?: (product: Product) => ReactNode; children?: ReactNode;
}) {
  return (
    <nav aria-label="Produtos" className="flex flex-wrap items-center gap-2">
      {products.map((p) => {
        const active = p.id === current;
        return (
          <button key={p.id} type="button" aria-current={active ? "page" : undefined} onClick={() => onSelect(p.id)}
            className={cn("inline-flex cursor-pointer items-center gap-2 rounded-full border px-4 py-2 text-sm font-semibold transition-colors",
              active ? "border-primary bg-primary/15" : "border-border hover:bg-muted")}>
            {render(p)}
          </button>
        );
      })}
      {children}
    </nav>
  );
}
