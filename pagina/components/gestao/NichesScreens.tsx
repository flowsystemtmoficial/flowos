"use client";

// Nichos: lista e ficha do nicho.
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { toast } from "sonner";
import { useWorkspace, type Market } from "@/lib/gestao/business";
import {
  NICHE_DATA_SECTIONS, applyNiche, importNicheMap, importNiches, nicheDataPrompt, nicheMapOf, nicheMapPrompt, nichesPrompt, parseNiche,
} from "@/lib/gestao/prompts/mapping";
import { AiButton, ExportButton } from "./AiTools";
import { ScoreRadar } from "./charts";
import { toMarkdown } from "@/lib/gestao/ai";
import {
  CRITERIA, STAGES, THESES, allNiches, list, obj, putNiche, saveDetails, saveNiches, sortNiches, str, totalScore, type FieldDef, type NicheObj, type Obj,
} from "@/lib/gestao/mapping";
import { Btn, Card, Pill, inputClass } from "@/components/imobgrowth/app/ui";
import { FieldsSection, ListSection, MarketPage, useSave } from "./mapping-parts";
import { P } from "@/lib/gestao/product";

export function NichesScreen() {
  return (
    <MarketPage title="Nichos" subtitle="Onde concentrar a energia">
      {(market) => <NicheList market={market} />}
    </MarketPage>
  );
}

function NicheList({ market }: { market: Market }) {
  const { busy, save } = useSave();
  const [name, setName] = useState("");
  const [description, setDescription] = useState("");
  const niches = sortNiches(allNiches(market));
  const create = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    if (niches.some((n) => str(n.name).toLowerCase() === name.trim().toLowerCase())) return void toast.error("Já existe um nicho com esse nome.");
    const niche: NicheObj = { id: `niche_${Date.now()}`, name: name.trim(), description: description.trim(), status: "foco" };
    if (await save(() => putNiche(market, niche, false), `Nicho "${niche.name}" criado e em foco.`)) {
      setName("");
      setDescription("");
    }
  };
  return (
    <>
      <div>
        <AiButton title="Prompt dos nichos" allowReplace prompt={() => nichesPrompt(`${P.name}`, niches.map((n) => str(n.name)))}
          onImport={async (text, replace) => {
            const result = importNiches(market, text, replace);
            await saveNiches(market, result.niches);
            return result.message;
          }} />
      </div>
      {niches.length > 1 && (
        <Card className="space-y-2">
          <h2 className="font-bold">Niche Score comparado</h2>
          {[...niches].filter((n) => n.status !== "arquivado").sort((a, b) => totalScore(b) - totalScore(a)).map((n) => (
            <div key={n.id}>
              <div className="flex justify-between gap-2 text-sm"><span className="truncate">{str(n.name)}</span><b>{totalScore(n)}/50</b></div>
              <div className="h-2 overflow-hidden rounded bg-muted"><div className="h-full bg-primary" style={{ width: `${totalScore(n) * 2}%` }} /></div>
            </div>
          ))}
        </Card>
      )}
      <form className="flex flex-wrap gap-2" onSubmit={create}>
        <input className={`${inputClass} flex-1`} placeholder="Nome do nicho" aria-label="Nome do nicho" value={name} onChange={(e) => setName(e.target.value)} />
        <input className={`${inputClass} flex-1`} placeholder="Problema central (opcional)" aria-label="Problema central" value={description} onChange={(e) => setDescription(e.target.value)} />
        <Btn type="submit" loading={busy}>Novo nicho</Btn>
      </form>
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {niches.map((n) => (
          <Link key={n.id} href={`/gestao/nichos/${encodeURIComponent(n.id)}`} className="block">
            <Card className={`h-full space-y-1 text-sm hover:bg-muted ${n.status === "arquivado" ? "opacity-60" : ""}`}>
              <p className="font-semibold">{str(n.name) || "Sem nome"}</p>
              <p className="text-xs text-muted-foreground">
                {n.status === "foco" ? "Em foco" : n.status === "arquivado" ? "Arquivado" : "Ativo"} · score {totalScore(n)}/50
              </p>
              <p className="line-clamp-3 text-muted-foreground">{str(n.description)}</p>
            </Card>
          </Link>
        ))}
      </div>
      {!niches.length && <p className="text-sm text-muted-foreground">Nenhum nicho cadastrado.</p>}
    </>
  );
}

