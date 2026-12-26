"use client";

import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { mutate, query } from "@/lib/imob-app/api";
import { currentNiche, costsTotal, nichesOf, toNumber, useWorkspace, type InfraRow, type Niche } from "@/lib/imob-gestao/business";
import { mainPlan, normalize, type Catalog, type CatalogState, type Plan } from "@/lib/imob-gestao/plans";
import { toMarkdown } from "@/lib/imob-gestao/ai";
import { putNiche, allNiches } from "@/lib/imob-gestao/mapping";
import { parsePlans, plansPrompt } from "@/lib/imob-gestao/prompts/plans";
import { fee, isPaying, money, useTenants } from "@/lib/imob-gestao/tenants";
import { AiButton, ExportButton } from "./AiTools";
import { Btn, Card, Page, QueryState } from "../app/ui";
import { account, NicheAccount, NicheCosts } from "./NicheEconomics";
import { Kpi } from "./parts";
import { PlanEditor } from "./PlanEditor";

/** Copia o preço publicado para a infraestrutura (Odisseia, Ofertas e prompts leem dali). */
async function syncCommercial(infra: InfraRow, catalog: Catalog, rationale?: string) {
  const plan = mainPlan(catalog);
  if (!plan) return;
  const c = infra.commercial ?? {};
  const changed = toNumber(c.setup) !== plan.setupPrice || toNumber(c.monthly) !== plan.monthlyPrice;
  await mutate("alinhamento:saveBusiness", {
    entity: "infrastructure", id: infra.id,
    name: infra.name, description: infra.description ?? "", client: infra.client ?? "", environment: infra.environment,
    status: infra.status, revenue: toNumber(infra.revenue),
    market: infra.market?.trim() || "Geral",
    niche: infra.niche?.trim() || "Operação AI-First",
    pains: infra.pains?.trim() || "Gargalos manuais e perda de clientes",
    mechanism: infra.mechanism?.trim() || infra.name,
    offer_definition: infra.offer_definition?.trim() || `${infra.name} · Oferta Comercial`,
    // Camadas, arquitetura e KPI ficam de fora: o servidor preserva o que não é enviado.
    commercial: {
      ...c,
      pricing_model: plan.monthlyPrice <= 0 ? "projeto" : plan.setupPrice > 0 ? "setup_recorrencia" : "recorrencia_pura",
      setup: plan.setupPrice, monthly: plan.monthlyPrice, fee_percent: 0,
      // Sem justificativa nova, a antiga só fica se o preço não mudou.
      growth_goal: rationale != null
        ? `${catalog.plans.length === 1 ? "Preço fixo" : `${catalog.plans.length} planos`}: ${money(plan.monthlyPrice)}/mês. ${rationale}`.trim()
        : changed ? "" : (c.growth_goal ?? ""),
    },
  });
}

/** Ganho mensal estimado pelo LTV do nicho (1 venda a mais por mês), enquanto "A conta" não está preenchida. */
function ltvEstimate(n: Niche | undefined) {
  const num = (k: string) => Number(String(n?.market_data?.[k] ?? "").replace(/\D/g, "")) || 0;
  const lo = num("ltv_min"), hi = num("ltv_max");
  return lo && hi ? (lo + hi) / 2 : lo || hi ? Math.max(lo, hi) : num("ltv_estimado");
}

