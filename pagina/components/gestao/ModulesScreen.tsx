"use client";

// Banco de módulos do ImobGrowth.
import { useState } from "react";
import { toast } from "sonner";
import { mutate, uploadImage } from "@/lib/imob-app/api";
import { LAYERS, layerName, useInfra } from "@/lib/gestao/infra";
import { str, texts, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { toMarkdown } from "@/lib/gestao/ai";
import { modulesPrompt, parseModules } from "@/lib/gestao/prompts/infra";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card, Page, QueryState, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { AiButton, ExportButton } from "./AiTools";
import { FieldsModal, useSave } from "./mapping-parts";
import { ModuleToolsModal, ToolCatalog } from "./ToolCatalog";
import { P } from "@/lib/gestao/product";

const FIELDS: FieldDef[] = [
  ["name", "Nome"],
  ["kind", "Tipo", { atendimento: "Atendimento", ia: "IA", automacao: "Automação", dados: "Dados", observabilidade: "Observabilidade", outro: "Outro" }],
  ["layer", "Camada", Object.fromEntries(LAYERS.map((l) => [l.id, l.name]))],
  ["description", "Descrição", "long"], ["provider", "Ferramenta / provedor"], ["version", "Versão"],
  ["deliverables", "Entregáveis", "lines"], ["provides", "Entrega (capacidades, ex.: canal.mensagens)", "lines"], ["needs", "Precisa de (capacidades)", "lines"],
  ["status", "Status", { ativo: "Ativo", inativo: "Inativo" }],
];

export function ModulesScreen() {
  const { q, modules, connections, tools, ctx, focusNiche } = useInfra();
  const { busy, save } = useSave();
  const [search, setSearch] = useState("");
  const [layer, setLayer] = useState("");
  const [editing, setEditing] = useState<Obj | null>(null);
  const [linking, setLinking] = useState<Obj | null>(null);
  const shown = modules.filter((m) => (!layer || str(m.layer) === layer) &&
    [m.name, m.provider, m.description, ...texts(m.deliverables)].join(" ").toLowerCase().includes(search.toLowerCase()));

  // `tools` fica de fora: enviar a lista regravaria os vínculos de ferramentas do módulo.
  const store = (record: Obj) => {
    const rest = { ...record };
    delete rest.tools;
    return save(() => mutate("alinhamento:saveBusiness", { ...rest, entity: "module", product: P.key }));
  };
  const cover = async (module: Obj, file: File | undefined) => {
    if (!file) return;
    try {
      await store({ ...module, cover_url: await uploadImage(file) });
    } catch (e) {
      toast.error((e as Error).message);
    }
  };
  const importModules = async (text: string) => {
    const result = parseModules(text, modules.map((m) => str(m.name)));
    for (const m of result.modules) await mutate("alinhamento:saveBusiness", { ...m, entity: "module", product: P.key });
    return `${result.modules.length} módulo(s) adicionado(s)${result.skipped ? `, ${result.skipped} já existiam` : ""}.`;
  };
  const exported = {
    modulos: modules.map((m) => ({
      nome: str(m.name), camada: str(m.layer), tipo: str(m.kind), descricao: str(m.description), provedor: str(m.provider), versao: str(m.version),
      entregaveis: texts(m.deliverables), entrega: texts(m.provides), precisa: texts(m.needs),
    })),
  };

  const remove = async (m: Obj) => {
    const used = Number(m.usage_count) || connections.filter((c) => c.module_id === m.id).length;
    const warning = used
      ? `O módulo "${str(m.name)}" está conectado a ${used} infraestrutura(s). Excluir também desconecta e apaga as configurações dessas conexões. Não dá para desfazer.`
      : `Excluir o módulo "${str(m.name)}" do banco?`;
    if (window.confirm(warning)) await save(() => mutate("alinhamento:removeBusiness", { entity: "module", id: m.id, ...(used ? { force: true } : {}) }), "Módulo excluído.");
  };

  return (
    <Page title="Banco de módulos" subtitle={`Peças reutilizáveis que o ${P.name} entrega aos clientes`}
      actions={
        <div className="flex flex-wrap gap-2">
          <AiButton title="Prompt do banco de módulos" onImport={importModules} prompt={() => modulesPrompt({ ...ctx, focusNiche, modules })} />
          <ExportButton title={`${ctx.infraName} · Banco de Módulos`} name={`${ctx.infraName}_modulos`} json={exported}
            body={modules.length ? toMarkdown(exported) : ""} />
          <Btn onClick={() => setEditing({ kind: "outro", status: "ativo", version: "1" })}>Novo módulo</Btn>
        </div>
      }>
      <div className="flex flex-wrap gap-2">
        <input className={`${inputClass} flex-1`} placeholder="Buscar módulo, entregável ou ferramenta" aria-label="Buscar" value={search} onChange={(e) => setSearch(e.target.value)} />
        <Select placeholder="Todas as camadas" options={Object.fromEntries(LAYERS.map((l) => [l.id, l.name]))} value={layer} onChange={(e) => setLayer(e.target.value)} />
      </div>
      <QueryState q={q} />
      {q.data && !shown.length && <p className="text-sm text-muted-foreground">Nenhum módulo.</p>}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {shown.map((m) => (
          <Card key={str(m.id)} className={`space-y-2 text-sm ${m.status === "inativo" ? "opacity-60" : ""}`}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            {!!str(m.cover_url) && <img src={str(m.cover_url)} alt="" className="h-32 w-full rounded-lg object-cover" />}
            <p className="font-semibold">{str(m.name)}</p>
            <p className="text-xs text-muted-foreground">
              {layerName(str(m.layer))} · {str(m.provider)} · v{str(m.version)} · {money(Number(m.total_tool_cost) || 0)}/mês
            </p>
            <p className="line-clamp-3 text-muted-foreground">{str(m.description)}</p>
            <ul className="list-disc pl-5">{texts(m.deliverables).slice(0, 4).map((d) => <li key={d}>{d}</li>)}</ul>
            <div className="flex flex-wrap items-center gap-2">
              <Btn variant="ghost" onClick={() => setEditing(m)}>Editar</Btn>
              <Btn variant="ghost" onClick={() => setLinking(m)}>Ferramentas ({Array.isArray(m.tools) ? m.tools.length : 0})</Btn>
              <Btn variant="danger" disabled={busy} onClick={() => void remove(m)}>Excluir</Btn>
              <label className="cursor-pointer text-xs underline">
                Trocar capa
                <input type="file" accept="image/*" className="sr-only" disabled={busy} onChange={(e) => { void cover(m, e.target.files?.[0]); e.target.value = ""; }} />
              </label>
            </div>
          </Card>
        ))}
      </div>
      {q.data && <ToolCatalog tools={tools} />}
      {linking && <ModuleToolsModal module={linking} tools={tools} onClose={() => setLinking(null)} />}
      {editing && <FieldsModal title={editing.id ? "Editar módulo" : "Novo módulo"} fields={FIELDS} value={editing} onSave={store} onClose={() => setEditing(null)} />}
    </Page>
  );
}
