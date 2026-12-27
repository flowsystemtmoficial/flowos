"use client";

// Mapeamento: visão geral e mercado.
import Link from "next/link";
import { VERDICTS, dossier, importMarket, marketPrompt, parseVerdict, verdictPrompt } from "@/lib/gestao/prompts/mapping";
import { AiButton, ExportButton } from "./AiTools";
import { SizeCircles } from "./charts";
import { useAln } from "@/lib/gestao/queries";
import { money } from "@/lib/gestao/tenants";
import { useWorkspace, type Market } from "@/lib/gestao/business";
import {
  QUESTIONS, STAGES, THESES, allNiches, competitorMap, list, marketMap, monthlyLoss, obj, saveDetails, saveMarketMap, str, texts, today, type FieldDef, type Obj,
} from "@/lib/gestao/mapping";
import { Card, Pill } from "@/components/imobgrowth/app/ui";
import { FieldsSection, ListSection, MarketPage, Section, useSave } from "./mapping-parts";
import { P } from "@/lib/gestao/product";

export function MappingScreen() {
  return (
    <MarketPage title="Mapeamento" subtitle="Visão estratégica do mercado">
      {(market) => <Overview market={market} />}
    </MarketPage>
  );
}

function Overview({ market }: { market: Market }) {
  const infra = useWorkspace().data?.infra;
  const personas = useAln<{ personas?: Obj[] }>("listBusiness").data?.personas;
  const details = market.details ?? {};
  const map = marketMap(details);
  const competitors = list(competitorMap(details).concorrentes);
  const focus = allNiches(market).find((n) => n.status === "foco");
  const pains = list(obj(focus?.pain_map).pains);
  const persona = personas?.find((p) => str(p.infrastructure_id) === str(infra?.id) && p.status !== "arquivada");
  const dossierData = obj(details.market_dossier_json);
  const loss = monthlyLoss(focus);
  const hasMarket = !!(str(map.resumo) || str(map.tese_uma_linha) || list(map.segmentos).length);

  const steps: [boolean, string, string, string][] = [
    [hasMarket, "Mercado", "mercado", str(map.resumo) || "Tamanho, segmentos e para onde está indo"],
    [!!competitors.length, "Concorrentes", "concorrentes", competitors.map((c) => str(c.nome)).join(", ") || "Onde eles deixam brecha"],
    [!!focus, "Nicho em foco", "nichos", str(focus?.name) || "Escolher o nicho em foco"],
    [!!pains.length, "Dores", "dores", pains.map((p) => str(p.title)).join(", ") || "Mapear as dores do nicho em foco"],
    [!!persona, "Persona", "personas", str(persona?.name) || "Definir a persona"],
  ];

  const personaDate = parseDate(persona?.updated_at ?? persona?.updatedAt);
  const nicheDate = parseDate(focus?.last_mapped_at);
  const dates = [
    hasMarket ? parseDate(map.atualizado_em) : null,
    competitors.length ? parseDate(competitorMap(details).atualizado_em) : null,
    nicheDate, personaDate,
  ].filter((d): d is Date => !!d);
  const last = dates.length ? new Date(Math.max(...dates.map((d) => d.getTime()))) : null;
  const due = last && new Date(last.getFullYear(), last.getMonth() + 6, last.getDate());
  const overdue = !!due && due.getTime() <= new Date().setHours(23, 59, 59);
  const label = `${P.name}`;
  const doc = dossier(market, label, persona);
  const saved = VERDICTS[str(dossierData.veredito)];

  return (
    <>
      {overdue && (
        <Card className="border-amber-500 text-sm">
          <b>Mapeamento com mais de 6 meses</b>
          <p>Venceu em {due!.toLocaleDateString("pt-BR")}. Revise mercado, concorrentes, nicho, dores e persona.</p>
        </Card>
      )}
      <Card className="space-y-2">
        <p className="text-lg font-bold">{str(map.tese_uma_linha) || "A tese do mercado ainda não foi escrita."}</p>
        <p className="text-sm text-muted-foreground">
          Para {str(persona?.name) || "[persona a definir]"}, no nicho {str(focus?.name) || "[nicho a escolher]"}, a dor principal é{" "}
          {str(pains[0]?.title) || "[dor a mapear]"} e a perda estimada é de {loss > 0 ? `${money(loss)} por mês` : "[conta a fazer]"}.
        </p>
        <p className="text-xs text-muted-foreground">
          {steps.filter((s) => s[0]).length} de {steps.length} mapeados
          {last ? ` · último mapeamento em ${last.toLocaleDateString("pt-BR")}` : ""}
        </p>
        <ExportButton title={doc.title} name={`${label}_dossie_de_mercado`} body={steps.some((s) => s[0]) ? doc.body : ""} json={doc.data} />
      </Card>
      <div className="grid gap-3 md:grid-cols-2">
        {steps.map(([done, title, path, text]) => (
          <Link key={path} href={`/gestao/${path}`} className="block">
            <Card className="h-full space-y-1 hover:bg-muted">
              <p className="font-semibold">{done ? "✓" : "○"} {title}</p>
              <p className="line-clamp-3 text-sm text-muted-foreground">{text}</p>
            </Card>
          </Link>
        ))}
      </div>
      <Section title="Veredito" hint={str(dossierData.atualizado_em) ? `Decisão de ${str(dossierData.atualizado_em)}` : "Entrar, testar antes ou não entrar, a partir do dossiê"}
        action={
          <AiButton title="Prompt do veredito" label="Pedir à IA" prompt={() => verdictPrompt(label, doc.body)}
            hint={steps.some((s) => s[0]) ? undefined : "Preencha o mapeamento antes de pedir o veredito."}
            onImport={async (text) => {
              await saveDetails(market, { market_dossier_json: JSON.stringify(parseVerdict(text)) });
              return "Veredito salvo.";
            }} />
        }>
        {saved ? (
          <div className="space-y-2 text-sm">
            <Pill color={dossierData.veredito === "entrar" ? "#10B981" : dossierData.veredito === "testar" ? "#F59E0B" : "#EF4444"}>{saved}</Pill>
            <p className="whitespace-pre-wrap">{str(dossierData.por_que)}</p>
            {([["riscos", "Riscos"], ["a_validar", "A validar"], ["proximos_passos", "Próximos passos"]] as const).map(([k, title]) => !!texts(dossierData[k]).length && (
              <div key={k}>
                <p className="font-semibold">{title}</p>
                <ul className="list-disc pl-5">{texts(dossierData[k]).map((t) => <li key={t}>{t}</li>)}</ul>
              </div>
            ))}
          </div>
        ) : <p className="text-sm text-muted-foreground">Sem veredito ainda.</p>}
      </Section>
    </>
  );
}

