"use client";

// Porte de frontend/lib/features/alinhamento/presentation/infra_overview_screen.dart.
import { Pencil, Plus, RefreshCw, Trash2 } from "lucide-react";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { INFRA_KEY, useAln } from "@/lib/imob-gestao/queries";
import { BU_STAGES, TARGET_METRICS, type BuMetrics, type BuTarget } from "@/lib/imob-gestao/types";
import { cn } from "@/lib/utils";
import { Btn, Card, Field, inputClass, Modal, Page, QueryState, Select } from "../app/ui";

const money = new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL" });
const brl = (v: number) => money.format(v);
const MONEY_METRICS = new Set(["mrr", "margemMensal"]);
const metricValue = (metric: string, v: number) => (MONEY_METRICS.has(metric) ? brl(v) : v.toLocaleString("pt-BR", { maximumFractionDigits: 1 }));
const date = (iso: string) => iso.split("-").reverse().join("/");
const MONTHS = ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"];
const month = (ym: string) => `${MONTHS[Number(ym.slice(5, 7)) - 1] ?? ym}/${ym.slice(2, 4)}`;
/** Daqui a 90 dias, no fuso do navegador. */
const defaultDue = () => new Date(Date.now() + 90 * 86_400_000).toLocaleDateString("sv-SE");

export default function OverviewScreen() {
  const q = useAln<BuMetrics>("getBuMetrics", { key: INFRA_KEY });
  const data = q.data;
  return (
    <Page
      title="ImobGrowth · Visão geral"
      actions={
        <Btn variant="ghost" onClick={() => void q.refetch()} loading={q.isFetching} aria-label="Atualizar">
          {!q.isFetching && <RefreshCw className="size-4" />}
        </Btn>
      }
    >
      {data ? <Overview m={data} /> : <QueryState q={q} />}
    </Page>
  );
}

function Overview({ m }: { m: BuMetrics }) {
  const k = m.kpis;
  return (
    <>
      <div className="grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-5">
        <Kpi label="MRR" value={brl(k.mrr)} color="text-primary" />
        <Kpi label="Clientes ativos" value={k.clientesAtivos} hint={`de ${k.clientesTotal} cadastrados`} />
        {k.emTeste !== null && <Kpi label="Em teste" value={k.emTeste} />}
        <Kpi label="Inadimplentes" value={k.inadimplentes} color={k.inadimplentes > 0 ? "text-red-500" : undefined} />
        {k.leads30d !== null && <Kpi label="Leads (30 dias)" value={k.leads30d} />}
        <Kpi label="Custo mensal" value={brl(k.custoMensal)} />
        <Kpi
          label="Margem mensal"
          value={brl(k.margemMensal)}
          color={k.margemMensal < 0 ? "text-red-500" : "text-green-500"}
          hint={k.margemPct === null ? "sem receita" : `${k.margemPct.toFixed(1)}% do MRR`}
        />
        <Kpi label="Tarefas abertas" value={k.tarefasAbertas} hint={k.tarefasAtrasadas > 0 ? `${k.tarefasAtrasadas} atrasadas` : "nenhuma atrasada"} />
      </div>
      <Profile perfil={m.perfil} />
      <Targets metas={m.metas} />
      <Dre rows={m.dre} />
      <p className="text-xs text-muted-foreground">{m.observacao}</p>
    </>
  );
}

function Kpi({ label, value, hint, color }: { label: string; value: string | number; hint?: string; color?: string }) {
  return (
    <Card>
      <p className="text-xs text-muted-foreground">{label}</p>
      <p className={cn("mt-1.5 text-2xl font-bold", color)}>{value}</p>
      {hint && <p className="mt-1 text-xs text-muted-foreground">{hint}</p>}
    </Card>
  );
}

