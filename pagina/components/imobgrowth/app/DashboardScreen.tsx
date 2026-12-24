"use client";

import { useState } from "react";
import { useAction, useImob, useStages, useTenant } from "@/lib/imob-app/queries";
import { LOST_REASONS, SOURCES, brl } from "@/lib/imob-app/types";
import { Btn, Card, Empty, Modal, Page, QueryState, Select, inputClass } from "./ui";

type Dashboard = {
  leads: number;
  funnel: { stage: string; name?: string; color?: string; count: number }[];
  sources: { source: string; leads: number; closed: number }[];
  brokers: { name: string; leads: number; closed: number; volume: number; commission: number; brokerCommission: number; unanswered?: number; responseMinutes?: number | null }[];
  lostReasons?: { reason: string; count: number }[];
  response?: { medianMinutes: number | null; answered: number; unanswered: number };
  visits?: number;
  topProperties?: { title: string; views: number; leads: number }[];
  campaigns?: { name: string; views: number; leads: number }[];
  totals: { sales: number; volume: number; commission: number; brokerCommission: number };
};
type Goals = Record<string, number>;
const leadsExtra = (n: number) => (n ? ` · ${n} lead(s)` : "");
const GOALS = [
  ["captures", "captured", "Captações"], ["clients", "newClients", "Clientes novos"], ["visits", "visited", "Visitas"],
  ["proposals", "proposed", "Propostas"], ["sales", "sold", "Vendas"],
] as const;

function duration(minutes?: number | null) {
  if (minutes === null || minutes === undefined) return "—";
  if (minutes < 60) return `${minutes} min`;
  if (minutes < 1440) return `${Math.floor(minutes / 60)}h ${minutes % 60}min`;
  return `${Math.round(minutes / 1440)} dia(s)`;
}

function Bar({ label, value, max, color, extra }: { label: string; value: number; max: number; color?: string; extra?: string }) {
  return (
    <div className="space-y-1">
      <div className="flex justify-between text-sm"><span>{label}</span><span className="font-semibold">{value}{extra}</span></div>
      <div className="h-2 overflow-hidden rounded-full bg-muted">
        <div className="h-full rounded-full bg-primary" style={{ width: `${Math.min(100, (value / Math.max(max, 1)) * 100)}%`, ...(color && { background: color }) }} />
      </div>
    </div>
  );
}

