"use client";

// Dossiê do nicho em seis atos: raio-x, cliente, dinheiro, jornada, ataque e teses.
import { Copy, Plus } from "lucide-react";
import { MotionConfig } from "motion/react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { toast } from "sonner";
import { Btn, Card, Pill } from "@/components/imobgrowth/app/ui";
import { toMarkdown } from "@/lib/gestao/ai";
import type { Market } from "@/lib/gestao/business";
import {
  CRITERIA, STAGES, allNiches, list, obj, putNiche, saveDetails, saveNiches, str, type NicheObj, type Obj,
} from "@/lib/gestao/mapping";
import { NICHE_DATA_SECTIONS, applyNiche, importNicheMap, nicheDataPrompt, nicheMapOf, nicheMapPrompt, parseNiche } from "@/lib/gestao/prompts/mapping";
import { cn } from "@/lib/utils";
import { AiButton, ExportButton } from "../AiTools";
import { useMapScope } from "../map-scope";
import { ScoreRadar } from "../charts";
import { FieldsModal, FieldsSection, ListSection, useSave } from "../mapping-parts";
import { Journey } from "../market/Journey";
import { editItem, type Edit } from "../market/model";
import { Act, ActNav, EditButton, Kicker } from "../market/parts";
import { ScoreRing } from "./Arena";
import {
  APPROACH, BASICS, COMPETITION, EVIDENCE, GAP, LOSSES, MAP_SUMMARY, MONEY_GAP, NICHE_THESES, OBJECTION, PAIN, PLAYER, PROFILE, SIZE, SOLUTION, SOURCE, SPEND,
  STAKEHOLDERS, TICKETS, rating,
} from "./model";

const ACTS = [["raio-x", "Raio-X"], ["cliente", "Cliente"], ["dinheiro", "Dinheiro"], ["jornada", "Jornada"], ["ataque", "Ataque"], ["teses", "Teses"]] as const;