export function NicheScreen({ id }: { id: string }) {
  return (
    <MarketPage title="Nicho" subtitle="Ficha completa do nicho">
      {(market) => <NicheBody market={market} id={id} />}
    </MarketPage>
  );
}

const SCORES = Object.fromEntries([0, 1, 2, 3, 4, 5].map((v) => [String(v), v ? String(v) : "0 — não avaliado"]));

const RANGES: [string, string][] = [
  ["num_empresas", "Número de negócios"], ["crescimento", "Crescimento anual (%)"], ["capacidade", "Atendimentos por mês"],
  ["receita", "Faturamento anual (R$)"], ["ltv", "LTV (R$)"],
];
const SIZE: FieldDef[] = [
  ["cidade_foco", "Cidade em foco"],
  ...RANGES.flatMap(([k, l]): FieldDef[] => [[`${k}_min`, `${l}: de`], [`${k}_max`, `${l}: até`]]),
  ["ticket_medio_aov", "Ticket médio"], ["facilidade_encontrar", "Facilidade de encontrar"], ["facilidade_reunioes", "Facilidade de marcar reunião"],
  ["potencial_economico", "Potencial econômico"],
];
const TICKETS: FieldDef[] = [["label", "Item"], ["type", "Tipo (Único, Mensal ou Anual)"], ["min", "Valor de"], ["max", "Valor até"]];
const MONEY_GAP: FieldDef[] = [
  ["onde_dinheiro_perdido", "Onde o dinheiro está sendo perdido", "long"], ["como_geram_clientes_hoje", "Como geram clientes hoje", "long"],
  ["onde_perda_oportunidade", "Onde há perda de oportunidade", "long"], ["o_que_depende_manual", "O que depende de trabalho manual", "long"],
  ["onde_leads_receita_escapam", "Onde leads e receita escapam", "long"], ["problema_aparece_repetidamente", "Problema que se repete", "long"],
  ["problema_mais_caro", "Problema mais caro", "long"],
];
const STAKEHOLDERS: FieldDef[] = [["role", "Quem"], ["perception", "Como percebe o problema", "long"]];
const LOSSES: FieldDef[] = [["title", "Perda"], ["business_effect", "Efeito no negócio", "long"], ["ai_investigation", "Onde investigar IA", "long"], ["focus", "Foco"]];
const GAP: FieldDef[] = ([
  ["problem_attack", "Problema que atacamos"], ["problem_moment", "Momento do problema"], ["problem_loss", "O que se perde"],
  ["problem_market_today", "Como o mercado resolve hoje"], ["problem_insufficient", "Por que não basta"], ["old_method", "Método antigo"],
  ["old_inefficiency", "Ineficiência"], ["old_financial_impact", "Impacto financeiro"], ["chain_first", "Cadeia 1"], ["chain_second", "Cadeia 2"],
  ["chain_third", "Cadeia 3"], ["proof_data", "Prova: dado"], ["proof_case", "Prova: caso"], ["proof_evidence", "Prova: evidência"],
] as [string, string][]).map(([k, l]) => [k, l, "long"]);
const SOLUTION: FieldDef[] = [
  ["what_to_sell", "O que vender", "long"], ["start_with_cut", "Começar por qual recorte", "long"], ["track_result", "Resultado que acompanhar", "long"],
  ["first_conversation_questions", "Perguntas da primeira conversa", "lines"],
];