function Profile({ perfil }: { perfil: BuMetrics["perfil"] }) {
  const { busy, run } = useAction();
  const [form, setForm] = useState<BuMetrics["perfil"] | null>(null);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    const ok = await run(async () => {
      await mutate("alinhamento:saveBuProfile", { key: INFRA_KEY, responsible: form!.responsavel.trim(), stage: form!.estagio });
      return true;
    }, "Perfil da BU salvo.");
    if (ok) setForm(null);
  }

  return (
    <Card className="flex flex-wrap items-center justify-between gap-2">
      <p className="text-sm">
        Responsável: {perfil.responsavel || "não definido"} · Estágio: {BU_STAGES[perfil.estagio] ?? BU_STAGES.ideia}
      </p>
      <Btn variant="ghost" onClick={() => setForm({ ...perfil, estagio: BU_STAGES[perfil.estagio] ? perfil.estagio : "ideia" })}>
        <Pencil className="size-4" /> Editar
      </Btn>
      <Modal open={!!form} onClose={() => setForm(null)} title="Responsável e estágio">
        {form && (
          <form onSubmit={submit} className="space-y-3">
            <Field label="Responsável">
              <input className={inputClass} maxLength={120} value={form.responsavel} onChange={(e) => setForm({ ...form, responsavel: e.target.value })} />
            </Field>
            <Field label="Estágio">
              <Select options={BU_STAGES} value={form.estagio} onChange={(e) => setForm({ ...form, estagio: e.target.value })} />
            </Field>
            <Btn type="submit" loading={busy} className="w-full">Salvar</Btn>
          </form>
        )}
      </Modal>
    </Card>
  );
}

function Targets({ metas }: { metas: BuTarget[] }) {
  const { busy, run } = useAction();
  const [form, setForm] = useState<{ metric: string; target: string; dueOn: string } | null>(null);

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
    <Card className="space-y-3">
      <div className="flex items-center justify-between gap-2">
        <h2 className="font-bold">Metas</h2>
        <Btn variant="ghost" onClick={() => setForm({ metric: "mrr", target: "", dueOn: defaultDue() })}>
          <Plus className="size-4" /> Nova meta
        </Btn>
      </div>
      {metas.length === 0 && <p className="text-xs text-muted-foreground">Nenhuma meta definida. Ex.: MRR de R$ 1.000 até o fim do trimestre.</p>}
      {metas.map((t) => (
        <div key={t.id} className="space-y-1">
          <div className="flex items-center gap-2 text-sm">
            <p className="flex-1">
              {TARGET_METRICS[t.metric] ?? t.metric}: {t.realizado === null ? "sem dado" : metricValue(t.metric, t.realizado)} de {metricValue(t.metric, t.alvo)} até {date(t.dueOn)}
            </p>
            <span className={cn("text-xs font-bold", t.atingida ? "text-green-500" : t.atrasada ? "text-red-500" : "text-muted-foreground")}>
              {t.atingida ? "Atingida" : t.atrasada ? "Atrasada" : "Em andamento"}
            </span>
            <Btn variant="ghost" className="border-0 px-2" disabled={busy} onClick={() => remove(t.id)} aria-label="Remover meta" title="Remover meta">
              <Trash2 className="size-4" />
            </Btn>
          </div>
          <div className="h-1.5 overflow-hidden rounded-full bg-muted">
            <div className={cn("h-full", t.atrasada ? "bg-red-500" : "bg-primary")} style={{ width: `${Math.min(100, Math.max(0, t.progressoPct ?? 0))}%` }} />
          </div>
        </div>
      ))}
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

function Dre({ rows }: { rows: BuMetrics["dre"] }) {
  return (
    <section className="space-y-2">
      <h2 className="font-bold">DRE · últimos 6 meses (caixa realizado)</h2>
      <Card className="overflow-x-auto">
        <table className="w-full text-right text-sm">
          <thead className="text-xs text-muted-foreground">
            <tr className="border-b border-border">
              <th className="pb-2 text-left font-normal">Mês</th>
              <th className="pb-2 font-normal">Receita</th>
              <th className="pb-2 font-normal">Custo</th>
              <th className="pb-2 font-normal">Resultado</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((r) => (
              <tr key={r.mes}>
                <td className="py-1.5 text-left">{month(r.mes)}</td>
                <td>{brl(r.receita)}</td>
                <td>{brl(r.custo)}</td>
                <td className={cn("font-bold", r.resultado < 0 ? "text-red-500" : r.resultado > 0 ? "text-green-500" : "text-muted-foreground")}>{brl(r.resultado)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </Card>
    </section>
  );
}
