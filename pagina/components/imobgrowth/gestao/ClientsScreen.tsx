"use client";

import Link from "next/link";
import { useState } from "react";
import { toast } from "sonner";
import { useAction } from "@/lib/imob-app/queries";
import { mutate } from "@/lib/imob-app/api";
import {
  APP_URL, PAYMENT, PAYMENT_COLOR, fee, health, isActive, isPaying, lastSeenLabel, money, onboarding, paymentOf,
  signals, siteUrl, useTenants, type AdminTenant,
} from "@/lib/imob-gestao/tenants";
import { Btn, Card, Empty, Page, Pill, QueryState, copy, inputClass } from "../app/ui";
import { Avatar, Chips, Kpi } from "./parts";

const FILTERS = { all: "Todos", active: "Ativos", suspended: "Suspensos", atrasado: "Pagamento atrasado", risco: "Em risco" };

const matches = (t: AdminTenant, filter: string) =>
  filter === "all" ||
  (filter === "active" && isActive(t)) ||
  (filter === "suspended" && !isActive(t)) ||
  (filter === "atrasado" && paymentOf(t) === "atrasado") ||
  (filter === "risco" && health(t).key === "vermelho");

export function ClientsScreen() {
  const q = useTenants();
  const [search, setSearch] = useState("");
  const [filter, setFilter] = useState("all");
  const all = q.data ?? [];

  const paying = all.filter(isPaying);
  const mrr = paying.reduce((s, t) => s + fee(t), 0);
  const late = all.filter((t) => isActive(t) && paymentOf(t) === "atrasado");
  const month = new Date().toISOString().slice(0, 7);
  const leads = all.reduce((s, t) => s + (t.leadsMonth ?? 0), 0);
  const clicks = all.reduce((s, t) => s + (t.whatsappClicksMonth ?? 0), 0);

  const term = search.trim().toLowerCase();
  const list = all.filter(
    (t) =>
      matches(t, filter) &&
      (!term || [t.name, t.slug, t.customDomain, t.loginEmail, t.city].some((v) => v?.toLowerCase().includes(term))),
  );

  return (
    <Page
      title="Clientes"
      subtitle="Infraestrutura de IA white-label para corretores: cada cliente ganha o app para cadastrar imóveis e um site-catálogo próprio para enviar aos compradores."
      actions={<Link href="/gestao/suporte"><Btn variant="ghost">Chamados de suporte</Btn></Link>}
    >
      <QueryState q={q} />
      {q.data && (
        <>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
            <Kpi label="MRR" value={money(mrr)} hint={`${paying.length} pagantes`} />
            <Kpi label="Ticket médio" value={money(paying.length ? mrr / paying.length : 0)} />
            <Kpi label="Atrasados" value={money(late.reduce((s, t) => s + fee(t), 0))} color={late.length ? "#EF4444" : undefined} />
            <Kpi label="Cancelados no mês" value={all.filter((t) => t.canceledAt?.startsWith(month)).length} />
            <Kpi label="Clientes ativos" value={all.filter(isActive).length} />
            <Kpi label="Em risco" value={all.filter((t) => health(t).key === "vermelho").length} />
            <Kpi label="Leads no mês" value={leads} hint={`${clicks} cliques no WhatsApp`} />
            <Kpi label="Imóveis publicados" value={all.reduce((s, t) => s + (t.publishedCount ?? 0), 0)} />
          </div>
          <input className={inputClass} placeholder="Buscar por nome, domínio, e-mail ou cidade" value={search} onChange={(e) => setSearch(e.target.value)} />
          <Chips options={FILTERS} value={filter} onChange={setFilter} />
          {list.length === 0 && (
            <Empty>
              {all.length === 0
                ? 'Nenhum cliente ImobGrowth ainda. Peça ao TRI: "cadastrar cliente imob". Ele recebe login no app e um site-catálogo.'
                : "Nenhum cliente encontrado."}
            </Empty>
          )}
          <div className="grid gap-3 lg:grid-cols-2">
            {list.map((t) => <ClientCard key={t.id} t={t} />)}
          </div>
        </>
      )}
    </Page>
  );
}

function ClientCard({ t }: { t: AdminTenant }) {
  const { busy, run } = useAction();
  const h = health(t);
  const steps = onboarding(t);
  const active = isActive(t);
  const toggle = () =>
    void run(
      () => mutate("imob:adminUpdateTenant", { id: t.id, status: active ? "suspended" : "active" }),
      active ? `${t.name} suspenso (site e app bloqueados).` : `${t.name} reativado.`,
    );
  return (
    <Card className="space-y-3">
      <div className="flex items-start gap-3">
        <Avatar name={t.name} url={t.logoUrl} />
        <div className="min-w-0 flex-1">
          <div className="truncate font-bold">{t.name}</div>
          <div className="truncate text-xs text-muted-foreground">
            {t.loginEmail || "sem login"}{t.city ? ` · ${t.city}` : ""}
          </div>
        </div>
        <span title={signals(t).map(([l, ok]) => `${ok ? "✓" : "✗"} ${l}`).join("\n")}>
          <Pill color={h.color}>{h.label}</Pill>
        </span>
      </div>
      <div className="flex flex-wrap gap-2">
        <Pill color={active ? "#10B981" : "#EF4444"}>{active ? "ATIVO" : "SUSPENSO"}</Pill>
        <Pill color={PAYMENT_COLOR[paymentOf(t)]}>{PAYMENT[paymentOf(t)] ?? paymentOf(t)}</Pill>
      </div>
      <div className="space-y-0.5 text-xs text-muted-foreground">
        <div>{t.planName || "Sem plano"} · {money(fee(t))}/mês{t.billingDay ? ` · vence dia ${t.billingDay}` : ""}</div>
        <div>{t.propertyCount ?? 0} imóveis ({t.publishedCount ?? 0} no site)</div>
        <div>{t.leadsMonth ?? 0} leads · {t.whatsappClicksMonth ?? 0} cliques no mês · {lastSeenLabel(t)}</div>
        <div>Onboarding {steps.filter(([, ok]) => ok).length}/{steps.length}</div>
        <div className="truncate">{siteUrl(t)}</div>
      </div>
      <div className="flex flex-wrap gap-2">
        <Link href={`/gestao/clientes/${t.id}`}><Btn>Gerenciar</Btn></Link>
        <Btn variant="ghost" onClick={() => void copy(siteUrl(t), (m) => toast.success(m))}>Copiar link</Btn>
        <Btn variant="ghost" onClick={() => window.open(siteUrl(t), "_blank", "noopener")}>Abrir site</Btn>
        <Btn variant="ghost" onClick={() => window.open(APP_URL, "_blank", "noopener")}>Abrir app</Btn>
        <Btn variant={active ? "danger" : "ghost"} loading={busy} onClick={toggle}>{active ? "Suspender" : "Reativar"}</Btn>
      </div>
    </Card>
  );
}