export function Dossier({ market, id }: { market: Market; id: string }) {
  const router = useRouter();
  const { base } = useMapScope();
  const { busy, save } = useSave();
  const [edit, setEdit] = useState<Edit | null>(null);
  const niches = allNiches(market);
  const niche = niches.find((n) => n.id === decodeURIComponent(id));
  if (!niche) return <p className="text-sm text-muted-foreground">Nicho não encontrado. <Link href={`${base}/nichos`} className="underline">Voltar à arena</Link></p>;

  const put = (patch: Obj) => save(() => putNiche(market, { ...niche, ...patch }));
  const setStatus = (status: string) => void save(() => putNiche(market, { ...niche, status }, false));
  const sub = (key: string) => ({ value: obj(niche[key]), onSave: (v: Obj) => put({ [key]: v }) });
  const marketData = obj(niche.market_data), opportunity = obj(niche.opportunity);
  const aiMap = nicheMapOf(market, niche.id);
  const putMap = (patch: Obj) => save(() => saveDetails(market, {
    niche_maps_json: JSON.stringify({ ...obj(market.details?.niche_maps_json), [niche.id]: { ...aiMap, ...patch } }),
  }));
  const approach = obj(aiMap.abordagem);
  // A jornada sempre com as 5 etapas, senão editar uma etapa vazia não grava.
  const stages = list(aiMap.jornada);
  const journeyMap: Obj = { ...aiMap, jornada: STAGES.map(([k]) => stages.find((s) => str(s.etapa) === k) ?? { etapa: k }) };
  const remove = edit?.remove;
  const status = niche.status === "foco" ? { label: "Em foco", color: "#10B981" }
    : niche.status === "arquivado" ? { label: "Arquivado", color: "#94A3B8" } : { label: "Ativo", color: "#38BDF8" };

  return (
    <MotionConfig reducedMotion="user">
      <Card className="relative overflow-hidden border-primary/30 bg-linear-to-br from-primary/20 via-card to-card p-5 md:p-8">
        <div aria-hidden className="pointer-events-none absolute -top-32 -right-20 size-96 rounded-full bg-primary/25 blur-3xl" />
        <div className="relative space-y-5">
          <div className="flex flex-wrap items-center gap-2">
            <Link href={`${base}/nichos`} className="text-sm text-muted-foreground hover:text-foreground">‹ Arena</Link>
            <Kicker className="text-primary">Dossiê do nicho</Kicker>
            <Pill color={status.color}>{status.label}</Pill>
          </div>
          <div className="flex flex-col-reverse gap-5 md:flex-row md:items-center md:justify-between">
            <div className="min-w-0 space-y-2">
              <h2 className="text-3xl font-black tracking-tight text-balance md:text-5xl">{str(niche.name) || "Sem nome"}</h2>
              <p className="line-clamp-3 max-w-2xl text-sm text-muted-foreground md:text-base">
                {str(aiMap.tese_uma_linha) || str(niche.description) || "A tese deste nicho ainda não foi escrita."}
              </p>
            </div>
            <ScoreRing niche={niche} className="self-center" />
          </div>
          <div className="flex flex-wrap gap-2">
            {niche.status !== "foco" && <Btn loading={busy} onClick={() => setStatus("foco")}>Colocar em foco</Btn>}
            <AiButton title={`Market Data e Score · ${str(niche.name)}`} label="Prompt: dados do nicho" allowReplace prompt={() => nicheDataPrompt(niche, market)}
              onImport={async (text, replace) => {
                await putNiche(market, applyNiche(niche, parseNiche(text, NICHE_DATA_SECTIONS), NICHE_DATA_SECTIONS, replace));
                return "Dados do nicho importados.";
              }} />
            <AiButton title={`Mapa do nicho · ${str(niche.name)}`} label="Prompt: mapa completo" allowReplace prompt={() => nicheMapPrompt(niche, market)}
              onImport={async (text, replace) => {
                const result = importNicheMap(aiMap, niche, text, replace);
                // Duas gravações no mesmo mercado: o nicho vai junto no mesmo `details`.
                const next = { ...result.niche, last_mapped_at: new Date().toISOString() };
                await saveDetails(market, {
                  niche_maps_json: JSON.stringify({ ...obj(market.details?.niche_maps_json), [niche.id]: result.map }),
                  niches_json: JSON.stringify(niches.map((n) => (n.id === niche.id ? next : n))),
                });
                return "Mapa do nicho importado.";
              }} />
            <ExportButton title={`Nicho · ${str(niche.name)}`} name={`imobgrowth_nicho_${str(niche.name)}`}
              body={toMarkdown({ nicho: { ...niche, id: undefined }, mapa: aiMap })} json={{ nicho: niche, mapa: aiMap }} />
            <Btn variant="ghost" disabled={busy} onClick={() => setStatus(niche.status === "arquivado" ? "ativo" : "arquivado")}>
              {niche.status === "arquivado" ? "Reativar" : "Arquivar"}
            </Btn>
            <Btn variant="danger" disabled={busy} onClick={async () => {
              if (!window.confirm(`Excluir o nicho "${str(niche.name)}"? Não dá para desfazer.`)) return;
              if (await save(() => saveNiches(market, niches.filter((n) => n.id !== niche.id)), "Nicho excluído.")) router.push(`${base}/nichos`);
            }}>Excluir</Btn>
          </div>
        </div>
      </Card>

      <ActNav acts={ACTS} label="Atos do dossiê" />

      <Act id="raio-x" step={1} title="Raio-X" question="Este nicho merece a nossa energia?">
        <FieldsSection title="O problema" value={niche} onSave={put} fields={BASICS} />
        <div className="grid items-start gap-4 xl:grid-cols-2">
          <Card><ScoreRadar score={obj(niche.score)} /></Card>
          <Criteria niche={niche} why={obj(aiMap.justificativas)} busy={busy} onRate={(k, v) => void put({ score: { ...obj(niche.score), [k]: v } })}
            onWhy={(k, label) => setEdit({
              title: `Por que a nota: ${label}`, fields: [[k, label, "long"]], value: obj(aiMap.justificativas),
              save: (_, v) => ({ justificativas: v }),
            })} />
        </div>
        <FieldsSection title="Concorrência" fields={COMPETITION} {...sub("market_data")} />
        <ListSection title="Provas" fields={EVIDENCE} items={marketData.evidencias} onSave={(v) => put({ market_data: { ...marketData, evidencias: v } })} />
      </Act>

      <Act id="cliente" step={2} title="O cliente" question="Quem compra, o que dói e quem decide?">
        <FieldsSection title="Perfil do cliente" value={obj(aiMap.perfil)} fields={PROFILE} onSave={(v) => putMap({ perfil: v })} />
        <Pains map={aiMap} onEdit={setEdit} />
        <ListSection title="Gastos de hoje" fields={SPEND} items={aiMap.gastos_hoje} onSave={(v) => putMap({ gastos_hoje: v })} />
        <ListSection title="Quem decide e como percebe" fields={STAKEHOLDERS} items={opportunity.stakeholders} onSave={(v) => put({ opportunity: { ...opportunity, stakeholders: v } })} />
      </Act>

      <Act id="dinheiro" step={3} title="O dinheiro" question="Quanto vale, quanto vamos cobrar e onde escapa?">
        <FieldsSection title="O tamanho do nicho" fields={SIZE} {...sub("market_data")} />
        <ListSection title="Quanto vou cobrar" fields={TICKETS} items={marketData.tickets} onSave={(v) => put({ market_data: { ...marketData, tickets: v } })} />
        <FieldsSection title="Onde o dinheiro escapa" fields={MONEY_GAP} {...sub("money_gap")} />
        <ListSection title="Onde perde valor" fields={LOSSES} items={opportunity.value_losses} onSave={(v) => put({ opportunity: { ...opportunity, value_losses: v } })} />
        <FieldsSection title="Tese da oportunidade" fields={[["thesis", "Tese", "long"]]} {...sub("opportunity")} />
        {!!list(niche.costs).length && <p className="text-xs text-muted-foreground">Os custos deste nicho ficam em Financeiro › Custos.</p>}
      </Act>

      <Journey map={journeyMap} onEdit={setEdit} step={4} />

      <Act id="ataque" step={5} title="O ataque" question="Contra quem, com qual mensagem e o que vender?">
        <ListSection title="Quem já atende o nicho" fields={PLAYER} items={aiMap.players} onSave={(v) => putMap({ players: v })} />
        <FirstMessage text={str(approach.primeira_mensagem)} />
        <FieldsSection title="Abordagem" value={approach} fields={APPROACH} onSave={(v) => putMap({ abordagem: v })} />
        <ListSection title="Objeções" fields={OBJECTION} items={approach.objecoes} onSave={(v) => putMap({ abordagem: { ...approach, objecoes: v } })} />
        <FieldsSection title="A lógica da oportunidade" fields={GAP} {...sub("gap_analysis")} />
        <FieldsSection title="A solução" fields={SOLUTION} {...sub("solution")} />
      </Act>

      <Act id="teses" step={6} title="Teses e fontes" question="No que acreditamos e de onde veio?">
        <FieldsSection title="Resumo do mapa" value={aiMap} onSave={putMap} fields={MAP_SUMMARY} />
        <FieldsSection title="Teses do nicho" value={obj(aiMap.teses)} fields={NICHE_THESES} onSave={(v) => putMap({ teses: v })} />
        <ListSection title="Fontes do nicho" fields={SOURCE} items={aiMap.fontes} onSave={(v) => putMap({ fontes: v })} />
      </Act>

      {edit && (
        <FieldsModal title={edit.title} fields={edit.fields} value={edit.value} onClose={() => setEdit(null)}
          onSave={(v) => putMap(edit.save(journeyMap, v))}
          onDelete={remove ? () => putMap(remove(journeyMap)) : undefined} />
      )}
    </MotionConfig>
  );
}

