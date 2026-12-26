"use client";

import { useQuery } from "@tanstack/react-query";
import Link from "next/link";
import { useState } from "react";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { currentNiche, nichesOf, toField, toNumber, useWorkspace } from "@/lib/imob-gestao/business";
import { INFRA_KEY } from "@/lib/imob-gestao/queries";
import { money } from "@/lib/imob-gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card, Empty, Field, Modal, Page, Pill, QueryState, Select, inputClass } from "../app/ui";
import { NicheCosts } from "./NicheEconomics";
import { Kpi } from "./parts";

export const CATEGORIES = ["Infra / VPS", "IA / APIs", "Domínio / SSL", "Mensageria / WhatsApp", "Lojas / Taxas", "Marketing", "Outros"];
/** SaaS que podem dividir um custo. */
export const SAAS: Record<string, string> = {
  fitflow: "FitFlow", sentinela: "Sentinela GPS", agenda: "Agenda OS", grillflow: "GrillFlow", autoflow: "AutoFlow",
  conectaplay: "ConectaPlay", triforce: "Triforce", corretorlink: "CorretorLink", imobgrowth: "ImobGrowth",
  "growth-restaurante": "Growth Restaurante", fightgrowth: "FightGrowth", autogrowth: "AutoGrowth", bioflow: "BioFlow",
};

type Cost = {
  _id?: string; id?: string; nome?: string; valor?: number | string; categoria?: string; recorrencia?: string; ativo?: boolean;
  observacoes?: string; platform?: string; platforms?: string[]; domain_id?: string; domainId?: string; domain_name?: string; domainName?: string;
};
type Domain = { _id?: string; id?: string; domain?: string; annualCost?: number };

const idOf = (c: { _id?: string; id?: string }) => String(c._id ?? c.id ?? "");
const platformsOf = (c: Cost) => {
  const list = [c.platform, ...(c.platforms ?? [])].map((p) => (p ?? "").trim().toLowerCase()).filter(Boolean);
  return list.length ? [...new Set(list)] : [INFRA_KEY];
};

export function CostsScreen() {
  const q = useQuery({
    queryKey: ["platform_costs", INFRA_KEY],
    queryFn: async () => (await query<Cost[]>("platform_costs:list", { platform: INFRA_KEY })) ?? [],
    refetchInterval: 15_000,
  });
  const domains = useQuery({
    queryKey: ["operacao:listDomains"],
    queryFn: async () => (await query<Domain[]>("operacao:listDomains")) ?? [],
  });
  const ws = useWorkspace();
  const niche = currentNiche(nichesOf(ws.data?.market));
  const [editing, setEditing] = useState<Cost | null>(null);
  const { busy, run } = useAction();
  const costs = q.data ?? [];

  let monthly = 0, annual = 0, once = 0;
  for (const c of costs.filter((c) => c.ativo !== false)) {
    const share = toNumber(c.valor) / platformsOf(c).length;
    const rec = c.recorrencia ?? "mensal";
    if (rec === "mensal") monthly += share;
    else if (rec === "anual") {
      monthly += share / 12;
      annual += share;
    } else once += share;
  }

  return (
    <Page title="ImobGrowth · Custos">
      <QueryState q={q} />
      {q.data && (
        <>
          <div className="grid gap-3 md:grid-cols-3">
            <Kpi label="Custo Mensal (OPEX)" value={money(monthly)} hint="Inclui mensalidades + anuais/12" />
            <Kpi label="Projeção Anual" value={money(monthly * 12)} hint={`Anuais diretos: ${money(annual)}`} />
            <Kpi label="Setup / Únicos" value={money(once)} hint={`${costs.filter((c) => c.ativo !== false).length} custos ativos`} />
          </div>
          {ws.data?.market && (niche
            ? <NicheCosts market={ws.data.market} niche={niche} />
            : <Card className="text-sm text-muted-foreground">Nenhum nicho ainda. Crie em Nichos para calcular o custo por cliente.</Card>)}
          {ws.error && <p className="text-sm text-muted-foreground">Não foi possível carregar o custo por cliente do nicho.</p>}
          <Card className="space-y-2">
            <h2 className="font-bold">Custos cadastrados ({costs.length})</h2>
            {costs.length === 0 && <Empty>Nenhum custo cadastrado para ImobGrowth ainda. Peça ao Tri para cadastrar.</Empty>}
            {costs.map((c) => {
              const plats = platformsOf(c);
              const domain = (c.domain_name ?? c.domainName ?? "").trim();
              return (
                <div key={idOf(c)} className={cn("flex flex-wrap items-center gap-3 border-t border-border pt-2", c.ativo === false && "opacity-50")}>
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-center gap-2 text-sm font-semibold">
                      {c.nome || "-"} {domain && <Pill color="#38BDF8">{domain}</Pill>} {c.ativo === false && <Pill>inativo</Pill>}
                    </div>
                    <div className="text-xs text-muted-foreground">
                      {c.categoria || "Geral"} · {c.recorrencia || "mensal"}
                      {plats.length > 1 && ` · Rateado em ${plats.length} SaaS (Total ${money(toNumber(c.valor))}: ${plats.map((p) => SAAS[p] ?? p).join(", ")})`}
                      {c.observacoes && ` · ${c.observacoes}`}
                    </div>
                  </div>
                  <b className="text-sm">{money(toNumber(c.valor) / plats.length)}</b>
                  <Btn variant="ghost" onClick={() => setEditing(c)}>Editar</Btn>
                  <Btn variant="danger" disabled={busy}
                    onClick={() => window.confirm(`Excluir custo?\n\nRemover "${c.nome}"?`) && void run(() => mutate("platform_costs:delete", { costId: idOf(c) }), "Custo excluído.")}>
                    Excluir
                  </Btn>
                </div>
              );
            })}
          </Card>
          <Link href="/gestao/financeiro/visao-geral" className="text-sm text-primary">Ver margem</Link>
        </>
      )}
      {editing && <CostModal cost={editing} domains={domains.data ?? []} onClose={() => setEditing(null)} />}
    </Page>
  );
}