function NicheBody({ market, id }: { market: Market; id: string }) {
  const router = useRouter();
  const { busy, save } = useSave();
  const infra = useWorkspace().data?.infra;
  const niches = allNiches(market);
  const niche = niches.find((n) => n.id === decodeURIComponent(id));
  if (!niche) return <p className="text-sm text-muted-foreground">Nicho não encontrado.</p>;

  const put = (patch: Obj) => save(() => putNiche(market, { ...niche, ...patch }));
  const setStatus = (status: string) => void save(() => putNiche(market, { ...niche, status }, false));
  const sub = (key: string) => ({ value: obj(niche[key]), onSave: (v: Obj) => put({ [key]: v }) });
  const marketData = obj(niche.market_data), opportunity = obj(niche.opportunity);
  const aiMap = nicheMapOf(market, niche.id);
  const base = { infraName: infra?.name ?? `${P.name}`, mechanism: infra?.mechanism ?? "", offer: infra?.offer_definition ?? "" };
  const putMap = (map: Obj) => saveDetails(market, { niche_maps_json: JSON.stringify({ ...obj(market.details?.niche_maps_json), [niche.id]: map }) });

  return (
    <>
      <div className="flex flex-wrap items-center gap-2">
        <Link href="/gestao/nichos" className="text-sm text-muted-foreground">‹ Nichos</Link>
        <Pill color="#F59E0B">score {totalScore(niche)}/50</Pill>
        {niche.status !== "foco" && <Btn loading={busy} onClick={() => setStatus("foco")}>Colocar em foco</Btn>}
        <Btn variant="ghost" disabled={busy} onClick={() => setStatus(niche.status === "arquivado" ? "ativo" : "arquivado")}>
          {niche.status === "arquivado" ? "Reativar" : "Arquivar"}
        </Btn>
        <Btn variant="danger" disabled={busy} onClick={async () => {
          if (!window.confirm(`Excluir o nicho "${str(niche.name)}"? Não dá para desfazer.`)) return;
          if (await save(() => saveNiches(market, niches.filter((n) => n.id !== niche.id)), "Nicho excluído.")) router.push("/gestao/nichos");
        }}>Excluir</Btn>
      </div>
      <div className="flex flex-wrap gap-2">
        <AiButton title={`Market Data e Score · ${str(niche.name)}`} label="Prompt: dados do nicho" allowReplace prompt={() => nicheDataPrompt(niche, base)}
          onImport={async (text, replace) => {
            await putNiche(market, applyNiche(niche, parseNiche(text, NICHE_DATA_SECTIONS), NICHE_DATA_SECTIONS, replace));
            return "Dados do nicho importados.";
          }} />
        <AiButton title={`Mapa do nicho · ${str(niche.name)}`} label="Prompt: mapa completo" allowReplace prompt={() => nicheMapPrompt(niche, base.infraName)}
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
      </div>
      <ScoreRadar score={obj(niche.score)} />
      <FieldsSection title={str(niche.name) || "Sem nome"} value={niche} onSave={put}
        fields={[["name", "Nome"], ["description", "Problema central", "long"], ["why_market", "Por que este mercado", "long"], ["why_now", "Por que agora", "long"]]} />
      <FieldsSection title="O tamanho do nicho" fields={SIZE} {...sub("market_data")} />
      <ListSection title="Quanto vou cobrar" fields={TICKETS} items={marketData.tickets} onSave={(v) => put({ market_data: { ...marketData, tickets: v } })} />
      <FieldsSection title="Tese" fields={[["thesis", "Tese da oportunidade", "long"]]} {...sub("opportunity")} />
      <ListSection title="Quem decide e como percebe" fields={STAKEHOLDERS} items={opportunity.stakeholders} onSave={(v) => put({ opportunity: { ...opportunity, stakeholders: v } })} />
      <ListSection title="Onde perde valor" fields={LOSSES} items={opportunity.value_losses} onSave={(v) => put({ opportunity: { ...opportunity, value_losses: v } })} />
      <FieldsSection title="Onde o dinheiro escapa" fields={MONEY_GAP} {...sub("money_gap")} />
      <FieldsSection title="Niche Score" hint="Dez critérios, de 0 a 5" fields={CRITERIA.map(([k, l]) => [k, l, SCORES])} {...sub("score")} />
      <FieldsSection title="A lógica da oportunidade" fields={GAP} {...sub("gap_analysis")} />
      <FieldsSection title="A solução" fields={SOLUTION} {...sub("solution")} />
      <NicheMap map={aiMap} onSave={(patch) => save(() => putMap({ ...aiMap, ...patch }))} />
      {!!list(niche.costs).length && <p className="text-xs text-muted-foreground">Os custos deste nicho ficam em Financeiro › Custos.</p>}
    </>
  );
}

