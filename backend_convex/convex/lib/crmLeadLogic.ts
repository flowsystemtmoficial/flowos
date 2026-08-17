import { v } from "convex/values";
import type { Doc } from "../_generated/dataModel";

/** Status canônicos do funil CRM (17). */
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

/** Status legados mantidos no schema durante migração. */
export const CRM_LEGACY_STATUSES = [
  "respondeu",
  "conversa marcada",
  "conversado",
  "piloto oferecido",
  "piloto aceito",
  "ativo",
  "sem prioridade",
  "Não contatado",
  "Piloto",
  "Contatado",
  "Sem resposta",
  "Em negociação",
  "Já possui sistema",
  "Fechado",
  "Sem interesse",
] as const;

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

export const CRM_PRIORITIES = ["baixa", "media", "alta", "muito_alta"] as const;
export type CrmPriority = (typeof CRM_PRIORITIES)[number];

export const TERMINAL_STATUSES: CrmLeadStatus[] = ["perdido", "sem_interesse", "cliente_pagante"];

export const crmLeadStatusValidator = v.union(
  ...CRM_LEAD_STATUSES.map((s) => v.literal(s)),
  v.literal("conversa marcada"),
  v.literal("conversado"),
  v.literal("piloto oferecido"),
  v.literal("piloto aceito"),
  v.literal("ativo"),
  v.literal("sem prioridade"),
  v.literal("Não contatado"),
  v.literal("Piloto"),
  v.literal("Contatado"),
  v.literal("Sem resposta"),
  v.literal("Em negociação"),
  v.literal("Já possui sistema"),
  v.literal("Fechado"),
  v.literal("Sem interesse"),
);

/** Valor reservado do select no front — nunca persiste no banco. */
export const CUSTOM_NEXT_ACTION_SELECT = "__custom__";

export function isPredefinedCrmNextAction(action: string): action is CrmNextAction {
  return (CRM_NEXT_ACTIONS as readonly string[]).includes(action);
}

export function normalizeCrmNextAction(action: string): string {
  const trimmed = action.trim();
  if (!trimmed) {
    throw new Error("Descrição da próxima ação é obrigatória.");
  }
  if (isPredefinedCrmNextAction(trimmed)) return trimmed;
  if (trimmed.length < 2) {
    throw new Error("Ação personalizada deve ter pelo menos 2 caracteres.");
  }
  if (trimmed.length > 200) {
    throw new Error("Ação personalizada muito longa (máximo 200 caracteres).");
  }
  return trimmed;
}

export const crmNextActionValidator = v.union(
  ...CRM_NEXT_ACTIONS.map((a) => v.literal(a)),
  v.string(),
);

export const crmPriorityValidator = v.union(
  v.literal("baixa"),
  v.literal("media"),
  v.literal("alta"),
  v.literal("muito_alta"),
);

const STATUS_MAP: Record<string, CrmLeadStatus> = {
  novo: "novo",
  contatado: "contatado",
  sem_resposta: "sem_resposta",
  respondeu: "respondeu",
  dor_identificada: "dor_identificada",
  pediu_demo: "pediu_demo",
  piloto_aceito: "piloto_aceito",
  acesso_criado: "acesso_criado",
  configuracao_pendente: "configuracao_pendente",
  ct_configurado: "ct_configurado",
  link_enviado_alunos: "link_enviado_alunos",
  alunos_cadastrados: "alunos_cadastrados",
  pix_real: "pix_real",
  cliente_pagante: "cliente_pagante",
  ja_possui_sistema: "ja_possui_sistema",
  sem_interesse: "sem_interesse",
  perdido: "perdido",
  Piloto: "piloto_aceito",
  "piloto aceito": "piloto_aceito",
  Contatado: "contatado",
  "Sem resposta": "sem_resposta",
  "Já possui sistema": "ja_possui_sistema",
  "Sem interesse": "sem_interesse",
  "Não contatado": "novo",
  "Em negociação": "respondeu",
  Fechado: "cliente_pagante",
  ativo: "cliente_pagante",
  conversado: "dor_identificada",
  "piloto oferecido": "pediu_demo",
  "conversa marcada": "pediu_demo",
  "sem prioridade": "perdido",
};

