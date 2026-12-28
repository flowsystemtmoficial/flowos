"use client";

import { BookOpen, Gem, Package, Palette, type LucideIcon } from "lucide-react";
import Link from "next/link";
import { readinessColor, type Pillar } from "@/lib/gestao/product-insights";
import { cn } from "@/lib/utils";
import { Bar } from "./parts";

const PILLARS: { id: Pillar; label: string; detail: string; icon: LucideIcon }[] = [
  { id: "produto", label: "Produto", detail: "Essenciais prontos", icon: Package },
  { id: "oferta", label: "Oferta", detail: "Ficha preenchida", icon: Gem },
  { id: "marca", label: "Marca", detail: "Força da marca", icon: Palette },
  { id: "manuais", label: "Manuais", detail: "Manuais escritos", icon: BookOpen },
];

export const PILLAR_ROUTES: Record<Pillar, string> = {
  produto: "/gestao/produto",
  oferta: "/gestao/produto/oferta",
  marca: "/gestao/produto/marca",
  manuais: "/gestao/produto/manuais",
};

/** Placar da oferta completa, com atalho para a tela de cada pilar. */
export function Pillars({ scores }: { scores: Record<Pillar, number | null> }) {
  return (
    <nav aria-label="Pilares da oferta" className="grid grid-cols-2 gap-2 lg:grid-cols-4">
      {PILLARS.map(({ id, label, detail, icon: Icon }) => {
        const value = scores[id];
        const color = readinessColor(value);
        return (
          <Link key={id} href={PILLAR_ROUTES[id]} aria-current={id === "produto" ? "page" : undefined}
            className={cn("block space-y-2 rounded-2xl border p-3 transition-colors",
              id === "produto" ? "border-primary bg-primary/10 shadow-lg shadow-primary/20" : "border-border bg-card hover:bg-muted")}>
            <span className="flex items-center justify-between gap-2">
              <Icon aria-hidden className="size-5 text-primary" />
              <span className="text-xl font-black tabular-nums" style={{ color }}>{value === null ? "—" : `${value}%`}</span>
            </span>
            <span className="block text-base font-black tracking-tight">{label}</span>
            <span className="block text-xs text-muted-foreground">{value === null ? "Vazio" : detail}</span>
            <Bar value={value ?? 0} color={color} />
          </Link>
        );
      })}
    </nav>
  );
}
