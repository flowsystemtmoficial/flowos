"use client";

// Sala da Oferta: a proposta no topo e os seis atos.
import { Crosshair, Presentation, ShieldCheck, Tag } from "lucide-react";
import { MotionConfig, motion } from "motion/react";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { toNumber, type Market } from "@/lib/gestao/business";
import { toMarkdown } from "@/lib/gestao/ai";
import { list, obj, putNiche, str, type Obj } from "@/lib/gestao/mapping";
import { applyNiche, mergeAi } from "@/lib/gestao/prompts/mapping";
import { OFFER_TEST, OPERATION_STEPS, mechanismOfferPrompt, mergeOffer, mergeProof, offerQuestions, parseAiFirst, parseMechanismOffer, proofPrompt } from "@/lib/gestao/prompts/positioning";
import { offerSheet, saveRecord, sheetPrice, usePositioning } from "@/lib/gestao/positioning";
import { cn } from "@/lib/utils";
import { Btn, Card, inputClass } from "@/components/imobgrowth/app/ui";
import { AiButton, ExportButton } from "../AiTools";
import { FieldsModal, useSave } from "../mapping-parts";
import { ActNav, EditButton } from "../market/parts";
import { PositioningPage } from "../PositioningScreens";
import { Phrase, Plans, Stack } from "./Acts";
import { FIELDS, PLAN_FIELDS, essentials, verdict, type Edit, type Gap, type Target } from "./model";
import { Numbers } from "./Numbers";
import { Proof } from "./Proof";
import { Backstage, Pitch, Sheet } from "./Sheet";

const ACTS = [["frase", "Frase"], ["pilha", "Pilha"], ["planos", "Planos"], ["conta", "Conta"], ["prova", "Prova"], ["folha", "Folha"]] as const;

export function OfferScreen() {
  return (
    <PositioningPage title="Oferta" subtitle="O que o cliente vê">
      {(data) => <Offers {...data} />}
    </PositioningPage>
  );
}