export function normalizeLeadStatus(
  raw: string,
  lead?: Pick<Doc<"crmLeads">, "hasStrongPain">,
): CrmLeadStatus {
  const direct = STATUS_MAP[raw];
  if (direct) {
    if (raw === "Em negociação" && lead?.hasStrongPain) {
      return "dor_identificada";
    }
    return direct;
  }
  const lower = raw.toLowerCase().trim();
  if (lower === "piloto") return "piloto_aceito";
  return STATUS_MAP[lower] ?? "novo";
}

export function suggestNextAction(status: CrmLeadStatus): CrmNextAction {
  const map: Partial<Record<CrmLeadStatus, CrmNextAction>> = {
    novo: "enviar_primeira_mensagem",
    contatado: "enviar_follow_up",
    sem_resposta: "enviar_follow_up",
    respondeu: "diagnosticar_dor",
    dor_identificada: "oferecer_piloto",
    pediu_demo: "oferecer_piloto",
    piloto_aceito: "pedir_infos_ct",
    acesso_criado: "ajudar_configuracao",
    configuracao_pendente: "ajudar_configuracao",
    ct_configurado: "liberar_link_alunos",
    link_enviado_alunos: "acompanhar_cadastros",
    alunos_cadastrados: "acompanhar_pix",
    pix_real: "validar_valor",
    cliente_pagante: "acompanhamento_sucesso",
    ja_possui_sistema: "aguardar_resposta",
    sem_interesse: "descartar_por_enquanto",
    perdido: "descartar_por_enquanto",
  };
  return map[status] ?? "aguardar_resposta";
}

export function suggestNextActionDate(status: CrmLeadStatus, fromMs: number = Date.now()): number {
  if (status === "sem_resposta") {
    return fromMs + 3 * 24 * 60 * 60 * 1000;
  }
  return fromMs;
}

export type ConversationSignals = {
  talkedRealFacts?: boolean;
  painsIdentified?: string[];
  askedToSeeSystem?: boolean;
  acceptedPilot?: boolean;
  createdAccess?: boolean;
  sentLinkToStudents?: boolean;
  hadRealPix?: boolean;
  acceptedToPay?: boolean;
  askedAboutPrice?: boolean;
};

export type PilotSignals = {
  status?: string;
  studentsRegistered?: boolean;
  firstPixHappened?: boolean;
  acceptedToPay?: boolean;
};

export type CtContext = {
  onboardingCompleted?: boolean;
  studentCount?: number;
  plansWithPix?: boolean;
};

