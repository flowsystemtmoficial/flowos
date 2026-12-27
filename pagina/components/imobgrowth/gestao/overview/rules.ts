// Regras da Sala de Guerra: equilíbrio, funil e missão do momento. Só cálculo.
import type { BuMetrics } from "@/lib/imob-gestao/types";
import { PIPELINE, STATUS, STATUS_COLOR, type Status } from "../leads/rules";

const money = new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL" });
export const brl = (v: number) => money.format(v);
const MONTHS = ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"];
export const month = (ym: string) => `${MONTHS[Number(ym.slice(5, 7)) - 1] ?? ym}/${ym.slice(2, 4)}`;
export const plural = (n: number, one: string, many: string) => `${n} ${n === 1 ? one : many}`;

export type Kpis = BuMetrics["kpis"];

/** O que falta para o MRR pagar o custo mensal. `faltam` é null sem preço de referência. */
export function breakEven(k: Kpis, ticket: number | null | undefined) {
  const gap = Math.max(0, k.custoMensal - k.mrr);
  const pct = k.custoMensal > 0 ? Math.min(100, (k.mrr / k.custoMensal) * 100) : k.mrr > 0 ? 100 : 0;
  const faltam = gap === 0 ? 0 : ticket && ticket > 0 ? Math.ceil(gap / ticket) : null;
  return { gap, pct, faltam };
}

export type Step = { status: Status; label: string; color: string; count: number; rate: number | null };

/** Quem está numa etapa adiante já passou pelas anteriores. `gargalo` é a passagem mais fraca. */
export function funnelOf(leads: { status: Status }[]) {
  const counts: Partial<Record<Status, number>> = {};
  for (const l of leads) counts[l.status] = (counts[l.status] ?? 0) + 1;
  const reached = PIPELINE.map((_, i) => PIPELINE.slice(i).reduce((sum, s) => sum + (counts[s] ?? 0), 0));
  const steps: Step[] = PIPELINE.map((status, i) => ({
    status,
    label: i === 0 ? "Leads" : STATUS[status],
    color: STATUS_COLOR[status],
    count: reached[i],
    rate: i > 0 && reached[i - 1] > 0 ? Math.round((reached[i] / reached[i - 1]) * 100) : null,
  }));
  const gargalo = steps.reduce<Step | null>((worst, s) => (s.rate != null && (!worst || s.rate < worst.rate!) ? s : worst), null);
  return { counts, steps, gargalo };
}

export type Mission = { title: string; why: string; cta: string; href: string };

/** A jogada que mais aproxima dinheiro, na ordem: receber, converter, fechar, abordar, prospectar. */
export function missionOf(k: Kpis, counts: Partial<Record<Status, number>> | undefined): Mission {
  const clientes = "/gestao/clientes";
  const crm = "/gestao/prospeccao";
  if (k.inadimplentes > 0) {
    return { title: `Cobrar ${plural(k.inadimplentes, "cliente em atraso", "clientes em atraso")}`, why: "Dinheiro já vendido é o mais rápido de entrar.", cta: "Abrir clientes", href: clientes };
  }
  if (k.emTeste) {
    return { title: `Converter ${plural(k.emTeste, "piloto", "pilotos")} em pagante`, why: "Quem já usa o produto é a venda mais próxima.", cta: "Ver pilotos", href: clientes };
  }
  if (!counts) return { title: "Abrir o CRM", why: "Não deu para ler os leads agora.", cta: "Ir para os leads", href: crm };
  if (counts.demo) {
    return { title: `Fechar ${plural(counts.demo, "demo aberta", "demos abertas")}`, why: "A demo esfria rápido: peça o fechamento.", cta: "Ver demos", href: crm };
  }
  if (counts.interessado) {
    return { title: `Levar ${plural(counts.interessado, "interessado", "interessados")} para a demo`, why: "Interesse sem data marcada se perde.", cta: "Marcar demos", href: crm };
  }
  if (counts.novo) {
    return { title: `Abordar ${plural(counts.novo, "lead novo", "leads novos")}`, why: "Lead parado não vira cliente. Comece pelo de maior score.", cta: "Atacar a fila", href: crm };
  }
  return { title: "Encher o funil", why: "Não há lead novo para abordar. Varra um território.", cta: "Prospectar", href: crm };
}
