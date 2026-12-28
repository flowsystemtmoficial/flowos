// Campos das Dores, a conta da perda e a leitura das premissas.
import { toNumber } from "@/lib/gestao/business";
import { str, texts, type FieldDef, type Obj } from "@/lib/gestao/mapping";

export const PAIN: FieldDef[] = [["title", "Dor"], ["moment", "Quando acontece", "long"], ["today", "Como resolve hoje", "long"], ["loss", "O que se perde", "long"],
  ["frequency", "Frequência", { alta: "Alta", media: "Média", baixa: "Baixa" }], ["evidence", "Evidência", "long"]];
export const ACCOUNT: FieldDef[] = [
  ["monthly_opportunities", "Oportunidades por mês"], ["conversion_improvement_percent", "Melhoria de conversão (%)"],
  ["contribution_margin_per_sale", "Margem de contribuição por venda (R$)"],
];
export const PREMISES: FieldDef[] = [["premises", "Premissas (uma por linha)", "long"]];
export const QUESTIONS: FieldDef[] = [["first_conversation_questions", "Perguntas", "lines"]];
export const STAKEHOLDER: FieldDef[] = [["role", "Quem decide"], ["perception", "O que essa pessoa percebe", "long"]];
export const PLAN: FieldDef[] = [["implementation_description", "Implantação (separe com ;)", "long"], ["recurrence_description", "Recorrência (separe com ;)", "long"]];

/** Edição aberta: os campos, o valor atual e o que gravar no nicho. */
export type Edit = { title: string; fields: FieldDef[]; value: Obj; save: (v: Obj) => Obj; remove?: () => Obj };
export type OnEdit = (edit: Edit) => void;

export type Numbers = { opportunities: number; percent: number; margin: number };

export const numbersOf = (account: Obj): Numbers => ({
  opportunities: Math.max(0, toNumber(account.monthly_opportunities)),
  percent: Math.max(0, toNumber(account.conversion_improvement_percent)),
  margin: Math.max(0, toNumber(account.contribution_margin_per_sale)),
});

export const lostSales = (n: Numbers) => n.opportunities * (n.percent / 100);
export const lossOf = (n: Numbers) => lostSales(n) * n.margin;

export const decimal = (v: number) => v.toLocaleString("pt-BR", { maximumFractionDigits: 1 });

export type Premise = { text: string; kind: "estimate" | "source" | "note" };

/** "estimativa" pede confirmação; linha que cita um ano tem fonte; o resto é só explicação. */
export const premisesOf = (v: unknown): Premise[] =>
  (Array.isArray(v) ? texts(v) : str(v).split("\n")).map((t) => t.trim()).filter(Boolean)
    .map((text) => ({ text, kind: /estimativa/i.test(text) ? "estimate" : /\b20\d{2}\b/.test(text) ? "source" : "note" }));

/** Texto corrido separado por ";" ou linha vira lista. */
export const items = (v: unknown) =>
  str(v).split(/\n|;\s*/).map((t) => t.trim()).filter(Boolean).map((t) => t.charAt(0).toUpperCase() + t.slice(1));
