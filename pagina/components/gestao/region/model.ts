// Base de Operações: ondas, estado de cada cidade e a próxima jogada, a partir da região e dos leads do CRM.
import { extractAiJson } from "@/lib/gestao/ai";
import { obj, str, type Obj } from "@/lib/gestao/mapping";
import type { Cidade, Regiao } from "@/lib/gestao/regiao";

export type Status = "inexplorada" | "mapeada" | "ataque" | "conquistada";
export const STATUS: Record<Status, { label: string; color: string }> = {
  inexplorada: { label: "Inexplorada", color: "#94A3B8" },
  mapeada: { label: "Mapeada", color: "#38BDF8" },
  ataque: { label: "Em ataque", color: "#F59E0B" },
  conquistada: { label: "Conquistada", color: "#10B981" },
};

/** 4 = fora do alcance. */
export type Wave = 1 | 2 | 3 | 4;
export const WAVES: { wave: Wave; name: string; goal: string }[] = [
  { wave: 1, name: "Base", goal: "Domine a sua cidade primeiro." },
  { wave: 2, name: "Vizinhas", goal: "Até metade do alcance: dá para ir e voltar no mesmo turno." },
  { wave: 3, name: "Fronteira", goal: "No limite do alcance: agrupe as visitas num dia." },
];

export type City = Cidade & {
  base: boolean; wave: Wave; status: Status;
  leads: number; contacted: number; clients: number; waiting: number;
};

export const hoursText = (h: number) => `${String(h).replace(".", ",")} h`;
/** Estimativa a 60 km/h. */
export const kmText = (h: number) => `≈ ${Math.round(h * 60)} km`;
export const parseHours = (text: string) => Math.min(48, Math.max(0, Math.round((Number(text.trim().replace(",", ".")) || 0) * 10) / 10));

/** "Itapipoca - CE" e "itapipóca" são a mesma cidade. */
export const cityKey = (name: string) => name.split(" - ")[0].normalize("NFD").replace(/[\u0300-\u036f]/g, "").trim().toLowerCase();

/** Nome usado na busca do Google Maps. */
export const searchName = (name: string, estado?: string) => (name.includes(" - ") || !estado ? name : `${name} - ${estado}`);

function waveOf(hours: number, reach: number): Wave {
  if (!reach) return 2;
  return hours > reach ? 4 : hours <= reach / 2 ? 2 : 3;
}

export function buildCities(region: Regiao, reach: number, leads: Obj[]): City[] {
  const byCity = new Map<string, Obj[]>();
  for (const lead of leads) {
    const key = cityKey(str(lead.city));
    byCity.set(key, [...(byCity.get(key) ?? []), lead]);
  }
  const city = (c: Cidade, base: boolean): City => {
    const found = byCity.get(cityKey(c.nome)) ?? [];
    const count = (test: (s: string) => boolean) => found.filter((l) => test(str(l.status) || "novo")).length;
    const contacted = count((s) => s !== "novo" && s !== "numero_invalido");
    const clients = count((s) => s === "cliente");
    return {
      ...c, base, wave: base ? 1 : waveOf(c.horas, reach), leads: found.length, contacted, clients, waiting: count((s) => s === "novo"),
      status: clients ? "conquistada" : contacted ? "ataque" : found.length ? "mapeada" : "inexplorada",
    };
  };
  const home = region.cidade?.trim();
  const others = (region.cidades ?? []).filter((c) => !home || cityKey(c.nome) !== cityKey(home));
  return [
    ...(home ? [city({ nome: home, horas: 0 }, true)] : []),
    ...others.sort((a, b) => a.horas - b.horas).map((c) => city(c, false)),
  ];
}

export type Move =
  | { kind: "base" | "cidades"; title: string; why: string }
  | { kind: "varrer"; title: string; why: string; city: City }
  | { kind: "leads" | "ok"; title: string; why: string };

export function nextMove(cities: City[]): Move {
  const [first] = cities;
  if (!first?.base) return { kind: "base", title: "Defina a sua base", why: "Sem a cidade, a IA e a busca não sabem de onde você parte." };
  if (!first.leads) return { kind: "varrer", city: first, title: `Varrer ${first.nome}`, why: "Sua base ainda não foi explorada. É a venda mais barata que existe." };
  const reachable = cities.filter((c) => c.wave < 4);
  const unexplored = reachable.find((c) => !c.leads);
  if (unexplored) return { kind: "varrer", city: unexplored, title: `Varrer ${unexplored.nome}`, why: `É a cidade inexplorada mais próxima (${hoursText(unexplored.horas)}).` };
  const hot = [...reachable].sort((a, b) => b.waiting - a.waiting)[0];
  if (hot?.waiting) return { kind: "leads", title: `Abordar ${hot.waiting} leads em ${hot.nome}`, why: "Já estão mapeados e ninguém falou com eles." };
  if (cities.length === 1) return { kind: "cidades", title: "Abrir a segunda onda", why: "Liste as cidades vizinhas para expandir o território." };
  return { kind: "ok", title: "Território em dia", why: "Toda cidade do alcance foi varrida e abordada." };
}

export function citiesPrompt(region: Regiao, reach: number) {
  const home = [region.cidade, region.estado].filter(Boolean).join(", ");
  return [
    `Liste as cidades vizinhas de ${home || "[minha cidade]"} que eu consigo atender presencialmente, a até ${hoursText(reach || 2)} de carro.`,
    "Priorize as que têm mais restaurantes, bares e lanchonetes. No máximo 15, sem incluir a minha.",
    "Responda apenas com este JSON, com o tempo de viagem em horas (estimativa):",
    '{"cidades": [{"nome": "Nome da cidade", "horas": 0.8}]}',
  ].join("\n");
}

export function parseCities(text: string): Cidade[] {
  const raw = extractAiJson(text).cidades;
  const found = (Array.isArray(raw) ? raw : [])
    .map(obj)
    .map((c) => ({ nome: str(c.nome).trim(), horas: parseHours(str(c.horas)) }))
    .filter((c) => c.nome);
  if (!found.length) throw new Error('O JSON precisa ter a lista "cidades" com nome e horas.');
  return found;
}

/** Junta as novas às gravadas; nome repetido fica com o tempo novo. */
export function mergeCities(current: Cidade[], added: Cidade[]): Cidade[] {
  return [...new Map([...current, ...added].map((c) => [cityKey(c.nome), c])).values()];
}
