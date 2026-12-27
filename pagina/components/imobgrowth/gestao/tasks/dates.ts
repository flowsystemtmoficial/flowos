// Datas e ordenação usadas pelas Tarefas.
import { dueOf, today } from "@/lib/imob-gestao/tasks";
import type { Task } from "./TaskModal";

export const addDays = (date: string, n: number) => {
  const d = new Date(`${date}T12:00:00`);
  d.setDate(d.getDate() + n);
  return d.toLocaleDateString("sv-SE");
};

export const dueLabel = (t: Task) => {
  const due = dueOf(t);
  if (!due) return "";
  if (due === today()) return "Hoje";
  if (due === addDays(today(), 1)) return "Amanhã";
  return due.split("-").reverse().slice(0, 2).join("/");
};

const PRIO_ORDER: Record<string, number> = { alta: 0, media: 1, baixa: 2 };
const prio = (t: Task) => PRIO_ORDER[t.prioridade ?? ""] ?? 3;

/** Atrasadas primeiro, depois prioridade, depois prazo (usado para sugerir a vital). */
export const urgency = (a: Task, b: Task) =>
  Number(!!b.atrasada) - Number(!!a.atrasada) || prio(a) - prio(b) || (dueOf(a) || "9999").localeCompare(dueOf(b) || "9999");

/** Prazo primeiro, depois prioridade (ordem dos cartões no quadro). */
export const byDue = (a: Task, b: Task) => (dueOf(a) || "9999").localeCompare(dueOf(b) || "9999") || prio(a) - prio(b);