export function PricingScreen() {
  const ws = useWorkspace();
  const catalog = useQuery({ queryKey: ["adminGetPlanCatalog:state"], queryFn: () => query<CatalogState>("imob:adminGetPlanCatalog") });
  const niches = nichesOf(ws.data?.market);
  const focus = niches.find((n) => n.status === "foco");
  const current = currentNiche(niches);
  const infra = ws.data?.infra;
  const live = catalog.data?.published ? normalize(catalog.data.published) : null;
  const plan = mainPlan(live);
  const accountGain = account(focus).gain;
  const estimate = accountGain > 0 ? 0 : ltvEstimate(focus);
  const c = infra?.commercial ?? {};
  // A justificativa só aparece se ainda fala do preço que está no ar.
  const reason = plan && toNumber(c.setup) === plan.setupPrice && toNumber(c.monthly) === plan.monthlyPrice ? String(c.growth_goal ?? "") : "";

  return (
    <Page title="ImobGrowth · Precificação" subtitle="O que você publica aqui é o que aparece em /planos."
      actions={infra && catalog.data && <PricingTools infra={infra} catalog={catalog.data} />}>
      <QueryState q={ws.data ? catalog : ws} />
      {ws.data && !infra && <p className="text-sm text-muted-foreground">Infraestrutura do ImobGrowth não encontrada.</p>}
      {catalog.data && infra && (
        <>
          <h2 className="text-lg font-bold"><span className="text-primary">1</span> Preço</h2>
          {reason.trim() && <Card className="text-sm">{reason}</Card>}
          {/* A chave remonta o editor quando algo é publicado fora daqui. */}
          <PlanEditor key={catalog.data.publishedAt ?? "draft"} state={catalog.data} modules={ws.data!.modules}
            onPublished={(next) => syncCommercial(infra, next)} />

          {plan && (
            <Simulation plan={plan} gain={accountGain || estimate} estimated={estimate > 0} niche={focus?.name ?? ""}
              costs={costsTotal(focus, true)} />
          )}

          <h2 className="pt-3 text-lg font-bold"><span className="text-primary">4</span> A conta e os custos por nicho</h2>
          {current && ws.data!.market ? (
            <div className="grid items-start gap-3 lg:grid-cols-2">
              <NicheAccount market={ws.data!.market} niche={current} />
              <NicheCosts market={ws.data!.market} niche={current} />
            </div>
          ) : (
            <Card className="text-sm text-muted-foreground">Nenhum nicho ainda. Crie em Nichos para calcular a conta e os custos.</Card>
          )}
        </>
      )}
    </Page>
  );
}

