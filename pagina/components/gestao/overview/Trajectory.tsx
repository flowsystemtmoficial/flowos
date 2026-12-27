"use client";

// Rota até a meta: histórico de MRR contra a linha do equilíbrio e a meta, mais as metas da BU.
import { Flag, Plus, Trash2 } from "lucide-react";
import { useState } from "react";
import { Area, AreaChart, CartesianGrid, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { INFRA_KEY } from "@/lib/gestao/queries";
import { TARGET_METRICS, type BuMetrics } from "@/lib/gestao/types";
import { cn } from "@/lib/utils";
import { Btn, Card, Field, inputClass, Modal, Select } from "@/components/imobgrowth/app/ui";
import { brl, month } from "./rules";

const MONEY_METRICS = new Set(["mrr", "margemMensal"]);
const metricValue = (metric: string, v: number) => (MONEY_METRICS.has(metric) ? brl(v) : v.toLocaleString("pt-BR", { maximumFractionDigits: 1 }));
const date = (iso: string) => iso.split("-").reverse().join("/");
/** Daqui a 90 dias, no fuso do navegador. */
const defaultDue = () => new Date(Date.now() + 90 * 86_400_000).toLocaleDateString("sv-SE");

export function Trajectory({ m }: { m: BuMetrics }) {
  const { busy, run } = useAction();
  const [form, setForm] = useState<{ metric: string; target: string; dueOn: string } | null>(null);
  const create = () => setForm({ metric: "mrr", target: "", dueOn: defaultDue() });

  // Sem histórico (API antiga ou primeiro mês), o ponto de hoje já mostra a distância até as linhas.
  const points = m.historico?.length ? m.historico : [{ mes: m.dre.at(-1)?.mes ?? "", mrr: m.kpis.mrr }];
  const data = points.map((p) => ({ mes: month(p.mes), mrr: p.mrr }));
  const goal = m.metas.filter((t) => t.metric === "mrr" && !t.atingida).sort((a, b) => a.dueOn.localeCompare(b.dueOn))[0];
  const cost = m.kpis.custoMensal;
  const max = Math.max(100, cost, goal?.alvo ?? 0, ...data.map((d) => d.mrr)) * 1.2;

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    const target = Number(form!.target.trim().replace(",", "."));
    const ok = await run(async () => {
      if (!Number.isFinite(target) || target === 0) throw new Error("Informe um valor de meta válido.");
      await mutate("alinhamento:saveBuTarget", { key: INFRA_KEY, metric: form!.metric, target, dueOn: form!.dueOn, note: "" });
      return true;
    }, "Meta salva.");
    if (ok) setForm(null);
  }

  const remove = (id: string) => void run(() => mutate("alinhamento:removeBuTarget", { key: INFRA_KEY, id }), "Meta removida.");

  return (
    <Card className="space-y-4 p-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="font-bold">Rota até a meta</h2>
        <Btn variant="ghost" onClick={create}><Plus className="size-4" /> Nova meta</Btn>
      </div>

      <div className="h-56" role="img" aria-label={`MRR atual ${brl(m.kpis.mrr)}, custo mensal ${brl(cost)}${goal ? `, meta ${brl(goal.alvo)}` : ""}`}>
        <ResponsiveContainer width="100%" height="100%">
          <AreaChart data={data} margin={{ top: 16, right: 8, left: 0, bottom: 0 }}>
            <defs>
              <linearGradient id="mrr-fill" x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stopColor="var(--primary)" stopOpacity={0.4} />
                <stop offset="100%" stopColor="var(--primary)" stopOpacity={0} />
              </linearGradient>
            </defs>
            <CartesianGrid vertical={false} stroke="var(--border)" />
            <XAxis dataKey="mes" tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "var(--muted-foreground)" }} />
            <YAxis domain={[0, Math.ceil(max)]} width={56} tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "var(--muted-foreground)" }} tickFormatter={(v: number) => v.toLocaleString("pt-BR", { notation: "compact" })} />
            <Tooltip formatter={(v) => [brl(Number(v)), "MRR"]} contentStyle={{ background: "var(--card)", border: "1px solid var(--border)", borderRadius: 8, fontSize: 12 }} />
            {cost > 0 && <ReferenceLine y={cost} stroke="#f59e0b" strokeDasharray="5 5" label={{ value: `Equilíbrio ${brl(cost)}`, position: "insideTopLeft", fill: "#f59e0b", fontSize: 11 }} />}
            {goal && <ReferenceLine y={goal.alvo} stroke="#10b981" strokeDasharray="5 5" label={{ value: `Meta ${brl(goal.alvo)}`, position: "insideTopRight", fill: "#10b981", fontSize: 11 }} />}
            <Area type="monotone" dataKey="mrr" stroke="var(--primary)" strokeWidth={3} fill="url(#mrr-fill)" dot={{ r: 4, fill: "var(--primary)" }} />
          </AreaChart>
        </ResponsiveContainer>
      </div>

      {m.metas.length === 0 ? (
        <button type="button" onClick={create} className="flex w-full cursor-pointer items-center justify-center gap-2 rounded-xl border border-dashed border-border p-4 text-sm text-muted-foreground hover:border-primary hover:text-primary">
          <Flag aria-hidden className="size-4" /> Finque a primeira bandeira. Ex.: MRR de R$ 1.000 até o fim do trimestre.
        </button>
      ) : (
        <ul className="space-y-3">
          {m.metas.map((t) => (
            <li key={t.id} className="space-y-1">
              <div className="flex items-center gap-2 text-sm">
                <p className="flex-1">
                  {TARGET_METRICS[t.metric] ?? t.metric}: {t.realizado === null ? "sem dado" : metricValue(t.metric, t.realizado)} de {metricValue(t.metric, t.alvo)} até {date(t.dueOn)}
                </p>
                <span className={cn("text-xs font-bold", t.atingida ? "text-emerald-500" : t.atrasada ? "text-red-500" : "text-muted-foreground")}>
                  {t.atingida ? "Atingida" : t.atrasada ? "Atrasada" : "Em andamento"}
                </span>
                <Btn variant="ghost" className="border-0 px-2" disabled={busy} onClick={() => remove(t.id)} aria-label="Remover meta" title="Remover meta">
                  <Trash2 className="size-4" />
                </Btn>
              </div>
              <div className="h-1.5 overflow-hidden rounded-full bg-muted">
                <div className={cn("h-full", t.atingida ? "bg-emerald-500" : t.atrasada ? "bg-red-500" : "bg-primary")} style={{ width: `${Math.min(100, Math.max(0, t.progressoPct ?? 0))}%` }} />
              </div>
            </li>
          ))}
        </ul>
      )}

      <Modal open={!!form} onClose={() => setForm(null)} title="Nova meta">
        {form && (
          <form onSubmit={submit} className="space-y-3">
            <Field label="Métrica">
              <Select options={TARGET_METRICS} value={form.metric} onChange={(e) => setForm({ ...form, metric: e.target.value })} />
            </Field>
            <Field label="Valor da meta">
              <input className={inputClass} inputMode="decimal" required value={form.target} onChange={(e) => setForm({ ...form, target: e.target.value })} />
            </Field>
            <Field label="Prazo">
              <input className={inputClass} type="date" required value={form.dueOn} onChange={(e) => setForm({ ...form, dueOn: e.target.value })} />
            </Field>
            <Btn type="submit" loading={busy} className="w-full">Salvar</Btn>
          </form>
        )}
      </Modal>
    </Card>
  );
}
