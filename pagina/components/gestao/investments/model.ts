// Tipos, consulta e contas de Investimentos e Estoque (mesma consulta `platform_inventory:overview`).
// A API devolve camelCase (`toConvex`), números NUMERIC como texto e datas como timestamp.
import { useQuery } from "@tanstack/react-query";
import { query } from "@/lib/imob-app/api";
import { toNumber } from "@/lib/gestao/business";
import { INFRA_KEY } from "@/lib/gestao/queries";
import { contribution, type Unit } from "../costs/model";

export type Item = {
  _id?: string; id?: string; nome?: string; unidade?: string; quantidadeAtual?: number | string; estoqueMinimo?: number | string;
  custoUnitario?: number | string; kitPorProduto?: number | string; fornecedor?: string; linkRecompra?: string; essencial?: boolean;
  observacoes?: string;
};
export type Investment = {
  _id?: string; id?: string; nome?: string; tipo?: string; quantidade?: number | string; custoUnitario?: number | string;
  valorTotal?: number | string; fornecedor?: string; itemNome?: string; dataCompra?: number | string; observacoes?: string; linkProduto?: string; platforms?: string[];
};
export type Overview = {
  items?: Item[]; investments?: Investment[];
  summary?: { totalInvestido?: number; valorEmEstoque?: number; custoUnitarioKit?: number; kitsDisponiveis?: number; itensCriticos?: number };
};

export const useInventory = () =>
  useQuery({
    queryKey: ["platform_inventory", INFRA_KEY],
    queryFn: () => query<Overview>("platform_inventory:overview", { platform: INFRA_KEY }),
    refetchInterval: 15_000,
  });

export const qty = (v: unknown) => toNumber(v).toLocaleString("pt-BR", { maximumFractionDigits: 2 });
export const openLink = (url: string) => window.open(/^https?:\/\//.test(url) ? url : `https://${url}`, "_blank", "noopener");

export const KINDS = {
  investimento: { label: "Equipamento", color: "#38BDF8" },
  compra: { label: "Material", color: "#34D399" },
  baixa: { label: "Baixa", color: "#FBBF24" },
} as const;
export type Kind = keyof typeof KINDS;
export const kindOf = (i: Investment): Kind => (i.tipo && i.tipo in KINDS ? (i.tipo as Kind) : "compra");

/** AAAA-MM-DD da compra. A coluna é DATE: ler em UTC não volta um dia. */
export const dayOf = (i: Investment) => (i.dataCompra ? new Date(i.dataCompra).toISOString().slice(0, 10) : "");

export function ageLabel(day: string) {
  if (!day) return "";
  const days = Math.round((Date.parse(new Date().toLocaleDateString("en-CA")) - Date.parse(day)) / 86_400_000);
  if (days < 0) return "agendada";
  if (days === 0) return "hoje";
  if (days === 1) return "ontem";
  if (days < 60) return `há ${days} dias`;
  return `há ${Math.floor(days / 30)} meses`;
}

/** A parte que cabe a esta infra (compra dividida entre várias). */
export const shareOf = (i: Investment) => toNumber(i.valorTotal) / (i.platforms?.length || 1);

export const spentOn = (list: Investment[], kind: Kind) =>
  list.filter((i) => kindOf(i) === kind).reduce((s, i) => s + shareOf(i), 0);

/** Últimos `count` meses, com o gasto de cada um e o acumulado (incluindo o que veio antes). */
export function monthlyFlow(list: Investment[], count = 6) {
  const now = new Date();
  const spending = list.filter((i) => kindOf(i) !== "baixa" && dayOf(i));
  return Array.from({ length: count }, (_, n) => {
    const date = new Date(now.getFullYear(), now.getMonth() - (count - 1 - n), 1);
    const key = date.toLocaleDateString("en-CA").slice(0, 7);
    const sum = (match: (month: string) => boolean) =>
      spending.filter((i) => match(dayOf(i).slice(0, 7))).reduce((s, i) => s + shareOf(i), 0);
    return {
      key,
      label: date.toLocaleDateString("pt-BR", { month: "short" }).replace(".", ""),
      value: sum((m) => m === key),
      total: sum((m) => m <= key),
    };
  });
}

/** Lucro do mês com `clients` pagantes e em quantos meses ele devolve o capital (setup por cliente fica de fora). */
export function payback(capital: number, fixed: number, clients: number, unit: Unit) {
  const profit = clients * contribution(unit) - fixed;
  return { profit, months: profit > 0 ? capital / profit : null };
}

/** Clientes para o capital voltar em `months` meses; null quando cada cliente não deixa nada. */
export function clientsFor(capital: number, fixed: number, months: number, unit: Unit) {
  const left = contribution(unit);
  return left > 0 ? Math.max(0, Math.ceil((fixed + capital / months) / left - 1e-9)) : null;
}

export const monthsLabel = (months: number) =>
  months < 1 ? "menos de 1 mês" : months > 120 ? "mais de 10 anos" : `${months.toLocaleString("pt-BR", { maximumFractionDigits: 1 })} ${months === 1 ? "mês" : "meses"}`;
