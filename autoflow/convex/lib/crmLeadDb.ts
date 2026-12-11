import type { MutationCtx, QueryCtx } from "../_generated/server";
import type { Doc, Id } from "../_generated/dataModel";
import {
  computePilotJourneySteps,
  computeValidationLevel,
  normalizeLeadStatus,
  pilotJourneyStepsToLeadPatch,
  suggestNextAction,
  suggestNextActionDate,
  suggestPriority,
  type ConversationSignals,
  type CtContext,
} from "./crmLeadLogic";

export async function recordStatusHistory(
  ctx: MutationCtx,
  leadId: Id<"crmLeads">,
  oldStatus: string | undefined,
  newStatus: string,
): Promise<void> {
  if (oldStatus === newStatus) return;
  await ctx.db.insert("crmStatusHistory", {
    leadId,
    oldStatus,
    newStatus,
    createdAt: Date.now(),
  });
}

export async function getLeadConversationSignals(
  ctx: QueryCtx | MutationCtx,
  leadId: Id<"crmLeads">,
): Promise<ConversationSignals[]> {
  const conversations = await ctx.db
    .query("validationConversations")
    .withIndex("by_lead", (q) => q.eq("leadId", leadId))
    .collect();
  return conversations.map((c) => ({
    talkedRealFacts: c.talkedRealFacts,
    painsIdentified: c.painsIdentified,
    askedToSeeSystem: c.askedToSeeSystem,
    acceptedPilot: c.acceptedPilot,
    createdAccess: c.createdAccess,
    sentLinkToStudents: c.sentLinkToStudents,
    hadRealPix: c.hadRealPix,
    acceptedToPay: c.acceptedToPay,
    askedAboutPrice: c.askedAboutPrice,
  }));
}

function normalizeLeadEmail(email: string): string {
  return email.trim().toLowerCase();
}

function normalizePhoneDigits(phone: string): string {
  const digits = phone.replace(/\D/g, "");
  return digits.length > 11 ? digits.slice(-11) : digits;
}

function normalizeNameKey(name: string): string {
  return name.trim().toLowerCase().replace(/\s+/g, " ");
}

async function findInvitationForLeadEmail(
  ctx: QueryCtx | MutationCtx,
  email: string,
): Promise<Doc<"invitations"> | null> {
  const candidates = [
    email,
    normalizeLeadEmail(email),
  ].filter((v, i, arr) => v && arr.indexOf(v) === i);

  for (const candidate of candidates) {
    const inv = await ctx.db
      .query("invitations")
      .withIndex("by_email", (q) => q.eq("email", candidate))
      .filter((q) => q.neq(q.field("status"), "revoked"))
      .order("desc")
      .first();
    if (inv) return inv;
  }
  return null;
}

/** Admin do FightFlow com mesmo nome do ownerName do lead (ex.: perfil /perfil). */
async function resolveLeadCtByOwnerUser(
  ctx: QueryCtx | MutationCtx,
  lead: Doc<"crmLeads">,
): Promise<Doc<"cts"> | null> {
  if (!lead.ownerName) return null;
  const ownerKey = normalizeNameKey(lead.ownerName);

  const admins = await ctx.db
    .query("users")
    .filter((q) => q.eq(q.field("role"), "admin"))
    .collect();

  const matchedAdmin = admins.find(
    (u) => normalizeNameKey(u.name) === ownerKey,
  );
  if (matchedAdmin?.ctId) {
    return (await ctx.db.get(matchedAdmin.ctId)) ?? null;
  }

  return null;
}