/** As dez notas: clicar na nota atual de novo volta para "não avaliado". */
function Criteria({ niche, why, busy, onRate, onWhy }: {
  niche: NicheObj; why: Obj; busy: boolean; onRate: (key: string, value: number) => void; onWhy: (key: string, label: string) => void;
}) {
  return (
    <Card className="space-y-1">
      <h3 className="font-bold">Niche Score</h3>
      <p className="pb-2 text-xs text-muted-foreground">Dez critérios de 1 a 5. Capacidade financeira e recorrência pesam em dobro.</p>
      {CRITERIA.map(([key, label]) => {
        const value = rating(niche, key);
        return (
          <div key={key} className="border-t border-border py-2">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <span className="flex items-center gap-1 text-sm font-semibold">
                {label}
                <EditButton label={`Justificar ${label}`} onClick={() => onWhy(key, label)} />
              </span>
              <span className="flex gap-1">
                {[1, 2, 3, 4, 5].map((v) => (
                  <button key={v} type="button" disabled={busy} aria-pressed={value === v} aria-label={`${label}: nota ${v}`}
                    onClick={() => onRate(key, value === v ? 0 : v)}
                    className={cn("size-7 cursor-pointer rounded-md text-xs font-black disabled:cursor-default", v <= value ? "bg-primary text-primary-foreground" : "bg-muted text-muted-foreground hover:bg-primary/30")}>
                    {v}
                  </button>
                ))}
              </span>
            </div>
            {str(why[key]) && <p className="text-xs text-muted-foreground">{str(why[key])}</p>}
          </div>
        );
      })}
    </Card>
  );
}

