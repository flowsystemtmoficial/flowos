"use client";

import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { toast } from "sonner";
import { API_URL, rest } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { APP_URL, CATALOG_BASE } from "@/lib/imob-gestao/tenants";
import { Btn, Card, Empty, QueryState, copy, inputClass } from "../app/ui";
import { AppProfileCard } from "./AppProfileCard";
import { Chips, Kpi } from "./parts";
import { Checklist, ErrorList, Hero, Section, errorsLast24h, useChecklist, useOpenErrors, type CheckGroup } from "./product";

type Site = {
  slug: string; name?: string; status?: string; enabled?: boolean; host?: string | null; propertiesOnSite?: number;
  leads30d?: number; leadsForm30d?: number; leadsWhatsapp30d?: number; leadsPerProperty?: number; lastLeadAt?: string | null;
};

const CHECKLIST: CheckGroup[] = [
  ["Presença e domínio", [
    ["dominios", "Domínio próprio nos clientes", "Cada cliente ativo com domínio próprio apontado e HTTPS válido."],
    ["seo", "SEO e sitemap", "Títulos, descrições e sitemap por site e por imóvel."],
    ["velocidade", "Velocidade", "Fotos otimizadas e carregamento rápido no celular."],
  ]],
  ["Distribuição de imóveis", [
    ["feed", "Feed ZAP / VivaReal / OLX", "Feed VRSync validado e enviado aos portais."],
    ["templates", "Templates de site", "Mais de um visual por cliente, mantendo a marca dele."],
  ]],
  ["Confiança e medição", [
    ["lgpd", "LGPD e cookies", "Aviso de privacidade e consentimento nos formulários."],
    ["visitas", "Analytics de visitas", "Contar visitas por site para medir conversão real (hoje só há leads)."],
  ]],
];

/** Sem domínio próprio, o site fica no catálogo. */
const urlOf = (s: Site) => (s.host ? `https://${s.host}` : `${CATALOG_BASE}/${s.slug}`);

function ago(v?: string | null) {
  if (!v) return "—";
  const min = Math.max(0, Math.floor((Date.now() - new Date(v).getTime()) / 60_000));
  return min >= 1440 ? `há ${Math.floor(min / 1440)}d` : min >= 60 ? `há ${Math.floor(min / 60)}h` : `há ${min}min`;
}