export function computeValidationLevel(
  lead: Doc<"crmLeads">,
  conversations: ConversationSignals[],
  pilot?: PilotSignals | null,
  ct?: CtContext | null,
): { level: number; reasons: string[] } {
  const reasons: string[] = [];
  const status = normalizeLeadStatus(lead.status, lead);

  const anyConv = (fn: (c: ConversationSignals) => boolean) => conversations.some(fn);

  if (status === "cliente_pagante" || lead.willingToPay === true) {
    if (anyConv((c) => !!c.acceptedToPay) || pilot?.acceptedToPay || status === "cliente_pagante") {
      reasons.push("Cliente pagante / aceitou pagar");
      return { level: 11, reasons };
    }
  }

  if (
    lead.realPixHappened ||
    status === "pix_real" ||
    anyConv((c) => !!c.hadRealPix) ||
    pilot?.firstPixHappened
  ) {
    reasons.push("Pix real");
    return { level: 10, reasons };
  }

  const studentsCount = ct?.studentCount ?? 0;
  if (
    studentsCount > 0 ||
    lead.studentsRegistered ||
    status === "alunos_cadastrados" ||
    pilot?.studentsRegistered
  ) {
    reasons.push("Alunos cadastrados no CT");
    return { level: 9, reasons };
  }

  if (
    lead.linkSentToStudents ||
    status === "link_enviado_alunos" ||
    anyConv((c) => !!c.sentLinkToStudents)
  ) {
    reasons.push("Link enviado para alunos");
    return { level: 8, reasons };
  }

  if (
    ct?.onboardingCompleted ||
    status === "ct_configurado" ||
    pilot?.status === "planos configurados"
  ) {
    reasons.push("CT configurado / onboarding concluído");
    return { level: 7, reasons };
  }

  if (
    lead.accessCreated ||
    status === "acesso_criado" ||
    anyConv((c) => !!c.createdAccess) ||
    pilot?.status === "acesso criado"
  ) {
    reasons.push("Acesso criado");
    return { level: 6, reasons };
  }

  if (
    status === "piloto_aceito" ||
    anyConv((c) => !!c.acceptedPilot) ||
    pilot?.status === "convidado"
  ) {
    reasons.push("Piloto aceito");
    return { level: 5, reasons };
  }

  if (anyConv((c) => !!c.askedToSeeSystem) || status === "pediu_demo") {
    reasons.push("Pediu para ver o sistema");
    return { level: 4, reasons };
  }

  if (
    anyConv(
      (c) =>
        c.talkedRealFacts === true || (c.painsIdentified != null && c.painsIdentified.length > 0),
    ) ||
    status === "dor_identificada" ||
    lead.hasStrongPain
  ) {
    reasons.push("Dor identificada");
    return { level: 3, reasons };
  }

  if (status === "respondeu") {
    reasons.push("Respondeu");
    return { level: 2, reasons };
  }

  if (status === "contatado" || status === "sem_resposta") {
    reasons.push("Mensagem enviada / aguardando");
    return { level: 1, reasons };
  }

  if (status === "novo") {
    return { level: 0, reasons: ["Só cadastrado"] };
  }

  return { level: 0, reasons: ["Padrão"] };
}

export function suggestPriority(
  lead: Doc<"crmLeads">,
  conversations: ConversationSignals[],
): CrmPriority {
  const status = normalizeLeadStatus(lead.status, lead);
  const anyConv = (fn: (c: ConversationSignals) => boolean) => conversations.some(fn);

  if (
    ["piloto_aceito", "acesso_criado", "configuracao_pendente"].includes(status) ||
    lead.painIntensity === "forte" ||
    lead.hasStrongPain ||
    lead.willingToPay ||
    anyConv((c) => !!c.askedAboutPrice) ||
    anyConv((c) => !!c.askedToSeeSystem)
  ) {
    return "muito_alta";
  }

  if (
    status === "respondeu" ||
    status === "dor_identificada" ||
    lead.painIntensity === "média" ||
    (lead.currentTool && /whatsapp|planilha|caderno/i.test(lead.currentTool)) ||
    (lead.estimatedStudents != null &&
      lead.estimatedStudents >= 40 &&
      lead.estimatedStudents <= 150)
  ) {
    return "alta";
  }

  if (
    (status === "sem_resposta" && isValidWhatsApp(lead.whatsapp)) ||
    (lead.estimatedStudents != null && lead.estimatedStudents > 40)
  ) {
    return "media";
  }

  if (
    !isValidWhatsApp(lead.whatsapp) ||
    status === "sem_interesse" ||
    status === "ja_possui_sistema" ||
    (lead.estimatedStudents != null && lead.estimatedStudents < 15)
  ) {
    return "baixa";
  }

  return "media";
}

export function isValidWhatsApp(whatsapp: string): boolean {
  const digits = whatsapp.replace(/\D/g, "");
  return digits.length >= 10;
}

