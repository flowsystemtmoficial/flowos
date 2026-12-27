"use client";

// Anatomia de 1 cliente: a mensalidade descendo até a sobra.
import { motion } from "motion/react";
import { useState } from "react";
import { toNumber, type Market, type Niche } from "@/lib/gestao/business";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { CostsModal } from "../NicheEconomics";
import { contribution, type Unit } from "./model";

export function UnitEconomics({ market, niche, unit }: { market: Market; niche: Niche; unit: Unit | null }) {
  const [editing, setEditing] = useState(false);
  const items = niche.costs ?? [];
  const monthly = items.filter((c) => c.recurrence !== "unico");
  const once = items.filter((c) => c.recurrence === "unico");

  const left = unit ? contribution(unit) : 0;
  const scale = unit ? Math.max(unit.price, unit.variable) : 0;
  // Cada degrau começa onde o anterior terminou.
  let rest = unit?.price ?? 0;
  const steps = unit
    ? [
        { label: `Mensalidade · ${unit.planName}`, value: unit.price, from: 0, color: "#38BDF8", sign: "" },
        ...monthly.map((c) => {
          const value = toNumber(c.amount);
          rest -= value;
          return { label: c.name || c.category || "Custo", value, from: Math.max(0, rest), color: "#F87171", sign: "− " };
        }),
        { label: "Sobra por cliente", value: Math.abs(left), from: 0, color: left > 0 ? "#34D399" : "#EF4444", sign: left < 0 ? "− " : "" },
      ]
    : [];
  const onceTotal = once.reduce((s, c) => s + toNumber(c.amount), 0);
  const oncePending = unit ? onceTotal - unit.setup : 0;
  const payback = oncePending <= 0 ? "no ato, pelo setup" : left > 0 ? `em ${Math.ceil(oncePending / left)} ${Math.ceil(oncePending / left) === 1 ? "mês" : "meses"}` : "nunca, com a sobra atual";

  return (
    <Card className="space-y-4 p-5">
      <div className="flex items-start justify-between gap-2">
        <div>
          <h2 className="text-lg font-black">Anatomia de 1 cliente</h2>
          <p className="text-xs text-muted-foreground">{niche.name} · o que entra e o que sai por cada um. Não mexe na margem da Visão geral.</p>
        </div>
        <Btn variant="ghost" onClick={() => setEditing(true)}>Editar</Btn>
      </div>

      {items.length === 0 && <p className="text-sm text-muted-foreground">Nenhum custo por cliente cadastrado. Sem ele, a sobra é a mensalidade inteira.</p>}

      {unit ? (
        <div className="space-y-2">
          {steps.map((s, i) => (
            <div key={i} className="space-y-1">
              <div className="flex items-baseline justify-between gap-2 text-sm">
                <span className="min-w-0 truncate text-muted-foreground">{s.label}</span>
                <b className="shrink-0 tabular-nums">{s.sign}{money(s.value)}</b>
              </div>
              <div className="relative h-2.5 rounded bg-muted">
                <motion.div className="absolute inset-y-0 rounded" style={{ backgroundColor: s.color }}
                  initial={{ width: 0 }}
                  animate={{ width: `${scale ? (s.value / scale) * 100 : 0}%`, left: `${scale ? (s.from / scale) * 100 : 0}%` }}
                  transition={{ duration: 0.4, delay: i * 0.06 }} />
              </div>
            </div>
          ))}
          {unit.price > 0 && (
            <p className="pt-1 text-sm font-bold" style={{ color: left > 0 ? "#34D399" : "#EF4444" }}>
              {((left / unit.price) * 100).toFixed(0)}% de cada mensalidade fica com você.
            </p>
          )}
        </div>
      ) : (
        monthly.map((c, i) => (
          <div key={c.id ?? i} className="flex justify-between gap-2 text-sm">
            <span className="truncate">{c.name || c.category}</span>
            <b className="shrink-0 tabular-nums">{money(toNumber(c.amount))}/mês</b>
          </div>
        ))
      )}

      {once.length > 0 && (
        <div className="space-y-1 rounded-xl border border-dashed border-border p-3 text-sm">
          <div className="text-xs font-bold uppercase tracking-wider text-muted-foreground">Para ativar</div>
          {once.map((c, i) => (
            <div key={c.id ?? i} className="flex justify-between gap-2">
              <span className="min-w-0">{c.name || c.category}</span>
              <b className="shrink-0 tabular-nums">{money(toNumber(c.amount))}</b>
            </div>
          ))}
          {unit && (
            <p className="pt-1 text-xs text-muted-foreground">
              Setup cobrado: <b className="text-foreground">{money(unit.setup)}</b>. A ativação se paga <b className="text-foreground">{payback}</b>.
            </p>
          )}
        </div>
      )}

      {editing && <CostsModal market={market} niche={niche} onClose={() => setEditing(false)} />}
    </Card>
  );
}
