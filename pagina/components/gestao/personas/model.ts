// Ficha da persona: campos, leitura das listas de texto e derivados usados pela Sala do Cliente.
import { str, texts, type FieldDef, type Obj } from "@/lib/gestao/mapping";

export const PERSONA: FieldDef[] = [
  ["name", "Nome da persona"], ["profile", "Perfil / cliente ideal", "long"], ["characteristics", "Características (uma por linha)", "long"],
  ["mindset_pains", "Mentalidade e dores", "long"], ["central_problem", "Problema central"], ["inaction_cost", "Custo da inação"],
  ["desires", "3 desejos práticos (um por linha)", "long"], ["aspirations", "1 ambição maior"], ["transformation", "Transformação", "long"],
  ["language_quotes", "Como ela fala (uma frase por linha)", "long"], ["objections", "Objeções (uma por linha)", "long"],
  ["triggers", "Gatilhos de compra (um por linha)", "long"], ["channels", "Canais (um por linha)", "long"],
  ["communication_care", "Cuidados de comunicação (um por linha)", "long"], ["notes", "Observações", "long"],
];

export const fieldsOf = (keys?: string[]) => (keys ? PERSONA.filter(([k]) => keys.includes(k)) : PERSONA);
export const labelOf = (key: string) => (PERSONA.find(([k]) => k === key)?.[1] ?? key).replace(/ \(.*\)$/, "");

/** Abre o editor: sem chaves, a ficha inteira. */
export type Edit = (keys?: string[]) => void;

export const lines = (v: unknown) =>
  (Array.isArray(v) ? texts(v) : str(v).split("\n")).map((l) => l.replace(/^\s*(?:[-•*]|\d+[.)])\s+/, "").trim()).filter(Boolean);

/** "Nome, dono do negócio" → nome, papel e iniciais. */
export function identity(persona: Obj) {
  const full = str(persona.name) || "Sem nome";
  const comma = full.indexOf(",");
  const name = comma > 0 ? full.slice(0, comma) : full;
  const role = comma > 0 ? full.slice(comma + 1).trim() : "";
  const words = name.split(/\s+/).filter((w) => w.length > 2);
  const initials = ((words[0]?.[0] ?? name[0] ?? "?") + (words.length > 1 ? words[words.length - 1][0] : "")).toUpperCase();
  return { full, name, role, initials };
}

export function completeness(persona: Obj) {
  const keys = PERSONA.map(([k]) => k).filter((k) => k !== "name" && k !== "notes");
  const missing = keys.filter((k) => !lines(persona[k]).length);
  return { missing, percent: Math.round(((keys.length - missing.length) / keys.length) * 100) };
}

/** Separa "Antes: … Depois: …"; sem o marcador "Depois:", devolve só o texto inteiro. */
export function transformation(v: unknown) {
  const text = str(v);
  const [head, ...tail] = text.split(/depois\s*:/i);
  if (!tail.length) return { whole: text, before: "", after: "" };
  return { whole: "", before: head.replace(/^\s*antes\s*:/i, "").trim(), after: tail.join("").trim() };
}

export function care(v: unknown) {
  const all = lines(v);
  const isNever = (l: string) => /^(nunca|não|nao|evit)/i.test(l);
  return { always: all.filter((l) => !isNever(l)), never: all.filter(isNever) };
}

export const sheet = (persona: Obj) =>
  [`# ${identity(persona).full}`, ...PERSONA.slice(1).map(([k]) => str(persona[k]) && `## ${labelOf(k)}\n${str(persona[k])}`)]
    .filter(Boolean).join("\n\n");
