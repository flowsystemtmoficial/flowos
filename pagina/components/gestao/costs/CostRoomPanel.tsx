"use client";

// Painel de comando da Sala de Margem: o que o rascunho de custos faz com a sobra, em tempo real.
import { motion } from "motion/react";
import Link from "next/link";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { breakEven, payback, priceForMargin } from "./model";

export type Line = { id: string; label: string; color: string; value: number; once: boolean };

const TARGET = 0.7;

export function verdict(price: number, monthly: number) {
  if (price <= 0) return { label: "Sem preço", color: "#94A3B8" };
  if (price - monthly <= 0) return { label: "Sangrando", color: "#EF4444" };
  if ((price - monthly) / price < 0.5) return { label: "Apertado", color: "#FBBF24" };
  return { label: "Saudável", color: "#34D399" };
}

export const signed = (v: number) => `${v < 0 ? "− " : ""}${money(Math.abs(v))}`;

export function CostRoomPanel({ lines, price, published, onPrice, setup, planName, fixed }: {
  lines: Line[]; price: number; published: number; onPrice: (v: number | null) => void;
  setup: number; planName: string; fixed: number | null;
}) {
  const monthly = lines.filter((l) => !l.once && l.value > 0);
  const variable = monthly.reduce((s, l) => s + l.value, 0);
  const once = lines.filter((l) => l.once).reduce((s, l) => s + l.value, 0);
  const left = price - variable;
  const state = verdict(price, variable);
  const scale = Math.max(price, variable, 1);
  const villain = monthly.length ? monthly.reduce((a, b) => (b.value > a.value ? b : a)) : null;
  const target = priceForMargin(variable, TARGET);
  const clients = fixed == null || price <= 0 ? null : breakEven(fixed, { price, setup, variable, once, planName });
  const max = Math.ceil(Math.max(published * 3, target * 1.25, price, 500));
  const simulating = price !== published;

  return (
    <div className="space-y-4">
      <div className="relative overflow-hidden rounded-2xl border p-4" style={{ borderColor: `${state.color}55` }}>
        <div aria-hidden className="pointer-events-none absolute -right-10 -top-16 size-40 rounded-full opacity-25 blur-3xl" style={{ backgroundColor: state.color }} />
        <div className="text-xs font-bold uppercase tracking-wider text-muted-foreground">Sobra por cliente / mês</div>
        <motion.div key={left} initial={{ opacity: 0.4, y: 4 }} animate={{ opacity: 1, y: 0 }}
          className="text-4xl font-black tabular-nums" style={{ color: state.color }}>
          {price > 0 ? signed(left) : "—"}
        </motion.div>
        <p className="text-xs text-muted-foreground">
          {price > 0 ? `${((left / price) * 100).toFixed(0)}% de margem sobre ${money(price)}${simulating ? " (simulado)" : ` · ${planName}`}` : "Defina um preço para ver a margem."}
        </p>

        <div className="relative mt-3 flex h-4 overflow-hidden rounded-full bg-muted">
          {monthly.map((l) => (
            <motion.div key={l.id} title={`${l.label}: ${money(l.value)}`} className="h-full border-r border-background"
              style={{ backgroundColor: l.color }} initial={{ width: 0 }} animate={{ width: `${(l.value / scale) * 100}%` }} />
          ))}
          {left > 0 && <motion.div className="h-full bg-emerald-400" initial={{ width: 0 }} animate={{ width: `${(left / scale) * 100}%` }} />}
          {left < 0 && price > 0 && (
            <motion.div aria-hidden className="absolute inset-y-0 w-0.5 bg-foreground" initial={false} animate={{ left: `${(price / scale) * 100}%` }} />
          )}
        </div>
        {left < 0 && price > 0 && <p className="mt-1 text-[11px] text-muted-foreground">A linha branca é a mensalidade: tudo à direita sai do seu bolso.</p>}
      </div>

      <div className="grid grid-cols-2 gap-2">
        <div className="rounded-xl bg-muted/50 p-3">
          <div className="text-xs text-muted-foreground">Ativação se paga</div>
          <div className="text-sm font-black">{once > 0 ? payback(once, setup, price > 0 ? left : 0) : "sem custo"}</div>
        </div>
        <div className="rounded-xl bg-muted/50 p-3">
          <div className="text-xs text-muted-foreground">Pagar o custo fixo</div>
          <div className="text-sm font-black tabular-nums">
            {fixed == null || price <= 0 ? "—" : clients == null ? "nenhum nº resolve" : `${clients} ${clients === 1 ? "cliente" : "clientes"}`}
          </div>
        </div>
      </div>

      <div className="space-y-2 rounded-2xl border border-border p-4">
        <div className="text-xs font-bold uppercase tracking-wider text-primary">Jogadas</div>
        {!villain && <p className="text-sm text-muted-foreground">Cadastre um custo mensal para ver onde agir.</p>}
        {villain && (
          <>
            <p className="text-sm">
              Maior vilão: <b>{villain.label}</b>, {money(villain.value)}/mês ({((villain.value / variable) * 100).toFixed(0)}% do custo).
            </p>
            {price > 0 && (
              <p className="text-sm">
                {left <= 0
                  ? <>Para sobrar algo, corte mais de <b>{money(-left)}</b> por mês ou cobre acima de <b>{money(variable)}</b>.</>
                  : <>Cada cliente deixa <b>{money(left * 12)}</b> por ano.</>}
              </p>
            )}
            <div className="flex flex-wrap items-center justify-between gap-2 text-sm">
              <span>Preço para {TARGET * 100}% de margem: <b>{money(target)}</b></span>
              {price !== target && (
                <button type="button" onClick={() => onPrice(target)} className="cursor-pointer rounded-full border border-primary/50 px-2.5 py-0.5 text-xs font-bold text-primary hover:bg-primary/10">
                  Testar
                </button>
              )}
            </div>
          </>
        )}
      </div>

      <div className="space-y-2 rounded-2xl border border-dashed border-border p-4">
        <div className="flex items-baseline justify-between gap-2">
          <span className="text-xs font-bold uppercase tracking-wider text-muted-foreground">Testar preço</span>
          <b className="tabular-nums">{money(price)}</b>
        </div>
        <input type="range" min={0} max={max} value={price} onChange={(e) => onPrice(Number(e.target.value))}
          className="w-full cursor-pointer accent-primary" aria-label="Mensalidade simulada" />
        <div className={cn("flex justify-between gap-2 text-xs text-muted-foreground", !simulating && published > 0 && "invisible")}>
          {published > 0
            ? <button type="button" onClick={() => onPrice(null)} className="cursor-pointer text-primary">Voltar ao publicado ({money(published)})</button>
            : <Link href="/gestao/precificacao" className="text-primary">Sem plano publicado: ver Precificação</Link>}
          <span>Só simulação</span>
        </div>
      </div>
    </div>
  );
}
