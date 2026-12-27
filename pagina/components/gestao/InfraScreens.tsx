"use client";

// Infraestrutura: visão das 5 camadas e a tela de cada camada (plano, inventário e módulos conectados).
import Link from "next/link";
import { useState, type ReactNode } from "react";
import { mutate } from "@/lib/imob-app/api";
import {
  ITEM_STATUS, ITEM_TYPES, LAYERS, PLAN_FIELDS, buildGraph, itemsOf, layerOf, saveLayer, useInfra, userAttrs, type Item,
} from "@/lib/gestao/infra";
import { toMarkdown } from "@/lib/gestao/ai";
import { applyLayer, layerPrompt } from "@/lib/gestao/prompts/infra";
import { money } from "@/lib/gestao/tenants";
import { str, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { Btn, Card, Page, Pill, QueryState, Select } from "@/components/imobgrowth/app/ui";
import { AiButton, ExportButton } from "./AiTools";
import { SystemMap } from "./InfraMap";
import { FieldsModal, FieldsSection, Section, useSave } from "./mapping-parts";
import { P } from "@/lib/gestao/product";

export function InfraPage({ title, subtitle, children }: { title: string; subtitle: string; children: (data: ReturnType<typeof useInfra> & { infra: Obj }) => ReactNode }) {
  const data = useInfra();
  return (
    <Page title={title} subtitle={subtitle}>
      <QueryState q={data.ws} />
      <QueryState q={data.q} />
      {data.ws.data && data.q.data && !data.infra && <p className="text-sm text-muted-foreground">Infraestrutura do {P.name} não encontrada.</p>}
      {data.infra && children({ ...data, infra: data.infra })}
    </Page>
  );
}

const STATE: Record<string, [string, string]> = { viva: ["Viva", "#22C55E"], planejada: ["Planejada", "#F59E0B"], vazia: ["Vazia", "#F87171"] };

export function InfraScreen() {
  return (
    <InfraPage title="Infraestrutura" subtitle="Cinco camadas que aprendem em ciclo">
      {({ infra, connections }) => {
        const graph = buildGraph(infra, connections);
        return (
          <>
            <SystemMap graph={graph} />
            <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
              {LAYERS.map((layer, i) => {
                const [label, color] = STATE[graph.state(layer.id)];
                return (
                  <Link key={layer.id} href={`/gestao/infraestrutura/${layer.id}`} className="block">
                    <Card className="h-full space-y-2 text-sm hover:bg-muted">
                      <div className="flex items-center justify-between gap-2">
                        <p className="font-semibold">{i + 1}. {layer.name}</p>
                        <Pill color={color}>{label}</Pill>
                      </div>
                      <p className="text-muted-foreground">{layer.principle}</p>
                      <p className="text-xs text-muted-foreground">
                        {itemsOf(infra, layer.id).length} item(ns) · {connections.filter((c) => str(c.layer) === layer.id).length} módulo(s)
                      </p>
                    </Card>
                  </Link>
                );
              })}
            </div>
            <Section title="O ciclo">
              <ul className="space-y-1 text-sm">
                {graph.cycle.map((c) => (
                  <li key={c.verb}>
                    {c.flow === "ok" ? "✓" : c.flow === "parcial" ? "◐" : "✕"} {LAYERS.find((l) => l.id === c.a)?.name} {c.verb} {LAYERS.find((l) => l.id === c.b)?.name}
                  </li>
                ))}
              </ul>
              <Link href="/gestao/infraestrutura/conexoes" className="text-sm underline">Ver e editar ligações</Link>
            </Section>
          </>
        );
      }}
    </InfraPage>
  );
}

// Sugestões da camada Dados: o que o produto realmente consome.
// Só o ImobGrowth tem sugestões prontas; no ChefGrowth a lista começa vazia.
const SUGGESTIONS: Item[] = P.id !== "imobgrowth" ? [] : [
  { type: "fonte", name: "Perfil do corretor", status: "ativo", attrs: { origem: `Triforce (cadastro) e app ${P.name} (perfil)`, tipo_dado: "Nome, e-mail, WhatsApp, CRECI, cidade, logo, cor, sobre", frequencia: "Sob demanda", dado_pessoal: "Sim", base_legal: "Execução de contrato", retencao: "Enquanto o cliente estiver ativo", local: "PostgreSQL da VPS (ig_tenants)" } },
  { type: "fonte", name: "Fotos dos imóveis", status: "ativo", attrs: { origem: `App ${P.name} (upload)`, tipo_dado: "Imagens", frequencia: "Tempo real", dado_pessoal: "Não", base_legal: "Não se aplica", local: "Uploads da API (/uploads)" } },
  { type: "processo", name: "Catálogo público acessado", status: "planejado", attrs: { evento: "Visita ao site-catálogo e ao detalhe do imóvel", origem: "pagina (Next.js) /imoveis" } },
  { type: "integracao_crm", name: "WhatsApp do corretor", status: "ativo", attrs: { sistema: "WhatsApp (link wa.me)", como: "Manual", dado_pessoal: "Sim" } },
];

const CORE = ["name", "description", "owner", "status"];
const CONNECTION: FieldDef[] = [
  ["alias", "Apelido"], ["status", "Status", { configurando: "Configurando", ativa: "Ativa", pausada: "Pausada" }], ["provider", "Provedor"], ["endpoint", "Endereço"],
  ["instance", "Instância"], ["model", "Modelo"], ["credential_ref", "Nome do segredo (nunca a chave)"], ["monthly_cost", "Custo por mês (R$)"], ["notes", "Observações", "long"],
];

export function LayerScreen({ layerId }: { layerId: string }) {
  const layer = LAYERS.find((l) => l.id === layerId);
  return (
    <InfraPage title={layer?.name ?? "Camada"} subtitle={layer ? `${layer.purpose} · ${layer.principle}` : ""}>
      {(data) => (layer ? <Layer key={layer.id} layerId={layer.id} {...data} /> : <p className="text-sm">Camada não encontrada.</p>)}
    </InfraPage>
  );
}

function Layer({ layerId, infra, connections, modules, ctx, focusNiche }: {
  layerId: string; infra: Obj; connections: Obj[]; modules: Obj[]; ctx: ReturnType<typeof useInfra>["ctx"]; focusNiche: string;
}) {
  const { busy, save } = useSave();
  const [editing, setEditing] = useState<Item | null>(null);
  const [conn, setConn] = useState<Obj | null>(null);
  const [moduleId, setModuleId] = useState("");
  const types = ITEM_TYPES[layerId] ?? [];
  const items = itemsOf(infra, layerId);
  const mine = connections.filter((c) => str(c.layer) === layerId);
  const putItems = (next: Item[], ok?: string) => save(() => saveLayer(infra, layerId, { items: next }), ok);
  const type = types.find((t) => t.id === editing?.type);
  const fields: FieldDef[] = [["name", "Nome"], ["status", "Status", ITEM_STATUS], ["description", "Descrição", "long"], ["owner", "Responsável"], ...(type?.fields ?? [])];

  const putConnection = (record: Obj, patch: Obj) =>
    save(() => mutate("alinhamento:saveBusiness", { ...record, ...patch, entity: "connection" }));

  const name = LAYERS.find((l) => l.id === layerId)?.name ?? layerId;
  const plan = layerOf(infra, layerId);
  const exported = {
    plano: { texto: str(plan.plan), responsavel: str(plan.owner), evidencia: str(plan.evidence) },
    itens: items.map((i) => ({ tipo: i.type, nome: i.name, descricao: i.description ?? "", responsavel: i.owner ?? "", status: i.status, atributos: userAttrs(i.attrs ?? {}) })),
  };

  const importLayer = async (text: string, replace: boolean) => {
    const result = applyLayer(text, layerId, plan, items, replace);
    await saveLayer(infra, layerId, { plan: result.plan, items: result.items });
    return `Camada ${name} importada (${result.count} item(ns) na resposta).`;
  };

  return (
    <>
      <div className="flex flex-wrap gap-2">
        <AiButton title={`Prompt de ${name}`} allowReplace={items.length > 0 || !!str(plan.plan)} onImport={importLayer}
          prompt={() => layerPrompt(layerId, { ...ctx, focusNiche, existing: items })} />
        <ExportButton title={`${ctx.infraName} · ${name}`} name={`${ctx.infraName}_${layerId}`} json={exported}
          body={str(plan.plan) || items.length ? toMarkdown(exported) : ""} />
      </div>
      <FieldsSection title="Plano da camada" fields={PLAN_FIELDS} value={layerOf(infra, layerId)}
        onSave={(plan) => save(() => saveLayer(infra, layerId, { plan }))} />
      {types.map((t) => {
        const list = items.filter((i) => i.type === t.id);
        return (
          <Section key={t.id} title={t.label} action={<Btn variant="ghost" onClick={() => setEditing({ type: t.id, name: "", status: "planejado", attrs: {} })}>Adicionar</Btn>}>
            {!list.length && <p className="text-sm text-muted-foreground">Nada cadastrado.</p>}
            <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
              {list.map((item) => (
                <button key={item.id} type="button" onClick={() => setEditing(item)}
                  className="cursor-pointer space-y-1 rounded-lg border border-border p-3 text-left text-sm hover:bg-muted">
                  <span className="block font-semibold">{item.name}</span>
                  <span className="block text-xs text-muted-foreground">{ITEM_STATUS[item.status] ?? item.status}{item.owner ? ` · ${item.owner}` : ""}</span>
                  <span className="line-clamp-3 block text-muted-foreground">{item.description}</span>
                </button>
              ))}
            </div>
          </Section>
        );
      })}
      {layerId === "dados" && SUGGESTIONS.some((s) => !items.some((i) => i.name === s.name)) && (
        <Btn variant="ghost" loading={busy} onClick={() => void putItems([...items, ...SUGGESTIONS.filter((s) => !items.some((i) => i.name === s.name))], "Sugestões adicionadas.")}>
          Adicionar fontes sugeridas
        </Btn>
      )}

      <Section title="Módulos conectados" action={<Link href="/gestao/modulos" className="text-sm underline">Banco de módulos</Link>}>
        {mine.map((c) => (
          <button key={str(c.id)} type="button" onClick={() => setConn(c)}
            className="flex w-full cursor-pointer justify-between gap-2 rounded-lg border border-border p-3 text-left text-sm hover:bg-muted">
            <span className="font-semibold">{str(c.alias) || str(c.module_name)}</span>
            <span className="text-muted-foreground">{str(c.status)} · {money(Number(c.monthly_cost) || 0)}/mês</span>
          </button>
        ))}
        <form className="flex gap-2" onSubmit={async (e) => {
          e.preventDefault();
          const m = modules.find((m) => str(m.id) === moduleId);
          if (!m) return;
          if (await putConnection({ infrastructure_id: infra.id, module_id: m.id, alias: str(m.name), provider: str(m.provider), layer: layerId, status: "configurando", monthly_cost: 0 }, {})) setModuleId("");
        }}>
          <Select placeholder="Conectar um módulo…" value={moduleId} onChange={(e) => setModuleId(e.target.value)}
            options={Object.fromEntries(modules.filter((m) => m.status !== "inativo").map((m) => [str(m.id), str(m.name)]))} />
          <Btn type="submit" loading={busy} disabled={!moduleId}>Conectar</Btn>
        </form>
      </Section>

      {editing && (
        <FieldsModal title={`${type?.label ?? "Item"}${editing.id ? "" : " · novo"}`} fields={fields} onClose={() => setEditing(null)}
          value={{ ...editing.attrs, name: editing.name, status: editing.status, description: editing.description, owner: editing.owner }}
          onSave={(v) => {
            // As demais chaves de attrs (inclusive as ligações) são mantidas.
            const attrs = { ...editing.attrs };
            for (const [k] of type?.fields ?? []) if (v[k] !== undefined) attrs[k] = str(v[k]);
            const next = { ...editing, ...Object.fromEntries(CORE.map((k) => [k, str(v[k])])), attrs } as Item;
            return putItems(editing.id ? items.map((i) => (i.id === editing.id ? next : i)) : [...items, next]);
          }}
          onDelete={editing.id ? () => putItems(items.filter((i) => i.id !== editing.id), "Item excluído.") : undefined} />
      )}
      {conn && (
        <FieldsModal title={`Conexão · ${str(conn.module_name)}`} fields={CONNECTION} value={conn} onClose={() => setConn(null)}
          onSave={(v) => putConnection(v, {})}
          onDelete={() => save(() => mutate("alinhamento:removeBusiness", { entity: "connection", id: conn.id }), "Módulo desconectado.")} />
      )}
    </>
  );
}
