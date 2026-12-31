// Contas da tela de Funcionalidades: situação de cada item, veredito, ordem da prova e exportação.
import { Check, CircleDashed, EyeOff, TriangleAlert } from "lucide-react";
import { obj, str, type Obj } from "@/lib/gestao/mapping";
import type { FeatureCatalog } from "@/lib/gestao/pdv-features";
import { AMBER, GREEN, RED } from "@/lib/gestao/product-insights";

export const STATUS = {
  funciona: { label: "Funciona", color: GREEN, icon: Check },
  problema: { label: "Com problema", color: RED, icon: TriangleAlert },
  nao_testado: { label: "Não testado", color: "#64748B", icon: CircleDashed },
  fora: { label: "Fora por enquanto", color: "#8B5CF6", icon: EyeOff },
} as const;
export type Status = keyof typeof STATUS;

export type Mark = { status: Status; nota: string; em: string; tarefa: boolean };
export type Changes = Record<string, Partial<Mark>>;
export type Get = (id: string) => Mark;

export type Item = { id: string; name: string; where: string; module: string; station: string; critical: boolean };

/** O catálogo pronto para a tela. */
export type Board = FeatureCatalog & { items: Item[] };

/** Junta os itens do catálogo, já na ordem da rota do turno. */
export const boardOf = (catalog: FeatureCatalog): Board => ({
  ...catalog,
  items: catalog.stations.flatMap((station) =>
    station.modules.flatMap((module) =>
      (catalog.modules.find((m) => m.name === module)?.features ?? []).map(([id, name, where]) => (
        { id, name, where, module, station: station.name, critical: catalog.critical.has(id) }
      )))),
});

/** O que está no ar: é o que conta, entra na prova e pode ser mostrado. */
export const visible = (items: Item[], get: Get) => items.filter((i) => get(i.id).status !== "fora");

/** Situação de um item que nunca foi marcado. */
const initial = (id: string, parked?: Set<string>): Status => (parked?.has(id) ? "fora" : "nao_testado");

export const read = (marks: Obj, id: string, parked?: Set<string>): Mark => {
  const m = obj(marks[id]);
  const saved = str(m.status);
  const status = Object.hasOwn(STATUS, saved) ? (saved as Status) : initial(id, parked);
  return { status, nota: str(m.nota), em: str(m.em), tarefa: m.tarefa === true };
};

/** Aplica um lote de mudanças. Item na situação inicial e sem observação sai do mapa. */
export function apply(marks: Obj, changes: Changes, parked?: Set<string>): Obj {
  const next: Obj = { ...marks };
  for (const [id, change] of Object.entries(changes)) {
    const before = read(marks, id, parked);
    const mark = { ...before, ...change };
    // A tarefa vale para o problema atual: se a situação mudar, um novo problema pode virar outra.
    if (mark.status !== before.status) mark.tarefa = false;
    if (mark.status === initial(id, parked) && !mark.nota) delete next[id];
    else next[id] = mark;
  }
  return next;
}

export function stats(all: Item[], get: Get) {
  const items = visible(all, get);
  const count = (status: Status, list: Item[] = items) => list.filter((i) => get(i.id).status === status).length;
  const critical = items.filter((i) => i.critical);
  const percent = (part: number, total: number) => (total ? Math.round((part / total) * 100) : 0);
  return {
    total: items.length,
    works: count("funciona"),
    broken: count("problema"),
    untested: count("nao_testado"),
    critical: critical.length,
    criticalWorks: count("funciona", critical),
    criticalBroken: count("problema", critical),
    criticalPercent: percent(count("funciona", critical), critical.length),
    coverage: percent(items.length - count("nao_testado"), items.length),
  };
}

export function verdict({ items, surface }: Board, get: Get) {
  const s = stats(items, get);
  const pending = s.critical - s.criticalWorks - s.criticalBroken;
  if (s.criticalBroken) return {
    color: RED, title: "Não venda ainda",
    detail: `${s.criticalBroken} ${s.criticalBroken === 1 ? "função essencial está quebrada" : "funções essenciais estão quebradas"}. Conserte antes de instalar em um restaurante.`,
  };
  if (pending) return {
    color: AMBER, title: "Ainda não dá para garantir",
    detail: `${pending === 1 ? "Falta provar 1 função essencial" : `Faltam ${pending} funções essenciais para provar`} antes de prometer o ${surface} a um cliente.`,
  };
  return { color: GREEN, title: "Pronto para vender", detail: "Tudo que sustenta uma venda real foi provado e funciona." };
}

/** Essenciais sem teste primeiro, depois o resto. Sem nada pendente, a prova revisa o que quebrou. */
export function proofQueue({ items }: Board, get: Get, station = ""): Item[] {
  const pool = visible(items, get).filter((i) => !station || i.station === station);
  const untested = pool.filter((i) => get(i.id).status === "nao_testado");
  if (untested.length) return [...untested.filter((i) => i.critical), ...untested.filter((i) => !i.critical)];
  const broken = pool.filter((i) => get(i.id).status === "problema");
  return broken.length ? broken : pool;
}

/** Onde o código de cada produto mora, para o prompt do Claude Code. */
const CODE: Record<FeatureCatalog["surface"], string> = {
  PDV: "grillflow-csharp/",
  App: "frontend/ (flavor grillflow, lib/main_grillflow.dart)",
  Painel: "pagina/app/app/ e pagina/components/restaurante/",
  Site: "pagina/app/(sites)/riva, pagina/app/(sites)/miraima e pagina/app/(sites)/crush-burger",
};

/** Pedido pronto para colar no Claude Code e conferir a funcionalidade no código. */
export function promptOf(surface: FeatureCatalog["surface"], item: Item, { status, nota }: Mark) {
  const broken = status === "problema";
  return [
    `Verifique no código se esta funcionalidade do ${surface} está correta.`,
    "",
    `Funcionalidade: ${item.name}`,
    `Onde fica: ${item.where}`,
    `Módulo: ${item.module}${item.critical ? " (essencial para vender)" : ""}`,
    `Código: ${CODE[surface]} e, se depender da API, servidor/src/routes/grill_routes.js`,
    ...(broken ? ["", `Marquei como "com problema" no teste.${nota ? ` O que vi: ${nota}` : ""} Ache a causa.`] : []),
    "",
    "Siga o fluxo da tela até o banco, procure falhas e casos de borda.",
    "Não altere nada ainda. Responda em português com:",
    "1. Veredito: funciona, problema ou não deu para confirmar pelo código",
    "2. Problemas encontrados, com arquivo e linha",
    "3. Passo a passo para eu testar na mão",
  ].join("\n");
}

const cell = (v: string) =>`"${(/^[=+\-@]/.test(v) ? `'${v}` : v).replace(/"/g, '""')}"`;

export function exportOf(items: Item[], get: Get) {
  const modules = [...new Set(items.map((i) => i.module))];
  const label = (i: Item) => STATUS[get(i.id).status].label;
  const body = modules.map((module) => `## ${module}\n\n${items.filter((i) => i.module === module).map((i) => {
    const { nota } = get(i.id);
    return `- [${label(i)}] ${i.name}${i.critical ? " (essencial)" : ""}${nota ? ` — ${nota}` : ""}`;
  }).join("\n")}`).join("\n\n");
  const csv = [["Módulo", "Funcionalidade", "Essencial", "Status", "Observação", "Testado em"], ...items.map((i) => {
    const { nota, em } = get(i.id);
    return [i.module, i.name, i.critical ? "sim" : "não", label(i), nota, em];
  })].map((row) => row.map(cell).join(";")).join("\r\n");
  return { body, csv };
}
