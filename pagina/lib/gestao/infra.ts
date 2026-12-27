"use client";

// Infraestrutura em 5 camadas: catálogo, inventário e ligações (mesmas chaves do app Flutter e de servidor/src/business/layers.js).
import { mutate } from "@/lib/imob-app/api";
import { useWorkspace } from "./business";
import { allNiches, list, str, type FieldDef, type Obj } from "./mapping";
import { useAln } from "./queries";
import { P } from "@/lib/gestao/product";

/** `checklist` segue a ordem de ITEM_TYPES: o n-ésimo tipo cobre o n-ésimo item. */
export const LAYERS = [
  { id: "dados", name: "Dados", purpose: "Base", principle: "Sem dado, a IA chuta.",
    checklist: ["Histórico de leads e vendas", "CRM e canais conectados", "Memória do negócio", "Dados do processo, não só do produto"] },
  { id: "inteligencia", name: "Inteligência", purpose: "Capacidade", principle: "O modelo é commodity. O contexto é o diferencial.",
    checklist: ["Agentes com papel definido", "Base de conhecimento da vertical", "Skills e prompts versionados", "Contexto do negócio"] },
  { id: "orquestracao", name: "Orquestração", purpose: "Execução", principle: "Transformar resposta em ação.",
    checklist: ["Fluxos, gatilhos e filas", "Integrações entre sistemas", "SOPs digitais", "Tratamento de erro", "Handoff para o humano"] },
  { id: "interface", name: "Interface", purpose: "Contato", principle: "Experiência, não tela. É onde o cliente sente a infraestrutura.",
    checklist: ["WhatsApp, e-mail e telefone", "CRM e painel do dono", "Site, LP e formulários", "Experiência do cliente"] },
  { id: "governanca", name: "Governança", purpose: "Confiança", principle: "Operar e provar o resultado.",
    checklist: ["KPIs e painel de resultado", "Logs e rastreabilidade", "Revisão humana no ponto crítico", "Segurança e LGPD", "Custo por execução sob controle"] },
];
export const layerName = (id: string) => LAYERS.find((l) => l.id === id)?.name ?? id;

export const PLAN_FIELDS: FieldDef[] = [
  ["status", "Estágio", { pendente: "Pendente", definida: "Definida", implantada: "Implantada", validada: "Validada" }],
  ["plan", "Plano da camada", "long"], ["owner", "Responsável"], ["evidence", "Evidência", "long"],
];
export const ITEM_STATUS: Record<string, string> = { planejado: "Planejado", ativo: "Ativo", pausado: "Pausado", descontinuado: "Descontinuado" };

const opts = (...values: string[]) => Object.fromEntries(values.map((v) => [v, v]));
const YES_NO = opts("Sim", "Não");
type ItemType = { id: string; label: string; fields: FieldDef[] };
const T = (id: string, label: string, ...fields: FieldDef[]): ItemType => ({ id, label, fields });

