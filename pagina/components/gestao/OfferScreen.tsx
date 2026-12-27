"use client";

// Oferta: dados, promessa, planos, folha do corretor e premissas internas.
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { toNumber } from "@/lib/gestao/business";
import { toMarkdown } from "@/lib/gestao/ai";
import { putNiche } from "@/lib/gestao/mapping";
import { applyNiche, mergeAi } from "@/lib/gestao/prompts/mapping";
import { OFFER_TEST, OPERATION_STEPS, mechanismOfferPrompt, mergeOffer, offerQuestions, parseMechanismOffer } from "@/lib/gestao/prompts/positioning";
import { money } from "@/lib/gestao/tenants";
import { AiButton, ExportButton } from "./AiTools";
import { list, obj, str, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { offerSheet, saveRecord, sheetPrice, usePositioning } from "@/lib/gestao/positioning";
import { cn } from "@/lib/utils";
import { Btn, Card, inputClass } from "@/components/imobgrowth/app/ui";
import { FieldsSection, ListSection, Section, useSave } from "./mapping-parts";
import { PositioningPage } from "./PositioningScreens";
import { P } from "@/lib/gestao/product";

export function OfferScreen() {
  return (
    <PositioningPage title="Oferta" subtitle="O que o cliente vê">
      {(data) => <Offers {...data} />}
    </PositioningPage>
  );
}

const BASICS: FieldDef[] = [
  ["name", "Nome"], ["headline", "Promessa", "long"], ["expanded_promise", "Promessa detalhada", "long"], ["description", "Descrição", "long"],
  ["positioning", "Posicionamento", "long"], ["personality", "Personalidade", "long"],
  ["status", "Status", { ativa: "Ativa", rascunho: "Rascunho", pausada: "Pausada", arquivada: "Arquivada" }], ["notes", "Observações", "long"],
];
const SENTENCE: FieldDef[] = [
  ["target", "Para quem é", "long"], ["problem", "Qual problema resolve", "long"], ["mechanism", "Mecanismo"], ["result", "Resultado"],
  ["old_method", "Método antigo"], ["sentence", "Oferta em uma frase", "long"],
];
const DELIVERY: FieldDef[] = [["deliverables", "O que está incluído (a folha mostra os 5 primeiros)", "lines"], ["bonuses", "Bônus", "lines"]];
const PRICE: FieldDef[] = [["price", "Preço mensal sem plano (R$)"], ["guarantee", "Garantia", "long"]];
const PLAN: FieldDef[] = [
  ["name", "Nome do plano"], ["model", "Modelo de entrega", { DIY: "DIY", DWY: "DWY", DFY: "DFY" }], ["setup_price", "Implementação (R$)"], ["monthly_price", "Mensalidade (R$)"],
  ["headline", "Headline do plano", "long"], ["bullets", "O que está incluído", "lines"],
];
const SHEET: FieldDef[] = [
  ["plan_name", "Plano que vai na folha"], ["differentiator", "Diferencial", "long"], ["usage_limit", "Limite de uso", "long"],
  ["one_sale_math", "A conta de uma venda", "long"], ["how_to_start", "Como começar (um passo por linha)", "long"],
  ["assumptions", "Premissas internas (uma por linha)", "long"],
];
const GROUPS: [string, string, FieldDef[]][] = [
  ["value_equation", "Equação de valor", [["problem_eliminated", "Problema eliminado", "long"], ["result_created", "Resultado criado", "long"], ["financial_impact", "Impacto financeiro", "long"], ["why_now", "Por que agora", "long"]]],
  ["monetization", "Monetização", [["setup_fee", "Taxa de implementação"], ["management_retainer", "Mensalidade de gestão"], ["fulfillment_cost", "Custo de entrega"], ["target_cac", "CAC alvo"], ["gross_margin", "Margem bruta"]]],
  ["roi_logic", "Lógica de retorno", [["results_to_breakeven", "Resultados para empatar"], ["new_client_value", "Valor de um novo cliente"], ["problem_value", "Valor do problema"], ["why_obvious", "Por que é óbvio", "long"]]],
];

const META: FieldDef[] = [["setup_medio", "Setup médio por cliente (R$)"], ["mrr_medio", "Mensalidade média (R$)"], ["novos_clientes", "Novos clientes por mês"], ["clientes_recorrentes", "Clientes recorrentes ativos"]];
const AI_FIRST: FieldDef[] = [
  ["meu_nicho", "Meu nicho"], ["meu_icp", "Meu ICP"], ["meu_problema_1", "Meu problema Nº 1", "long"], ["minha_infraestrutura", "Minha infraestrutura"],
  ["meu_mecanismo", "Meu mecanismo"], ["minha_promessa", "Minha promessa", "long"], ["meu_setup", "Meu setup"], ["meu_mrr", "Meu MRR"], ["meta_clientes", "Meta de clientes"],
];

/** Mecanismo e oferta por IA. Grava na infraestrutura, na oferta e no nicho em foco. */
function MechanismTools({ offer, data }: { offer?: Obj; data: ReturnType<typeof usePositioning> }) {
  const { ws, info, audience, niche, infraId } = data;
  const infra = ws.data?.infra;
  const market = ws.data?.market;
  const current = obj(obj(infra?.primary_kpi).unique_mechanism);

  const prompt = () => mechanismOfferPrompt({
    infraName: info.infraName, focusNiche: audience.focusNiche, persona: audience.persona,
    pains: list(obj(niche?.pain_map).pains).map((p) => str(p.title)).filter(Boolean).join("; ") || str(obj(niche?.money_gap).problema_mais_caro),
    currentMechanism: str(current.chosen_name) ? [str(current.chosen_name), str(current.chosen_suffix)].filter(Boolean).join(" ") : "",
  });

  const importIt = async (text: string, replace: boolean) => {
    const result = parseMechanismOffer(text);
    if (infra && Object.keys(result.mechanism).length) {
      // O mecanismo é o próprio ImobGrowth: o nome não vem da IA.
      const mechanism = { ...(mergeAi(current, result.mechanism, replace) as Obj), chosen_name: infra.name, chosen_suffix: "", one_liner_mechanism: infra.name };
      await mutate("alinhamento:saveBusiness", {
        entity: "infrastructure", id: infra.id, name: infra.name, description: infra.description ?? "", client: infra.client ?? "",
        environment: infra.environment, status: infra.status, revenue: toNumber(infra.revenue), commercial: infra.commercial ?? {},
        market: infra.market?.trim() || "Geral", niche: infra.niche?.trim() || "Operação AI-First",
        pains: infra.pains?.trim() || "Gargalos manuais e perda de clientes", mechanism: infra.name,
        offer_definition: infra.offer_definition?.trim() || `${infra.name} · Oferta Comercial`,
        primary_kpi: { ...obj(infra.primary_kpi), unique_mechanism: mechanism },
      });
    }
    if (Object.keys(result.offer).length) {
      const base: Obj = offer ?? { infrastructure_id: infraId, category: "Oferta", status: "ativa", pricing_model: "setup_mais_mensal", price: 0, plans: [] };
      const merged = mergeOffer(base, result.offer, replace);
      await saveRecord("offer", base, { ...merged, name: str(merged.name) || `${info.infraName} · Oferta` });
    }
    if (Object.keys(result.solution).length) {
      if (!market || !niche) return "Mecanismo e oferta importados. Sem nicho em foco: solução e piloto não foram salvos.";
      const solution = obj(niche.solution);
      const steps = list(solution.operation_steps).length ? solution.operation_steps : OPERATION_STEPS;
      await putNiche(market, applyNiche({ ...niche, solution: { ...solution, operation_steps: steps } }, { solution: result.solution }, ["solution"], replace));
    }
    return "Mecanismo e oferta importados.";
  };

  return <AiButton title="Prompt do mecanismo e da oferta" label="Prompt IA: mecanismo e oferta" allowReplace prompt={prompt} onImport={importIt} />;
}

function MetaSummary({ meta }: { meta: Obj }) {
  const n = (k: string, fallback: number) => Number(str(meta[k]).replace(/\D/g, "")) || fallback;
  const setup = n("setup_medio", 3000) * n("novos_clientes", 2), mrr = n("mrr_medio", 1200) * n("clientes_recorrentes", 15);
  return (
    <Card className="text-sm">
      Cenário mensal: {money(setup)} em entradas + {money(mrr)} recorrentes = <b>{money(setup + mrr)}</b> ({Math.round((setup + mrr) / 1000)}% da meta de R$ 100 mil).
    </Card>
  );
}

function Offers(data: ReturnType<typeof usePositioning>) {
  const { offers, infraId, info, niche } = data;
  const { busy, save } = useSave();
  const [selected, setSelected] = useState("");
  const [name, setName] = useState("");
  const offer = offers.find((o) => str(o.id) === selected) ?? offers[0];

  const create = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    const record = { infrastructure_id: infraId, category: "Oferta", status: "ativa", pricing_model: "setup_mais_mensal", price: 0, plans: [] };
    if (await save(() => saveRecord("offer", record, { name: name.trim() }), "Oferta criada.")) setName("");
  };

  const creator = (
    <form className="flex gap-2" onSubmit={create}>
      <input className={inputClass} placeholder="Nome da nova oferta" aria-label="Nome da nova oferta" value={name} onChange={(e) => setName(e.target.value)} />
      <Btn type="submit" loading={busy}>Criar oferta</Btn>
    </form>
  );
  if (!offer) {
    return (
      <>
        <div><MechanismTools data={data} /></div>
        {creator}
      </>
    );
  }

  const put = (patch: Obj) => save(() => saveRecord("offer", offer, patch));
  const one = obj(offer.one_sentence_offer);
  const putOne = (patch: Obj) => put({ one_sentence_offer: { ...one, ...patch } });
  const price = sheetPrice(offer);
  const meta = obj(one.meta_math), aiFirst = obj(one.ai_first), checks = obj(aiFirst.checklist);
  const validated = OFFER_TEST.filter((q) => checks[q] === true).length;
  // Na tela da infraestrutura vale a primeira oferta.
  const sheetText = offerSheet(offer);
  const economics = {
    oferta: offer.name, custo_margem_aquisicao: one.monetization, retorno: one.roi_logic, valor: one.value_equation,
    planos: offer.plans, premissas: obj(one.client_page).assumptions,
    mecanismo: obj(data.ws.data?.infra?.primary_kpi).unique_mechanism, solucao_e_piloto: niche?.solution,
  };

  return (
    <>
      <div className="flex flex-wrap gap-2">
        <MechanismTools offer={offer} data={data} />
        <ExportButton title={str(offer.name) || info.infraName} name="imobgrowth_oferta" body={sheetText} />
        <ExportButton title={`Economia da oferta · ${str(offer.name)}`} name="imobgrowth_economia_da_oferta" body={toMarkdown(economics)}
          json={{ mecanismo: economics.mecanismo, oferta: offer, solucao: niche?.solution }} />
      </div>
      {offers.length > 1 && (
        <div className="flex flex-wrap gap-2">
          {offers.map((o) => (
            <button key={str(o.id)} type="button" onClick={() => setSelected(str(o.id))}
              className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs", o === offer ? "border-primary bg-primary/15 font-semibold" : "border-border text-muted-foreground")}>
              {str(o.name)}
            </button>
          ))}
        </div>
      )}
      <p className="text-sm">Preço na folha: <strong>{price || "a definir"}</strong></p>
      <FieldsSection key={`b${str(offer.id)}`} title="A oferta" fields={BASICS} value={offer} onSave={put} />
      <FieldsSection title="Para quem é e qual problema resolve" fields={SENTENCE} value={one} onSave={(v) => put({ one_sentence_offer: v })} />
      <FieldsSection title="O que está incluído" fields={DELIVERY} value={offer} onSave={put} />
      <FieldsSection title="Preço e garantia" fields={PRICE} value={offer} onSave={(v) => put({ ...v, price: toNumber(v.price) })} />
      <ListSection title="Planos" fields={PLAN} items={offer.plans}
        onSave={(plans) => put({ plans: list(plans).map((p) => ({ ...p, setup_price: toNumber(p.setup_price), monthly_price: toNumber(p.monthly_price) })) })} />
      <FieldsSection title={`Folha do ${P.customer}`} hint="O documento de uma página e as premissas internas" fields={SHEET} value={obj(one.client_page)}
        onSave={(v) => putOne({ client_page: v })} />
      {GROUPS.map(([key, title, fields]) => (
        <FieldsSection key={key} title={title} fields={fields} value={obj(one[key])} onSave={(v) => putOne({ [key]: v })} />
      ))}
      <FieldsSection title="Metas" hint="A matemática do negócio" fields={META} value={meta} onSave={(v) => putOne({ meta_math: v })} />
      <MetaSummary meta={meta} />
      <FieldsSection title="AI-First: os 9 pilares" fields={AI_FIRST} value={aiFirst} onSave={(v) => putOne({ ai_first: v })} />
      <Section title="The AI-First Offer Test" hint={`${validated} / ${OFFER_TEST.length} validados`}>
        {OFFER_TEST.map((q) => (
          <label key={q} className="flex cursor-pointer items-center gap-2 text-sm">
            <input type="checkbox" className="size-4" disabled={busy} checked={checks[q] === true}
              onChange={(e) => void putOne({ ai_first: { ...aiFirst, checklist: { ...checks, [q]: e.target.checked } } })} />
            {q}
          </label>
        ))}
      </Section>
      <Section title="Perguntas para a IA" hint="Para continuar no mesmo chat, uma parte da oferta por vez">
        <div className="flex flex-wrap gap-2">
          {offerQuestions(offer, info.infraName).map(([title, prompt]) => (
            <AiButton key={title} title={title} label={title} prompt={() => prompt} />
          ))}
        </div>
      </Section>
      {creator}
      <div>
        <Btn variant="danger" disabled={busy} onClick={() => {
          if (window.confirm(`Excluir a oferta "${str(offer.name)}"? Não dá para desfazer.`)) {
            void save(() => mutate("alinhamento:removeBusiness", { entity: "offer", id: offer.id }), "Oferta excluída.");
          }
        }}>Excluir oferta</Btn>
      </div>
    </>
  );
}
