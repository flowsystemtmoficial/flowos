export const CRM_LEAD_STATUSES = [
  "novo",
  "contatado",
  "sem_resposta",
  "respondeu",
  "dor_identificada",
  "pediu_demo",
  "piloto_aceito",
  "acesso_criado",
  "configuracao_pendente",
  "ct_configurado",
  "link_enviado_alunos",
  "alunos_cadastrados",
  "pix_real",
  "cliente_pagante",
  "ja_possui_sistema",
  "sem_interesse",
  "perdido",
] as const;

export type CrmLeadStatus = (typeof CRM_LEAD_STATUSES)[number];

export const STATUS_LABELS: Record<CrmLeadStatus, string> = {
  novo: "Novo",
  contatado: "Contatado",
  sem_resposta: "Sem resposta",
  respondeu: "Respondeu",
  dor_identificada: "Dor identificada",
  pediu_demo: "Pediu demonstração",
  piloto_aceito: "Piloto aceito",
  acesso_criado: "Acesso criado",
  configuracao_pendente: "Configuração pendente",
  ct_configurado: "Unidade configurado",
  link_enviado_alunos: "Link enviado para alunos",
  alunos_cadastrados: "Alunos cadastrados",
  pix_real: "Pix real",
  cliente_pagante: "Cliente pagante",
  ja_possui_sistema: "Já possui sistema",
  sem_interesse: "Sem interesse",
  perdido: "Perdido",
};

export const STATUS_COLORS: Record<CrmLeadStatus, string> = {
  novo: "#3b82f6",
  contatado: "#6366f1",
  sem_resposta: "#f97316",
  respondeu: "#8b5cf6",
  dor_identificada: "#a855f7",
  pediu_demo: "#d946ef",
  piloto_aceito: "#10b981",
  acesso_criado: "#14b8a6",
  configuracao_pendente: "#eab308",
  ct_configurado: "#22c55e",
  link_enviado_alunos: "#84cc16",
  alunos_cadastrados: "#65a30d",
  pix_real: "#059669",
  cliente_pagante: "#047857",
  ja_possui_sistema: "#ef4444",
  sem_interesse: "#6b7280",
  perdido: "#374151",
};

export const CRM_NEXT_ACTIONS = [
  "enviar_primeira_mensagem",
  "enviar_follow_up",
  "perguntar_como_controla",
  "diagnosticar_dor",
  "pedir_email",
  "enviar_convite",
  "ajudar_configuracao",
  "pedir_infos_ct",
  "configurar_ct",
  "validar_planos_turmas",
  "liberar_link_alunos",
  "cobrar_retorno",
  "aguardar_resposta",
  "descartar_por_enquanto",
  "tentar_logo_3d",
  "oferecer_piloto",
  "pedir_indicacao",
  "acompanhar_cadastros",
  "acompanhar_pix",
  "validar_valor",
  "acompanhamento_sucesso",
] as const;

export type CrmNextAction = (typeof CRM_NEXT_ACTIONS)[number];

export const NEXT_ACTION_LABELS: Record<CrmNextAction, string> = {
  enviar_primeira_mensagem: "Enviar primeira mensagem",
  enviar_follow_up: "Enviar follow-up",
  perguntar_como_controla: "Perguntar como controla hoje",
  diagnosticar_dor: "Diagnosticar dor",
  pedir_email: "Pedir e-mail",
  enviar_convite: "Enviar convite",
  ajudar_configuracao: "Ajudar na configuração",
  pedir_infos_ct: "Pedir informações do Unidade",
  configurar_ct: "Configurar Unidade",
  validar_planos_turmas: "Validar planos/turmas",
  liberar_link_alunos: "Liberar link dos alunos",
  cobrar_retorno: "Cobrar retorno",
  aguardar_resposta: "Aguardar resposta",
  descartar_por_enquanto: "Descartar por enquanto",
  tentar_logo_3d: "Oferecer logo 3D",
  oferecer_piloto: "Oferecer piloto",
  pedir_indicacao: "Pedir indicação",
  acompanhar_cadastros: "Acompanhar cadastros",
  acompanhar_pix: "Acompanhar Pix",
  validar_valor: "Validar valor",
  acompanhamento_sucesso: "Acompanhamento de sucesso",
};

export const CRM_PRIORITIES = ["baixa", "media", "alta", "muito_alta"] as const;
export type CrmPriority = (typeof CRM_PRIORITIES)[number];

export const PRIORITY_LABELS: Record<CrmPriority, string> = {
  baixa: "Baixa",
  media: "Média",
  alta: "Alta",
  muito_alta: "Muito alta",
};

export const PRIORITY_COLORS: Record<CrmPriority, string> = {
  baixa: "#9ca3af",
  media: "#3b82f6",
  alta: "#f97316",
  muito_alta: "#ef4444",
};

export const KANBAN_COLUMNS: CrmLeadStatus[] = [
  "novo",
  "contatado",
  "sem_resposta",
  "respondeu",
  "dor_identificada",
  "piloto_aceito",
  "configuracao_pendente",
  "link_enviado_alunos",
  "pix_real",
  "cliente_pagante",
  "perdido",
];

export const VALIDATION_LEVEL_LABELS: Record<number, string> = {
  0: "Só cadastrado",
  1: "Mensagem enviada",
  2: "Respondeu",
  3: "Explicou a dor",
  4: "Pediu para ver o sistema",
  5: "Aceitou piloto",
  6: "Criou acesso",
  7: "Configurou Unidade",
  8: "Enviou link para alunos",
  9: "Alunos cadastrados",
  10: "Pix real",
  11: "Cliente pagante",
};

export function formatStatusLabel(status: string): string {
  return STATUS_LABELS[status as CrmLeadStatus] ?? status;
}

/** Valor do select quando o usuário escolhe ação personalizada (não vai ao banco). */
export const CUSTOM_NEXT_ACTION_SELECT = "__custom__";

export function isPredefinedNextAction(action: string | undefined): action is CrmNextAction {
  if (!action) return false;
  return (CRM_NEXT_ACTIONS as readonly string[]).includes(action);
}

export function formatNextActionLabel(action: string | undefined): string {
  if (!action) return "—";
  return NEXT_ACTION_LABELS[action as CrmNextAction] ?? action;
}

export function formatPriorityLabel(priority: string | undefined): string {
  if (!priority) return "—";
  return PRIORITY_LABELS[priority as CrmPriority] ?? priority;
}
