// Tipos e regras da tela Equipe (Formação de batalha).
import { INFRA_KEY } from "@/lib/imob-gestao/queries";

/** As mesmas chaves de `FRENTES` em servidor/src/business/team.js. */
export const FRONTS = [
  { key: "produto", label: "Produto", hint: "Construir e manter o sistema" },
  { key: "marketing", label: "Marketing", hint: "Atrair corretores e imobiliárias" },
  { key: "vendas", label: "Vendas", hint: "Abordar, demonstrar e fechar" },
  { key: "atendimento", label: "Atendimento", hint: "Implantar, dar suporte e reter" },
  { key: "gestao", label: "Gestão", hint: "Dinheiro, contratos e rumo" },
] as const;
export type FrontKey = (typeof FRONTS)[number]["key"];

export type Member = {
  nome: string; funcao: string; area: string; vinculo: string; situacao: string; horasSemana: number;
  disponibilidade: string; custoMensal: number; lider: boolean; quando: string; habilidades: string[]; frentes?: string[];
};
export type Team = { membros: Member[]; orcamentoContratacaoMensal: number; observacoes: string };
/** Pessoa e o índice dela no documento completo. */
export type Row = { m: Member; i: number };

export const BONDS: Record<string, string> = { socio: "Sócio", clt: "CLT", pj: "PJ", freelancer: "Freelancer", estagio: "Estágio" };
export const SITUATIONS: Record<string, string> = { atual: "Trabalha hoje", planejado: "Contratação planejada" };
export const AREAS: Record<string, string> = { [INFRA_KEY]: "ImobGrowth", "": "Empresa toda" };

export const toInput = (v?: number) => (v ? String(v).replace(".", ",") : "");
export const sumOf = (rows: Row[], key: "custoMensal" | "horasSemana") => rows.reduce((total, r) => total + (r.m[key] || 0), 0);
export const covers = (m: Member, front: FrontKey) => !!m.frentes?.includes(front);
export const initials = (m: Member) =>
  (m.nome || m.funcao).replace(/\(.*?\)/g, "").trim().split(/\s+/).slice(0, 2).map((w) => w[0]).join("").toUpperCase();

export const STATES = {
  dominada: { label: "Dominada", color: "#34D399" },
  fio: { label: "Por um fio", color: "#FBBF24" },
  reforco: { label: "Reforço a caminho", color: "#38BDF8" },
  descoberta: { label: "Descoberta", color: "#F87171" },
} as const;

export function frontsOf(current: Row[], planned: Row[]) {
  return FRONTS.map((front) => {
    const people = current.filter((r) => covers(r.m, front.key));
    const hires = planned.filter((r) => covers(r.m, front.key));
    const state: keyof typeof STATES =
      people.length >= 2 ? "dominada" : people.length === 1 ? "fio" : hires.length ? "reforco" : "descoberta";
    return { ...front, people, hires, state };
  });
}
export type Front = ReturnType<typeof frontsOf>[number];

export type Move = {
  title: string; detail: string; cta?: string;
  action?: { kind: "edit"; index: number } | { kind: "hire"; front?: FrontKey } | { kind: "budget" };
};

/** A jogada mais urgente, na ordem em que as regras aparecem. */
export function nextMove(current: Row[], planned: Row[], fronts: Front[], hiringCost: number, budget: number): Move {
  if (!current.length && !planned.length) {
    return { title: "Monte o seu time", detail: "Comece cadastrando você e as frentes que carrega.", cta: "Recrutar", action: { kind: "hire" } };
  }
  if (![...current, ...planned].some((r) => r.m.frentes?.length)) {
    return {
      title: "Marque as frentes da equipe", detail: "Sem isso o mapa não sabe o que está coberto.",
      cta: "Marcar agora", action: { kind: "edit", index: (current[0] ?? planned[0]).i },
    };
  }
  const open = fronts.find((f) => f.state === "descoberta");
  if (open) {
    return {
      title: `Abra uma vaga de ${open.label}`, detail: `Ninguém cobre: ${open.hint.toLowerCase()}.`,
      cta: "Abrir vaga", action: { kind: "hire", front: open.key },
    };
  }
  for (const { m } of current) {
    const alone = fronts.filter((f) => f.people.length === 1 && f.people[0].m === m);
    if (alone.length >= 3) {
      return {
        title: "Ponto único de falha",
        detail: `${m.nome || m.funcao} segura sozinho: ${alone.map((f) => f.label).join(", ")}.`,
        cta: "Planejar reforço", action: { kind: "hire", front: alone.find((f) => !f.hires.length)?.key ?? alone[0].key },
      };
    }
  }
  if (budget > 0 && hiringCost > budget) {
    return { title: "Vagas acima do orçamento", detail: "Adie uma contratação ou reveja o teto de 2027.", cta: "Rever orçamento", action: { kind: "budget" } };
  }
  if (!budget) {
    return { title: "Defina quanto dá para contratar", detail: "O teto mensal mostra quais vagas cabem em 2027.", cta: "Definir", action: { kind: "budget" } };
  }
  return { title: "Formação completa", detail: "Todas as frentes têm cobertura e as vagas cabem no orçamento." };
}
