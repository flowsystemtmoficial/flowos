"use client";

import { ArrowDown, ArrowUp } from "lucide-react";
import { useState } from "react";
import { Area, AreaChart, CartesianGrid, Cell, Pie, PieChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { AMENITY_LABEL, PURPOSE_LABEL, TYPE_LABEL, formatBRL } from "@/lib/imobgrowth";
import { useImob, useTenant } from "@/lib/imob-app/queries";
import { cn } from "@/lib/utils";
import { Card, Empty, Page, QueryState, Select } from "./ui";

type Stats = {
  daily: { day: string; views: number }[];
  devices: Record<string, number>;
  conversions: { total: number; form: number; whatsapp: number; previous: number };
  rate: { current: number | null; previous: number | null };
  // Ausentes enquanto a API antiga estiver no ar.
  since?: string | null;
  traffic?: { visitors: number; visitorsPrevious: number; sessions: number; sessionsPrevious: number; pages: number; seconds: number };
  channels?: { name: string; sessions: number; conversions: number }[];
  cities?: Ranked[];
  funnel?: { viewed: number; started: number; sent: number };
  searches?: {
    total: number;
    purpose: Ranked[];
    type: Ranked[];
    bedrooms: Ranked[];
    parking: Ranked[];
    places: Ranked[];
    amenities: Ranked[];
    empty: EmptySearch[];
  };
};

type Ranked = { name: string; count: number };
type EmptySearch = {
  purpose: string; propertyType: string; bedrooms: number; bathrooms: number; parking: number;
  query: string; amenities: string[]; count: number;
};
type Item = {
  id: string; slug: string; title: string; neighborhood: string | null; price: number;
  views: number; visitors: number; form: number; whatsapp: number; rate: number | null;
};

const TABS = { traffic: "Tráfego", conversions: "Conversões", searches: "Buscas", properties: "Imóveis" } as const;
type Tab = keyof typeof TABS;
const CHANNELS: Record<string, string> = {
  direto: "Direto", busca: "Busca (Google e outros)", social: "Redes sociais", portais: "Portais",
  whatsapp: "WhatsApp", outros: "Outros sites",
};

const DEVICES = [["mobile", "Celular", "#2563eb"], ["tablet", "Tablet", "#1e3a8a"], ["desktop", "Computador", "#60a5fa"]] as const;
const LINE = "#2563eb";
const tooltipStyle = { background: "var(--card)", border: "1px solid var(--border)", borderRadius: 8, color: "var(--foreground)" };
const percent = (v: number) => `${v.toLocaleString("pt-BR", { maximumFractionDigits: 2 })}%`;

/** Selo "vs período anterior"; some quando não há base de comparação. */
function Change({ current, previous }: { current: number | null; previous: number | null }) {
  if (current === null || !previous) return null;
  const change = ((current - previous) / previous) * 100;
  const up = change >= 0;
  const Icon = up ? ArrowUp : ArrowDown;
  return (
    <span className={cn("inline-flex items-center gap-1 rounded-full px-2 py-0.5 text-xs font-semibold", up ? "bg-green-500/10 text-green-600" : "bg-red-500/10 text-red-500")}>
      <Icon className="size-3" /> {percent(Math.abs(change))} vs período anterior
    </span>
  );
}

function Metric({ label, value, hint, current, previous }: { label: string; value: string; hint: string; current: number | null; previous: number | null }) {
  return (
    <div className="flex flex-col items-center gap-2 rounded-xl border border-border p-4 text-center">
      <p className="text-sm">{label}</p>
      <p className="text-3xl font-bold">{value}</p>
      <Change current={current} previous={previous} />
      <p className="text-xs text-muted-foreground">{hint}</p>
    </div>
  );
}

function Traffic({ devices }: { devices: Stats["devices"] }) {
  const data = DEVICES.map(([key, name, color]) => ({ name, color, value: devices[key] ?? 0 }));
  const total = data.reduce((sum, d) => sum + d.value, 0);
  return (
    <Card className="space-y-3">
      <div>
        <p className="text-sm font-semibold">Tráfego</p>
        <p className="text-xs text-muted-foreground">De onde seus visitantes acessam</p>
      </div>
      {total === 0 ? (
        <p className="py-10 text-center text-sm text-muted-foreground">Nenhum acesso no período.</p>
      ) : (
        <>
          <ResponsiveContainer width="100%" height={180}>
            <PieChart>
              <Pie data={data} dataKey="value" innerRadius={55} outerRadius={80} stroke="var(--card)" strokeWidth={2}>
                {data.map((d) => <Cell key={d.name} fill={d.color} />)}
              </Pie>
              <Tooltip contentStyle={tooltipStyle} itemStyle={{ color: "var(--foreground)" }} />
            </PieChart>
          </ResponsiveContainer>
          {data.map((d) => (
            <div key={d.name} className="flex items-center gap-2 text-sm">
              <span className="size-3 rounded" style={{ background: d.color }} />
              <span className="flex-1">{d.name}</span>
              <span className="text-muted-foreground">{d.value}</span>
              <span className="w-14 text-right font-semibold">{Math.round((d.value / total) * 100)}%</span>
            </div>
          ))}
        </>
      )}
    </Card>
  );
}

/** Um ponto por dia; em 12 meses, um por mês. */
function series(daily: Stats["daily"], byMonth: boolean) {
  const points = new Map<string, number>();
  for (const { day, views } of daily) {
    const [year, month, date] = day.split("-");
    const label = byMonth ? `${month}/${year.slice(2)}` : `${date}/${month}`;
    points.set(label, (points.get(label) ?? 0) + views);
  }
  return [...points].map(([label, views]) => ({ label, views }));
}

/** Lista com barra proporcional ao maior valor. */
function Ranking({ title, hint, rows }: { title: string; hint?: string; rows: { label: string; value: number; extra?: string }[] }) {
  const max = Math.max(1, ...rows.map((r) => r.value));
  return (
    <Card className="space-y-3">
      <div>
        <p className="text-sm font-semibold">{title}</p>
        {hint && <p className="text-xs text-muted-foreground">{hint}</p>}
      </div>
      {rows.length === 0 && <p className="py-4 text-center text-sm text-muted-foreground">Sem dados no período.</p>}
      {rows.map((r) => (
        <div key={r.label} className="space-y-1">
          <div className="flex justify-between gap-3 text-sm">
            <span className="min-w-0 truncate">{r.label}</span>
            <span className="shrink-0 font-semibold">
              {r.value}
              {r.extra && <span className="ml-2 font-normal text-muted-foreground">{r.extra}</span>}
            </span>
          </div>
          <div className="h-1.5 rounded-full bg-muted">
            <div className="h-full rounded-full" style={{ width: `${(r.value / max) * 100}%`, background: LINE }} />
          </div>
        </div>
      ))}
    </Card>
  );
}

const ranked = (rows: Ranked[] | undefined, label: (name: string) => string = (n) => n) =>
  (rows ?? []).map((r) => ({ label: label(r.name), value: r.count }));

const duration = (seconds: number) =>
  seconds < 60 ? `${seconds} s` : `${Math.floor(seconds / 60)} min ${String(seconds % 60).padStart(2, "0")} s`;

function TrafficTab({ s, days }: { s: Stats; days: string }) {
  const t = s.traffic;
  return (
    <>
      {t && (
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          <Metric label="Visitantes" value={String(t.visitors)} hint="Soma dos visitantes únicos de cada dia" current={t.visitors} previous={t.visitorsPrevious} />
          <Metric label="Visitas" value={String(t.sessions)} hint="Sessões de navegação" current={t.sessions} previous={t.sessionsPrevious} />
          <Metric label="Páginas por visita" value={t.sessions ? (t.pages / t.sessions).toLocaleString("pt-BR", { maximumFractionDigits: 1 }) : "—"} hint="Página inicial e imóveis" current={null} previous={null} />
          <Metric label="Tempo médio" value={t.seconds ? duration(t.seconds) : "—"} hint="Com o site visível na tela" current={null} previous={null} />
        </div>
      )}
      <Card className="space-y-3">
        <p className="text-sm font-semibold">Evolução de acessos</p>
        <ResponsiveContainer width="100%" height={260}>
          <AreaChart data={series(s.daily, days === "365")} margin={{ top: 8, right: 8, left: -16, bottom: 0 }}>
            <defs>
              <linearGradient id="visits-fill" x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stopColor={LINE} stopOpacity={0.3} />
                <stop offset="100%" stopColor={LINE} stopOpacity={0} />
              </linearGradient>
            </defs>
            <CartesianGrid vertical={false} stroke="var(--border)" />
            <XAxis dataKey="label" tickLine={false} axisLine={false} minTickGap={24} tick={{ fontSize: 12, fill: "var(--muted-foreground)" }} />
            <YAxis allowDecimals={false} tickLine={false} axisLine={false} tick={{ fontSize: 12, fill: "var(--muted-foreground)" }} />
            <Tooltip contentStyle={tooltipStyle} />
            <Area type="monotone" dataKey="views" name="Acessos" stroke={LINE} strokeWidth={2} fill="url(#visits-fill)" />
          </AreaChart>
        </ResponsiveContainer>
      </Card>
      <div className="grid gap-4 lg:grid-cols-3">
        <Traffic devices={s.devices} />
        <Ranking title="Canais" hint="Como chegaram ao site" rows={(s.channels ?? []).map((c) => ({ label: CHANNELS[c.name] ?? c.name, value: c.sessions }))} />
        <Ranking title="Cidades" hint="Localização aproximada dos visitantes" rows={ranked(s.cities)} />
      </div>
    </>
  );
}

function ConversionsTab({ s }: { s: Stats }) {
  const f = s.funnel;
  return (
    <>
      <div className="grid gap-3 sm:grid-cols-2">
        <Metric
          label="Total de conversões"
          value={`${s.conversions.total} ${s.conversions.total === 1 ? "contato" : "contatos"}`}
          hint={`${s.conversions.form} pelo formulário · ${s.conversions.whatsapp} pelo WhatsApp`}
          current={s.conversions.total}
          previous={s.conversions.previous}
        />
        <Metric
          label="Taxa de conversão do site"
          value={s.rate.current === null ? "—" : percent(s.rate.current)}
          hint="Contatos a cada 100 acessos"
          current={s.rate.current}
          previous={s.rate.previous}
        />
      </div>
      <div className="grid gap-4 lg:grid-cols-2">
        <Ranking
          title="Funil do formulário"
          hint="Em quantas visitas o formulário apareceu, foi preenchido e enviado"
          rows={f && f.viewed > 0 ? [
            { label: "Viu o formulário", value: f.viewed },
            { label: "Começou a preencher", value: f.started, extra: percent((f.started / f.viewed) * 100) },
            { label: "Enviou", value: f.sent, extra: percent((f.sent / f.viewed) * 100) },
          ] : []}
        />
        <Ranking
          title="Conversões por canal"
          hint="Visitas que viraram contato e a taxa do canal"
          rows={(s.channels ?? []).filter((c) => c.conversions > 0).sort((a, b) => b.conversions - a.conversions)
            .map((c) => ({ label: CHANNELS[c.name] ?? c.name, value: c.conversions, extra: percent((c.conversions / c.sessions) * 100) }))}
        />
      </div>
    </>
  );
}

function describeSearch(e: EmptySearch) {
  return [
    TYPE_LABEL[e.propertyType],
    PURPOSE_LABEL[e.purpose],
    e.bedrooms > 0 && `${e.bedrooms}+ quartos`,
    e.bathrooms > 0 && `${e.bathrooms}+ banheiros`,
    e.parking > 0 && `${e.parking}+ vagas`,
    e.query && `"${e.query}"`,
    ...e.amenities.map((a) => AMENITY_LABEL[a] ?? a),
  ].filter(Boolean).join(" · ");
}

function SearchesTab({ s }: { s: Stats }) {
  const b = s.searches;
  if (!b?.total) return <Empty>Nenhuma busca registrada no período.</Empty>;
  return (
    <>
      <p className="text-sm text-muted-foreground">
        {b.total} {b.total === 1 ? "visita usou" : "visitas usaram"} a busca ou os filtros. Os números contam visitas, não cliques.
      </p>
      <Ranking
        title="Procuraram e não acharam"
        hint="Buscas sem nenhum resultado: oportunidades de captação"
        rows={b.empty.map((e) => ({ label: describeSearch(e), value: e.count }))}
      />
      <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-3">
        <Ranking title="Finalidade" rows={ranked(b.purpose, (n) => PURPOSE_LABEL[n] ?? n)} />
        <Ranking title="Tipo de imóvel" rows={ranked(b.type, (n) => TYPE_LABEL[n] ?? n)} />
        <Ranking title="Onde procuram" hint="Cidade, bairro ou rua digitados" rows={ranked(b.places)} />
        <Ranking title="Quartos" rows={ranked(b.bedrooms, (n) => `${n}+ quartos`)} />
        <Ranking title="Vagas" rows={ranked(b.parking, (n) => `${n}+ vagas`)} />
        <Ranking title="Comodidades" rows={ranked(b.amenities, (n) => AMENITY_LABEL[n] ?? n)} />
      </div>
    </>
  );
}

const COLUMNS = [["views", "Acessos"], ["visitors", "Visitantes"], ["form", "Formulário"], ["whatsapp", "WhatsApp"], ["rate", "Conversão"]] as const;
type SortKey = (typeof COLUMNS)[number][0];
/** A partir daqui, imóvel sem nenhum contato pede revisão de preço, fotos ou descrição. */
const REVIEW_VIEWS = 20;

function PropertiesTab({ days }: { days: string }) {
  const data = useImob<{ items: Item[] }>("getSiteInventory", { days: Number(days) });
  const [sort, setSort] = useState<{ key: SortKey; asc: boolean }>({ key: "views", asc: false });
  const items = [...(data.data?.items ?? [])].sort(
    (a, b) => ((a[sort.key] ?? -1) - (b[sort.key] ?? -1)) * (sort.asc ? 1 : -1),
  );
  if (!data.data) return <QueryState q={data} />;
  if (!items.length) return <Empty>Nenhum imóvel publicado no site.</Empty>;
  return (
    <Card className="overflow-x-auto">
      <table className="w-full min-w-[640px] text-sm">
        <thead>
          <tr className="border-b border-border text-left text-xs text-muted-foreground">
            <th className="py-2 pr-3 font-medium">Imóvel</th>
            {COLUMNS.map(([key, label]) => (
              <th key={key} className="px-2 py-2 text-right font-medium" aria-sort={sort.key === key ? (sort.asc ? "ascending" : "descending") : "none"}>
                <button type="button" className="inline-flex cursor-pointer items-center gap-1" onClick={() => setSort({ key, asc: sort.key === key && !sort.asc })}>
                  {label}
                  {sort.key === key && (sort.asc ? <ArrowUp className="size-3" /> : <ArrowDown className="size-3" />)}
                </button>
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {items.map((p) => (
            <tr key={p.id} className="border-b border-border last:border-0">
              <td className="py-2 pr-3">
                <p className="max-w-[280px] truncate font-medium">{p.title}</p>
                <p className="text-xs text-muted-foreground">{[p.neighborhood, p.price > 0 && formatBRL(p.price)].filter(Boolean).join(" · ")}</p>
                {p.views >= REVIEW_VIEWS && p.form + p.whatsapp === 0 && (
                  <span className="text-xs font-semibold text-amber-500">Muita visita e nenhum contato: revise o anúncio</span>
                )}
              </td>
              <td className="px-2 text-right">{p.views}</td>
              <td className="px-2 text-right">{p.visitors}</td>
              <td className="px-2 text-right">{p.form}</td>
              <td className="px-2 text-right">{p.whatsapp}</td>
              <td className="px-2 text-right font-semibold">{p.rate === null ? "—" : percent(p.rate)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </Card>
  );
}

export default function StatsScreen() {
  const manager = !!useTenant().data?.isManager;
  const [days, setDays] = useState("30");
  const [tab, setTab] = useState<Tab>("traffic");
  const data = useImob<Stats>("getSiteStats", { days: Number(days) }, { enabled: manager });
  const s = data.data;
  if (!manager) return <Page title="Estatísticas"><Empty>As estatísticas são do gestor da imobiliária.</Empty></Page>;

  return (
    <Page title="Estatísticas" subtitle="Visitas, buscas e contatos do seu site" actions={
      <Select value={days} onChange={(e) => setDays(e.target.value)} options={{ "30": "30 dias", "90": "90 dias", "365": "12 meses" }} />
    }>
      <div className="flex flex-wrap gap-2" role="tablist">
        {(Object.keys(TABS) as Tab[]).map((key) => (
          <button
            key={key}
            type="button"
            role="tab"
            aria-selected={tab === key}
            onClick={() => setTab(key)}
            className={cn("cursor-pointer rounded-full border px-4 py-1.5 text-sm font-semibold", tab === key ? "border-primary bg-primary text-primary-foreground" : "border-border text-muted-foreground")}
          >
            {TABS[key]}
          </button>
        ))}
      </div>
      <QueryState q={data} />
      {s && tab === "traffic" && <TrafficTab s={s} days={days} />}
      {s && tab === "conversions" && <ConversionsTab s={s} />}
      {s && tab === "searches" && <SearchesTab s={s} />}
      {tab === "properties" && <PropertiesTab days={days} />}
      {tab !== "properties" && s?.since && (
        <p className="text-xs text-muted-foreground">
          Visitantes, canais, cidades, funil e buscas são contados desde {s.since.split("-").reverse().join("/")}.
        </p>
      )}
    </Page>
  );
}
