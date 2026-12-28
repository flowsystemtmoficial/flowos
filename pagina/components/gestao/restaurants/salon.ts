// Regras do Salão de comando: temperatura, cadeiras, jogadas e metas. Sem React.
import { money, whatsappUrl } from "@/lib/gestao/tenants";
import type { Restaurant } from "./data";

export type Temperature = "quente" | "morno" | "frio";

export const TEMPERATURES: Record<Temperature, { label: string; icon: string; color: string; hint: string; empty: string }> = {
  quente: { label: "Quentes", icon: "🔥", color: "#F97316", hint: "venderam há até 2 dias", empty: "Nenhuma mesa pegando fogo ainda." },
  morno: { label: "Mornas", icon: "♨️", color: "#FBBF24", hint: "3 a 6 dias sem vender", empty: "Nenhuma mesa esfriando." },
  frio: { label: "Frias", icon: "❄️", color: "#38BDF8", hint: "7 dias ou mais sem vender", empty: "Nenhuma mesa fria. Salão aquecido." },
};

const PRICE_FALLBACK = 70;
const DAY_MS = 86_400_000;
const MILESTONES = [500, 1_000, 2_500, 5_000, 10_000, 25_000, 50_000, 100_000];

const startOfDay = (d: Date) => new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();

/** Dias de calendário desde a data (negativo = no futuro). `null` sem data. */
export const daysSince = (value?: string | null, now = new Date()) =>
  value ? Math.round((startOfDay(now) - startOfDay(new Date(value))) / DAY_MS) : null;

export const temperature = (r: Restaurant): Temperature => {
  const idle = daysSince(r.ultimaVenda);
  if (r.suspenso || idle === null || idle >= 7) return "frio";
  return idle <= 2 ? "quente" : "morno";
};

export const isPaying = (r: Restaurant) => r.pagamento === "em_dia" && !r.suspenso;

/** As 4 cadeiras da mesa. */
export const seats = (r: Restaurant): [string, boolean][] => {
  const idle = daysSince(r.ultimaVenda);
  return [
    ["Cardápio montado", (r.itensCardapioAtivos ?? 0) > 0],
    ["Primeira venda", !!r.ultimaVenda || !!r.vendas30d],
    ["Vendeu nos últimos 7 dias", idle !== null && idle < 7],
    ["Pagando em dia", isPaying(r)],
  ];
};

export const idleLabel = (r: Restaurant) => {
  const idle = daysSince(r.ultimaVenda);
  if (idle === null) return "Sem vendas nos últimos 30 dias";
  if (idle <= 0) return "Vendeu hoje";
  if (idle === 1) return "Vendeu ontem";
  return `Há ${idle} dias sem vender`;
};

/** Variação percentual sobre o período anterior. `null` sem base de comparação. */
export const variation = (now: number, before?: number) => (before ? Math.round(((now - before) / before) * 100) : null);

export type Play = { key: string; rank: number; title: string; detail: string; color: string; value: number; whatsapp: string | null };

export function plays(r: Restaurant): Play[] {
  if (r.suspenso) return [];
  const value = r.mensalidade ?? 0;
  const idle = daysSince(r.ultimaVenda);
  const trialLeft = r.pagamento === "teste" ? -(daysSince(r.acessoAte) ?? -99) : null;
  const drop = variation(r.receita30d ?? 0, r.receitaAnterior30d);
  const phone = whatsappUrl(r.whatsapp);
  const out: Play[] = [];
  const add = (key: string, rank: number, color: string, title: string, detail: string, message: string) =>
    out.push({ key, rank, color, title, detail, value, whatsapp: phone && `${phone}?text=${encodeURIComponent(message)}` });
  const hi = `Olá! Aqui é do ChefGrowth, sobre o ${r.nome}.`;

  if (r.pagamento === "atrasado")
    add("cobrar", 1, "#EF4444", "Cobrar a mensalidade", `${money(value)} em atraso`,
      `${hi} A mensalidade está em aberto. Posso te mandar o PIX para regularizar?`);
  if (isPaying(r) && (idle === null || idle >= 7))
    add("resgatar", 2, "#38BDF8", "Resgatar antes de cancelar", idleLabel(r),
      `${hi} Notei que faz uns dias sem vendas no sistema. Está tudo certo por aí? Posso ajudar em algo?`);
  if (trialLeft !== null && trialLeft <= 3)
    add("fechar", 3, "#A78BFA", "Fechar o plano", trialLeft <= 0 ? "Teste termina hoje" : `Teste termina em ${trialLeft} ${trialLeft === 1 ? "dia" : "dias"}`,
      `${hi} Seu período de teste está terminando. Vamos garantir seu plano?`);
  if (r.pagamento === "expirado")
    add("recuperar", 4, "#94A3B8", "Recuperar o teste vencido", "Acesso encerrado sem pagamento",
      `${hi} Seu teste acabou. O que faltou para seguir com a gente?`);
  if (!r.itensCardapioAtivos || (!r.ultimaVenda && !isPaying(r)))
    add("implantar", 5, "#F59E0B", "Implantar de verdade", !r.itensCardapioAtivos ? "Cardápio vazio" : "Ainda sem primeira venda",
      `${hi} Quer ajuda para montar o cardápio e fazer a primeira venda? Faço junto com você.`);
  if (drop !== null && drop <= -30 && idle !== null && idle < 7)
    add("queda", 6, "#FB923C", "Ligar antes de perder", `Vendas caíram ${Math.abs(drop)}% em 30 dias`,
      `${hi} Vi que o movimento caiu um pouco. Quero entender como posso ajudar.`);
  if (r.plano !== "GrillOsPlan.allAccess" && (r.vendas30d ?? 0) >= 100)
    add("premium", 7, "#10B981", "Oferecer o Premium", `${r.vendas30d} vendas em 30 dias`,
      `${hi} Seu movimento está ótimo! Quero te mostrar o que o plano Premium libera.`);

  return out.sort((a, b) => a.rank - b.rank);
}

export function summary(all: Restaurant[]) {
  const paying = all.filter(isPaying);
  const sum = (list: Restaurant[], pick: (r: Restaurant) => number | undefined) => list.reduce((s, r) => s + (pick(r) ?? 0), 0);
  const mrr = sum(paying, (r) => r.mensalidade);
  const average = paying.length && mrr ? mrr / paying.length : PRICE_FALLBACK;
  const goal = MILESTONES.find((m) => m > mrr) ?? Math.ceil((mrr + 1) / 100_000) * 100_000;
  const revenue = sum(all, (r) => r.receita30d);
  const sales = sum(all, (r) => r.vendas30d);
  return {
    mrr,
    goal,
    missing: Math.ceil((goal - mrr) / average),
    average,
    paying: paying.length,
    total: all.length,
    revenue,
    revenueChange: variation(revenue, sum(all, (r) => r.receitaAnterior30d)),
    ticket: sales ? revenue / sales : 0,
    atRisk: sum(all.filter((r) => !r.suspenso && (r.pagamento === "atrasado" || (isPaying(r) && temperature(r) === "frio"))), (r) => r.mensalidade),
  };
}
