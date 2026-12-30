import { P, PRODUCTS } from "@/lib/gestao/product";
// Regras das tarefas do ImobGrowth dentro das Tarefas Vitais, usadas pela tela e pelo sininho.
const KEYWORDS = P.keywords;
export const TAG = P.tag;

type TaskRules = {
  status?: string; statusEfetivo?: string; prazo?: string | null; dataInicio?: string | null;
  projectId?: string | null; projetoTitulo?: string | null; notaRapida?: string | null;
};

export const day = (v?: string | null) => (v ?? "").slice(0, 10);
export const today = () => new Date().toLocaleDateString("sv-SE");
export const statusOf = (t: TaskRules) => t.statusEfetivo ?? t.status ?? "a_fazer";
export const isOpen = (t: TaskRules) => statusOf(t) !== "feito" && statusOf(t) !== "cancelado";
export const dueOf = (t: TaskRules) => day(t.prazo ?? t.dataInicio);

const hasKeyword = (s: string) => KEYWORDS.some((k) => s.toLowerCase().includes(k));

/** Projeto do Triforce que representa o ImobGrowth. */
export const ownProject = <P extends { titulo?: string }>(projects: P[]) => projects.find((p) => hasKeyword(p.titulo ?? ""));

export const isImobTask = (t: TaskRules, own?: { _id: string }) => {
  if (own && t.projectId === own._id) return true;
  const note = (t.notaRapida ?? "").toLowerCase();
  return hasKeyword(t.projetoTitulo ?? "") || note.includes(TAG) || note.includes(P.keywords[0]);
};

/** Infras que uma tarefa pode atender, pelas mesmas hashtags do app Triforce. */
const INFRAS: Record<string, { label: string; tag: string; keywords: string[] }> = {
  imobgrowth: { label: PRODUCTS.imobgrowth.name, tag: PRODUCTS.imobgrowth.tag, keywords: PRODUCTS.imobgrowth.keywords },
  chefgrowth: { label: PRODUCTS.chefgrowth.name, tag: PRODUCTS.chefgrowth.tag, keywords: PRODUCTS.chefgrowth.keywords },
  fightgrowth: { label: PRODUCTS.fightgrowth.name, tag: PRODUCTS.fightgrowth.tag, keywords: PRODUCTS.fightgrowth.keywords },
  autogrowth: { label: "AutoGrowth", tag: "#autogrowth", keywords: ["autogrowth", "auto growth"] },
};
export const INFRA_OPTIONS = Object.fromEntries(Object.entries(INFRAS).map(([id, i]) => [id, i.label]));

/** Infra que o título do projeto já representa. */
export const projectInfra = (title: string) => Object.keys(INFRAS).find((id) => INFRAS[id].keywords.some((k) => title.toLowerCase().includes(k)));

const tagPattern = (tag: string) => new RegExp(`${tag}(?![\\w-])`, "gi");
export const noteInfras = (note: string) => Object.keys(INFRAS).filter((id) => tagPattern(INFRAS[id].tag).test(note));
export const addTag = (note: string, tag: string) => (tagPattern(tag).test(note) ? note : [note.trim(), tag].filter(Boolean).join(" "));

/** Põe e tira as hashtags da nota conforme as infras marcadas. */
export function setNoteInfras(note: string, before: string[], after: string[]) {
  let next = note;
  for (const id of before) if (!after.includes(id)) next = next.replace(tagPattern(INFRAS[id].tag), "").replace(/ {2,}/g, " ").trim();
  for (const id of after) if (!before.includes(id)) next = addTag(next, INFRAS[id].tag);
  return next;
}