export function SitesScreen() {
  const q = useQuery({
    queryKey: ["sites:overview"],
    queryFn: async () => (await rest<{ sites: Site[] }>("GET", "/api/imobgrowth/admin/sites/overview")).sites ?? [],
    refetchInterval: 20_000,
  });
  const errors = useOpenErrors(["imobgrowth_site"]).data ?? [];
  const list = useChecklist("imob_sites_checklist_v1", CHECKLIST);
  const [search, setSearch] = useState("");
  const [filter, setFilter] = useState("all");

  const sites = q.data ?? [];
  const on = sites.filter((s) => s.status === "active" && s.enabled !== false);
  const silent = on.filter((s) => !s.leads30d);
  const errors24h = errorsLast24h(errors);
  const health =
    errors24h >= 10 ? { label: "Precisa de atenção", color: "#EF4444" }
    : errors24h > 0 || (on.length > 0 && silent.length === on.length) ? { label: "Atenção moderada", color: "#F59E0B" }
    : { label: "Saudável", color: "#10B981" };

  const term = search.trim().toLowerCase();
  const filtered = sites.filter(
    (s) =>
      (filter === "all" || (s.enabled !== false) === (filter === "enabled")) &&
      (!term || [s.name, s.slug, s.host].some((v) => v?.toLowerCase().includes(term))),
  );

  return (
    <Hero title="ImobGrowth Sites" subtitle="Central estratégica dos sites: presença, leads, saúde e distribuição" health={health}>
      <div className="grid grid-cols-2 gap-3 md:grid-cols-6">
        <Kpi label="Sites ativos" value={on.length} />
        <Kpi label="Desligados" value={sites.filter((s) => s.enabled === false).length} />
        <Kpi label="Domínio próprio" value={sites.filter((s) => s.host).length} />
        <Kpi label="Imóveis no ar" value={on.reduce((n, s) => n + (s.propertiesOnSite ?? 0), 0)} />
        <Kpi label="Leads 30 dias" value={sites.reduce((n, s) => n + (s.leads30d ?? 0), 0)} />
        <Kpi label="Erros 24h" value={errors24h} color={errors24h ? "#EF4444" : undefined} />
      </div>
      <AppProfileCard app="sites" />

      <Section n="01" title="Sites dos clientes" subtitle="Ligar, desligar, abrir e copiar o link">
        <input className={inputClass} placeholder="Buscar site" value={search} onChange={(e) => setSearch(e.target.value)} />
        <Chips options={{ all: "Todos", enabled: "Ligados", disabled: "Desligados" }} value={filter} onChange={setFilter} />
        <QueryState q={q} />
        {q.data && filtered.length === 0 && <Empty>Nenhum site.</Empty>}
        <div className="grid gap-3 md:grid-cols-2">
          {filtered.map((s) => <SiteCard key={s.slug} site={s} />)}
        </div>
      </Section>

      <Section n="02" title="Leads, conversão & saúde">
        <Card className="space-y-2">
          <h3 className="font-bold">Leads por site · últimos 30 dias</h3>
          <p className="text-xs text-muted-foreground">Conversão = leads ÷ imóveis publicados. Ainda não há contador de visitas.</p>
          {silent.length > 0 && (
            <p className="text-sm text-amber-500">
              {silent.length} site(s) ativo(s) sem nenhum lead em 30 dias: {silent.slice(0, 4).map((s) => s.name || s.slug).join(", ")}
              {silent.length > 4 ? "…" : ""}
            </p>
          )}
          {q.data && sites.length === 0 ? (
            <p className="text-sm text-muted-foreground">Nenhum site cadastrado ainda.</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full whitespace-nowrap text-sm">
                <thead className="text-left text-xs text-muted-foreground">
                  <tr>{["Site", "Leads", "Formulário", "WhatsApp", "Imóveis", "Leads/imóvel", "Último lead"].map((h) => <th key={h} className="py-1 pr-3 font-medium">{h}</th>)}</tr>
                </thead>
                <tbody>
                  {sites.map((s) => (
                    <tr key={s.slug} className="border-t border-border">
                      <td className="py-1.5 pr-3">
                        <span style={{ color: s.status === "active" && s.enabled !== false ? "#10B981" : "#EF4444" }}>● </span>
                        {s.name || s.slug} <span className="text-xs text-muted-foreground">{s.host || `/${s.slug}`}</span>
                      </td>
                      <td className="pr-3 font-bold">{s.leads30d ?? 0}</td>
                      <td className="pr-3">{s.leadsForm30d ?? 0}</td>
                      <td className="pr-3">{s.leadsWhatsapp30d ?? 0}</td>
                      <td className="pr-3">{s.propertiesOnSite ?? 0}</td>
                      <td className="pr-3">{Number(s.leadsPerProperty ?? 0).toLocaleString("pt-BR", { maximumFractionDigits: 2 })}</td>
                      <td>{ago(s.lastLeadAt)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </Card>
        <ErrorList errors={errors} empty="Nenhum erro aberto nos sites. 🎉" />
      </Section>

      <Section n="03" title="Site institucional & checklist" subtitle={`${list.done}/${list.total} itens feitos`}>
        <Card className="space-y-2">
          {([
            ["Página inicial", APP_URL],
            ["Planos", `${APP_URL}/planos`],
            ["Produto · App", `${APP_URL}/produtos/app`],
            ["Vitrine pública de sites (API)", `${API_URL}/api/imobgrowth/public/sites`],
          ] as const).map(([label, url]) => (
            <div key={url} className="flex items-center gap-2">
              <div className="min-w-0 flex-1">
                <div className="text-xs text-muted-foreground">{label}</div>
                <a href={url} target="_blank" rel="noreferrer" className="block truncate text-sm text-primary">{url}</a>
              </div>
              <Btn variant="ghost" onClick={() => void copy(url, (m) => toast.success(m))}>Copiar</Btn>
            </div>
          ))}
        </Card>
        <Checklist list={list} />
      </Section>
    </Hero>
  );
}

function SiteCard({ site: s }: { site: Site }) {
  const { busy, run } = useAction();
  const enabled = s.enabled !== false;
  const name = s.name || s.slug;
  return (
    <Card className="space-y-2">
      <div className="flex items-center justify-between gap-2">
        <div className="min-w-0">
          <div className="truncate font-bold">{name}</div>
          <div className="truncate text-xs text-muted-foreground">{s.host || `/${s.slug}`}</div>
        </div>
        <label className="flex shrink-0 cursor-pointer items-center gap-2 text-xs">
          {enabled ? "Ligado" : "Desligado"}
          <input type="checkbox" className="size-4" checked={enabled} disabled={busy}
            onChange={() => void run(() => rest("PATCH", `/api/imobgrowth/admin/sites/${s.slug}`, { enabled: !enabled }),
              `Site "${name}" ${enabled ? "desativado" : "ativado"}!`)} />
        </label>
      </div>
      <div className="flex gap-2">
        <Btn variant="ghost" onClick={() => window.open(urlOf(s), "_blank", "noopener")}>Abrir</Btn>
        <Btn variant="ghost" onClick={() => void copy(urlOf(s), (m) => toast.success(m))}>Copiar link</Btn>
      </div>
    </Card>
  );
}
