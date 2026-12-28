// Mesa de Comando: leituras do mapeamento (passos, datas, atraso e próxima jogada).
import type { Market } from "@/lib/gestao/business";
import { allNiches, competitorMap, list, marketMap, obj, str, texts, verdictOf, type Obj } from "@/lib/gestao/mapping";
import { VERDICTS } from "@/lib/gestao/prompts/mapping";

export type Step = { done: boolean; title: string; href: string; text: string; todo: string };
export type Move = { title: string; detail: string; href: string };

/** Âncora do veredito na própria tela. */
export const VERDICT_ID = "veredito";

/** Linhas de um campo que pode vir como texto ou lista. */
export const lines = (v: unknown) =>
  Array.isArray(v) ? texts(v) : str(v).split("\n").map((l) => l.trim()).filter(Boolean);

function parseDate(v: unknown) {
  const s = str(v);
  if (!s) return null;
  const br = /^(\d{2})\/(\d{2})\/(\d{4})$/.exec(s);
  const d = br ? new Date(+br[3], +br[2] - 1, +br[1]) : new Date(s);
  return Number.isNaN(d.getTime()) ? null : d;
}

export function readOverview(market: Market, persona: Obj | undefined) {
  const details = market.details ?? {};
  const map = marketMap(details);
  const competitorData = competitorMap(details);
  const competitors = list(competitorData.concorrentes);
  const features = list(competitorData.funcionalidades);
  const focus = allNiches(market).find((n) => n.status === "foco");
  const pains = list(obj(focus?.pain_map).pains);
  const verdict = verdictOf(details, focus);
  const hasMarket = !!(str(map.resumo) || str(map.tese_uma_linha) || list(map.segmentos).length);

  const steps: Step[] = [
    {
      done: hasMarket, title: "Mercado", href: "/gestao/mercado",
      text: list(map.segmentos).length ? `${list(map.segmentos).length} territórios` : "Terreno mapeado",
      todo: "Medir o tamanho e os segmentos",
    },
    {
      done: !!competitors.length, title: "Concorrentes", href: "/gestao/concorrentes",
      text: `${competitors.length} ${competitors.length === 1 ? "rival" : "rivais"} no radar`,
      todo: "Achar onde eles deixam brecha",
    },
    { done: !!focus, title: "Nicho em foco", href: "/gestao/nichos", text: str(focus?.name), todo: "Escolher o nicho em foco" },
    {
      done: !!pains.length, title: "Dores", href: "/gestao/dores",
      text: `${pains.length} ${pains.length === 1 ? "dor mapeada" : "dores mapeadas"}`,
      todo: "Mapear as dores do nicho",
    },
    { done: !!persona, title: "Persona", href: "/gestao/personas", text: str(persona?.name), todo: "Definir quem compra" },
  ];

  const dates = [
    hasMarket ? parseDate(map.atualizado_em) : null,
    competitors.length ? parseDate(competitorData.atualizado_em) : null,
    parseDate(focus?.last_mapped_at),
    parseDate(persona?.updated_at ?? persona?.updatedAt),
  ].filter((d): d is Date => !!d);
  const last = dates.length ? new Date(Math.max(...dates.map((d) => d.getTime()))) : null;
  const due = last && new Date(last.getFullYear(), last.getMonth() + 6, last.getDate());
  const overdue = !!due && due.getTime() <= new Date().setHours(23, 59, 59);

  // Uma jogada só: preencher o que falta, revisar o que venceu, decidir e então executar.
  const gap = steps.find((s) => !s.done);
  const nextStep = texts(verdict.proximos_passos)[0];
  const decided = !!VERDICTS[str(verdict.veredito)];
  const move: Move = gap
    ? { title: gap.todo, detail: `Falta o bloco ${gap.title} para o dossiê ficar completo.`, href: gap.href }
    : overdue
      ? { title: "Revisar o mapeamento", detail: `Venceu em ${due!.toLocaleDateString("pt-BR")}.`, href: "/gestao/mercado" }
      : !decided
        ? { title: "Pedir o veredito", detail: "O dossiê está completo: decida se entra, testa antes ou não entra.", href: `#${VERDICT_ID}` }
        : { title: nextStep || "Executar o veredito", detail: "Primeiro passo do plano de 30 dias.", href: `#${VERDICT_ID}` };

  return { map, competitors, features, focus, pains, verdict, steps, last, due, overdue, move };
}

export type Overview = ReturnType<typeof readOverview>;