export const ITEM_TYPES: Record<string, ItemType[]> = {
  dados: [
    T("fonte", "Fonte de dados", ["origem", "Origem / sistema"], ["tipo_dado", "Tipo de dado"],
      ["frequencia", "Atualização", opts("Tempo real", "Diária", "Semanal", "Mensal", "Sob demanda", "Manual")], ["dado_pessoal", "Contém dado pessoal?", YES_NO],
      ["base_legal", "Base legal (LGPD)", opts("Execução de contrato", "Consentimento", "Legítimo interesse", "Obrigação legal", "Não se aplica")],
      ["retencao", "Retenção"], ["local", "Onde fica"]),
    T("integracao_crm", "Canal / CRM conectado", ["sistema", "Sistema"], ["como", "Como conecta", opts("API", "Webhook", "Importação", "Manual")], ["dado_pessoal", "Contém dado pessoal?", YES_NO]),
    T("memoria", "Memória do negócio", ["origem", "Tipo de memória", opts("Resumo do mercado", "Regra confirmada", "Observação")], ["conteudo", "O que guarda", "long"], ["evidencia", "Origem e evidência"], ["onde", "Onde fica"]),
    T("processo", "Dado de processo", ["evento", "Evento medido"], ["origem", "Origem"]),
  ],
  inteligencia: [
    T("agente", "Agente", ["papel", "Papel"], ["objetivo", "Objetivo", "long"], ["entradas", "Entradas (o que recebe)", "long"], ["saidas", "Saídas (o que entrega)", "long"],
      ["ferramentas", "Ferramentas / ações"], ["gatilho", "Quando roda (gatilho)"], ["handoff", "Quando passa para o humano"], ["modelo", "Modelo"]),
    T("conhecimento", "Base de conhecimento", ["conteudo", "Conteúdo", "long"], ["fonte", "Fonte"], ["atualizacao", "Atualização", opts("Contínua", "Semanal", "Mensal", "Manual")]),
    T("prompt", "Prompt / skill", ["versao", "Versão"], ["modelo", "Modelo"], ["objetivo", "Objetivo"], ["uso", "Onde é usado"], ["texto", "Texto do prompt", "long"]),
    T("contexto", "Contexto do negócio", ["conteudo", "Contexto", "long"]),
  ],
  orquestracao: [
    T("fluxo", "Fluxo / gatilho", ["gatilho", "Gatilho"], ["passos", "Passos", "long"], ["fila", "Fila / agendamento"], ["ferramenta", "Ferramenta"]),
    T("integracao", "Integração", ["origem", "Sistema de origem"], ["destino", "Sistema de destino"], ["como", "Como", opts("API", "Webhook", "Fila", "Arquivo", "Manual")]),
    T("sop", "SOP digital", ["passos", "Passo a passo", "long"]),
    T("erro", "Tratamento de erro", ["falha", "Falha prevista"], ["resposta", "O que acontece", "long"], ["alerta", "Quem é avisado"]),
    T("handoff", "Handoff para o humano", ["quando", "Quando acontece"], ["para", "Para quem"], ["sla", "Prazo de resposta"]),
  ],
  interface: [
    T("canal", "Canal de contato", ["tipo", "Tipo", opts("WhatsApp", "E-mail", "Telefone", "Instagram", "Outro")], ["publico", "Para quem"], ["ferramenta", "Ferramenta"], ["horario", "Horário"]),
    T("painel", "CRM / painel do dono", ["onde", "Onde acessa"], ["o_que_ve", "O que mostra", "long"]),
    T("site", "Site, LP ou formulário", ["url", "Endereço"], ["objetivo", "Objetivo"]),
    T("experiencia", "Experiência do cliente", ["momento", "Momento da jornada"], ["como_sente", "Como o cliente sente", "long"]),
  ],
  governanca: [
    T("kpi", "KPI", ["meta", "Meta"], ["frequencia", "Frequência", opts("Diária", "Semanal", "Mensal")], ["fonte", "Fonte do número"]),
    T("log", "Log / rastreabilidade", ["o_que", "O que é registrado"], ["onde", "Onde fica"], ["retencao", "Retenção"]),
    T("revisao", "Revisão humana", ["ponto", "Ponto crítico"], ["quem", "Quem revisa"]),
    T("seguranca", "Segurança / LGPD", ["controle", "Controle", "long"], ["risco", "Risco que cobre"]),
    T("custo", "Custo por execução", ["custo", "Custo (R$)"], ["unidade", "Por"], ["limite", "Limite mensal (R$)"]),
  ],
};

export type Item = { id?: string; type: string; name: string; description?: string; owner?: string; status: string; attrs?: Record<string, string> };

export function useInfra() {
  const ws = useWorkspace();
  const q = useAln<{ infrastructures?: Obj[]; connections?: Obj[]; modules?: Obj[]; tools?: Obj[] }>("listBusiness");
  const id = str(ws.data?.infra?.id);
  const infra = q.data?.infrastructures?.find((i) => str(i.id) === id);
  const niche = allNiches(ws.data?.market ?? null).find((n) => n.status === "foco");
  return {
    ws,
    q,
    infra,
    /** O que os prompts de IA precisam saber da infraestrutura. */
    ctx: { infraName: ws.data?.infra?.name || `${P.name}`, mechanism: ws.data?.infra?.mechanism ?? "", offer: ws.data?.infra?.offer_definition ?? "" },
    focusNiche: niche ? `${str(niche.name)}${str(niche.description) ? ` (${str(niche.description)})` : ""}` : "",
    tools: (q.data?.tools ?? []),
    connections: (q.data?.connections ?? []).filter((c) => str(c.infrastructure_id) === id),
    modules: (q.data?.modules ?? []).filter((m) => (str(m.product) || "imobgrowth") === P.key),
  };
}

export const layerOf = (infra: Obj, layer: string): Obj => ((infra.layers as Record<string, Obj> | undefined)?.[layer] ?? {});
export const itemsOf = (infra: Obj, layer: string) => list(layerOf(infra, layer).items) as unknown as Item[];

