"use client";

// Cabeçalho de comando da base e a faixa da próxima jogada.
import { ArrowRight, Zap } from "lucide-react";
import { motion } from "motion/react";
import Link from "next/link";
import type { ReactNode } from "react";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import type { Regiao } from "@/lib/gestao/regiao";
import { cn } from "@/lib/utils";
import { AddButton, EditButton, Kicker } from "../market/parts";
import { hoursText, type City, type Move } from "./model";

export function Command({ region, reach, cities, actions, onEdit, onAddCity }: {
  region: Regiao; reach: number; cities: City[]; actions: ReactNode; onEdit: () => void; onAddCity: () => void;
}) {
  const inReach = cities.filter((c) => !c.base && c.wave < 4).length;
  const conquered = cities.filter((c) => c.status === "conquistada").length;
  const blocks = [
    { label: "Sua cidade", done: !!region.cidade, open: onEdit },
    { label: "Alcance", done: reach > 0, open: onEdit },
    { label: "Plano de ataque", done: !!region.observacoes, open: onEdit },
    { label: "Cidades vizinhas", done: !!region.cidades?.length, open: onAddCity },
  ];
  const done = blocks.filter((b) => b.done).length;
  return (
    <Card className="relative overflow-hidden border-primary/30 bg-linear-to-br from-primary/20 via-card to-card p-5 md:p-8">
      <div aria-hidden className="pointer-events-none absolute -top-32 -right-20 size-96 rounded-full bg-primary/25 blur-3xl" />
      <div aria-hidden className="pointer-events-none absolute inset-0 opacity-[0.07]"
        style={{ backgroundImage: "linear-gradient(currentColor 1px, transparent 1px), linear-gradient(90deg, currentColor 1px, transparent 1px)", backgroundSize: "32px 32px" }} />
      <div className="relative space-y-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <Kicker className="text-primary">Base de operações</Kicker>
          <div className="flex flex-wrap gap-2">{actions}</div>
        </div>

        <div>
          <div className="flex items-start gap-2">
            <h1 className={cn("text-4xl font-black uppercase leading-none tracking-tighter text-balance md:text-6xl", !region.cidade && "text-muted-foreground")}>
              {region.cidade || "Onde você está?"}
              {region.estado && <span className="text-primary"> · {region.estado}</span>}
            </h1>
            <EditButton label="Editar base" onClick={onEdit} />
          </div>
          <p className="mt-3 max-w-3xl text-base text-muted-foreground">
            {reach > 0
              ? `Daqui você alcança ${inReach} ${inReach === 1 ? "cidade vizinha" : "cidades vizinhas"} em até ${hoursText(reach)}. ${conquered} já ${conquered === 1 ? "conquistada" : "conquistadas"}.`
              : "Diga até onde você vai para desenhar o seu território."}
          </p>
          {region.observacoes && (
            <p className="mt-3 max-w-3xl whitespace-pre-wrap border-l-2 border-primary pl-3 text-sm">{region.observacoes}</p>
          )}
        </div>

        <div className="space-y-2">
          <div className="flex items-baseline justify-between gap-3 text-xs">
            <span className="font-semibold text-muted-foreground">Território mapeado</span>
            <span className="font-black tabular-nums">{done} de {blocks.length}</span>
          </div>
          <div className="flex gap-1">
            {blocks.map((b, i) => (
              <motion.span key={b.label} aria-hidden initial={{ opacity: 0 }} animate={{ opacity: 1 }} transition={{ delay: i * 0.08 }}
                className={cn("h-2 flex-1 rounded-full", b.done ? "bg-primary shadow-[0_0_8px] shadow-primary/60" : "bg-muted")} />
            ))}
          </div>
          {done < blocks.length && (
            <div className="flex flex-wrap items-center gap-2 pt-1">
              <span className="text-xs text-muted-foreground">Pontos cegos:</span>
              {blocks.filter((b) => !b.done).map((b) => <AddButton key={b.label} label={b.label} onClick={b.open} />)}
            </div>
          )}
        </div>
      </div>
    </Card>
  );
}

export function NextMove({ move, busy, onSweep, onEdit, onAddCity }: {
  move: Move; busy: boolean; onSweep: (city: City) => void; onEdit: () => void; onAddCity: () => void;
}) {
  return (
    <motion.div key={move.title} initial={{ opacity: 0, x: -16 }} animate={{ opacity: 1, x: 0 }}>
      <Card className="flex flex-wrap items-center gap-4 border-l-4 border-l-primary">
        <span className="flex size-11 shrink-0 items-center justify-center rounded-xl bg-primary/15 text-primary">
          <Zap className="size-5" />
        </span>
        <div className="min-w-0 flex-1 basis-64">
          <Kicker className="text-primary">Próxima jogada</Kicker>
          <p className="text-lg font-black tracking-tight">{move.title}</p>
          <p className="text-sm text-muted-foreground">{move.why}</p>
        </div>
        {move.kind === "varrer" && <Btn loading={busy} onClick={() => onSweep(move.city)}>Varrer agora</Btn>}
        {move.kind === "base" && <Btn onClick={onEdit}>Definir base</Btn>}
        {move.kind === "cidades" && <Btn onClick={onAddCity}>Adicionar cidade</Btn>}
        {move.kind === "leads" && (
          <Link href="/gestao/prospeccao" className="flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-semibold text-primary-foreground">
            Abrir Leads <ArrowRight className="size-4" />
          </Link>
        )}
      </Card>
    </motion.div>
  );
}