export default function DashboardScreen() {
  const manager = !!useTenant().data?.isManager;
  const [days, setDays] = useState("30");
  const data = useImob<Dashboard>("getDashboard", { days: Number(days) }, { enabled: manager });
  const goals = useImob<Goals>("getGoals");
  const [editing, setEditing] = useState(false);
  const stages = useStages();
  const d = data.data;
  if (!manager) return <Page title="Indicadores"><Empty>Os indicadores são do gestor da imobiliária.</Empty></Page>;

  return (
    <Page title="Indicadores" actions={<>
      <Select value={days} onChange={(e) => setDays(e.target.value)} options={{ "30": "30 dias", "90": "90 dias", "365": "12 meses" }} />
      <Btn variant="ghost" onClick={() => setEditing(true)}>Metas do mês</Btn>
    </>}>
      <QueryState q={data} />
      {d && (
        <>
          <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
            {[["Atendimentos", d.leads], ["Vendas fechadas", d.totals.sales], ["Volume vendido", brl(d.totals.volume)], ["Comissão", brl(d.totals.commission)]].map(([label, value]) => (
              <Card key={label}><p className="text-xs text-muted-foreground">{label}</p><p className="text-2xl font-bold">{value}</p></Card>
            ))}
          </div>
          {d.response && (
            <div className="grid gap-4 lg:grid-cols-3">
              <Card><p className="text-xs text-muted-foreground">Tempo de primeira resposta (mediana)</p><p className="text-2xl font-bold">{duration(d.response.medianMinutes)}</p></Card>
              <Card><p className="text-xs text-muted-foreground">Leads sem resposta</p><p className="text-2xl font-bold">{d.response.unanswered}</p></Card>
              <Card className="space-y-3">
                <p className="text-sm font-semibold">Motivos de perda</p>
                {!d.lostReasons?.length && <p className="text-sm text-muted-foreground">Nenhuma perda no período.</p>}
                {d.lostReasons?.map((r) => <Bar key={r.reason} label={LOST_REASONS[r.reason] ?? "Não informado"} value={r.count} max={d.lostReasons![0].count} />)}
              </Card>
            </div>
          )}
          <div className="grid gap-4 lg:grid-cols-3">
            <Card className="space-y-3">
              <p className="text-sm font-semibold">Funil</p>
              {d.funnel.map((s) => <Bar key={s.stage} label={s.name ?? stages.label(s.stage)} value={s.count} max={d.leads} color={s.color ?? stages.color(s.stage)} />)}
            </Card>
            <Card className="space-y-3">
              <p className="text-sm font-semibold">Origem dos leads</p>
              {d.sources.length === 0 && <p className="text-sm text-muted-foreground">Sem leads no período.</p>}
              {d.sources.map((s) => <Bar key={s.source} label={SOURCES[s.source] ?? s.source} value={s.leads} max={d.leads} extra={s.closed ? ` · ${s.closed} fechado(s)` : ""} />)}
            </Card>
            <Card className="space-y-3">
              <p className="text-sm font-semibold">Metas do mês</p>
              {goals.data && GOALS.map(([goal, done, label]) => (
                <Bar key={goal} label={label} value={goals.data[done]} max={goals.data[goal] || goals.data[done]} extra={goals.data[goal] ? ` / ${goals.data[goal]}` : ""} />
              ))}
            </Card>
          </div>
          {d.visits !== undefined && (
            <div className="grid gap-4 lg:grid-cols-3">
              <Card><p className="text-xs text-muted-foreground">Visualizações no site</p><p className="text-2xl font-bold">{d.visits}</p></Card>
              <Card className="space-y-3">
                <p className="text-sm font-semibold">Imóveis mais vistos</p>
                {!d.topProperties?.length && <p className="text-sm text-muted-foreground">Sem visitas no período.</p>}
                {d.topProperties?.map((p, i) => <Bar key={`${i}-${p.title}`} label={p.title} value={p.views} max={d.topProperties![0].views} extra={leadsExtra(p.leads)} />)}
              </Card>
              <Card className="space-y-3">
                <p className="text-sm font-semibold">Campanhas (visualizações)</p>
                {!d.campaigns?.length && <p className="text-sm text-muted-foreground">Use links com utm_source e utm_campaign nos anúncios.</p>}
                {d.campaigns?.map((c) => <Bar key={c.name} label={c.name} value={c.views} max={Math.max(...d.campaigns!.map((x) => x.views))} extra={leadsExtra(c.leads)} />)}
              </Card>
            </div>
          )}
          <Card className="overflow-x-auto p-0">
            <table className="w-full text-left text-sm">
              <thead className="text-xs text-muted-foreground">
                <tr>{["Corretor", "Leads", "Resposta", "Sem resposta", "Fechados", "Volume", "Comissão", "Parte do corretor"].map((h) => <th key={h} className="p-3">{h}</th>)}</tr>
              </thead>
              <tbody>
                {d.brokers.map((b) => (
                  <tr key={b.name} className="border-t border-border">
                    <td className="p-3 font-semibold">{b.name}</td><td className="p-3">{b.leads}</td><td className="p-3">{duration(b.responseMinutes)}</td><td className="p-3">{b.unanswered ?? 0}</td><td className="p-3">{b.closed}</td>
                    <td className="p-3">{brl(b.volume)}</td><td className="p-3">{brl(b.commission)}</td><td className="p-3">{brl(b.brokerCommission)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </Card>
        </>
      )}
      {editing && goals.data && <GoalsForm goals={goals.data} onClose={() => setEditing(false)} />}
    </Page>
  );
}

function GoalsForm({ goals, onClose }: { goals: Goals; onClose: () => void }) {
  const { busy, save } = useAction();
  const [f, setF] = useState<Record<string, string>>(() => Object.fromEntries(GOALS.map(([k]) => [k, String(goals[k] || "")])));
  return (
    <Modal open onClose={onClose} title="Metas do mês">
      <form className="space-y-3" onSubmit={async (e) => {
        e.preventDefault();
        const args = Object.fromEntries(GOALS.map(([k]) => [k, Number(f[k] || 0)]));
        if (await save("saveGoals", args, "Metas salvas")) onClose();
      }}>
        {GOALS.map(([k, , label]) => (
          <label key={k} className="flex items-center justify-between gap-3 text-sm">
            {label}
            <input className={`${inputClass} max-w-28`} type="number" min="0" max="9999" value={f[k]} onChange={(e) => setF({ ...f, [k]: e.target.value })} />
          </label>
        ))}
        <Btn type="submit" loading={busy} className="w-full">Salvar metas</Btn>
      </form>
    </Modal>
  );
}