function CostModal({ cost, domains, onClose }: { cost: Cost; domains: Domain[]; onClose: () => void }) {
  const [f, setF] = useState({
    nome: cost.nome ?? "", valor: toField(cost.valor), recorrencia: cost.recorrencia ?? "mensal",
    categoria: CATEGORIES.includes(cost.categoria ?? "") ? cost.categoria! : "Outros",
    observacoes: cost.observacoes ?? "", ativo: cost.ativo !== false,
    domainId: String(cost.domain_id ?? cost.domainId ?? "").trim(), domainName: (cost.domain_name ?? cost.domainName ?? "").trim(),
  });
  const [platforms, setPlatforms] = useState(() => platformsOf(cost));
  const { busy, run } = useAction();
  const set = (patch: Partial<typeof f>) => setF((old) => ({ ...old, ...patch }));

  const options: Record<string, string> = {};
  for (const d of domains) {
    if (idOf(d)) options[idOf(d)] = `${d.domain ?? "-"}${d.annualCost ? ` (${money(d.annualCost)}/ano)` : ""}`;
  }
  if (f.domainId && !options[f.domainId]) options[f.domainId] = f.domainName || f.domainId;

  const pickDomain = (id: string) => {
    const d = domains.find((x) => idOf(x) === id);
    if (!id || !d) return set({ domainId: id, domainName: "" });
    const name = d.domain ?? "";
    set({
      domainId: id, domainName: name, categoria: "Domínio / SSL", recorrencia: "anual",
      nome: !f.nome.trim() || f.nome.startsWith("Domínio ") ? `Domínio ${name}` : f.nome,
      valor: d.annualCost && !f.valor.trim() ? toField(d.annualCost) : f.valor,
    });
  };

  const save = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await run(async () => {
      await mutate("platform_costs:update", {
        costId: idOf(cost), platform: platforms[0], platforms, nome: f.nome.trim(), categoria: f.categoria, valor: toNumber(f.valor),
        recorrencia: f.recorrencia, ativo: f.ativo, observacoes: f.observacoes.trim(),
        domainId: f.domainId || null, domainName: f.domainName || null,
      });
      return true;
    }, "Custo salvo.");
    if (ok) onClose();
  };

  return (
    <Modal open onClose={onClose} title="Editar Custo — ImobGrowth" wide>
      <form className="space-y-3" onSubmit={save}>
        {Object.keys(options).length > 0 && (
          <Field label="Conectar Domínio (opcional)">
            <Select placeholder="Nenhum domínio conectado" options={options} value={f.domainId} onChange={(e) => pickDomain(e.target.value)} />
          </Field>
        )}
        <Field label="Descrição do custo *">
          <input className={inputClass} required placeholder="Ex: VPS Contabo, API Gemini, Domínio .com.br" value={f.nome} onChange={(e) => set({ nome: e.target.value })} />
        </Field>
        <div className="grid gap-3 sm:grid-cols-2">
          <Field label="Valor (R$) *"><input className={inputClass} required inputMode="decimal" placeholder="0,00" value={f.valor} onChange={(e) => set({ valor: e.target.value })} /></Field>
          <Field label="Recorrência">
            <Select options={{ mensal: "Mensal", anual: "Anual", unico: "Único / Setup" }} value={f.recorrencia} onChange={(e) => set({ recorrencia: e.target.value })} />
          </Field>
        </div>
        <Field label="Categoria">
          <Select options={Object.fromEntries(CATEGORIES.map((c) => [c, c]))} value={f.categoria} onChange={(e) => set({ categoria: e.target.value })} />
        </Field>
        <Field label="Observações (opcional)"><textarea className={inputClass} rows={2} value={f.observacoes} onChange={(e) => set({ observacoes: e.target.value })} /></Field>
        <div>
          <div className="mb-1 text-xs font-medium text-muted-foreground">SaaS que dividem este custo ({platforms.length})</div>
          <div className="flex flex-wrap gap-2">
            {Object.entries(SAAS).map(([slug, label]) => {
              const on = platforms.includes(slug);
              return (
                <button key={slug} type="button" aria-pressed={on}
                  onClick={() => setPlatforms(on ? (platforms.length > 1 ? platforms.filter((p) => p !== slug) : platforms) : [...platforms, slug])}
                  className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs", on ? "border-primary bg-primary/15 font-semibold" : "border-border text-muted-foreground")}>
                  {label}
                </button>
              );
            })}
          </div>
          {platforms.length > 1 && <p className="mt-1 text-xs text-primary">Rateio automático entre {platforms.length} SaaS (valor ÷ {platforms.length} para cada um).</p>}
        </div>
        <label className="flex cursor-pointer items-center gap-2 text-sm">
          <input type="checkbox" className="size-4" checked={f.ativo} onChange={(e) => set({ ativo: e.target.checked })} /> Custo ativo
        </label>
        <Btn type="submit" loading={busy}>Salvar</Btn>
      </form>
    </Modal>
  );
}
