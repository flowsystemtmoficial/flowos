// Contas da tela de Produto: prontidão para vender, próximas jogadas e leitura de preço.
import { strength } from "@/components/gestao/brand/model";
import { MANUALS } from "@/components/gestao/manuals/model";
import { essentials } from "@/components/gestao/offer/model";
import { list, obj, str, type FieldDef, type Obj } from "./mapping";
import {
  FEATURE_FIELDS, GAP_FIELDS, PLAYER_FIELDS, REQUIREMENT_FIELDS, STEP_FIELDS, type Product,
} from "./prompts/product-map";

export const GREEN = "#10B981";
export const AMBER = "#F59E0B";
export const RED = "#EF4444";
const VIOLET = "#8B5CF6";
const SLATE = "#64748B";

export type ListKey = "como_funciona" | "funcionalidades" | "requisitos" | "mercado" | "lacunas";
export type View = "arsenal" | "jornada" | "batalha" | "ataque";
/** `index` igual ao tamanho da lista = item novo, iniciado com `preset`. */
export type Target = { key: ListKey; index: number; preset?: Obj };

export const BLOCKS: Record<ListKey, { title: string; view: View; fields: FieldDef[] }> = {
  funcionalidades: { title: "Funcionalidade", view: "arsenal", fields: FEATURE_FIELDS },
  como_funciona: { title: "Passo da jornada", view: "jornada", fields: STEP_FIELDS },
  requisitos: { title: "Requisito", view: "jornada", fields: REQUIREMENT_FIELDS },
  mercado: { title: "Concorrente", view: "batalha", fields: PLAYER_FIELDS },
  lacunas: { title: "Lacuna", view: "ataque", fields: GAP_FIELDS },
};

/** Rótulos de um campo de escolha, na ordem em que aparecem no editor. */
export const options = (fields: FieldDef[], key: string): Record<string, string> => {
  const kind = fields.find(([k]) => k === key)?.[2];
  return typeof kind === "object" ? kind : {};
};

export const nextStatus = (status: unknown) => (status === "sim" ? "nao" : status === "parcial" ? "sim" : "parcial");

/** Percentual pronto: `sim` vale 1 e `parcial` vale meio. `null` quando não há o que medir. */
export function score(rows: Obj[]): number | null {
  if (!rows.length) return null;
  const done = rows.reduce((s, r) => s + (r.situacao === "sim" ? 1 : r.situacao === "parcial" ? 0.5 : 0), 0);
  return Math.round((done / rows.length) * 100);
}

export const byPriority = (product: Product, priority: string) => list(product.funcionalidades).filter((f) => f.prioridade === priority);

export const readiness = (product: Product) => score(byPriority(product, "essencial"));

export const readinessColor = (value: number | null) => (value === null ? SLATE : value >= 80 ? GREEN : value >= 50 ? AMBER : RED);

export function verdict(product: Product) {
  const essentials = byPriority(product, "essencial");
  if (!essentials.length) return "Marque o que é essencial para medir se dá para vender.";
  const missing = essentials.filter((f) => f.situacao !== "sim").length;
  if (!missing) return "Essenciais completos. Hora de vender pelos diferenciais.";
  return `${missing === 1 ? "Falta 1 essencial" : `Faltam ${missing} essenciais`} para brigar de igual para igual.`;
}

export type Pillar = "produto" | "oferta" | "marca" | "manuais";

const writtenManuals = (product: Product) => MANUALS.filter(([k]) => str(obj(product.manuais)[k])).length;

/** Percentual de cada pilar da oferta completa; `null` é pilar vazio. */
export function pillarScores(product: Product): Record<Pillar, number | null> {
  const gaps = product.oferta ? essentials(obj(product.oferta)) : [];
  const brand = product.marca ? obj(product.marca) : undefined;
  const written = writtenManuals(product);
  return {
    produto: readiness(product),
    oferta: gaps.length ? Math.round((gaps.filter((g) => g.done).length / gaps.length) * 100) : null,
    marca: brand ? strength(brand, str(brand.logo_url)).percent : null,
    manuais: written ? Math.round((written / MANUALS.length) * 100) : null,
  };
}

