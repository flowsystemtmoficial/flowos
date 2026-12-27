// Resposta de `alinhamento:getBuMetrics` (servidor/src/business/bu-metrics.js).

export type BuTarget = {
  id: string;
  metric: string;
  alvo: number;
  realizado: number | null;
  progressoPct: number | null;
  dueOn: string; // YYYY-MM-DD
  atingida: boolean;
  atrasada: boolean;
};

export type BuMetrics = {
  perfil: { responsavel: string; estagio: string };
  kpis: {
    mrr: number;
    clientesAtivos: number;
    clientesTotal: number;
    emTeste: number | null;
    inadimplentes: number;
    leads30d: number | null;
    custoMensal: number;
    margemMensal: number;
    margemPct: number | null;
    tarefasAbertas: number;
    tarefasAtrasadas: number;
  };
  metas: BuTarget[];
  /** Opcionais: uma API ainda não atualizada não os manda. */
  ticketMedio?: number | null;
  historico?: { mes: string; mrr: number; custo: number; clientes: number }[];
  dre: { mes: string; receita: number; custo: number; resultado: number }[];
  observacao: string;
};

/** Métricas que aceitam meta. */
export const TARGET_METRICS: Record<string, string> = {
  mrr: "MRR",
  clientesAtivos: "Clientes ativos",
  margemMensal: "Margem mensal",
  leads30d: "Leads (30 dias)",
};

export const BU_STAGES: Record<string, string> = {
  ideia: "Ideia",
  validacao: "Validação",
  tracao: "Tração",
  escala: "Escala",
};
