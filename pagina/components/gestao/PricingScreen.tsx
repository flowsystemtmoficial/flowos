"use client";

import { useQuery } from "@tanstack/react-query";
import { MotionConfig } from "motion/react";
import { useState } from "react";
import { mutate, query } from "@/lib/imob-app/api";
import { currentNiche, costsTotal, nichesOf, toNumber, useWorkspace, type InfraRow, type Market, type ModuleRow, type Niche } from "@/lib/gestao/business";
import { mainPlan, normalize, type Catalog, type CatalogState } from "@/lib/gestao/plans";
import { toMarkdown } from "@/lib/gestao/ai";
import { putNiche, allNiches } from "@/lib/gestao/mapping";
import { parsePlans, plansPrompt } from "@/lib/gestao/prompts/plans";
import { fee, isPaying, money, useTenants } from "@/lib/gestao/tenants";
import { AiButton, ExportButton } from "./AiTools";
import { Page, QueryState } from "@/components/imobgrowth/app/ui";
import { account } from "./NicheEconomics";
import { Chips } from "./parts";
import { Arena } from "./pricing/Arena";
import { Cash } from "./pricing/Cash";
import { ClientCase } from "./pricing/ClientCase";
import { kindOf, rivals } from "./pricing/model";
import { Offer } from "./pricing/Offer";
import { PublishBar } from "./pricing/PublishBar";
import { Signals } from "./pricing/Signals";
import { useDraft } from "./pricing/useDraft";
import { P } from "@/lib/gestao/product";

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

const TABS = { oferta: "Oferta", valor: "Vale a pena", caixa: "Meu caixa" };

export function PricingScreen() {
  const ws = useWorkspace();
  const catalog = useQuery({ queryKey: ["adminGetPlanCatalog:state"], queryFn: () => query<CatalogState>(`${P.ns}:adminGetPlanCatalog`) });
  const [tab, setTab] = useState("oferta");
  const infra = ws.data?.infra;

  return (
    <MotionConfig reducedMotion="user">
      <Page title={`${P.name} · Precificação`} subtitle="O que você publica aqui é o que aparece em /planos."
        actions={infra && catalog.data && <PricingTools infra={infra} catalog={catalog.data} />}>
        <QueryState q={ws.data ? catalog : ws} />
        {ws.data && !infra && <p className="text-sm text-muted-foreground">Infraestrutura do {P.name} não encontrada.</p>}
        {/* A chave remonta o rascunho quando algo é publicado fora daqui. */}
        {catalog.data && infra && (
          <WarRoom key={catalog.data.publishedAt ?? "draft"} state={catalog.data} infra={infra} market={ws.data!.market}
            modules={ws.data!.modules} tab={tab} onTab={setTab} />
        )}
      </Page>
    </MotionConfig>
  );
}

function WarRoom({ state, infra, market, modules, tab, onTab }: {
  state: CatalogState; infra: InfraRow; market: Market | null | undefined; modules: ModuleRow[]; tab: string; onTab: (v: string) => void;
}) {
  const d = useDraft(state, (next) => syncCommercial(infra, next));
  const [planId, setPlanId] = useState("");
  const plan = d.draft.plans.find((p) => p.id === planId) ?? mainPlan(d.draft);
  const niche = currentNiche(nichesOf(market));
  const accountGain = account(niche).gain;
  const estimate = accountGain > 0 ? 0 : ltvEstimate(niche);
  const gain = accountGain || estimate;
  const cost = costsTotal(niche, true);
  const once = costsTotal(niche, false);
  const others = rivals(market?.details ?? {});
  const c = infra.commercial ?? {};
  const live = d.published?.plans.find((p) => p.id === plan?.id);
  // A justificativa só aparece enquanto ainda fala do preço testado.
  const reason = plan && toNumber(c.setup) === plan.setupPrice && toNumber(c.monthly) === plan.monthlyPrice ? String(c.growth_goal ?? "").trim() : "";

  const soon = plan ? d.draft.rows.filter((r) => kindOf(plan.items[r.id]) === "soon").length : 0;
  const broken = d.draft.rows
    .filter((r) => r.moduleId && d.draft.plans.some((p) => kindOf(p.items[r.id]) === "ready"))
    .filter((r) => { const m = modules.find((x) => x.id === r.moduleId); return !m || m.status === "inativo"; })
    .map((r) => r.label);

  return (
    <>
      <PublishBar d={d} />

      {plan && (
        <>
          <Arena plan={plan} live={live} niche={niche?.name ?? ""} reason={reason} gain={gain} estimated={estimate > 0} cost={cost} rivals={others}
            plans={Object.fromEntries(d.draft.plans.map((p) => [p.id, p.name]))} onPlan={setPlanId}
            onPrice={(monthlyPrice) => d.setDraft((old) => ({ ...old, plans: old.plans.map((p) => (p.id === plan.id ? { ...p, monthlyPrice } : p)) }))} />
          <Signals plan={plan} gain={gain} cost={cost} once={once} rivals={others} soon={soon} broken={broken} onOffer={() => onTab("oferta")} />
        </>
      )}

      <div className="border-b border-border pb-3"><Chips options={TABS} value={tab} onChange={onTab} /></div>

      {tab === "oferta" && <Offer d={d} modules={modules} planId={plan?.id ?? ""} onPlan={setPlanId} />}
      {tab === "valor" && <ClientCase plan={plan} gain={gain} estimated={estimate > 0} market={market} niche={niche} />}
      {tab === "caixa" && <Cash plan={plan} cost={cost} once={once} />}
    </>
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
      <AiButton title={`Prompt da precificação do ${P.name}`} prompt={prompt} hint="Importar publica a resposta direto no site (/planos)."
        onImport={async (text) => {
          const result = parsePlans(text, new Set(modules.map((m) => m.id)), live.yearlyDiscount);
          // A IA não conhece as telas de cada plano: mantém as já marcadas (mesmo id ou mesmo nome).
          result.catalog.plans = result.catalog.plans.map((p) => {
            const old = live.plans.find((x) => x.id === p.id) ?? live.plans.find((x) => x.name.toLowerCase() === p.name.toLowerCase());
            return old?.screens ? { ...p, screens: old.screens } : p;
          });
          if (!window.confirm("Publicar estes planos no site agora?")) throw new Error("Importação cancelada.");
          const next = await mutate<CatalogState>(`${P.ns}:adminPublishPlanCatalog`, { catalog: result.catalog });
          await syncCommercial(infra, next.published ? normalize(next.published) : result.catalog, result.rationale);
          if (market && focus && (result.account || result.costs.length)) {
            await putNiche(market, { ...focus, ...(result.account ? { account: result.account } : {}), ...(result.costs.length ? { costs: result.costs } : {}) }, false);
          }
          return "Preço criado e publicado no site.";
        }} />
      <ExportButton title={`${P.name} · Precificação`} name={`${P.id}_precificacao`} body={c.pricing_model ? toMarkdown(data) : ""} json={data} />
    </div>
  );
}
