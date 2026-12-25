// Regras das tarefas do ImobGrowth dentro das Tarefas Vitais, usadas pela tela e pelo sininho.
const KEYWORDS = ["imobgrowth", "imob growth", "corretorlink"];
export const TAG = "#imobgrowth";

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
  return hasKeyword(t.projetoTitulo ?? "") || note.includes(TAG) || note.includes("imobgrowth");
};