export const saveLayer = (infra: Obj, layer: string, data: { plan?: Obj; items?: Item[] }) =>
  mutate("alinhamento:saveBusinessInfraLayer", { id: infra.id, layer, ...data });

// ── Ligações: ficam em `attrs` dos itens ───────────────────────────────────

const OUT = ["liga", "liga2", "liga3"];
const IN = "recebe";
export const isModuleNode = (id: string) => id.startsWith("mod:");
/** `ai`: veio da importação por IA (4º campo da linha gravada). */
export type Link = { from: string; to: string; label: string; journey: string; ai?: boolean; auto?: boolean };
type Row = [string, string, string, number];

function rows(raw: string | undefined): Row[] {
  try {
    const parsed = JSON.parse(raw || "[]") as unknown;
    return Array.isArray(parsed) ? parsed.filter((e) => Array.isArray(e) && e.length).map((e) => [String(e[0]), String(e[1] ?? ""), String(e[2] ?? ""), e[3] === 1 ? 1 : 0]) : [];
  } catch {
    return [];
  }
}

/** Blocos JSON de até 1000 caracteres (limite do servidor por atributo). */
function pack(all: Row[], keys: string[], attrs: Record<string, string>, name: string) {
  const chunks: Row[][] = [];
  for (const row of all) {
    const last = chunks[chunks.length - 1];
    if (last && JSON.stringify([...last, row]).length <= 1000) last.push(row);
    else chunks.push([row]);
  }
  if (chunks.length > keys.length) throw new Error(`O item "${name}" passou do limite de ligações.`);
  const next = Object.fromEntries(Object.entries(attrs).filter(([k]) => !keys.includes(k)));
  chunks.forEach((c, i) => (next[keys[i]] = JSON.stringify(c)));
  return next;
}

export const linkAttrs = (attrs: Record<string, string>) => Object.fromEntries(Object.entries(attrs).filter(([k]) => OUT.includes(k) || k === IN));
export const userAttrs = (attrs: Record<string, string>) => Object.fromEntries(Object.entries(attrs).filter(([k]) => !OUT.includes(k) && k !== IN));

export const clipText = (s: string, max: number) => s.trim().replace(/\s+/g, " ").slice(0, max).trim();

/** Junta nomes de jornada ("a|b") sem repetir, até 60 caracteres. */
export function mergeJourneys(a: string, b: string) {
  const out: string[] = [];
  for (const t of `${a}|${b}`.split("|").map((j) => j.trim())) {
    if (!t || out.some((o) => o.toLowerCase() === t.toLowerCase())) continue;
    if ([...out, t].join("|").length > 60) break;
    out.push(t);
  }
  return out.join("|");
}

/** Regrava o conjunto inteiro de ligações; só as camadas que mudaram são salvas. */
export async function saveLinks(infra: Obj, links: Link[]) {
  const changes: [string, Item[]][] = [];
  // Monta tudo antes de gravar: se um item estourar o limite, nada é salvo pela metade.
  for (const layer of LAYERS) {
    let changed = false;
    const next = itemsOf(infra, layer.id).map((item) => {
      const row = (other: string, l: Link): Row => [other, l.label, l.journey, l.ai ? 1 : 0];
      const attrs = item.attrs ?? {};
      const out = pack(links.filter((l) => l.from === item.id).map((l) => row(l.to, l)), OUT, {}, item.name);
      const incoming = pack(links.filter((l) => l.to === item.id && isModuleNode(l.from)).map((l) => row(l.from, l)), [IN], {}, item.name);
      const mine = { ...out, ...incoming };
      const old = linkAttrs(attrs);
      if (Object.keys(old).length === Object.keys(mine).length && Object.entries(mine).every(([k, v]) => old[k] === v)) return item;
      changed = true;
      return { ...item, attrs: { ...userAttrs(attrs), ...mine } };
    });
    if (changed) changes.push([layer.id, next]);
  }
  for (const [layer, items] of changes) await saveLayer(infra, layer, { items });
}

