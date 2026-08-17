import type { QueryCtx } from "../_generated/server";
import type { Doc, Id } from "../_generated/dataModel";
import {
  computePilotCtMetrics,
  getLeadConversationSignals,
  getLeadCtContext,
  resolveLeadCt,
} from "./crmLeadDb";
import {
  computePilotJourneySteps,
  normalizeLeadStatus,
  type PilotJourneySteps,
} from "./crmLeadLogic";

/** Status CRM em que o lead está no funil de ativação do piloto. */
export const PILOT_FUNNEL_CRM_STATUSES = new Set([
  "piloto_aceito",
  "acesso_criado",
  "configuracao_pendente",
  "ct_configurado",
  "link_enviado_alunos",
  "alunos_cadastrados",
  "pix_real",
]);

export type PilotListStatus =
  | "piloto_aceito"
  | "configuracao_pendente"
  | "ct_configurado"
  | "placa_qrcode_instalada"
  | "piloto_ativo_alunos_reais"
  | "pix_real_confirmado"
  | "valor_validado"
  | "cliente_pagante"
  | "piloto_encerrado"
  // Legado (compatibilidade)
  | "convidado"
  | "acesso criado"
  | "onboarding iniciado"
  | "Pix configurado nos planos"
  | "planos configurados"
  | "link enviado"
  | "alunos cadastrados"
  | "Pix realizado"
  | "piloto ativo"
  | "convertido"
  | "perdido";

export type PilotListItem = Doc<"validationPilots"> & {
  leadName: string;
  ctId?: string;
  registeredStudentsCount: number;
  pixPaymentsCount: number;
  totalProcessedValue: number;
  lastActivityAt: number;
  isLeadOnly?: boolean;
  hasOpenBlocker?: boolean;
  openBlockerCount?: number;
};

function inferPilotStatusFromJourney(journey: PilotJourneySteps): PilotListStatus {
  if (journey.willingToPay) return "cliente_pagante";
  if (journey.realPixHappened) return "pix_real_confirmado";
  if (journey.studentsRegistered) return "piloto_ativo_alunos_reais";
  if (journey.linkSentToStudents) return "ct_configurado";
  if (journey.onboardingCompleted) return "ct_configurado";
  if (journey.accessCreated) return "piloto_aceito";
  return "piloto_aceito";
}

function journeyToChecklist(journey: PilotJourneySteps) {
  return {
    receivedInvite: true,
    createdAccess: journey.accessCreated,
    enteredPanel: journey.accessCreated,
    configuredPixOnPlans: journey.pixConfiguredOnPlans,
    configuredPlans: journey.onboardingCompleted,
    copiedLink: journey.linkSentToStudents,
    sentLinkToStudents: journey.linkSentToStudents,
    studentsRegistered: journey.studentsRegistered,
    firstPixHappened: journey.realPixHappened,
    understoodPanel: journey.accessCreated,
    acceptedToPay: journey.willingToPay,
  };
}

async function enrichPilotRecord(
  ctx: QueryCtx,
  pilot: Doc<"validationPilots">,
  lead: Doc<"crmLeads"> | null,
  openBlockerCount: number,
): Promise<PilotListItem> {
  const metrics = lead
    ? await computePilotCtMetrics(ctx, lead, pilot.lastInteractionAt)
    : {
        registeredStudentsCount: 0,
        pixPaymentsCount: 0,
        totalProcessedValue: 0,
        lastActivityAt: pilot.lastInteractionAt,
      };

  return {
    ...pilot,
    ...metrics,
    leadName: lead?.name ?? "Desconhecido",
    hasOpenBlocker: openBlockerCount > 0,
    openBlockerCount,
  };
}

async function buildSyntheticPilot(
  ctx: QueryCtx,
  lead: Doc<"crmLeads">,
  openBlockerCount: number,
): Promise<PilotListItem> {
  const ct = await resolveLeadCt(ctx, lead);
  const ctContext = await getLeadCtContext(ctx, lead);
  const conversations = await getLeadConversationSignals(ctx, lead._id);

  let onboarding: Doc<"ctOnboarding"> | null = null;
  if (ct) {
    onboarding =
      (await ctx.db
        .query("ctOnboarding")
        .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
        .unique()) ?? null;
  }

  const journey = computePilotJourneySteps(lead, {
    onboarding,
    ctContext,
    conversations,
  });
  const checklist = journeyToChecklist(journey);
  const now = Date.now();
  const metrics = await computePilotCtMetrics(ctx, lead, lead.updatedAt);

  return {
    _id: lead._id as unknown as Id<"validationPilots">,
    _creationTime: now,
    leadId: lead._id,
    status: inferPilotStatusFromJourney(journey),
    startDate: lead.pilotStartedAt ?? lead.updatedAt,
    objective: lead.mainPain?.trim() || "Ativação do CT no piloto",
    minGoal: lead.estimatedStudents
      ? `${lead.estimatedStudents} alunos cadastrados`
      : "Validar uso real no piloto",
    registeredStudentsCount: metrics.registeredStudentsCount,
    pixPaymentsCount: metrics.pixPaymentsCount,
    totalProcessedValue: metrics.totalProcessedValue,
    lastInteractionAt: lead.updatedAt,
    lastActivityAt: metrics.lastActivityAt,
    ...checklist,
    createdAt: lead.createdAt,
    updatedAt: lead.updatedAt,
    leadName: lead.name,
    isLeadOnly: true,
    hasOpenBlocker: openBlockerCount > 0,
    openBlockerCount,
  };
}

export function isLeadEligibleWithoutPilotRecord(
  lead: Doc<"crmLeads">,
  openBlockerCount: number,
): boolean {
  if (openBlockerCount > 0) return true;
  const status = normalizeLeadStatus(lead.status, lead);
  return PILOT_FUNNEL_CRM_STATUSES.has(status);
}

export async function listAllPilotItems(ctx: QueryCtx): Promise<PilotListItem[]> {
  const [pilots, leads, blockers] = await Promise.all([
    ctx.db.query("validationPilots").order("desc").collect(),
    ctx.db.query("crmLeads").collect(),
    ctx.db.query("validationOnboardingBlockers").collect(),
  ]);

  const leadById = new Map(leads.map((l) => [l._id, l]));
  const pilotLeadIds = new Set(pilots.map((p) => p.leadId));

  const openBlockersByLead = new Map<Id<"crmLeads">, number>();
  for (const blocker of blockers) {
    if (blocker.status !== "aberto" && blocker.status !== "em análise") {
      continue;
    }
    openBlockersByLead.set(blocker.leadId, (openBlockersByLead.get(blocker.leadId) ?? 0) + 1);
  }

  const items: PilotListItem[] = [];

  for (const pilot of pilots) {
    const lead = leadById.get(pilot.leadId) ?? null;
    const openBlockerCount = openBlockersByLead.get(pilot.leadId) ?? 0;
    items.push(await enrichPilotRecord(ctx, pilot, lead, openBlockerCount));
  }

  for (const lead of leads) {
    if (pilotLeadIds.has(lead._id)) continue;
    const openBlockerCount = openBlockersByLead.get(lead._id) ?? 0;
    if (!isLeadEligibleWithoutPilotRecord(lead, openBlockerCount)) continue;
    items.push(await buildSyntheticPilot(ctx, lead, openBlockerCount));
  }

  return items;
}
