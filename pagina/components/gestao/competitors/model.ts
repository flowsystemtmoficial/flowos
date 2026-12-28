// Cálculos da Sala de Guerra. "?" (sem informação) fica sempre fora das contas.
import { list, obj, str, type Obj } from "@/lib/gestao/mapping";
import { parsePrice } from "../pricing/model";

export type State = "" | "sim" | "parcial" | "nao";
export type Zone = "vantagem" | "cego" | "livre" | "paridade" | "calibrar" | "semdados";
export type Level = "alta" | "media" | "baixa";

export const ZONES: Record<Zone, { label: string; color: string; hint: string }> = {
  vantagem: { label: "Vantagem", color: "#10B981", hint: "Temos e o mercado quase não tem. Venda isso." },
  cego: { label: "Ponto cego", color: "#EF4444", hint: "O mercado tem e nós não. Construa ou contorne." },
  livre: { label: "Terreno livre", color: "#38BDF8", hint: "Quase ninguém entrega e ainda não entregamos inteiro." },
  paridade: { label: "Paridade", color: "#94A3B8", hint: "Empate com o mercado." },
  calibrar: { label: "A calibrar", color: "#F59E0B", hint: "Falta marcar o nosso lado." },
  semdados: { label: "Sem dados", color: "#64748B", hint: "Nenhum rival com informação." },
};

export const LEVELS: Record<Level, { label: string; color: string }> = {
  alta: { label: "Ameaça alta", color: "#EF4444" },
  media: { label: "Ameaça média", color: "#F59E0B" },
  baixa: { label: "Ameaça baixa", color: "#10B981" },
};

export const featureKey = (f: Obj) => str(f.nome).toLowerCase();

export const stateOf = (v: unknown): State => {
  const s = str(v);
  return s === "sim" || s === "parcial" || s === "nao" ? s : "";
};

export const rivalState = (c: Obj, f: Obj) => stateOf(obj(c.funcionalidades)[featureKey(f)]);

const VALUE = { sim: 1, parcial: 0.5, nao: 0 } as const;

function average(states: State[]) {
  const known = states.flatMap((s) => (s ? [VALUE[s]] : []));
  return { score: known.length ? known.reduce<number>((a, b) => a + b, 0) / known.length : null, known: known.length };
}

export type Rival = {
  raw: Obj;
  name: string;
  price: number | null;
  /** 0 a 1; null quando há pouca informação. */
  arsenal: number | null;
  level: Level | null;
  known: number;
  complaints: number;
};

export function toRival(c: Obj, features: Obj[]): Rival {
  const prices = list(c.planos).map((p) => parsePrice(str(p.preco))).filter((v) => v > 0);
  const { score, known } = average(features.map((f) => rivalState(c, f)));
  const arsenal = known * 3 >= features.length ? score : null;
  return {
    raw: c,
    name: str(c.nome),
    price: prices.length ? Math.min(...prices) : null,
    arsenal,
    level: arsenal === null ? null : arsenal >= 0.65 ? "alta" : arsenal >= 0.4 ? "media" : "baixa",
    known,
    complaints: list(c.reclamacoes).length,
  };
}

/** Nosso arsenal, na mesma régua dos rivais. */
export const ourArsenal = (features: Obj[]) => average(features.map((f) => stateOf(f.nos))).score;

export type Row = { raw: Obj; name: string; key: string; ours: State; market: number | null; have: number; base: number; zone: Zone };

export function toRow(f: Obj, competitors: Obj[]): Row {
  const states = competitors.map((c) => rivalState(c, f));
  const { score, known } = average(states);
  const ours = stateOf(f.nos);
  let zone: Zone = "paridade";
  if (!ours) zone = "calibrar";
  else if (score === null) zone = "semdados";
  else if (ours !== "sim" && score < 0.35) zone = "livre";
  else if (VALUE[ours] - score >= 0.35) zone = "vantagem";
  else if (score - VALUE[ours] >= 0.35) zone = "cego";
  return {
    raw: f, name: str(f.nome), key: featureKey(f), ours, market: score,
    have: states.filter((s) => s === "sim" || s === "parcial").length, base: known, zone,
  };
}

export const countZones = (rows: Row[]) => {
  const count: Record<Zone, number> = { vantagem: 0, cego: 0, livre: 0, paridade: 0, calibrar: 0, semdados: 0 };
  for (const r of rows) count[r.zone]++;
  return count;
};

/** Mais fortes primeiro; sem informação no fim. */
export const byThreat = (a: Rival, b: Rival) => (b.arsenal ?? -1) - (a.arsenal ?? -1) || a.name.localeCompare(b.name);

/** O rival com mais brecha para explorar, e o porquê. */
export function pickTarget(rivals: Rival[]) {
  const scored = rivals.map((r) => ({
    rival: r,
    score: (1 - (r.arsenal ?? 0.5)) + Math.min(r.complaints, 5) / 5 + (str(r.raw.fraqueza) ? 0.5 : 0) + (str(r.raw.brecha) ? 0.25 : 0),
  })).sort((a, b) => b.score - a.score);
  const target = scored[0]?.rival;
  if (!target) return null;
  const reasons = [
    target.arsenal !== null && `arsenal de ${percent(target.arsenal)}`,
    target.complaints > 0 && `${target.complaints} ${target.complaints === 1 ? "reclamação registrada" : "reclamações registradas"}`,
    str(target.raw.fraqueza) && "ponto fraco conhecido",
    target.price === null && "preço escondido",
  ].filter(Boolean) as string[];
  return { rival: target, reasons };
}

/** Comparação direta com um rival: só entra o que os dois lados têm marcado. */
export function faceOff(c: Obj, features: Obj[]) {
  const ourWins: string[] = [];
  const theirWins: string[] = [];
  for (const f of features) {
    const ours = stateOf(f.nos);
    const theirs = rivalState(c, f);
    if (ours === "sim" && theirs === "nao") ourWins.push(str(f.nome));
    if (ours === "nao" && theirs === "sim") theirWins.push(str(f.nome));
  }
  return { ourWins, theirWins };
}

export const percent = (v: number) => `${Math.round(v * 100)}%`;