const FREQUENCY: Record<string, { label: string; color: string; order: number }> = {
  alta: { label: "Toda semana", color: "#EF4444", order: 0 },
  media: { label: "Todo mês", color: "#F59E0B", order: 1 },
  baixa: { label: "Eventual", color: "#38BDF8", order: 2 },
};
const UNKNOWN = { label: "Frequência?", color: "#94A3B8", order: 3 };

/** Dores da mais frequente para a mais rara. */
function Pains({ map, onEdit }: { map: Obj; onEdit: (edit: Edit) => void }) {
  const pains = list(map.dores)
    .map((pain, index) => ({ pain, index, heat: FREQUENCY[str(pain.frequencia)] ?? UNKNOWN }))
    .sort((a, b) => a.heat.order - b.heat.order);
  return (
    <Card className="space-y-3">
      <div className="flex items-center justify-between gap-3">
        <h3 className="font-bold">Dores do nicho</h3>
        <Btn variant="ghost" onClick={() => onEdit(editItem(map, "dores", "Dores do nicho", PAIN))}><Plus className="size-4" /> Adicionar</Btn>
      </div>
      {!pains.length && <p className="text-sm text-muted-foreground">Nenhuma dor mapeada.</p>}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {pains.map(({ pain, index, heat }) => (
          <button key={index} type="button" onClick={() => onEdit(editItem(map, "dores", "Dores do nicho", PAIN, index))}
            className="cursor-pointer space-y-2 rounded-xl border border-border border-l-4 p-3 text-left hover:bg-muted" style={{ borderLeftColor: heat.color }}>
            <Pill color={heat.color}>{heat.label}</Pill>
            <p className="font-bold">{str(pain.titulo) || "Sem nome"}</p>
            {str(pain.custo) && <p className="text-lg font-black tracking-tight text-primary">{str(pain.custo)}</p>}
            {str(pain.onde) && <p className="text-sm">{str(pain.onde)}</p>}
            {str(pain.evidencia) && <p className="text-xs text-muted-foreground">{str(pain.evidencia)}</p>}
          </button>
        ))}
      </div>
    </Card>
  );
}

function FirstMessage({ text }: { text: string }) {
  if (!text) return null;
  return (
    <Card className="space-y-3 border-primary/40 bg-primary/5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <Kicker className="text-primary">Primeiro disparo</Kicker>
        <Btn variant="ghost" onClick={() => void navigator.clipboard.writeText(text).then(() => toast.success("Mensagem copiada."), () => toast.error("Não consegui copiar."))}>
          <Copy className="size-4" /> Copiar
        </Btn>
      </div>
      <p className="max-w-3xl text-base font-semibold whitespace-pre-wrap">{text}</p>
    </Card>
  );
}
