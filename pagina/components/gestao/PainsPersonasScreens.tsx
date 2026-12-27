"use client";

// Dores do nicho em foco e personas.
import Link from "next/link";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { nichesOf, useWorkspace, type Market } from "@/lib/gestao/business";
import { useAln } from "@/lib/gestao/queries";
import { money } from "@/lib/gestao/tenants";
import { PAIN_SECTIONS, applyNiche, importPersona, painsPrompt, parseNiche, personaPrompt } from "@/lib/gestao/prompts/mapping";
import { AiButton } from "./AiTools";
import { allNiches, list, monthlyLoss, obj, putNiche, str, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { Btn, Card, Page, QueryState } from "@/components/imobgrowth/app/ui";
import { FieldsModal, FieldsSection, ListSection, MarketPage, Section, useSave } from "./mapping-parts";
import { P } from "@/lib/gestao/product";

const PAIN: FieldDef[] = [["title", "Dor"], ["moment", "Quando acontece", "long"], ["today", "Como resolve hoje", "long"], ["loss", "O que se perde", "long"]];
const ACCOUNT: FieldDef[] = [
  ["monthly_opportunities", "Oportunidades por mês"], ["conversion_improvement_percent", "Melhoria de conversão (%)"],
  ["contribution_margin_per_sale", "Margem de contribuição por venda (R$)"], ["implementation_description", "Implantação", "long"],
  ["recurrence_description", "Recorrência", "long"],
];

export function PainsScreen() {
  return (
    <MarketPage title="Dores" subtitle="Do nicho em foco">
      {(market) => <Pains market={market} />}
    </MarketPage>
  );
}

function Pains({ market }: { market: Market }) {
  const { save } = useSave();
  const infra = useWorkspace().data?.infra;
  const niche = allNiches(market).find((n) => n.status === "foco");
  if (!niche) {
    return <p className="text-sm text-muted-foreground">Nenhum nicho em foco. <Link href="/gestao/nichos" className="underline">Escolher nicho</Link></p>;
  }
  const painMap = obj(niche.pain_map), account = obj(niche.account), solution = obj(niche.solution);
  const put = (patch: Obj) => save(() => putNiche(market, { ...niche, ...patch }));
  const loss = monthlyLoss(niche);
  return (
    <>
      <div className="flex flex-wrap items-center justify-between gap-2">
        <p className="text-sm">Nicho em foco: <strong>{str(niche.name)}</strong></p>
        <AiButton title={`Dores · ${str(niche.name)}`} allowReplace
          prompt={() => painsPrompt(niche, { infraName: infra?.name ?? `${P.name}`, mechanism: infra?.mechanism ?? "", offer: infra?.offer_definition ?? "" })}
          onImport={async (text, replace) => {
            await putNiche(market, applyNiche(niche, parseNiche(text, PAIN_SECTIONS), PAIN_SECTIONS, replace));
            return "Dores importadas.";
          }} />
      </div>
      <ListSection title="As dores do lead" hint="Quando cada uma acontece e como é resolvida hoje" fields={PAIN} items={painMap.pains}
        onSave={(v) => put({ pain_map: { ...painMap, pains: v } })} />
      <Card>
        <p className="text-lg font-bold">{loss > 0 ? `Perda estimada: ${money(loss)} por mês` : "Perda estimada: conta a fazer"}</p>
        <p className="text-xs text-muted-foreground">Oportunidades × melhoria de conversão × margem por venda</p>
      </Card>
      <FieldsSection title="A conta" fields={ACCOUNT} value={account} onSave={(v) => put({ account: v })} />
      <FieldsSection title="De onde vem cada número" fields={[["premises", "Premissas", "long"]]} value={painMap} onSave={(v) => put({ pain_map: v })} />
      <FieldsSection title="Primeira conversa" hint="O que perguntar" fields={[["first_conversation_questions", "Perguntas", "lines"]]} value={solution}
        onSave={(v) => put({ solution: v })} />
    </>
  );
}

const PERSONA: FieldDef[] = [
  ["name", "Nome da persona"], ["profile", "Perfil / cliente ideal", "long"], ["characteristics", "Características (uma por linha)", "long"],
  ["mindset_pains", "Mentalidade e dores", "long"], ["central_problem", "Problema central"], ["inaction_cost", "Custo da inação"],
  ["desires", "3 desejos práticos (um por linha)", "long"], ["aspirations", "1 ambição maior"], ["transformation", "Transformação", "long"],
  ["language_quotes", "Como ela fala (uma frase por linha)", "long"], ["objections", "Objeções (uma por linha)", "long"],
  ["triggers", "Gatilhos de compra (um por linha)", "long"], ["channels", "Canais (um por linha)", "long"],
  ["communication_care", "Cuidados de comunicação (um por linha)", "long"], ["notes", "Observações", "long"],
];

export function PersonasScreen() {
  const ws = useWorkspace();
  const q = useAln<{ personas?: Obj[] }>("listBusiness");
  const { busy, save } = useSave();
  const [editing, setEditing] = useState<Obj | null>(null);
  const infraId = ws.data?.infra?.id;
  const personas = (q.data?.personas ?? []).filter((p) => str(p.infrastructure_id) === str(infraId) && p.status !== "arquivada");
  const persist = (v: Obj) => mutate("alinhamento:saveBusiness", {
    entity: "persona", ...(v.id ? { id: v.id } : {}), infrastructure_id: infraId, status: str(v.status) || "ativa",
    ...Object.fromEntries(PERSONA.map(([k]) => [k, str(v[k])])),
  });
  const store = (v: Obj) => save(() => persist(v));
  return (
    <Page title="Personas" subtitle="Quem compra" actions={infraId ? (
      <div className="flex flex-wrap gap-2">
        <AiButton title="Prompt da persona" allowReplace hint="Com persona cadastrada, a resposta atualiza a primeira."
          prompt={() => {
            const focus = nichesOf(ws.data?.market).find((n) => n.status === "foco");
            return personaPrompt(PERSONA.map(([k, l]) => [k, l]), {
              infraName: ws.data?.infra?.name ?? `${P.name}`, mechanism: ws.data?.infra?.mechanism ?? "", offer: ws.data?.infra?.offer_definition ?? "",
            }, focus?.name ?? "");
          }}
          onImport={async (text, replace) => {
            const next = importPersona(PERSONA.map(([k]) => k), personas[0] ?? {}, text, replace);
            await persist(next);
            return "Persona importada.";
          }} />
        <Btn onClick={() => setEditing({})}>Nova persona</Btn>
      </div>
    ) : undefined}>
      <QueryState q={ws} />
      <QueryState q={q} />
      {q.data && !list(personas).length && <p className="text-sm text-muted-foreground">Persona ainda não definida.</p>}
      {personas.map((p) => (
        <Section key={str(p.id)} title={str(p.name) || "Sem nome"} action={
          <div className="flex gap-2">
            <Btn variant="ghost" onClick={() => setEditing(p)}>Editar</Btn>
            <Btn variant="danger" disabled={busy} onClick={() => {
              if (window.confirm(`Excluir a persona "${str(p.name)}"?`)) {
                void save(() => mutate("alinhamento:removeBusiness", { entity: "persona", id: p.id }), "Persona excluída.");
              }
            }}>Excluir</Btn>
          </div>
        }>
          <div className="grid gap-3 md:grid-cols-2">
            {PERSONA.slice(1).map(([k, label]) => str(p[k]) && (
              <div key={k} className="text-sm">
                <p className="text-xs text-muted-foreground">{label.replace(/ \(.*\)$/, "")}</p>
                <p className="whitespace-pre-wrap break-words">{str(p[k])}</p>
              </div>
            ))}
          </div>
        </Section>
      ))}
      {editing && <FieldsModal title={editing.id ? "Editar persona" : "Nova persona"} fields={PERSONA} value={editing} onSave={store} onClose={() => setEditing(null)} />}
    </Page>
  );
}
