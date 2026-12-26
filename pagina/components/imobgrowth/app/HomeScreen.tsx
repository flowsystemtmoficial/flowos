"use client";

import { Building2, Check, CircleCheck, FileText, Pencil, Phone, MapPin, Target } from "lucide-react";
import Link from "next/link";
import { useState, type ReactNode } from "react";
import { useAction, useImob, useMyScreens, useTasks } from "@/lib/imob-app/queries";
import { PURPOSES, dateTime, type Task } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { HomeProperties } from "./HomeProperties";
import { TaskForm } from "./TaskForm";
import { Card, Empty, Page, QueryState } from "./ui";

type Opportunity = {
  funnel: { stage: string; name: string; color: string; count: number }[];
  fresh: number; expiring: number; expired: number; created: number; transferred: number; idle: number;
};
type Home = {
  opportunities: Record<string, Opportunity>;
  properties: { total: number; pending: number; fresh: number; expiring: number; outdated: number };
  proposals: { waiting: number; today: number; expired: number };
};

const HEALTH = [
  ["pending", "Em aprovação", "#2563EB"], ["fresh", "Atualizados", "#34A853"],
  ["expiring", "Expirando", "#F59E0B"], ["outdated", "Desatualizados", "#EF4444"],
] as const;

function Block({ icon: Icon, title, href, link = "Ver todas", children }: { icon: typeof Target; title: string; href: string; link?: string; children: ReactNode }) {
  return (
    <Card className="space-y-3">
      <div className="flex items-center justify-between gap-2">
        <h2 className="flex items-center gap-2 font-bold"><Icon className="size-4 text-primary" /> {title}</h2>
        <Link href={href} className="text-xs font-semibold text-primary">{link}</Link>
      </div>
      {children}
    </Card>
  );
}

const Line = ({ color, value, label }: { color: string; value: number; label: string }) => (
  <div className="rounded-lg border border-border py-2 pl-3 text-sm" style={{ boxShadow: `inset 3px 0 0 ${color}` }}>
    <strong>{value}</strong> {label}
  </div>
);

export default function HomeScreen() {
  const home = useImob<Home>("getHome", {}, { refetchInterval: 60_000 });
  const d = home.data;
  // Cada bloco acompanha a tela correspondente: desligada no menu, some daqui também.
  const screens = useMyScreens();
  const agenda = screens.allowed("agenda");
  const leads = screens.allowed("atendimentos");
  const properties = screens.allowed("imoveis");
  const left = agenda || properties;
  // Sem agenda, o início é sobre a vitrine; atendimentos, se liberados, vêm abaixo.
  if (!agenda && properties) {
    return (
      <Page>
        <QueryState q={home} />
        <HomeProperties health={d?.properties} />
        {d && leads && <div className="grid items-start gap-4 lg:grid-cols-2"><Pipeline data={d} /></div>}
      </Page>
    );
  }
  return (
    <Page title="Início">
      <QueryState q={home} />
      {!left && !leads && <Empty>Use o menu para acessar as suas telas.</Empty>}
      <div className={cn("grid items-start gap-4", left && leads && "lg:grid-cols-2")}>
        {left && (
          <div className="space-y-4">
            {agenda && <Activities canOpenLead={leads} />}
            {d && properties && <Properties health={d.properties} />}
          </div>
        )}
        {d && leads && (
          <div className="space-y-4">
            <Pipeline data={d} />
          </div>
        )}
      </div>
    </Page>
  );
}

const Pipeline = ({ data }: { data: Home }) => (
  <>
    <Opportunities data={data.opportunities} />
    <Block icon={FileText} title="Propostas" href="/painel/atendimentos" link="Ver atendimentos">
      <Line color="#34A853" value={data.proposals.waiting} label="aguardando resposta" />
      <Line color="#F59E0B" value={data.proposals.today} label={data.proposals.today === 1 ? "vence hoje" : "vencem hoje"} />
      <Line color="#EF4444" value={data.proposals.expired} label={data.proposals.expired === 1 ? "vencida" : "vencidas"} />
    </Block>
  </>
);