async function resolveLeadCtByHeuristics(
  ctx: QueryCtx | MutationCtx,
  lead: Doc<"crmLeads">,
): Promise<Doc<"cts"> | null> {
  const byOwnerUser = await resolveLeadCtByOwnerUser(ctx, lead);
  if (byOwnerUser) return byOwnerUser;

  const cts = await ctx.db.query("cts").collect();

  if (lead.whatsapp) {
    const leadPhone = normalizePhoneDigits(lead.whatsapp);
    if (leadPhone.length >= 10) {
      const byPhone = cts.find(
        (ct) => ct.phone && normalizePhoneDigits(ct.phone) === leadPhone,
      );
      if (byPhone) return byPhone;
    }
  }

  const leadName = normalizeNameKey(lead.name);
  const byCtName = cts.find((ct) => normalizeNameKey(ct.name) === leadName);
  if (byCtName) return byCtName;

  if (lead.ownerName) {
    const ownerKey = normalizeNameKey(lead.ownerName);
    const byOwner = cts.find(
      (ct) => normalizeNameKey(ct.ownerName) === ownerKey,
    );
    if (byOwner) return byOwner;
  }

  if (lead.email) {
    const emailKey = normalizeLeadEmail(lead.email);
    const byCtEmail = cts.find(
      (ct) => ct.email && normalizeLeadEmail(ct.email) === emailKey,
    );
    if (byCtEmail) return byCtEmail;
  }

  return null;
}

export async function findUserForLead(
  ctx: QueryCtx | MutationCtx,
  lead: Doc<"crmLeads">,
  invitation?: Doc<"invitations"> | null,
): Promise<Doc<"users"> | null> {
  if (!lead.email) return null;
  const normalized = normalizeLeadEmail(lead.email);

  if (invitation?.ctId) {
    const scoped = await ctx.db
      .query("users")
      .withIndex("by_ct_email", (q) =>
        q.eq("ctId", invitation.ctId!).eq("email", normalized),
      )
      .unique();
    if (scoped) return scoped;
  }

  const usersByNormalized = await ctx.db
    .query("users")
    .withIndex("by_email", (q) => q.eq("email", normalized))
    .collect();

  const users =
    usersByNormalized.length > 0
      ? usersByNormalized
      : await ctx.db
          .query("users")
          .withIndex("by_email", (q) => q.eq("email", lead.email!))
          .collect();

  if (users.length === 0) return null;
  if (users.length === 1) return users[0];

  const admins = users.filter((u) => u.role === "admin");
  if (admins.length > 0) {
    return admins.sort((a, b) => b.createdAt - a.createdAt)[0];
  }

  return users.sort((a, b) => b.createdAt - a.createdAt)[0];
}

/** Resolve CT vinculado ao lead: subdomínio, convite ou usuário admin criado. */
export async function resolveLeadCt(
  ctx: QueryCtx | MutationCtx,
  lead: Doc<"crmLeads">,
  invitation?: Doc<"invitations"> | null,
): Promise<Doc<"cts"> | null> {
  if (lead.subdomain) {
    const normalized = lead.subdomain.toLowerCase().trim();
    const bySubdomain = await ctx.db
      .query("cts")
      .withIndex("by_subdomain", (q) => q.eq("subdomain", normalized))
      .first();
    if (bySubdomain) return bySubdomain;
  }

  if (lead.email) {
    let inv = invitation;
    if (!inv) {
      inv = await findInvitationForLeadEmail(ctx, lead.email);
    }

    if (inv?.ctId) {
      const byInvitation = await ctx.db.get(inv.ctId);
      if (byInvitation) return byInvitation;
    }

    const user = await findUserForLead(ctx, lead, inv);
    if (user?.ctId) {
      const byUser = await ctx.db.get(user.ctId);
      if (byUser) return byUser;
    }
  }

  return await resolveLeadCtByHeuristics(ctx, lead);
}

/** Atualiza campos do lead para refletir o CT encontrado (subdomínio/e-mail). */
export async function syncLeadFieldsFromCt(
  ctx: MutationCtx,
  leadId: Id<"crmLeads">,
  ct: Doc<"cts">,
): Promise<void> {
  const lead = await ctx.db.get(leadId);
  if (!lead) return;

  const patch: Partial<Doc<"crmLeads">> = { updatedAt: Date.now() };

  if (ct.subdomain && !lead.subdomain) {
    patch.subdomain = ct.subdomain;
  }

  if (!lead.email) {
    if (ct.email) {
      patch.email = ct.email;
    } else {
      const admin = await ctx.db
        .query("users")
        .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
        .filter((q) => q.eq(q.field("role"), "admin"))
        .first();
      if (admin?.email) {
        patch.email = admin.email;
      }
    }
  }

  if (Object.keys(patch).length > 1) {
    await ctx.db.patch(leadId, patch);
  }
}

