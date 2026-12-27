"use client";

// Relatório mensal e mercados vinculados da infraestrutura do ImobGrowth.
import { useState } from "react";
import { toast } from "sonner";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toNumber, useWorkspace, type InfraRow } from "@/lib/gestao/business";
import { useAln } from "@/lib/gestao/queries";
import { fee, isActive, isDemo, isPaying, money, useTenants } from "@/lib/gestao/tenants";
import { Btn, Card, Empty, Modal, Page, QueryState, copy } from "@/components/imobgrowth/app/ui";
import { BusinessDataModal } from "./BusinessDataModal";
import { Kpi } from "./parts";
import { P } from "@/lib/gestao/product";

const MODELS: Record<string, string> = {
  projeto: "Projeto", setup_recorrencia: "Setup + Recorrência", recorrencia_pura: "Recorrência Pura", fixo_performance: "Fixo + Performance",
};

function kpiLine(infra: InfraRow) {
  const k = infra.primary_kpi ?? {};
  const name = String(k.name ?? "").trim();
  if (!name) return "KPI ÚNICO (30 DIAS): Não definido ainda. (Necessário calibrar para medir em 30 dias)";
  const target = toNumber(k.target_value), current = toNumber(k.current_value);
  const progress = target > 0 ? `${((current / target) * 100).toFixed(1)}%` : "N/D";
  return [
    `KPI ÚNICO (30 DIAS): ${name} = ${current} / ${target} ${k.unit ?? ""} (${progress} da meta · ${target > 0 && current >= target ? "META ATINGIDA" : "EM ANDAMENTO"})`,
    `COMO É MEDIDO: ${k.measurement_method ?? ""}`,
    k.scope_notes ? `RECORTE DE ESCOPO (30 DIAS): ${k.scope_notes}` : "",
  ].filter(Boolean).join("\n");
}

function reportText(infra: InfraRow) {
  const revenue = toNumber(infra.revenue), margin = toNumber(infra.margin);
  const r = infra.readiness ?? {};
  const c = infra.commercial ?? {};
  const model = MODELS[String(c.pricing_model)] ?? (toNumber(c.setup) > 0 && toNumber(c.monthly) > 0 ? "Setup + Recorrência" : "Não definido");
  return [
    `🎯 ${kpiLine(infra)}`,
    "",
    "====================================================",
    "RELATÓRIO MENSAL EXECUTIVO · INFRAESTRUTURA DE IA",
    "====================================================",
    `Stack: ${infra.name}`,
    `Cliente: ${infra.client || "Não informado"}`,
    `Ambiente: ${(infra.environment ?? "").toUpperCase()} | Status: ${(infra.status ?? "").toUpperCase()}`,
    "Ciclo de Auditoria: 30 dias",
    `Data de Emissão: ${new Date().toLocaleDateString("pt-BR")}`,
    "",
    "📊 BALANÇO FINANCEIRO DA INFRAESTRUTURA:",
    `• Receita Mensal: ${money(revenue)}`,
    `• Custo de Operação: ${money(toNumber(infra.monthly_cost))}`,
    `• Margem Líquida: ${money(margin)} (${revenue > 0 ? ((margin / revenue) * 100).toFixed(1) : 0}%)`,
    `• Modelo de Cobrança: ${model}`,
    "",
    "🏗️ ESTADO DE PRONTIDÃO TÉCNICA:",
    `• Prontidão de Conexões: ${(r.state ?? "").toUpperCase()} (${r.active_count ?? 0}/${r.total_count ?? 0})`,
    r.provides?.length ? `• Entregas Validadas: ${r.provides.join(", ")}` : null,
    r.open_needs?.length ? `• Gargalos Pendentes: ${r.open_needs.join(", ")}` : null,
    "",
    "📌 NOTA EXECUTIVA DE GESTÃO:",
    "Este relatório prioriza a North Star Metric acordada para o ciclo de 30 dias.",
    "Qualquer desvio na meta é corrigido por ajuste de escopo e automação nas camadas operacionais.",
  ].filter((l) => l !== null).join("\n");
}

type Markets = { markets?: { id: string; name: string }[]; links?: { infrastructure_id: string; market_id: string }[] };

