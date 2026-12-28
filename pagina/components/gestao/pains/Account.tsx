"use client";

// Ato 2: a conta em fluxo, o simulador "e se" e a origem de cada número.
import { ChevronRight } from "lucide-react";
import { motion } from "motion/react";
import { useState } from "react";
import { Btn, Card, Pill, inputClass } from "@/components/imobgrowth/app/ui";
import type { Obj } from "@/lib/gestao/mapping";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Act, EditButton, Kicker } from "../market/parts";
import { ACCOUNT, PREMISES, decimal, lossOf, lostSales, numbersOf, premisesOf, type Numbers, type OnEdit } from "./model";

export function AccountAct({ painMap, account, onEdit, onSave }: {
  painMap: Obj; account: Obj; onEdit: OnEdit; onSave: (account: Obj) => Promise<boolean>;
}) {
  return (
    <Act id="conta" step={2} title="A conta" question="Como provar o número na frente do dono?"
      action={<Btn variant="ghost" onClick={() => onEdit({ title: "A conta", fields: ACCOUNT, value: account, save: (v) => ({ account: v }) })}>Editar</Btn>}>
      <Simulator account={account} onSave={onSave} />
      <Sources painMap={painMap} onEdit={onEdit} />
    </Act>
  );
}

const CONTROLS: { key: keyof Numbers; label: string; max: number }[] = [
  { key: "opportunities", label: "Oportunidades por mês", max: 1000 },
  { key: "percent", label: "% que vira venda perdida", max: 50 },
  { key: "margin", label: "Margem por venda (R$)", max: 200 },
];

/** Fluxo da conta com controles; só grava quando pedem. */
export function Simulator({ account, onSave, compact }: { account: Obj; onSave: (account: Obj) => Promise<boolean>; compact?: boolean }) {
  const saved = numbersOf(account);
  const [draft, setDraft] = useState<Numbers | null>(null);
  const [busy, setBusy] = useState(false);
  const now = draft ?? saved;
  const loss = lossOf(now);
  const delta = loss - lossOf(saved);

  const store = async () => {
    setBusy(true);
    const ok = await onSave({
      ...account, monthly_opportunities: now.opportunities,
      conversion_improvement_percent: now.percent, contribution_margin_per_sale: now.margin,
    });
    setBusy(false);
    if (ok) setDraft(null);
  };

  const flow = [
    { label: "Oportunidades", value: decimal(now.opportunities), note: "por mês" },
    { label: "Perde", value: `${decimal(now.percent)}%`, note: "por causa das dores" },
    { label: "Vendas perdidas", value: decimal(lostSales(now)), note: "por mês" },
    { label: "Margem", value: money(now.margin), note: "por venda" },
    { label: "Deixa de ganhar", value: money(loss), note: `${money(loss * 12)} por ano`, hot: true },
  ];

  return (
    <Card className="space-y-5 p-5 md:p-6">
      <ol className={compact ? "grid gap-2 sm:grid-cols-2" : "flex flex-col gap-2 md:flex-row md:items-stretch"}>
        {flow.map((f, i) => (
          <li key={f.label} className="flex flex-1 flex-col items-center gap-2 md:flex-row">
            {i > 0 && !compact && <ChevronRight aria-hidden className="size-4 shrink-0 rotate-90 text-muted-foreground md:rotate-0" />}
            <motion.div initial={{ opacity: 0, y: 12 }} whileInView={{ opacity: 1, y: 0 }} viewport={{ once: true }} transition={{ delay: i * 0.1 }}
              className={cn("h-full w-full min-w-0 rounded-xl border p-3", f.hot ? "border-red-500/50 bg-red-500/10" : "border-border bg-muted/30")}>
              <Kicker className={f.hot ? "text-red-500" : undefined}>{f.label}</Kicker>
              <p className={cn("mt-1 text-2xl font-black tracking-tight break-words tabular-nums", f.hot && "text-red-500")}>{f.value}</p>
              <p className="text-xs text-muted-foreground">{f.note}</p>
            </motion.div>
          </li>
        ))}
      </ol>

      <div className="space-y-3 rounded-xl border border-dashed border-border p-4">
        <Kicker>E se? Use os números do próprio dono</Kicker>
        <div className="grid gap-4 md:grid-cols-3">
          {CONTROLS.map((c) => {
            const max = Math.max(c.max, saved[c.key] * 2);
            const set = (v: string) => setDraft({ ...now, [c.key]: Math.max(0, Number(v) || 0) });
            return (
              <div key={c.key} className="space-y-1">
                <span className="text-xs font-semibold text-muted-foreground">{c.label}</span>
                <input type="number" min={0} step="any" aria-label={c.label} className={inputClass} value={now[c.key]} onChange={(e) => set(e.target.value)} />
                <input type="range" min={0} max={max} step={1} aria-label={`${c.label}, controle deslizante`} className="w-full cursor-pointer accent-primary"
                  value={now[c.key]} onChange={(e) => set(e.target.value)} />
              </div>
            );
          })}
        </div>
        {draft && (
          <div className="flex flex-wrap items-center gap-2">
            {delta !== 0 && <Pill color={delta > 0 ? "#EF4444" : "#10B981"}>{delta > 0 ? "+" : "−"}{money(Math.abs(delta))} por mês no cenário</Pill>}
            <Btn loading={busy} onClick={() => void store()}>Salvar cenário</Btn>
            <Btn variant="ghost" disabled={busy} onClick={() => setDraft(null)}>Voltar ao salvo</Btn>
          </div>
        )}
      </div>
    </Card>
  );
}

const KIND = {
  estimate: { label: "a confirmar", color: "#F59E0B" },
  source: { label: "com fonte", color: "#10B981" },
  note: { label: "premissa", color: undefined },
};

function Sources({ painMap, onEdit }: { painMap: Obj; onEdit: OnEdit }) {
  const rows = premisesOf(painMap.premises);
  const sourced = rows.filter((r) => r.kind === "source").length;
  const rated = sourced + rows.filter((r) => r.kind === "estimate").length;
  const solid = rated ? Math.round((sourced / rated) * 100) : 0;
  return (
    <Card className="space-y-3">
      <div className="flex items-center gap-2">
        <Kicker>De onde vem cada número</Kicker>
        <EditButton label="Editar premissas" className="ml-auto"
          onClick={() => onEdit({ title: "De onde vem cada número", fields: PREMISES, value: painMap, save: (v) => ({ pain_map: v }) })} />
      </div>
      {!rows.length && <p className="text-sm text-muted-foreground">Nada preenchido.</p>}
      {rated > 0 && (
        <div className="space-y-1">
          <div className="flex items-baseline justify-between text-xs">
            <span className="font-semibold text-muted-foreground">Solidez da conta</span>
            <span className="font-black tabular-nums">{solid}% com fonte</span>
          </div>
          <div className="h-2 overflow-hidden rounded-full bg-amber-500/40">
            <div className="h-full bg-emerald-500" style={{ width: `${solid}%` }} />
          </div>
        </div>
      )}
      <ul className="space-y-2">
        {rows.map((r, i) => (
          <li key={i} className="flex flex-col gap-1 rounded-xl bg-muted/40 p-3 text-sm sm:flex-row sm:items-start sm:justify-between sm:gap-3">
            <span className="break-words">{r.text}</span>
            <span className="shrink-0"><Pill color={KIND[r.kind].color}>{KIND[r.kind].label}</Pill></span>
          </li>
        ))}
      </ul>
    </Card>
  );
}