export type Play = { key: string; title: string; detail: string; color: string; pillar: Pillar; view?: View; target?: Target };

/** O que fazer agora, do mais urgente para o menos. */
export function plays(product: Product): Play[] {
  const out: (Play & { rank: number })[] = [];
  const add = (rank: number, key: ListKey, color: string, title: (row: Obj) => string, detail: (row: Obj) => string, match: (row: Obj) => boolean) => {
    list(product[key]).forEach((row, index) => {
      if (!match(row)) return;
      out.push({ rank, key: `${key}:${index}:${color}`, title: title(row), detail: detail(row), color, pillar: "produto", view: BLOCKS[key].view, target: { key, index } });
    });
  };
  add(0, "requisitos", RED, (r) => `Cumprir: ${str(r.nome)}`, (r) => str(r.detalhe) || "Exigência fiscal ou legal",
    (r) => r.tipo === "legal" && r.situacao !== "sim");
  add(2, "funcionalidades", RED, (f) => `Construir: ${str(f.nome)}`, (f) => str(f.dor) || "Essencial que ainda não temos",
    (f) => f.prioridade === "essencial" && f.situacao !== "sim" && f.situacao !== "parcial");
  add(3, "funcionalidades", AMBER, (f) => `Terminar: ${str(f.nome)}`, (f) => str(f.dor) || "Essencial pela metade",
    (f) => f.prioridade === "essencial" && f.situacao === "parcial");
  add(6, "lacunas", VIOLET, (g) => `Atacar: ${str(g.titulo)}`, (g) => str(g.detalhe) || "Brecha de alto impacto",
    (g) => g.impacto === "alto");

  const next = (rank: number, pillar: Pillar, title: string, detail: string, color: string) =>
    out.push({ rank, key: `pilar:${pillar}`, title, detail, color, pillar });
  const missing = product.oferta ? essentials(obj(product.oferta)).find((g) => !g.done) : undefined;
  if (!product.oferta) next(1, "oferta", "Montar a oferta", "Sem promessa e preço não há o que vender", RED);
  else if (missing) next(1, "oferta", `Oferta: ${missing.label}`, "Próximo passo da oferta", AMBER);
  if (!product.marca) next(4, "marca", "Definir a marca", "Como este produto fala com o cliente", SLATE);
  const written = writtenManuals(product);
  if (written < MANUALS.length) next(5, "manuais", "Escrever os manuais", `${written} de ${MANUALS.length} prontos`, SLATE);

  const empty: [ListKey, string, string][] = [
    ["funcionalidades", "Listar as funcionalidades", "Sem elas não há como medir a prontidão"],
    ["mercado", "Mapear quem vende", "Preço, força e reclamações de cada concorrente"],
    ["como_funciona", "Desenhar a jornada de uso", "Onde o cliente trava é onde se ganha"],
    ["requisitos", "Levantar os requisitos", "Integrações, equipamentos e obrigações"],
    ["lacunas", "Achar as brechas", "O que ninguém resolve bem"],
  ];
  for (const [key, title, detail] of empty) {
    if (!list(product[key]).length) {
      out.push({ rank: 7, key: `vazio:${key}`, title, detail, color: SLATE, pillar: "produto", view: BLOCKS[key].view, target: { key, index: 0 } });
    }
  }
  return out.sort((a, b) => a.rank - b.rank);
}

/** Menor valor citado num texto de preço livre ("R$ 99,90/mês, R$ 1.200"). */
export function price(text: unknown): number | null {
  const raw = str(text);
  let found = [...raw.matchAll(/R\$\s*(\d[\d.]*(?:,\d{1,2})?)/g)].map((m) => m[1]);
  if (!found.length) found = raw.match(/^\d[\d.]*(?:,\d{1,2})?/) ?? [];
  const values = found
    .map((v) => Number(v.includes(",") || !/\.\d{2}$/.test(v) ? v.replace(/\./g, "").replace(",", ".") : v))
    .filter((v) => Number.isFinite(v) && v > 0);
  return values.length ? Math.min(...values) : null;
}