function Activities({ canOpenLead }: { canOpenLead: boolean }) {
  const tasks = useTasks();
  const { save } = useAction();
  const [editing, setEditing] = useState<Task | null>(null);
  const [now] = useState(() => Date.now());
  const list = tasks.data?.slice(0, 3) ?? [];
  return (
    <Block icon={CircleCheck} title="Atividades" href="/painel/agenda">
      <QueryState q={tasks} />
      {tasks.data && list.length === 0 && <p className="text-sm text-muted-foreground">Nenhuma visita ou retorno em aberto.</p>}
      {list.map((t) => (
        <div key={t._id} className="space-y-1 rounded-xl border border-border p-3">
          <div className="flex items-center gap-2">
            {t.kind === "visit" ? <MapPin className="size-4 text-primary" /> : <Phone className="size-4 text-primary" />}
            <p className="min-w-0 flex-1 truncate text-sm font-semibold">{t.title}</p>
            <button type="button" aria-label="Editar" onClick={() => setEditing(t)} className="cursor-pointer rounded-md border border-border p-1.5 text-primary hover:bg-muted"><Pencil className="size-3.5" /></button>
            <button type="button" aria-label="Concluir" onClick={() => void save("setTaskDone", { id: t._id }, "Concluído")} className="cursor-pointer rounded-md border border-border p-1.5 text-emerald-500 hover:bg-muted"><Check className="size-3.5" /></button>
          </div>
          {t.leadId && (
            <p className="text-sm text-muted-foreground">
              Vinculada ao atendimento de{" "}
              {canOpenLead ? <Link href={`/painel/atendimentos?lead=${t.leadId}`} className="text-primary">{t.leadName || "cliente"}</Link> : t.leadName || "cliente"}
            </p>
          )}
          <p className={cn("text-xs", t.dueAt < now ? "font-semibold text-red-500" : "text-muted-foreground")}>● {dateTime(t.dueAt)}</p>
        </div>
      ))}
      {editing && <TaskForm key={editing._id} task={editing} onClose={() => setEditing(null)} />}
    </Block>
  );
}

function Opportunities({ data }: { data: Record<string, Opportunity> }) {
  const [purpose, setPurpose] = useState("sale");
  const o = data[purpose] ?? data.sale;
  return (
    <Block icon={Target} title="Oportunidades" href="/painel/atendimentos">
      <div className="grid grid-cols-3 gap-1 rounded-lg bg-muted p-1">
        {Object.entries(PURPOSES).map(([key, label]) => (
          <button key={key} type="button" onClick={() => setPurpose(key)}
            className={cn("cursor-pointer rounded-md py-1.5 text-sm", purpose === key && "bg-card font-semibold text-primary shadow-sm")}>
            {label}
          </button>
        ))}
      </div>
      <div className="flex flex-col items-center gap-1">
        {o.funnel.map((s, i) => (
          <div key={s.stage} className="truncate rounded-md px-2 py-1.5 text-center text-xs font-bold text-white"
            style={{ background: s.color, width: `${100 - (i * 55) / Math.max(o.funnel.length - 1, 1)}%` }}>
            {s.count} {s.name}
          </div>
        ))}
      </div>
      <Line color="#34A853" value={o.fresh} label="atualizadas" />
      <Line color="#F59E0B" value={o.expiring} label="vencendo" />
      <Line color="#EF4444" value={o.expired} label="vencidas" />
      <div className="grid grid-cols-3 text-center">
        {([["Novas", o.created], ["Transferidas", o.transferred], ["Sem atividade", o.idle]] as const).map(([label, value]) => (
          <div key={label}><p className="text-xl font-bold">{value}</p><p className="text-xs text-muted-foreground">{label}</p></div>
        ))}
      </div>
    </Block>
  );
}

function Properties({ health }: { health: Home["properties"] }) {
  // Rosca em CSS: cada fatia ocupa o seu pedaço do círculo.
  const slices = HEALTH.map(([key, , color], i) => {
    const before = HEALTH.slice(0, i).reduce((sum, [k]) => sum + health[k], 0);
    const total = Math.max(health.total, 1);
    return `${color} ${(before / total) * 100}% ${((before + health[key]) / total) * 100}%`;
  }).join(", ");
  return (
    <Block icon={Building2} title="Imóveis" href="/painel/imoveis" link="Ver todos">
      <div className="relative mx-auto size-44 rounded-full" style={{ background: health.total ? `conic-gradient(${slices})` : "var(--muted)" }}>
        <div className="absolute inset-7 flex flex-col items-center justify-center rounded-full bg-card">
          <p className="text-2xl font-bold">{health.total}</p>
          <p className="text-xs text-muted-foreground">Imóveis</p>
        </div>
      </div>
      <div className="grid grid-cols-2 gap-2">
        {HEALTH.map(([key, label, color]) => (
          <Link key={key} href={key === "pending" ? "/painel/imoveis?pendentes=1" : "/painel/imoveis"}
            className="rounded-lg py-1.5 text-center text-xs font-semibold text-white" style={{ background: color }}>
            {health[key]} {label}
          </Link>
        ))}
      </div>
    </Block>
  );
}