/** Mecanismo e oferta por IA. Grava na infraestrutura, na oferta e no nicho em foco. */
function MechanismTools({ offer, data }: { offer?: Obj; data: ReturnType<typeof usePositioning> }) {
  const { ws, info, personaRecord, niche, infraId } = data;
  const infra = ws.data?.infra;
  const market = ws.data?.market;
  const current = obj(obj(infra?.primary_kpi).unique_mechanism);

  const prompt = () => mechanismOfferPrompt({ infraName: info.infraName, market, persona: personaRecord });

  const importIt = async (text: string, replace: boolean) => {
    const result = parseMechanismOffer(text);
    if (infra && Object.keys(result.mechanism).length) {
      // O mecanismo é o próprio produto: o nome não vem da IA.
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
    const hasProof = Object.keys(result.proof.checklist).length > 0;
    if (Object.keys(result.offer).length || (offer && hasProof)) {
      const base: Obj = offer ?? { infrastructure_id: infraId, category: "Oferta", status: "ativa", pricing_model: "setup_mais_mensal", price: 0, plans: [] };
      const merged = mergeOffer(base, result.offer, replace);
      if (hasProof) {
        const one = obj(merged.one_sentence_offer);
        merged.one_sentence_offer = { ...one, ai_first: mergeProof(obj(one.ai_first), result.proof, replace) };
      }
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

function Ring({ label, percent, value }: { label: string; percent: number; value: string }) {
  return (
    <div className="flex flex-col items-center gap-1">
      <div className="relative grid size-24 place-items-center">
        <svg aria-hidden viewBox="0 0 100 100" className="absolute inset-0 -rotate-90 text-primary">
          <circle cx="50" cy="50" r="45" fill="none" stroke="currentColor" strokeWidth="7" className="opacity-15" />
          <motion.circle cx="50" cy="50" r="45" fill="none" stroke="currentColor" strokeWidth="7" strokeLinecap="round"
            initial={{ pathLength: 0 }} animate={{ pathLength: percent / 100 }} transition={{ duration: 1 }} />
        </svg>
        <span className="text-xl font-black tabular-nums">{value}</span>
      </div>
      <span className="text-[11px] font-black uppercase tracking-[0.2em] text-muted-foreground">{label}</span>
    </div>
  );
}

function Hero({ offer, gaps, validated, edit, onGap, onPitch, tools }: {
  offer: Obj; gaps: Gap[]; validated: number; edit: Edit; onGap: (gap: Gap) => void; onPitch: () => void; tools: React.ReactNode;
}) {
  const percent = Math.round((gaps.filter((g) => g.done).length / gaps.length) * 100);
  const next = gaps.find((g) => !g.done);
  const price = sheetPrice(offer);
  const { text, tone } = verdict(validated);
  return (
    <Card className="relative overflow-hidden p-6 md:p-10">
      <div aria-hidden className="pointer-events-none absolute inset-0 bg-[radial-gradient(70%_90%_at_50%_0%,color-mix(in_srgb,var(--primary)_28%,transparent),transparent_70%)]" />
      <div aria-hidden className="pointer-events-none absolute inset-x-0 top-0 h-1 bg-primary" />
      <div className="relative space-y-6 text-center">
        <div className="flex items-center justify-center gap-2">
          <span className="text-xs font-bold uppercase tracking-[0.3em] text-primary">{str(offer.name) || "Oferta sem nome"}</span>
          <EditButton label="Editar nome e promessa" onClick={() => edit("offer", ["name", "headline", "expanded_promise"])} />
        </div>

        <motion.button key={str(offer.id)} type="button" onClick={() => edit("offer", ["headline"])}
          initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.5 }}
          className={cn("mx-auto block max-w-4xl cursor-pointer text-balance text-2xl font-black leading-tight tracking-tight md:text-5xl",
            !str(offer.headline) && "text-muted-foreground")}>
          {str(offer.headline) || "Qual é a promessa?"}
        </motion.button>
        {!!str(offer.expanded_promise) && <p className="mx-auto max-w-2xl text-sm text-muted-foreground">{str(offer.expanded_promise)}</p>}

        <div className="flex flex-wrap justify-center gap-2 text-sm font-bold">
          <span className="flex items-center gap-2 rounded-full bg-primary px-4 py-2 text-primary-foreground">
            <Tag aria-hidden className="size-4" /> {price || "Preço a definir"}
          </span>
          <span className={cn("flex items-center gap-2 rounded-full border px-4 py-2", str(offer.guarantee) ? "border-emerald-500/60 text-emerald-500" : "border-dashed border-border text-muted-foreground")}>
            <ShieldCheck aria-hidden className="size-4" /> {str(offer.guarantee) ? "Com garantia" : "Sem garantia"}
          </span>
        </div>

        <div className="flex flex-wrap items-center justify-center gap-6 md:gap-12">
          <Ring label="Ficha" percent={percent} value={`${percent}%`} />
          <Ring label="Prova" percent={(validated / OFFER_TEST.length) * 100} value={`${validated}/${OFFER_TEST.length}`} />
          <p className={cn("text-lg font-black", tone)}>{text}</p>
        </div>

        {next && (
          <div className="mx-auto flex max-w-xl flex-wrap items-center justify-between gap-3 rounded-2xl border border-primary/40 bg-primary/10 p-4 text-left">
            <div className="flex items-center gap-3">
              <Crosshair aria-hidden className="size-6 text-primary" />
              <div>
                <p className="text-[11px] font-black uppercase tracking-[0.2em] text-muted-foreground">Próxima jogada</p>
                <p className="font-bold">{next.label}</p>
              </div>
            </div>
            <Btn onClick={() => onGap(next)}>Resolver</Btn>
          </div>
        )}

        <div className="flex flex-wrap justify-center gap-2">
          <Btn onClick={onPitch}><Presentation className="size-4" /> Modo pitch</Btn>
          {tools}
        </div>
      </div>
    </Card>
  );
}

/** A sala inteira de uma oferta. Quem usa decide onde gravar (`onSave` recebe só o que mudou). */
export function OfferBoard({ offer, onSave, infraName, market, persona, mechanism, solution, tools }: {
  offer: Obj;
  onSave: (patch: Obj) => Promise<unknown>;
  infraName: string;
  market: Market | null | undefined;
  persona: Obj | undefined;
  mechanism: unknown;
  solution?: unknown;
  /** Botões extras no topo (ex.: o prompt de IA). */
  tools?: React.ReactNode;
}) {
  const { busy, save } = useSave();
  const [editing, setEditing] = useState<{ target: Target; keys?: string[] } | null>(null);
  const [planIndex, setPlanIndex] = useState<number | null>(null);
  const [pitch, setPitch] = useState(false);

  const one = obj(offer.one_sentence_offer);
  const aiFirst = obj(one.ai_first), checks = obj(aiFirst.checklist);
  const validated = OFFER_TEST.filter((q) => checks[q] === true).length;
  const plans = list(offer.plans);

  const put = (patch: Obj) => save(() => onSave(patch));
  const putOne = (patch: Obj) => put({ one_sentence_offer: { ...one, ...patch } });
  const putPlans = (next: Obj[]) =>
    put({ plans: next.map((p) => ({ ...p, setup_price: toNumber(p.setup_price), monthly_price: toNumber(p.monthly_price) })) });

  const edit: Edit = (target, keys) => setEditing({ target, keys });
  const valueOf = (target: Target) => (target === "offer" ? offer : target === "one" ? one : obj(one[target]));
  const saveTarget = (target: Target, value: Obj) =>
    target === "offer" ? put({ ...value, price: toNumber(value.price) })
      : target === "one" ? put({ one_sentence_offer: value })
        : putOne({ [target]: value });
  const onGap = (gap: Gap) => (gap.target === "plans" ? setPlanIndex(plans.length) : edit(gap.target, [gap.key]));

  const questions = offerQuestions(offer, infraName);
  const ai = (...titles: string[]) => questions.filter(([t]) => titles.includes(t)).map(([title, prompt]) => (
    <AiButton key={title} title={title} label={`IA: ${title}`} prompt={() => prompt} />
  ));

  const pillars = FIELDS.ai_first.fields.map(([k, label]): [string, string] => [k, label]);
  const aiFirstButton = (
    <AiButton title="Prova de fogo e AI-First" label="IA: AI-First" allowReplace
      prompt={() => proofPrompt({ offer, fields: pillars, mechanism, market, persona })}
      onImport={async (text, replace) => {
        const result = parseAiFirst(text, pillars);
        const next = mergeProof(mergeAi(aiFirst, result.pillars, replace) as Obj, result.proof, replace);
        await onSave({ one_sentence_offer: { ...one, ai_first: next } });
        return "Prova de fogo importada.";
      }} />
  );

  // Na tela da infraestrutura vale a primeira oferta.
  const sheetText = offerSheet(offer);
  const title = str(offer.name) || infraName;
  const economics = {
    oferta: offer.name, custo_margem_aquisicao: one.monetization, retorno: one.roi_logic, valor: one.value_equation,
    planos: offer.plans, premissas: obj(one.client_page).assumptions,
    mecanismo: mechanism, solucao_e_piloto: solution,
  };

  return (
    <MotionConfig reducedMotion="user">
      <Hero offer={offer} gaps={essentials(offer)} validated={validated} edit={edit} onGap={onGap} onPitch={() => setPitch(true)}
        tools={
          <>
            {tools}
            <ExportButton label="Exportar folha" title={title} name="imobgrowth_oferta" body={sheetText} />
            <ExportButton label="Exportar economia" title={`Economia da oferta · ${str(offer.name)}`} name="imobgrowth_economia_da_oferta" body={toMarkdown(economics)}
              json={{ mecanismo: economics.mecanismo, oferta: offer, solucao: solution }} />
          </>
        } />

      <ActNav acts={ACTS} label="Atos da oferta" />

      <Phrase offer={offer} edit={edit} ai={ai("A promessa", "Equação de valor")} />
      <Stack offer={offer} edit={edit} ai={ai("O que eles ganham")} />
      <Plans offer={offer} edit={edit} ai={ai("Planos")} onPlan={setPlanIndex} />
      <Numbers key={`n${str(offer.id)}`} offer={offer} busy={busy} edit={edit} ai={ai("Monetização", "Lógica de ROI", "Metas")}
        onSaveMeta={(meta) => void putOne({ meta_math: { ...obj(one.meta_math), ...meta } })} />
      <Proof checks={checks} notes={obj(aiFirst.checklist_notes)} busy={busy} ai={aiFirstButton}
        onToggle={(q, checked) => void putOne({ ai_first: { ...aiFirst, checklist: { ...checks, [q]: checked } } })} />
      <Sheet title={title} markdown={sheetText} edit={edit} onPitch={() => setPitch(true)} />
      <Backstage offer={offer} edit={edit} />

      {pitch && <Pitch title={title} markdown={sheetText} onClose={() => setPitch(false)} />}
      {editing && (
        <FieldsModal title={FIELDS[editing.target].title} value={valueOf(editing.target)}
          fields={FIELDS[editing.target].fields.filter(([k]) => !editing.keys || editing.keys.includes(k))}
          onSave={(v) => saveTarget(editing.target, v)} onClose={() => setEditing(null)} />
      )}
      {planIndex !== null && (
        <FieldsModal title={planIndex < plans.length ? "Editar plano" : "Novo plano"} fields={PLAN_FIELDS} value={plans[planIndex] ?? {}}
          onClose={() => setPlanIndex(null)}
          onSave={(v) => putPlans(planIndex < plans.length ? plans.map((p, i) => (i === planIndex ? v : p)) : [...plans, v])}
          onDelete={planIndex < plans.length ? () => putPlans(plans.filter((_, i) => i !== planIndex)) : undefined} />
      )}
    </MotionConfig>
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
      <Card className="space-y-4 border-dashed border-primary/40 bg-gradient-to-br from-primary/10 to-card p-10 text-center">
        <Crosshair aria-hidden className="mx-auto size-12 text-primary" />
        <p className="text-2xl font-black tracking-tight">Qual é a sua oferta?</p>
        <p className="mx-auto max-w-md text-sm text-muted-foreground">Gere o mecanismo e a oferta pela IA ou comece pelo nome.</p>
        <MechanismTools data={data} />
        <div className="mx-auto max-w-md">{creator}</div>
      </Card>
    );
  }

  return (
    <>
      {offers.length > 1 && (
        <div className="flex flex-wrap gap-2">
          {offers.map((o) => (
            <button key={str(o.id)} type="button" aria-pressed={o === offer} onClick={() => setSelected(str(o.id))}
              className={cn("cursor-pointer rounded-full border px-4 py-1.5 text-xs font-bold", o === offer ? "border-primary bg-primary text-primary-foreground" : "border-border text-muted-foreground hover:bg-muted")}>
              {str(o.name)}
            </button>
          ))}
        </div>
      )}

      <OfferBoard key={str(offer.id)} offer={offer} onSave={(patch) => saveRecord("offer", offer, patch)} infraName={info.infraName}
        market={data.ws.data?.market} persona={data.personaRecord} mechanism={obj(data.ws.data?.infra?.primary_kpi).unique_mechanism}
        solution={niche?.solution} tools={<MechanismTools offer={offer} data={data} />} />

      <div className="space-y-3 border-t border-border pt-4">
        {creator}
        <Btn variant="danger" disabled={busy} onClick={() => {
          if (window.confirm(`Excluir a oferta "${str(offer.name)}"? Não dá para desfazer.`)) {
            void save(() => mutate("alinhamento:removeBusiness", { entity: "offer", id: offer.id }), "Oferta excluída.");
          }
        }}>Excluir oferta</Btn>
      </div>
    </>
  );
}