/** Ordem dos status do piloto no funil de ativação. */
export const PILOT_STATUSES_ORDERED = [
  "convidado",
  "acesso criado",
  "onboarding iniciado",
  "Pix configurado nos planos",
  "planos configurados",
  "link enviado",
  "alunos cadastrados",
  "Pix realizado",
  "piloto ativo",
  "convertido",
] as const;

export type PilotJourneySteps = {
  accessCreated: boolean;
  onboardingCompleted: boolean;
  pixConfiguredOnPlans: boolean;
  linkSentToStudents: boolean;
  studentsRegistered: boolean;
  realPixHappened: boolean;
  willingToPay: boolean;
};

export function pilotStatusAtLeast(
  status: string | undefined,
  minStatus: (typeof PILOT_STATUSES_ORDERED)[number],
): boolean {
  if (!status) return false;
  const idx = PILOT_STATUSES_ORDERED.indexOf(status as (typeof PILOT_STATUSES_ORDERED)[number]);
  const minIdx = PILOT_STATUSES_ORDERED.indexOf(minStatus);
  if (idx < 0 || minIdx < 0) return false;
  return idx >= minIdx;
}

export type PilotChecklistSource = {
  status?: string;
  createdAccess?: boolean;
  configuredPixOnPlans?: boolean;
  sentLinkToStudents?: boolean;
  studentsRegistered?: boolean;
  firstPixHappened?: boolean;
  acceptedToPay?: boolean;
};

export function computePilotJourneySteps(
  lead: Doc<"crmLeads">,
  ctx: {
    pilot?: PilotChecklistSource | null;
    onboarding?: { status?: string } | null;
    ctContext?: CtContext | null;
    conversations?: ConversationSignals[];
  } = {},
): PilotJourneySteps {
  const { pilot, onboarding, ctContext, conversations = [] } = ctx;
  const anyConv = (fn: (c: ConversationSignals) => boolean) => conversations.some(fn);

  return {
    accessCreated:
      !!lead.accessCreated ||
      !!pilot?.createdAccess ||
      pilotStatusAtLeast(pilot?.status, "acesso criado") ||
      anyConv((c) => !!c.createdAccess),
    onboardingCompleted:
      onboarding?.status === "completed" ||
      !!ctContext?.onboardingCompleted ||
      pilotStatusAtLeast(pilot?.status, "planos configurados"),
    pixConfiguredOnPlans:
      !!pilot?.configuredPixOnPlans ||
      !!ctContext?.plansWithPix ||
      pilotStatusAtLeast(pilot?.status, "Pix configurado nos planos"),
    linkSentToStudents:
      !!lead.linkSentToStudents ||
      !!pilot?.sentLinkToStudents ||
      pilotStatusAtLeast(pilot?.status, "link enviado") ||
      anyConv((c) => !!c.sentLinkToStudents),
    studentsRegistered:
      !!lead.studentsRegistered ||
      !!pilot?.studentsRegistered ||
      (ctContext?.studentCount ?? 0) > 0 ||
      pilotStatusAtLeast(pilot?.status, "alunos cadastrados") ||
      pilotStatusAtLeast(pilot?.status, "piloto ativo"),
    realPixHappened:
      !!lead.realPixHappened ||
      !!pilot?.firstPixHappened ||
      pilotStatusAtLeast(pilot?.status, "Pix realizado") ||
      anyConv((c) => !!c.hadRealPix),
    willingToPay:
      !!lead.willingToPay ||
      !!pilot?.acceptedToPay ||
      pilotStatusAtLeast(pilot?.status, "convertido") ||
      anyConv((c) => !!c.acceptedToPay),
  };
}

