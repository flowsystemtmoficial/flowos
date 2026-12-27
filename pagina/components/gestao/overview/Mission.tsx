"use client";

// Missão agora: a jogada principal (regra de `rules.ts`) e a fila de pendências do painel.
import { ArrowRight, Crosshair } from "lucide-react";
import Link from "next/link";
import { Card } from "@/components/imobgrowth/app/ui";
import { usePendencias } from "../usePendencias";
import type { Mission as Play } from "./rules";

export function Mission({ mission }: { mission: Play | null }) {
  const { plays, loading } = usePendencias();
  return (
    <div className="grid gap-3 lg:grid-cols-5">
      <div className="relative overflow-hidden rounded-2xl border border-amber-500/40 bg-gradient-to-br from-amber-500/15 to-card p-5 lg:col-span-3">
        <Crosshair aria-hidden className="absolute -right-8 -top-8 size-44 text-amber-500/10" />
        <div className="relative flex h-full flex-col items-start gap-2">
          <p className="text-[11px] font-bold uppercase tracking-[0.2em] text-amber-500">Missão agora</p>
          {mission ? (
            <>
              <h2 className="text-2xl font-black leading-tight md:text-3xl">{mission.title}</h2>
              <p className="text-sm text-muted-foreground">{mission.why}</p>
              <Link href={mission.href} className="mt-auto inline-flex items-center gap-2 rounded-lg bg-amber-500 px-4 py-2 text-sm font-bold text-black transition hover:opacity-90">
                {mission.cta} <ArrowRight className="size-4" />
              </Link>
            </>
          ) : (
            <p className="text-sm text-muted-foreground">Lendo o campo…</p>
          )}
        </div>
      </div>

      <Card className="space-y-2 lg:col-span-2">
        <h2 className="text-sm font-bold">Na fila</h2>
        {loading ? (
          <p className="text-xs text-muted-foreground">Carregando…</p>
        ) : plays.length === 0 ? (
          <p className="text-xs text-muted-foreground">Nenhuma pendência. Campo livre para vender.</p>
        ) : (
          <ol className="space-y-1">
            {plays.slice(0, 3).map((p, i) => (
              <li key={`${p.section}-${p.key}`}>
                <Link href={p.href} className="flex items-center gap-3 rounded-lg p-2 hover:bg-muted">
                  <span className="text-lg font-black tabular-nums text-muted-foreground">{i + 1}</span>
                  <span className="min-w-0 flex-1">
                    <span className="block truncate text-sm font-semibold">{p.verb}: {p.title}</span>
                    <span className="block truncate text-xs text-muted-foreground">{p.detail}</span>
                  </span>
                  <ArrowRight aria-hidden className="size-4 shrink-0 text-muted-foreground" />
                </Link>
              </li>
            ))}
          </ol>
        )}
        {plays.length > 3 && <p className="text-xs text-muted-foreground">+ {plays.length - 3} no sino</p>}
      </Card>
    </div>
  );
}