const PROFILE: FieldDef[] = [
  ["quem", "Quem é", "long"], ["decisor", "Quem decide"], ["porte", "Porte"], ["rotina", "Rotina", "long"],
  ["ferramentas", "Ferramentas que já usa", "lines"], ["como_falam", "Como ele fala", "lines"],
];
const NICHE_PAIN: FieldDef[] = [["titulo", "Dor"], ["onde", "Onde aparece"], ["custo", "Quanto custa"], ["frequencia", "Frequência", { alta: "Alta", media: "Média", baixa: "Baixa" }], ["evidencia", "Evidência", "long"]];
const NICHE_STAGE: FieldDef[] = [
  ["hoje", "Como faz hoje", "long"], ["perda", "Onde perde", "long"], ["pontos_de_contato", "Pontos de contato", "lines"],
  ["ia_entra", "Onde a IA entra", "lines"], ["kpi", "Métrica"], ["intensidade_ia", "Intensidade", { baixa: "Baixa", media: "Média", alta: "Alta" }],
];
const NICHE_PLAYER: FieldDef[] = [["nome", "Nome"], ["tipo", "Tipo"], ["preco", "Preço"], ["forca", "Força", "long"], ["fraqueza", "Fraqueza", "long"], ["brecha", "Brecha", "long"]];
const APPROACH: FieldDef[] = [["gancho", "Gancho", "long"], ["primeira_mensagem", "Primeira mensagem", "long"], ["canais", "Canais", "lines"]];
const OBJECTION: FieldDef[] = [["objecao", "Objeção"], ["resposta", "Resposta", "long"]];
const SPEND: FieldDef[] = [["item", "Item"], ["valor", "Valor"], ["fonte", "Fonte"]];
const NICHE_SOURCE: FieldDef[] = [["titulo", "Título"], ["url", "Link"], ["ano", "Ano"]];

/** O mapa do nicho (`niche_maps_json`), editável. */
function NicheMap({ map, onSave }: { map: Obj; onSave: (patch: Obj) => Promise<boolean> }) {
  const journey = list(map.jornada);
  const approach = obj(map.abordagem);
  const why = obj(map.justificativas);
  return (
    <>
      <h2 className="pt-2 text-lg font-bold">Mapa do nicho</h2>
      <FieldsSection title="Resumo do mapa" value={map} onSave={onSave}
        fields={[["tese_uma_linha", "Tese em uma linha"], ["resumo", "Panorama", "long"], ["tendencias", "Tendências", "lines"]]} />
      <FieldsSection title="Perfil do cliente" value={obj(map.perfil)} fields={PROFILE} onSave={(v) => onSave({ perfil: v })} />
      <ListSection title="Dores do nicho" fields={NICHE_PAIN} items={map.dores} onSave={(v) => onSave({ dores: v })} />
      <ListSection title="Gastos de hoje" fields={SPEND} items={map.gastos_hoje} onSave={(v) => onSave({ gastos_hoje: v })} />
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {STAGES.map(([key, title], i) => (
          <FieldsSection key={key} title={`${i + 1}. ${title}`} value={journey.find((s) => str(s.etapa) === key) ?? { etapa: key }} fields={NICHE_STAGE}
            onSave={(v) => onSave({ jornada: STAGES.map(([k]) => (k === key ? v : (journey.find((s) => str(s.etapa) === k) ?? { etapa: k }))) })} />
        ))}
      </div>
      <ListSection title="Quem já atende o nicho" fields={NICHE_PLAYER} items={map.players} onSave={(v) => onSave({ players: v })} />
      <FieldsSection title="Abordagem" value={approach} fields={APPROACH} onSave={(v) => onSave({ abordagem: v })} />
      <ListSection title="Objeções" fields={OBJECTION} items={approach.objecoes} onSave={(v) => onSave({ abordagem: { ...approach, objecoes: v } })} />
      <FieldsSection title="Por que cada nota" value={why} fields={CRITERIA.map(([k, l]) => [k, l, "long"])} onSave={(v) => onSave({ justificativas: v })} />
      <FieldsSection title="Teses do nicho" value={obj(map.teses)} fields={THESES.map(([k, l]) => [k, l, "long"])} onSave={(v) => onSave({ teses: v })} />
      <ListSection title="Fontes do nicho" fields={NICHE_SOURCE} items={map.fontes} onSave={(v) => onSave({ fontes: v })} />
    </>
  );
}