function parseDate(v: unknown) {
  const s = str(v);
  if (!s) return null;
  const br = /^(\d{2})\/(\d{2})\/(\d{4})$/.exec(s);
  const d = br ? new Date(+br[3], +br[2] - 1, +br[1]) : new Date(s);
  return Number.isNaN(d.getTime()) ? null : d;
}

const SEGMENT: FieldDef[] = [["nome", "Segmento"], ["quantidade", "Quantidade"], ["ticket", "Ticket"], ["dor_principal", "Dor principal", "long"], ["canal", "Canal"]];
const STAT: FieldDef[] = [["rotulo", "Indicador"], ["valor", "Valor"], ["fonte", "Fonte"], ["ano", "Ano"]];
const PLAYER: FieldDef[] = [["nome", "Nome"], ["tipo", "Tipo"], ["preco", "Preço"], ["forca", "Força", "long"], ["fraqueza", "Fraqueza", "long"], ["brecha", "Brecha", "long"]];
const SOURCE: FieldDef[] = [["titulo", "Título"], ["url", "Link"], ["ano", "Ano"]];
const STAGE: FieldDef[] = [
  ["hoje", "Como funciona hoje", "long"], ["perda", "Onde perde dinheiro ou tempo", "long"], ["pontos_de_contato", "Pontos de contato", "lines"],
  ["ia_entra", "Onde a IA entra", "lines"], ["kpi", "Métrica impactada"], ["intensidade_ia", "Intensidade da IA", { baixa: "Baixa", media: "Média", alta: "Alta" }],
];

export function MarketScreen() {
  return (
    <MarketPage title="Mercado" subtitle="Tamanho, segmentos, jornada e teses">
      {(market) => <MarketBody market={market} />}
    </MarketPage>
  );
}

function MarketBody({ market }: { market: Market }) {
  const { save } = useSave();
  const map = marketMap(market.details ?? {});
  const put = (patch: Obj) => save(() => saveMarketMap(market, { ...map, ...patch, atualizado_em: today() }));
  const sizes = obj(map.tamanho);
  const journey = list(map.jornada);
  return (
    <>
      <div>
        <AiButton title="Prompt do mapeamento de mercado" allowReplace prompt={marketPrompt}
          onImport={async (text, replace) => {
            await saveMarketMap(market, importMarket(map, text, replace));
            return "Mercado importado.";
          }} />
      </div>
      <SizeCircles sizes={sizes} />
      <FieldsSection title="Resumo" hint={str(map.atualizado_em) && `Atualizado em ${str(map.atualizado_em)}`} value={map} onSave={put}
        fields={[["tese_uma_linha", "Tese em uma linha"], ["resumo", "Panorama", "long"], ["tendencias", "Tendências", "lines"], ["regulacao", "Regulação", "lines"]]} />
      <ListSection title="Contexto do setor" fields={STAT} items={map.contexto_setor} onSave={(v) => put({ contexto_setor: v })} />
      <div className="grid gap-3 md:grid-cols-3">
        {["tam", "sam", "som"].map((k) => (
          <FieldsSection key={k} title={k.toUpperCase()} value={obj(sizes[k])} fields={[["valor", "Valor"], ["conta", "Como chegou no número", "long"]]}
            onSave={(v) => put({ tamanho: { ...sizes, [k]: v } })} />
        ))}
      </div>
      <ListSection title="Segmentos" fields={SEGMENT} items={map.segmentos} onSave={(v) => put({ segmentos: v })} />
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {STAGES.map(([key, title], i) => (
          <FieldsSection key={key} title={`${i + 1}. ${title}`} value={journey[i] ?? { etapa: key }} fields={STAGE}
            onSave={(v) => put({ jornada: journey.map((s, at) => (at === i ? v : s)) })} />
        ))}
      </div>
      <ListSection title="Quem já atende" fields={PLAYER} items={map.players} onSave={(v) => put({ players: v })} />
      <FieldsSection title="Teses" value={obj(map.teses)} fields={THESES.map(([k, l]) => [k, l, "long"])} onSave={(v) => put({ teses: v })} />
      <FieldsSection title="Perguntas-chave" value={obj(map.perguntas)} fields={QUESTIONS.map(([k, l]) => [k, l, "long"])} onSave={(v) => put({ perguntas: v })} />
      <ListSection title="Fontes" fields={SOURCE} items={map.fontes} onSave={(v) => put({ fontes: v })} />
    </>
  );
}