/** Grava só o item que guarda a ligação: a origem (se for item) ou o destino (se a origem for módulo). */
export function changeLink(infra: Obj, link: Link, add: boolean) {
  const fromModule = isModuleNode(link.from);
  const owner = fromModule ? link.to : link.from;
  if (isModuleNode(owner)) throw new Error("Ligação entre dois módulos vem das capacidades deles, não é editável.");
  for (const layer of LAYERS) {
    const items = itemsOf(infra, layer.id);
    const item = items.find((i) => i.id === owner);
    if (!item) continue;
    const keys = fromModule ? [IN] : OUT;
    const other = fromModule ? link.from : link.to;
    const attrs = item.attrs ?? {};
    const kept = keys.flatMap((k) => rows(attrs[k])).filter((r) => r[0] !== other);
    if (add) kept.push([other, link.label.trim().slice(0, 40), link.journey.trim().slice(0, 60), 0]);
    const next = { ...item, attrs: pack(kept, keys, attrs, item.name) };
    return saveLayer(infra, layer.id, { items: items.map((i) => (i === item ? next : i)) });
  }
  throw new Error("Item da ligação não encontrado.");
}

export type Node = { id: string; layer: string; name: string; type: string; status: string; active: boolean; provides: string[]; needs: string[] };

const caps = (v: unknown) => (Array.isArray(v) ? v.map(String) : []);

export function buildGraph(infra: Obj, connections: Obj[]) {
  const nodes: Node[] = [];
  const raw: Link[] = [];
  for (const { id: layer } of LAYERS) {
    for (const item of itemsOf(infra, layer).filter((i) => i.status !== "descontinuado")) {
      const id = str(item.id);
      nodes.push({ id, layer, name: item.name, type: item.type, status: item.status, active: item.status === "ativo", provides: [], needs: [] });
      for (const key of OUT) for (const [to, label, journey, ai] of rows(item.attrs?.[key])) raw.push({ from: id, to, label, journey, ai: ai === 1 });
      for (const [from, label, journey, ai] of rows(item.attrs?.[IN])) raw.push({ from, to: id, label, journey, ai: ai === 1 });
    }
    for (const c of connections.filter((c) => str(c.layer) === layer)) {
      const active = c.status === "ativa" || c.status === "ativo";
      nodes.push({ id: `mod:${str(c.id)}`, layer, name: str(c.alias) || str(c.module_name) || "Módulo", type: "modulo", status: active ? "ativo" : "planejado", active, provides: caps(c.provides), needs: caps(c.needs) });
    }
  }
  const ids = new Set(nodes.map((n) => n.id));
  const links: Link[] = [];
  const has = (a: string, b: string) => links.some((l) => l.from === a && l.to === b);
  for (const l of raw) if (l.from !== l.to && ids.has(l.from) && ids.has(l.to) && !has(l.from, l.to)) links.push(l);
  // Módulos se ligam sozinhos quando um entrega o que o outro precisa.
  const modules = nodes.filter((n) => isModuleNode(n.id));
  for (const a of modules) {
    for (const b of modules) {
      const need = a !== b && b.needs.find((n) => a.provides.some((p) => p.toLowerCase() === n.toLowerCase()));
      if (need && !has(a.id, b.id)) links.push({ from: a.id, to: b.id, label: need, journey: "", auto: true });
    }
  }

  const state = (layer: string) => {
    const mine = nodes.filter((n) => n.layer === layer);
    return mine.some((n) => n.active) ? "viva" : mine.length ? "planejada" : "vazia";
  };
  const layerOfNode = (id: string) => nodes.find((n) => n.id === id)?.layer;
  const cycle = ([["dados", "inteligencia", "alimenta"], ["inteligencia", "orquestracao", "decide"], ["orquestracao", "interface", "entrega"], ["interface", "dados", "aprende"]] as const)
    .map(([a, b, verb]) => {
      const linked = links.some((l) => [a, b].includes(layerOfNode(l.from) as typeof a) && [a, b].includes(layerOfNode(l.to) as typeof a) && layerOfNode(l.from) !== layerOfNode(l.to));
      const flow = state(a) === "vazia" || state(b) === "vazia" ? "rompido" : state(a) === "viva" && state(b) === "viva" && linked ? "ok" : "parcial";
      return { a, b, verb, flow, linked };
    });
  const stopped = LAYERS.find((l) => state(l.id) !== "viva");
  const unlinked = cycle.find((c) => !c.linked);
  const bottleneck = stopped
    ? `${stopped.name} ${state(stopped.id) === "vazia" ? "está vazia. Cadastre o primeiro item." : "não tem nada ativo. Ative um item ou módulo."} ${stopped.principle}`
    : unlinked ? `Falta ligar ${layerName(unlinked.a)} a ${layerName(unlinked.b)} (${unlinked.verb}).` : "";
  return { nodes, links, cycle, state, bottleneck };
}