function PricingTools({ infra, catalog }: { infra: InfraRow; catalog: CatalogState }) {
  const ws = useWorkspace();
  const tenants = useTenants();
  const market = ws.data?.market;
  const modules = (ws.data?.modules ?? []).filter((m) => m.status !== "inativo");
  const focus = allNiches(market ?? null).find((n) => n.status === "foco");
  const live = normalize(catalog.published ?? catalog.draft);
  const c = infra.commercial ?? {};

  const prompt = () => {
    const paying = tenants.data?.filter(isPaying);
    const md = focus?.market_data ?? {};
    const range = (a: string, b: string) => [md[a], md[b]].map((v) => String(v ?? "").trim()).filter(Boolean).join(" a ");
    const tickets = Array.isArray(md.tickets) ? (md.tickets as Record<string, unknown>[]).map((t) => `${t.label} (${t.type}) R$ ${t.min} a ${t.max}`).join("; ") : "";
    const gain = account(focus).gain;
    const economics = [
      range("ltv_min", "ltv_max") && `LTV por cliente R$ ${range("ltv_min", "ltv_max")}`,
      range("receita_min", "receita_max") && `faturamento anual típico do negócio R$ ${range("receita_min", "receita_max")}`,
      tickets && `tickets que pagariam: ${tickets}`,
      gain > 0 && `ganho que a infra gera ao cliente ≈ R$ ${Math.round(gain)}/mês`,
    ].filter(Boolean).join("; ");
    const published = live.plans.map((p) => `${p.name}: ${p.monthlyPrice > 0 ? `${money(p.monthlyPrice)}/mês` : "sem mensalidade"}${p.setupPrice > 0 ? ` + setup ${money(p.setupPrice)}` : ""}${p.audience ? ` (${p.audience})` : ""}`)
      .concat(live.addons.map((a) => `Adicional ${a.label}: ${money(a.price)} (${a.billing})`)).join("; ");
    const current = c.pricing_model ? `${c.pricing_model}: setup R$ ${toNumber(c.setup)}, mensal R$ ${toNumber(c.monthly)}` : "";
    return plansPrompt({
      infraName: infra.name, mechanism: infra.mechanism ?? "", offer: infra.offer_definition ?? "",
      focusNiche: focus ? `${focus.name}${focus.description ? ` (${focus.description})` : ""}` : "",
      nicheEconomics: economics, currentPricing: catalog.published && published ? published : current,
      modules: modules.map((m) => `${m.name}${m.description ? ` (${m.description})` : ""}`).join("; "),
      foundation: [infra.market && `Mercado: ${infra.market}`, infra.niche && `Nicho: ${infra.niche}`, infra.pains && `Dores: ${infra.pains}`].filter(Boolean).join(" | "),
      clientsRevenue: [paying && `${paying.length} clientes pagantes, MRR ${money(paying.reduce((s, t) => s + fee(t), 0))}`,
        toNumber(infra.monthly_cost) > 0 && `custo mensal da infra ${money(toNumber(infra.monthly_cost))}`].filter(Boolean).join("; "),
      moduleIds: modules.map((m) => [m.id, m.name]),
    });
  };

  const data = { modelo: c.pricing_model, comercial: c, planos: live.plans, conta_do_nicho: focus?.account, custos: focus?.costs };

  return (
    <div className="flex flex-wrap gap-2">
      <AiButton title="Prompt da precificação do ImobGrowth" prompt={prompt} hint="Importar publica a resposta direto no site (/planos)."
        onImport={async (text) => {
          const result = parsePlans(text, new Set(modules.map((m) => m.id)), live.yearlyDiscount);
          // A IA não conhece as telas de cada plano: mantém as já marcadas (mesmo id ou mesmo nome).
          result.catalog.plans = result.catalog.plans.map((p) => {
            const old = live.plans.find((x) => x.id === p.id) ?? live.plans.find((x) => x.name.toLowerCase() === p.name.toLowerCase());
            return old?.screens ? { ...p, screens: old.screens } : p;
          });
          if (!window.confirm("Publicar estes planos no site agora?")) throw new Error("Importação cancelada.");
          const next = await mutate<CatalogState>("imob:adminPublishPlanCatalog", { catalog: result.catalog });
          await syncCommercial(infra, next.published ? normalize(next.published) : result.catalog, result.rationale);
          if (market && focus && (result.account || result.costs.length)) {
            await putNiche(market, { ...focus, ...(result.account ? { account: result.account } : {}), ...(result.costs.length ? { costs: result.costs } : {}) }, false);
          }
          return "Preço criado e publicado no site.";
        }} />
      <ExportButton title="ImobGrowth · Precificação" name="imobgrowth_precificacao" body={c.pricing_model ? toMarkdown(data) : ""} json={data} />
    </div>
  );
}

function Bar({ label, value, max }: { label: string; value: number; max: number }) {
  return (
    <div>
      <div className="flex justify-between text-sm">
        <span className="text-muted-foreground">{label}</span>
        <b>{money(value)}</b>
      </div>
      <div className="h-2 overflow-hidden rounded bg-muted">
        <div className="h-full bg-primary" style={{ width: `${max > 0 ? Math.min(100, (value / max) * 100) : 0}%` }} />
      </div>
    </div>
  );
}