/** Atualiza flags do lead quando a jornada do piloto avança (só define true, nunca reverte). */
export function pilotJourneyStepsToLeadPatch(
  lead: Doc<"crmLeads">,
  journey: PilotJourneySteps,
): Partial<Doc<"crmLeads">> {
  const patch: Partial<Doc<"crmLeads">> = { updatedAt: Date.now() };
  let changed = false;

  if (journey.accessCreated && !lead.accessCreated) {
    patch.accessCreated = true;
    changed = true;
  }
  if (journey.linkSentToStudents && !lead.linkSentToStudents) {
    patch.linkSentToStudents = true;
    changed = true;
  }
  if (journey.studentsRegistered && !lead.studentsRegistered) {
    patch.studentsRegistered = true;
    changed = true;
  }
  if (journey.realPixHappened && !lead.realPixHappened) {
    patch.realPixHappened = true;
    changed = true;
  }
  if (journey.willingToPay && !lead.willingToPay) {
    patch.willingToPay = true;
    changed = true;
  }

  return changed ? patch : {};
}

export function pilotStatusToLeadPatch(pilotStatus: string): Partial<Doc<"crmLeads">> {
  const map: Record<string, Partial<Doc<"crmLeads">>> = {
    piloto_aceito: { status: "piloto_aceito" as CrmLeadStatus },
    configuracao_pendente: { status: "configuracao_pendente" as CrmLeadStatus },
    ct_configurado: { status: "ct_configurado" as CrmLeadStatus },
    placa_qrcode_instalada: { status: "ct_configurado" as CrmLeadStatus },
    piloto_ativo_alunos_reais: {
      status: "alunos_cadastrados" as CrmLeadStatus,
      studentsRegistered: true,
    },
    pix_real_confirmado: {
      status: "pix_real" as CrmLeadStatus,
      realPixHappened: true,
    },
    valor_validado: { status: "pix_real" as CrmLeadStatus },
    cliente_pagante: { status: "cliente_pagante" as CrmLeadStatus, willingToPay: true },
    piloto_encerrado: { status: "perdido" as CrmLeadStatus },
    convidado: { status: "piloto_aceito" as CrmLeadStatus },
    "acesso criado": {
      status: "acesso_criado" as CrmLeadStatus,
      accessCreated: true,
    },
    "onboarding iniciado": { status: "configuracao_pendente" as CrmLeadStatus },
    "Pix configurado nos planos": {
      status: "configuracao_pendente" as CrmLeadStatus,
    },
    "planos configurados": { status: "ct_configurado" as CrmLeadStatus },
    "link enviado": {
      status: "link_enviado_alunos" as CrmLeadStatus,
      linkSentToStudents: true,
    },
    "alunos cadastrados": {
      status: "alunos_cadastrados" as CrmLeadStatus,
      studentsRegistered: true,
    },
    "Pix realizado": {
      status: "pix_real" as CrmLeadStatus,
      realPixHappened: true,
    },
    "piloto ativo": {
      status: "alunos_cadastrados" as CrmLeadStatus,
      accessCreated: true,
      linkSentToStudents: true,
      studentsRegistered: true,
    },
    convertido: { status: "cliente_pagante" as CrmLeadStatus, willingToPay: true },
    perdido: { status: "perdido" as CrmLeadStatus },
  };
  return map[pilotStatus] ?? {};
}

export function getValidationLevelLabel(level: number): string {
  const labels: Record<number, string> = {
    0: "Só cadastrado",
    1: "Mensagem enviada",
    2: "Respondeu",
    3: "Explicou a dor",
    4: "Pediu para ver o sistema",
    5: "Aceitou piloto",
    6: "Criou acesso",
    7: "Configurou CT",
    8: "Enviou link para alunos",
    9: "Alunos cadastrados",
    10: "Pix real",
    11: "Cliente pagante",
  };
  return labels[level] ?? `Nível ${level}`;
}

export function startOfDayMs(ms: number): number {
  const d = new Date(ms);
  d.setHours(0, 0, 0, 0);
  return d.getTime();
}

export function endOfDayMs(ms: number): number {
  const d = new Date(ms);
  d.setHours(23, 59, 59, 999);
  return d.getTime();
}
