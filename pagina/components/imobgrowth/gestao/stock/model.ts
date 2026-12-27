// Contas do Estoque: capacidade de kits, gargalo, próxima compra e autonomia. Mesmas regras do servidor.
import { toNumber } from "@/lib/imob-gestao/business";
import { dayOf, kindOf, type Investment, type Item } from "../investments/model";

export const idOf = (i: Item) => String(i._id ?? i.id ?? "");
export const unitOf = (i: Item) => i.unidade || "un";

export const STATUS = {
  zero: { label: "Zerado", color: "#EF4444" },
  low: { label: "Repor", color: "#F59E0B" },
  ok: { label: "OK", color: "#10B981" },
} as const;

export const statusOf = (i: Item): keyof typeof STATUS => {
  const stock = toNumber(i.quantidadeAtual);
  if (stock <= 0) return "zero";
  return stock <= toNumber(i.estoqueMinimo) ? "low" : "ok";
};

export type Part = { item: Item; id: string; stock: number; perKit: number; unitCost: number; capacity: number };

/** Peças que entram no kit: essenciais com quantidade por kit. */
export const partsOf = (items: Item[]): Part[] =>
  items
    .filter((i) => i.essencial !== false && toNumber(i.kitPorProduto) > 0)
    .map((item) => {
      const stock = toNumber(item.quantidadeAtual);
      const perKit = toNumber(item.kitPorProduto);
      return { item, id: idOf(item), stock, perKit, unitCost: toNumber(item.custoUnitario), capacity: Math.floor(stock / perKit) };
    });

export const kitsOf = (parts: Part[]) => (parts.length ? Math.min(...parts.map((p) => p.capacity)) : 0);

/** O que falta comprar para montar `target` kits. Peça sem custo deixa o total parcial. */
export function shoppingFor(parts: Part[], target: number) {
  const lines = parts
    .map((part) => {
      const missing = Math.max(0, Math.ceil((target * part.perKit - part.stock) * 100 - 1e-6) / 100);
      return { ...part, missing, cost: missing * part.unitCost };
    })
    .filter((line) => line.missing > 0);
  return { lines, cost: lines.reduce((s, l) => s + l.cost, 0), partial: lines.some((l) => l.unitCost <= 0) };
}

/** Próxima jogada: levar o gargalo até a segunda menor capacidade (ou +10 kits se não houver). */
export function nextMove(parts: Part[]) {
  if (!parts.length) return null;
  const kits = kitsOf(parts);
  const above = parts.map((p) => p.capacity).filter((c) => c > kits);
  const target = above.length ? Math.min(...above) : kits + 10;
  return { kits, target, ...shoppingFor(parts, target) };
}

/** Ritmo de montagem dos últimos 90 dias (baixas de kit não apontam para um insumo). */
export function autonomy(investments: Investment[], kits: number) {
  const now = Date.now();
  const built = investments.filter(
    (i) => kindOf(i) === "baixa" && !i.itemNome && i.nome?.startsWith("Saída de ") && dayOf(i) && now - Date.parse(dayOf(i)) <= 90 * 86_400_000,
  );
  const total = built.reduce((s, i) => s + toNumber(i.quantidade), 0);
  if (total <= 0) return null;
  // Histórico curto não pode ser diluído em 3 meses; abaixo de 30 dias conta como 1 mês.
  const span = Math.max(30, (now - Math.min(...built.map((i) => Date.parse(dayOf(i))))) / 86_400_000);
  const perMonth = total / (span / 30);
  return { perMonth, months: kits / perMonth };
}