function Simulation({ plan, gain, estimated, niche, costs }: { plan: Plan; gain: number; estimated: boolean; niche: string; costs: number }) {
  const [clients, setClients] = useState(10);
  const { setupPrice: setup, monthlyPrice: pay } = plan;
  const year1 = setup + pay * 12;
  const roi = year1 > 0 ? (gain * 12) / year1 : 0;
  const margin = gain - pay;
  const payback = setup <= 0 ? 0 : margin > 0 ? Math.ceil(setup / margin) : Infinity;
  const [verdict, color] =
    roi >= 5 ? ["Óbvio: o retorno vende sozinho", "#34D399"]
    : roi >= 3 ? ["Forte: fácil de justificar", "#34D399"]
    : roi >= 1.5 ? ["Aceitável: precisa de prova de resultado", "#FBBF24"]
    : ["Difícil: o cliente quase não ganha", "#F87171"];
  const entry = setup * clients;
  const mrr = pay * clients;
  const totals = [1, 3, 6, 12].map((m) => [m, entry + mrr * m] as const);
  const profit = mrr - costs * clients;

  return (
    <>
      <h2 className="pt-3 text-lg font-bold"><span className="text-primary">2</span> Vale a pena para o cliente?</h2>
      {gain <= 0 ? (
        <Card className="text-sm text-muted-foreground">Ainda não há a conta do nicho em foco (quanto a infra gera para o cliente). Preencha no capítulo 4.</Card>
      ) : (
        <div className="grid items-start gap-3 lg:grid-cols-2">
          <Card className="space-y-3">
            <div className="text-xs font-bold uppercase text-muted-foreground">Por mês{niche ? ` · ${niche}` : ""}</div>
            <Bar label="Ganho do corretor" value={gain} max={Math.max(gain, pay)} />
            <Bar label="Ele paga" value={pay} max={Math.max(gain, pay)} />
            <p className="text-sm font-bold" style={{ color }}>{verdict}</p>
            {estimated && <p className="text-xs text-muted-foreground">Estimativa do nicho: 1 venda a mais por mês pelo LTV médio. Preencha &quot;A conta&quot; para refinar.</p>}
          </Card>
          <div className="grid gap-3 sm:grid-cols-3">
            <Kpi label="Retorno no 1º ano" value={`${roi.toFixed(1).replace(".", ",")}x`} hint="ganho ÷ o que paga" color={color} />
            <Kpi label="Setup se paga em" value={payback === Infinity ? "—" : payback === 0 ? "já no 1º mês" : `${payback} ${payback === 1 ? "mês" : "meses"}`} hint={setup > 0 ? "ganho − mensalidade" : "não há setup"} />
            <Kpi label="Sobra para ele/mês" value={money(Math.max(0, margin))} hint="ganho depois de pagar você" />
          </div>
        </div>
      )}

      <h2 className="pt-3 text-lg font-bold"><span className="text-primary">3</span> E para você?</h2>
      <Card className="space-y-4">
        <div className="flex items-center justify-between text-sm">
          <b>Se você tiver</b>
          <span className="text-xl font-extrabold text-primary">{clients} {clients === 1 ? "cliente" : "clientes"}</span>
        </div>
        <input type="range" min={1} max={50} className="w-full" aria-label="Quantidade de clientes" value={clients} onChange={(e) => setClients(Number(e.target.value))} />
        <div className="grid gap-3 sm:grid-cols-4">
          <Kpi label="Entra de setup" value={money(entry)} hint="uma vez" />
          <Kpi label="Recorrência" value={`${money(mrr)}/mês`} hint="MRR da carteira" />
          <Kpi label="1º ano" value={money(entry + mrr * 12)} hint="setup + 12 meses" />
          {costs > 0 && <Kpi label="Sobra por mês" value={money(profit)} hint={`MRR − ${money(costs)} por cliente × ${clients}`} color={profit >= 0 ? "#34D399" : "#F87171"} />}
        </div>
        <div className="space-y-2">
          <div className="text-xs font-bold uppercase text-muted-foreground">Quanto já entrou no caixa</div>
          {totals.map(([m, v]) => <Bar key={m} label={`Mês ${m}`} value={v} max={totals[totals.length - 1][1]} />)}
        </div>
        {pay > 0 && <p className="text-sm">Para chegar a R$ 10 mil/mês de recorrência, são {Math.ceil(10000 / pay)} clientes neste preço.</p>}
      </Card>
    </>
  );
}
