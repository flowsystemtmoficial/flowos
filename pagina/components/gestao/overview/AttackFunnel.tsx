"use client";

// Funil de ataque: quantos leads chegaram a cada etapa e onde a passagem trava.
import { TriangleAlert } from "lucide-react";
import { motion } from "motion/react";
import Link from "next/link";
import { cn } from "@/lib/utils";
import { Card } from "@/components/imobgrowth/app/ui";
import type { funnelOf } from "./rules";

export function AttackFunnel({ funnel, failed }: { funnel: ReturnType<typeof funnelOf> | undefined; failed: boolean }) {
  const top = funnel?.steps[0].count ?? 0;
  const worst = funnel?.gargalo;
  return (
    <Card className="space-y-4 p-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="font-bold">Funil de ataque</h2>
        <Link href="/gestao/prospeccao" className="text-sm font-semibold text-primary hover:underline">Abrir leads</Link>
      </div>

      {!funnel ? (
        <p className="text-sm text-muted-foreground">{failed ? "Não deu para carregar os leads." : "Carregando leads…"}</p>
      ) : top === 0 ? (
        <p className="text-sm text-muted-foreground">O funil está vazio. Prospecte a primeira cidade para começar.</p>
      ) : (
        <>
          <ol className="space-y-1.5">
            {funnel.steps.map((s, i) => {
              const stuck = s.status === worst?.status;
              return (
                <li key={s.status} className="grid grid-cols-[5.5rem_1fr_3rem] items-center gap-2 sm:grid-cols-[7rem_1fr_4rem]">
                  <span className={cn("truncate text-xs", stuck ? "font-bold text-red-500" : "text-muted-foreground")}>{s.label}</span>
                  <div className="flex justify-center">
                    <motion.div
                      className="flex h-9 min-w-9 items-center justify-center rounded-lg border text-sm font-black tabular-nums"
                      style={{ borderColor: s.color, backgroundColor: `${s.color}26` }}
                      initial={{ width: 0 }}
                      animate={{ width: `${(s.count / top) * 100}%` }}
                      transition={{ duration: 0.6, delay: i * 0.08 }}
                    >
                      {s.count}
                    </motion.div>
                  </div>
                  <span className={cn("text-right text-xs tabular-nums", stuck ? "font-bold text-red-500" : "text-muted-foreground")} title="Passagem desde a etapa anterior">
                    {s.rate == null ? "" : `${s.rate}%`}
                  </span>
                </li>
              );
            })}
          </ol>
          {worst && (
            <p className="flex items-center gap-2 rounded-lg bg-red-500/10 p-2.5 text-sm">
              <TriangleAlert aria-hidden className="size-4 shrink-0 text-red-500" />
              <span>Gargalo em <strong>{worst.label}</strong>: só {worst.rate}% passam da etapa anterior.</span>
            </p>
          )}
        </>
      )}
    </Card>
  );
}