export async function countCtClients(
  ctx: QueryCtx | MutationCtx,
  ctId: Id<"cts">,
): Promise<number> {
  const clients = await ctx.db
    .query("clients")
    .withIndex("by_agency", (q) => q.eq("agencyId", ctId))
    .collect();
  return clients.length;
}

async function computeCtLastActivityAt(
  ctx: QueryCtx | MutationCtx,
  ctId: Id<"cts">,
  fallback: number,
): Promise<number> {
  let last = fallback;

  const vehicles = await ctx.db
    .query("vehicles")
    .withIndex("by_agency", (q) => q.eq("agencyId", ctId))
    .collect();

  for (const vehicle of vehicles) {
    if (vehicle.createdAt > last) last = vehicle.createdAt;
    if (vehicle.updatedAt > last) last = vehicle.updatedAt;
  }

  const clients = await ctx.db
    .query("clients")
    .withIndex("by_agency", (q) => q.eq("agencyId", ctId))
    .collect();

  for (const client of clients) {
    if (client.updatedAt > last) last = client.updatedAt;
  }

  const installments = await ctx.db
    .query("vehicleInstallments")
    .withIndex("by_agency", (q) => q.eq("agencyId", ctId))
    .collect();

  for (const installment of installments) {
    if (installment.updatedAt > last) last = installment.updatedAt;
    if (installment.paidAt) {
      const paidMs = Date.parse(installment.paidAt);
      if (!Number.isNaN(paidMs) && paidMs > last) last = paidMs;
    }
  }

  return last;
}

export type PilotCtMetrics = {
  ctId?: string;
  registeredStudentsCount: number;
  pixPaymentsCount: number;
  totalProcessedValue: number;
  lastActivityAt: number;
};

/** Métricas reais do CT vinculado ao lead (clientes, parcelas Pix e volume). */
export async function computePilotCtMetrics(
  ctx: QueryCtx | MutationCtx,
  lead: Doc<"crmLeads">,
  pilotLastInteractionAt: number,
): Promise<PilotCtMetrics> {
  const empty: PilotCtMetrics = {
    registeredStudentsCount: 0,
    pixPaymentsCount: 0,
    totalProcessedValue: 0,
    lastActivityAt: pilotLastInteractionAt,
  };

  const ct = await resolveLeadCt(ctx, lead);
  if (!ct) return empty;

  const registeredStudentsCount = await countCtClients(ctx, ct._id);

  const paidInstallments = await ctx.db
    .query("vehicleInstallments")
    .withIndex("by_agency_status", (q) =>
      q.eq("agencyId", ct._id).eq("status", "paid"),
    )
    .collect();

  let pixPaymentsCount = 0;
  let totalProcessedValue = 0;
  for (const installment of paidInstallments) {
    totalProcessedValue += installment.paidAmount || installment.expectedAmount || 0;
    if (installment.paymentMethod === "pix") {
      pixPaymentsCount += 1;
    }
  }

  const lastActivityAt = await computeCtLastActivityAt(
    ctx,
    ct._id,
    Math.max(pilotLastInteractionAt, lead.updatedAt),
  );

  return {
    ctId: ct._id,
    registeredStudentsCount,
    pixPaymentsCount,
    totalProcessedValue,
    lastActivityAt,
  };
}

export async function getLeadCtContext(
  ctx: QueryCtx | MutationCtx,
  lead: Doc<"crmLeads">,
): Promise<CtContext | null> {
  const ct = await resolveLeadCt(ctx, lead);
  if (!ct) return null;

  const onboarding = await ctx.db
    .query("ctOnboarding")
    .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
    .unique();

  return {
    onboardingCompleted: onboarding?.status === "completed",
    studentCount: await countCtClients(ctx, ct._id),
  };
}

