// Mapa de Guerra: as 5 frentes do posicionamento, a patente, a declaração e a revisão.
import { toMarkdown } from "@/lib/gestao/ai";
import { obj, str, type Obj } from "@/lib/gestao/mapping";
import { offerSheet, sheetPrice, type usePositioning } from "@/lib/gestao/positioning";
import { OFFER_TEST } from "@/lib/gestao/prompts/positioning";
import { BRAND, labelOf, strength } from "../brand/model";
import { MANUALS } from "../manuals/model";
import { essentials } from "../offer/model";

type Data = ReturnType<typeof usePositioning>;

export type FrontKey = "alvo" | "marca" | "oferta" | "prova" | "manuais";
export type Gap = { label: string; href: string; front: string };
export type Front = { key: FrontKey; name: string; question: string; percent: number; href: string; gaps: Gap[] };

/** Abaixo disto a oferta ainda não está pronta para escalar (mesma régua da Sala da Oferta). */
const PROOF_GOAL = 16;

const ratio = (done: number, total: number) => (total ? Math.round((done / total) * 100) : 0);

export function proofScore(offer: Obj | undefined) {
  const checks = obj(obj(obj(offer?.one_sentence_offer).ai_first).checklist);
  return { validated: OFFER_TEST.filter((q) => checks[q] === true).length, total: OFFER_TEST.length };
}

/** Na ordem em que a posição se constrói: alvo, marca, oferta, prova e manuais. */
export function fronts({ niche, audience, brand, manual, offers }: Data, logo: string): Front[] {
  const offer = offers[0];
  const one = obj(offer?.one_sentence_offer);
  const front = (key: FrontKey, name: string, question: string, percent: number, href: string, todo: [boolean, string, string?][]): Front => ({
    key, name, question, percent, href,
    gaps: todo.filter(([done]) => !done).map(([, label, to]) => ({ label, href: to ?? href, front: name })),
  });

  const target: [boolean, string, string][] = [
    [!!niche, "Escolher o nicho em foco", "/gestao/nichos"],
    [!!audience.persona, "Desenhar a persona", "/gestao/personas"],
    [!!str(one.target), "Dizer para quem é a oferta", "/gestao/oferta"],
    [!!str(one.problem), "Nomear o problema que dói", "/gestao/oferta"],
  ];

  const mark = strength(brand, logo);
  const key = ["master_message", "voice_tone"];
  const rest = mark.missing.filter((k) => !key.includes(k));
  const brandTodo: [boolean, string][] = [
    ...key.map((k): [boolean, string] => [!mark.missing.includes(k), `Definir na marca: ${labelOf(k).toLowerCase()}`]),
    [!rest.length, `Completar a marca (${rest.length} de ${BRAND.length} campos)`],
    [!!logo, "Enviar o logo"],
  ];

  const sheetGaps = offer ? essentials(offer) : [];
  // Público e problema já são cobrados na frente Alvo: não repetir na lista de pendências.
  const offerTodo: [boolean, string][] = offer
    ? sheetGaps.map((g) => [g.done || g.key === "target" || g.key === "problem", g.label])
    : [[false, "Criar a oferta"]];

  const { validated, total } = proofScore(offer);
  const manuals: [boolean, string][] = MANUALS.map(([k, title]) => [!!str(manual?.[k]), `Escrever: ${title.toLowerCase()}`]);

  return [
    front("alvo", "Alvo", "Sabemos quem atacar?", ratio(target.filter(([d]) => d).length, target.length), "/gestao/nichos", target),
    front("marca", "Marca", "Somos reconhecíveis?", mark.percent, "/gestao/marca", brandTodo),
    front("oferta", "Oferta", "É difícil dizer não?", ratio(sheetGaps.filter((g) => g.done).length, sheetGaps.length), "/gestao/oferta", offerTodo),
    front("prova", "Prova", "Aguenta o mercado?", ratio(validated, total), "/gestao/oferta",
      [[validated >= PROOF_GOAL, `Passar na prova de fogo (${validated} de ${total}, mínimo ${PROOF_GOAL})`]]),
    front("manuais", "Manuais", "O time executa igual?", ratio(manuals.filter(([d]) => d).length, manuals.length), "/gestao/manuais", manuals),
  ];
}

export const power = (all: Front[]) => Math.round(all.reduce((sum, f) => sum + f.percent, 0) / all.length);

export const rank = (value: number) =>
  value >= 80 ? "Território dominado" : value >= 50 ? "Posição tomada" : value >= 25 ? "Tropas em formação" : "Terreno desconhecido";

export const promiseOf = ({ brand, offers }: Data) => str(offers[0]?.headline) || str(brand?.master_message);

export type Slot = { before: string; value: string; gap: string; href: string };

export function declaration({ brand, offers }: Data): Slot[] {
  const offer = offers[0];
  const one = obj(offer?.one_sentence_offer);
  const slot = (before: string, value: unknown, gap: string, href: string): Slot => ({ before, value: str(value).trim().replace(/[.;]+$/, ""), gap, href });
  return [
    slot("Para", one.target, "público a definir", "/gestao/oferta"),
    slot(", que sofre com", one.problem, "problema a definir", "/gestao/oferta"),
    slot(", a", brand?.name, "marca a definir", "/gestao/marca"),
    slot("promete", offer?.headline, "promessa a escrever", "/gestao/oferta"),
    slot(", por", sheetPrice(offer), "preço a definir", "/gestao/oferta"),
    slot(", com", offer?.guarantee, "garantia a definir", "/gestao/oferta"),
  ];
}

export const declarationText = (slots: Slot[]) =>
  `${slots.map((s) => `${s.before} ${s.value || `[${s.gap}]`}`).join(" ").replace(/ ,/g, ",")}.`;

/** Revisão a cada 6 meses, contados da última mudança em marca, manuais ou oferta. */
export function review({ brand, manual, offers }: Data) {
  const dates = [brand, manual, offers[0]].map((r) => new Date(str(r?.updated_at)).getTime()).filter((t) => !Number.isNaN(t));
  if (!dates.length) return { due: null, overdue: false };
  const due = new Date(Math.max(...dates));
  due.setMonth(due.getMonth() + 6);
  return { due, overdue: due.getTime() <= new Date().setHours(23, 59, 59) };
}

export function exportData({ brand, manual, offers }: Data) {
  const offer = offers[0];
  const json = {
    marca: brand ? Object.fromEntries(BRAND.map(([k]) => [k, str(brand[k])])) : "",
    manuais: manual ? Object.fromEntries(MANUALS.map(([k]) => [k, str(manual[k])])) : "",
    oferta: offer ? offerSheet(offer) : "",
  };
  const body = brand || manual || offer
    ? Object.entries(json).map(([k, v]) => `## ${k[0].toUpperCase()}${k.slice(1)}\n\n${toMarkdown(v) || "_Ainda não preenchido._"}`).join("\n\n")
    : "";
  return { json, body };
}