export function ReportsScreen() {
  const ws = useWorkspace();
  const tenants = useTenants();
  const markets = useAln<Markets>("listBusinessMarkets");
  const [report, setReport] = useState(false);
  const [linking, setLinking] = useState(false);
  const [data, setData] = useState(false);
  const { busy, run } = useAction();
  const infra = ws.data?.infra;
  const linked = (markets.data?.links ?? []).filter((l) => l.infrastructure_id === infra?.id).map((l) => l.market_id);

  // A receita vem dos clientes (mensalidades), não do valor digitado na infra.
  const list = tenants.data?.filter((t) => !isDemo(t));
  const paying = list?.filter(isPaying);
  const mrr = paying?.reduce((s, t) => s + fee(t), 0);
  const revenue = mrr ?? toNumber(infra?.revenue);
  const margin = mrr == null ? toNumber(infra?.margin) : mrr - toNumber(infra?.monthly_cost);
  const infraRevenue = toNumber(infra?.revenue), infraCost = toNumber(infra?.monthly_cost), infraMargin = toNumber(infra?.margin);

  return (
    <Page title={`${P.name} · Relatórios`} subtitle="Relatório mensal, dados do negócio e mercados vinculados."
      actions={<Btn variant="ghost" loading={ws.isFetching} onClick={() => { void ws.refetch(); void markets.refetch(); void tenants.refetch(); }}>Atualizar</Btn>}>
      <QueryState q={ws} />
      {ws.data && !infra && <p className="text-sm text-muted-foreground">Infraestrutura do {P.name} não encontrada.</p>}
      {infra && (
        <>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
            <Kpi label={mrr == null ? "Receita/mês" : `MRR real (${paying!.length} clientes pagantes)`} value={money(revenue)} color="#38BDF8" />
            {list && <Kpi label="Atrasados" value={list.filter((t) => isActive(t) && t.paymentStatus === "atrasado").length} color="#F87171" />}
            {list && <Kpi label="Leads dos clientes no mês" value={list.reduce((s, t) => s + (t.leadsMonth ?? 0), 0)} color="#34D399" />}
            <Kpi label="Margem/mês" value={money(margin)} color={margin >= 0 ? "#34D399" : "#F87171"} />
          </div>
          <Card className="space-y-3">
            <div>
              <h2 className="font-bold">{infra.name}</h2>
              <p className="text-xs text-muted-foreground">{infra.client || "Sem cliente"}</p>
            </div>
            <div className="grid grid-cols-2 gap-3 text-sm md:grid-cols-4">
              {[
                ["Receita/mês", infraRevenue > 0 ? money(infraRevenue) : "—"],
                ["Custo/mês", infraCost > 0 ? money(infraCost) : "—"],
                ["Margem", infraRevenue > 0 ? `${money(infraMargin)} (${Math.round((infraMargin / infraRevenue) * 100)}%)` : "—"],
                ["KPI", String(infra.primary_kpi?.name ?? "").trim() || "—"],
              ].map(([label, value]) => (
                <div key={label}><div className="text-xs text-muted-foreground">{label}</div><b>{value}</b></div>
              ))}
            </div>
            <div className="flex flex-wrap gap-2">
              <Btn onClick={() => setReport(true)}>Relatório mensal</Btn>
              <Btn variant="ghost" onClick={() => setLinking(true)}>Mercados vinculados ({linked.length})</Btn>
              <Btn variant="ghost" onClick={() => setData(true)}>Dados do negócio</Btn>
            </div>
          </Card>
          {data && <BusinessDataModal infrastructureId={infra.id} name={infra.name} onClose={() => setData(false)} />}
          <Modal open={report} onClose={() => setReport(false)} title="Relatório mensal da infraestrutura" wide>
            <div className="space-y-3">
              <Btn onClick={() => void copy(reportText(infra), (m) => toast.success(m))}>Copiar relatório</Btn>
              <pre className="whitespace-pre-wrap text-sm">{reportText(infra)}</pre>
            </div>
          </Modal>
          <Modal open={linking} onClose={() => setLinking(false)} title={`Mercados de ${infra.name}`}>
            <div className="space-y-2">
              {!markets.data?.markets?.length && <Empty>Nenhum mercado cadastrado.</Empty>}
              {markets.data?.markets?.map((m) => (
                <label key={m.id} className="flex cursor-pointer items-center gap-2 text-sm">
                  <input type="checkbox" className="size-4" disabled={busy} checked={linked.includes(m.id)}
                    onChange={(e) => void run(
                      () => mutate("alinhamento:linkBusinessMarket", { market_id: m.id, infrastructure_id: infra.id, linked: e.target.checked }),
                      "Vínculo atualizado.")} />
                  {m.name}
                </label>
              ))}
            </div>
          </Modal>
        </>
      )}
    </Page>
  );
}