export async function getLeadPilot(
  ctx: QueryCtx | MutationCtx,
  leadId: Id<"crmLeads">,
) {
  return await ctx.db
    .query("validationPilots")
    .withIndex("by_lead", (q) => q.eq("leadId", leadId))
    .first();
}

/** Sincroniza flags da jornada do piloto no lead a partir do piloto, CT e conversas. */
export async function syncLeadJourneyFromSources(
  ctx: MutationCtx,
  leadId: Id<"crmLeads">,
): Promise<void> {
  const lead = await ctx.db.get(leadId);
  if (!lead) return;

  const pilot = await getLeadPilot(ctx, leadId);
  const ct = await resolveLeadCt(ctx, lead);
  const ctContext = await getLeadCtContext(ctx, lead);
  const conversations = await getLeadConversationSignals(ctx, leadId);

  let onboarding: Doc<"ctOnboarding"> | null = null;
  if (ct) {
    onboarding =
      (await ctx.db
        .query("ctOnboarding")
        .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
        .unique()) ?? null;
  }

  const journey = computePilotJourneySteps(lead, {
    pilot,
    ct,
    onboarding,
    ctContext,
    conversations,
  });
  const patch = pilotJourneyStepsToLeadPatch(lead, journey);
  if (Object.keys(patch).length > 0) {
    await ctx.db.patch(leadId, patch);
  }
}

export async function recomputeLeadDerivedFields(
  ctx: MutationCtx,
  leadId: Id<"crmLeads">,
): Promise<void> {
  const lead = await ctx.db.get(leadId);
  if (!lead) return;

  const conversations = await getLeadConversationSignals(ctx, leadId);
  const pilot = await getLeadPilot(ctx, leadId);
  const ct = await getLeadCtContext(ctx, lead);

  const updates: Partial<Doc<"crmLeads">> = { updatedAt: Date.now() };

  if (!lead.validationLevelIsManual) {
    const { level } = computeValidationLevel(
      lead,
      conversations,
      pilot
        ? {
            status: pilot.status,
            studentsRegistered: pilot.studentsRegistered,
            firstPixHappened: pilot.firstPixHappened,
            acceptedToPay: pilot.acceptedToPay,
          }
        : null,
      ct,
    );
    updates.validationLevel = level;
  }

  if (!lead.priority) {
    updates.priority = suggestPriority(lead, conversations);
  }

  const maxConvDate = await ctx.db
    .query("validationConversations")
    .withIndex("by_lead", (q) => q.eq("leadId", leadId))
    .collect();
  const lastConv = maxConvDate.reduce(
    (max, c) => Math.max(max, c.date),
    lead.lastContactAt ?? 0,
  );
  if (lastConv > (lead.lastContactAt ?? 0)) {
    updates.lastContactAt = lastConv;
  }

  await ctx.db.patch(leadId, updates);
}

export function buildLeadPatchWithStatus(
  lead: Doc<"crmLeads">,
  newStatus: string,
  options?: {
    setNextAction?: boolean;
    nextActionDate?: number;
  },
): Partial<Doc<"crmLeads">> {
  const normalized = normalizeLeadStatus(newStatus, lead);
  const patch: Partial<Doc<"crmLeads">> = {
    status: normalized,
    updatedAt: Date.now(),
  };

  if (options?.setNextAction !== false && !lead.nextAction) {
    patch.nextAction = suggestNextAction(normalized);
    patch.nextActionDate =
      options?.nextActionDate ?? suggestNextActionDate(normalized);
  }

  const contactStatuses = [
    "contatado",
    "respondeu",
    "sem_resposta",
    "dor_identificada",
  ];
  if (contactStatuses.includes(normalized)) {
    patch.lastContactAt = Date.now();
  }

  return patch;
}
