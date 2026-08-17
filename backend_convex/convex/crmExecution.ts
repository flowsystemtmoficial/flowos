// @ts-nocheck
import { v } from "convex/values";
import { paginationOptsValidator } from "convex/server";
import { mutation, query } from "./_generated/server";
import type { Doc, Id } from "./_generated/dataModel";
import { assertAdminAccess } from "./utils";
import {
  CRM_LEAD_STATUSES,
  TERMINAL_STATUSES,
  computePilotJourneySteps,
  computeValidationLevel,
  crmLeadStatusValidator,
  crmNextActionValidator,
  crmPriorityValidator,
  endOfDayMs,
  normalizeLeadStatus,
  normalizeCrmNextAction,
  startOfDayMs,
  suggestNextAction,
  suggestNextActionDate,
  suggestPriority,
  isValidWhatsApp,
  type CrmLeadStatus,
} from "./lib/crmLeadLogic";
import {
  buildLeadPatchWithStatus,
  getLeadConversationSignals,
  findUserForLead,
  getLeadCtContext,
  getLeadPilot,
  resolveLeadCt,
  recordStatusHistory,
  recomputeLeadDerivedFields,
  syncLeadFieldsFromCt,
  syncLeadJourneyFromSources,
} from "./lib/crmLeadDb";

const listFiltersValidator = {
  adminPassword: v.string(),
  paginationOpts: paginationOptsValidator,
  search: v.optional(v.string()),
  status: v.optional(v.string()),
  priority: v.optional(crmPriorityValidator),
  nextAction: v.optional(crmNextActionValidator),
  city: v.optional(v.string()),
  modality: v.optional(v.string()),
  approachChannel: v.optional(v.string()),
  validWhatsAppOnly: v.optional(v.boolean()),
  withoutNextAction: v.optional(v.boolean()),
  pilotAccepted: v.optional(v.boolean()),
  configPending: v.optional(v.boolean()),
  noResponse: v.optional(v.boolean()),
  hasExistingSystem: v.optional(v.boolean()),
  minValidationLevel: v.optional(v.number()),
  dueBefore: v.optional(v.number()),
  dueAfter: v.optional(v.number()),
  internalResponsible: v.optional(v.string()),
};

function matchesFilters(
  lead: Doc<"crmLeads">,
  args: {
    search?: string;
    status?: string;
    priority?: string;
    nextAction?: string;
    city?: string;
    modality?: string;
    approachChannel?: string;
    validWhatsAppOnly?: boolean;
    withoutNextAction?: boolean;
    pilotAccepted?: boolean;
    configPending?: boolean;
    noResponse?: boolean;
    hasExistingSystem?: boolean;
    minValidationLevel?: number;
    dueBefore?: number;
    dueAfter?: number;
    internalResponsible?: string;
  },
): boolean {
  const normalizedStatus = normalizeLeadStatus(lead.status, lead);
  const search = args.search?.toLowerCase().trim() ?? "";
  if (search) {
    const hay = [
      lead.name,
      lead.ownerName,
      lead.city,
      lead.mainModality,
      ...(lead.modalities ?? []),
    ]
      .filter(Boolean)
      .join(" ")
      .toLowerCase();
    if (!hay.includes(search)) return false;
  }
  if (args.status && args.status !== "all" && normalizedStatus !== args.status) {
    return false;
  }
  if (args.priority && lead.priority !== args.priority) return false;
  if (args.nextAction && lead.nextAction !== args.nextAction) return false;
  if (args.city && lead.city !== args.city) return false;
  if (args.modality) {
    const mods = [lead.mainModality, ...(lead.modalities ?? [])].filter(Boolean);
    if (!mods.some((m) => m?.toLowerCase().includes(args.modality!.toLowerCase()))) {
      return false;
    }
  }
  if (args.approachChannel && lead.approachChannel !== args.approachChannel) {
    return false;
  }
  if (args.validWhatsAppOnly && !isValidWhatsApp(lead.whatsapp)) return false;
  if (args.withoutNextAction && lead.nextAction) return false;
  if (args.pilotAccepted && normalizedStatus !== "piloto_aceito") return false;
  if (args.configPending && normalizedStatus !== "configuracao_pendente") {
    return false;
  }
  if (args.noResponse && normalizedStatus !== "sem_resposta") return false;
  if (args.hasExistingSystem && normalizedStatus !== "ja_possui_sistema") {
    return false;
  }
  if (args.minValidationLevel != null && (lead.validationLevel ?? 0) < args.minValidationLevel) {
    return false;
  }
  if (args.dueBefore != null && (lead.nextActionDate ?? Infinity) > args.dueBefore) {
    return false;
  }
  if (args.dueAfter != null && (lead.nextActionDate ?? 0) < args.dueAfter) {
    return false;
  }
  if (
    args.internalResponsible &&
    args.internalResponsible !== "all" &&
    (lead.internalResponsible ?? "") !== args.internalResponsible
  ) {
    return false;
  }
  return true;
}

function isEligibleActionLead(lead: Doc<"crmLeads">): boolean {
  const status = normalizeLeadStatus(lead.status, lead);
  if (TERMINAL_STATUSES.includes(status as CrmLeadStatus)) return false;
  if (status === "sem_interesse" || status === "perdido") return false;
  if (!lead.nextAction) return false;
  return true;
}

type ActionWindow = "today" | "overdue" | "upcoming" | "all";

function matchesActionWindow(lead: Doc<"crmLeads">, window: ActionWindow, now: number): boolean {
  if (window === "all") return true;
  const date = lead.nextActionDate;
  if (date == null) return false;
  const startToday = startOfDayMs(now);
  const endToday = endOfDayMs(now);
  if (window === "today") return date >= startToday && date <= endToday;
  if (window === "overdue") return date < startToday;
  if (window === "upcoming") {
    const endUpcoming = endToday + 7 * 24 * 60 * 60 * 1000;
    return date > endToday && date <= endUpcoming;
  }
  return false;
}

function filterActionLeads(
  leads: Doc<"crmLeads">[],
  args: {
    window: ActionWindow;
    priority?: string;
    nextAction?: string;
    internalResponsible?: string;
  },
  now: number,
): Doc<"crmLeads">[] {
  const filterArgs = {
    priority: args.priority,
    nextAction: args.nextAction,
    internalResponsible: args.internalResponsible,
  };
  return leads
    .filter((l) => isEligibleActionLead(l))
    .filter((l) => matchesFilters(l, filterArgs))
    .filter((l) => matchesActionWindow(l, args.window, now))
    .sort((a, b) => (a.nextActionDate ?? 0) - (b.nextActionDate ?? 0));
}

function countActionLeadsByWindow(
  leads: Doc<"crmLeads">[],
  args: {
    priority?: string;
    nextAction?: string;
    internalResponsible?: string;
  },
  now: number,
): Record<ActionWindow, number> {
  const windows: ActionWindow[] = ["today", "overdue", "upcoming", "all"];
  const counts = { today: 0, overdue: 0, upcoming: 0, all: 0 };
  for (const window of windows) {
    counts[window] = filterActionLeads(leads, { ...args, window }, now).length;
  }
  return counts;
}

export const migrateCrmLeadStatuses = mutation({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const leads = await ctx.db.query("crmLeads").collect();
    let migrated = 0;

    for (const lead of leads) {
      const normalized = normalizeLeadStatus(lead.status, lead);
      const patch: Partial<Doc<"crmLeads">> = { updatedAt: Date.now() };

      if (normalized !== lead.status) {
        await recordStatusHistory(ctx, lead._id, lead.status, normalized);
        patch.status = normalized;
        migrated++;
      }

      if (!lead.nextAction) {
        patch.nextAction = suggestNextAction(normalized);
        patch.nextActionDate =
          lead.nextStepDate ?? lead.nextActionDate ?? suggestNextActionDate(normalized);
      } else if (!lead.nextActionDate && lead.nextStepDate) {
        patch.nextActionDate = lead.nextStepDate;
      }

      if (!lead.priority) {
        const conversations = await getLeadConversationSignals(ctx, lead._id);
        patch.priority = suggestPriority(lead, conversations);
      }

      if (Object.keys(patch).length > 1) {
        await ctx.db.patch(lead._id, patch);
      }

      await recomputeLeadDerivedFields(ctx, lead._id);
    }

    return { total: leads.length, statusMigrated: migrated };
  },
});

/** Detecta CT existente (perfil, convite, subdomínio) e grava vínculo no lead. */
export const syncCrmLeadCtLink = mutation({
  args: {
    adminPassword: v.string(),
    leadId: v.id("crmLeads"),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const lead = await ctx.db.get(args.leadId);
    if (!lead) throw new Error("Lead não encontrado");

    const ct = await resolveLeadCt(ctx, lead);
    if (!ct) {
      return { linked: false as const };
    }

    await syncLeadFieldsFromCt(ctx, args.leadId, ct);
    await syncLeadJourneyFromSources(ctx, args.leadId);
    await recomputeLeadDerivedFields(ctx, args.leadId);

    return {
      linked: true as const,
      ctId: ct._id,
      ctName: ct.name,
      subdomain: ct.subdomain ?? undefined,
    };
  },
});

export const linkCrmLeadToCtBySubdomain = mutation({
  args: {
    adminPassword: v.string(),
    leadId: v.id("crmLeads"),
    subdomain: v.string(),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const normalized = args.subdomain.toLowerCase().trim();
    if (!normalized) {
      throw new Error("Informe um subdomínio válido.");
    }

    const ct = await ctx.db
      .query("cts")
      .withIndex("by_subdomain", (q) => q.eq("subdomain", normalized))
      .first();

    if (!ct) {
      throw new Error(`Nenhum CT encontrado com subdomínio "${normalized}".`);
    }

    await ctx.db.patch(args.leadId, {
      subdomain: normalized,
      updatedAt: Date.now(),
    });
    await syncLeadFieldsFromCt(ctx, args.leadId, ct);
    await syncLeadJourneyFromSources(ctx, args.leadId);
    await recomputeLeadDerivedFields(ctx, args.leadId);

    return {
      ctId: ct._id,
      ctName: ct.name,
      subdomain: ct.subdomain,
    };
  },
});

export const updateCrmLead = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("crmLeads"),
    name: v.optional(v.string()),
    email: v.optional(v.string()),
    subdomain: v.optional(v.string()),
    ownerName: v.optional(v.string()),
    whatsapp: v.optional(v.string()),
    instagram: v.optional(v.string()),
    city: v.optional(v.string()),
    mainModality: v.optional(v.string()),
    estimatedStudents: v.optional(v.number()),
    modalities: v.optional(v.array(v.string())),
    approachChannel: v.optional(v.string()),
    status: v.optional(crmLeadStatusValidator),
    nextAction: v.optional(crmNextActionValidator),
    nextActionDate: v.optional(v.number()),
    nextActionNotes: v.optional(v.string()),
    priority: v.optional(crmPriorityValidator),
    validationLevel: v.optional(v.number()),
    validationLevelIsManual: v.optional(v.boolean()),
    painIntensity: v.optional(v.union(v.literal("fraca"), v.literal("média"), v.literal("forte"))),
    mainPain: v.optional(v.string()),
    currentTool: v.optional(v.string()),
    generalNotes: v.optional(v.string()),
    internalResponsible: v.optional(v.string()),
    hasStrongPain: v.optional(v.boolean()),
    willingToPay: v.optional(v.boolean()),
    accessCreated: v.optional(v.boolean()),
    linkSentToStudents: v.optional(v.boolean()),
    studentsRegistered: v.optional(v.boolean()),
    realPixHappened: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, id, ...updates } = args;
    const existing = await ctx.db.get(id);
    if (!existing) throw new Error("Lead não encontrado");

    const patch: Partial<Doc<"crmLeads">> = {
      ...(updates as Partial<Doc<"crmLeads">>),
      updatedAt: Date.now(),
    };

    if (updates.status) {
      const normalized = normalizeLeadStatus(updates.status, existing);
      patch.status = normalized;
      if (normalized !== existing.status) {
        await recordStatusHistory(ctx, id, existing.status, normalized);
        if (!updates.nextAction && !existing.nextAction) {
          patch.nextAction = suggestNextAction(normalized);
          patch.nextActionDate = updates.nextActionDate ?? suggestNextActionDate(normalized);
        }
      }
    }

    if (updates.validationLevel != null) {
      patch.validationLevelIsManual = updates.validationLevelIsManual ?? true;
    }

    if (updates.nextAction !== undefined) {
      patch.nextAction = normalizeCrmNextAction(updates.nextAction);
    }

    await ctx.db.patch(id, patch);
    if (!patch.validationLevelIsManual && !updates.validationLevel) {
      await recomputeLeadDerivedFields(ctx, id);
    }
  },
});

export const setQuickStatus = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("crmLeads"),
    status: crmLeadStatusValidator,
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const lead = await ctx.db.get(args.id);
    if (!lead) throw new Error("Lead não encontrado");

    const normalized = normalizeLeadStatus(args.status, lead);
    if (normalized === normalizeLeadStatus(lead.status, lead)) {
      return { ok: true };
    }

    await recordStatusHistory(ctx, args.id, lead.status, normalized);
    await ctx.db.patch(args.id, {
      ...buildLeadPatchWithStatus(lead, normalized, { setNextAction: true }),
    });
    await recomputeLeadDerivedFields(ctx, args.id);
    return { ok: true };
  },
});

export const listLeadsForCrm = query({
  args: listFiltersValidator,
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, paginationOpts, ...filters } = args;

    let leads = await ctx.db.query("crmLeads").order("desc").collect();
    leads = leads.filter((l) => matchesFilters(l, filters));

    leads.sort((a, b) => {
      const da = a.nextActionDate ?? Number.MAX_SAFE_INTEGER;
      const db = b.nextActionDate ?? Number.MAX_SAFE_INTEGER;
      return da - db;
    });

    const { numItems, cursor } = paginationOpts;
    const start = cursor ? parseInt(cursor, 10) : 0;
    const page = leads.slice(start, start + numItems);
    const nextIndex = start + numItems;

    return {
      page,
      isDone: nextIndex >= leads.length,
      continueCursor: String(nextIndex),
      totalFiltered: leads.length,
    };
  },
});

export const getTodayActions = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const now = Date.now();
    const leads = await ctx.db.query("crmLeads").collect();
    return filterActionLeads(
      leads,
      { window: "today", priority: undefined, nextAction: undefined },
      now,
    );
  },
});

export const getCrmActionLeads = query({
  args: {
    adminPassword: v.string(),
    window: v.union(
      v.literal("today"),
      v.literal("overdue"),
      v.literal("upcoming"),
      v.literal("all"),
    ),
    priority: v.optional(crmPriorityValidator),
    nextAction: v.optional(crmNextActionValidator),
    internalResponsible: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const now = Date.now();
    const leads = await ctx.db.query("crmLeads").collect();
    const { adminPassword, window, priority, nextAction, internalResponsible } = args;
    const filterArgs = { priority, nextAction, internalResponsible };
    return {
      leads: filterActionLeads(leads, { window, ...filterArgs }, now),
      counts: countActionLeadsByWindow(leads, filterArgs, now),
    };
  },
});

export const getCrmAlerts = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const now = Date.now();
    const threeDaysAgo = now - 3 * 24 * 60 * 60 * 1000;
    const leads = await ctx.db.query("crmLeads").collect();

    const withoutNextAction: Doc<"crmLeads">[] = [];
    const pilotNoConfig: Doc<"crmLeads">[] = [];
    const configuredNoLink: Doc<"crmLeads">[] = [];
    const linkNoStudents: Doc<"crmLeads">[] = [];
    const noResponseStale: Doc<"crmLeads">[] = [];
    const hotNoFollowUp: Doc<"crmLeads">[] = [];

    for (const lead of leads) {
      const status = normalizeLeadStatus(lead.status, lead);
      if (TERMINAL_STATUSES.includes(status as CrmLeadStatus)) continue;
      if (status === "sem_interesse" || status === "perdido") continue;

      if (!lead.nextAction && !["novo"].includes(status)) {
        withoutNextAction.push(lead);
      }
      if (["piloto_aceito", "acesso_criado"].includes(status) && !lead.accessCreated) {
        pilotNoConfig.push(lead);
      }
      if (status === "ct_configurado" && !lead.linkSentToStudents) {
        configuredNoLink.push(lead);
      }
      if (status === "link_enviado_alunos" && !lead.studentsRegistered) {
        linkNoStudents.push(lead);
      }
      if (status === "sem_resposta" && (lead.lastContactAt ?? lead.updatedAt) < threeDaysAgo) {
        noResponseStale.push(lead);
      }
      if (
        (lead.priority === "muito_alta" || lead.priority === "alta") &&
        lead.nextActionDate &&
        lead.nextActionDate < startOfDayMs(now)
      ) {
        hotNoFollowUp.push(lead);
      }
    }

    return {
      withoutNextAction: withoutNextAction.slice(0, 20),
      pilotNoConfig: pilotNoConfig.slice(0, 20),
      configuredNoLink: configuredNoLink.slice(0, 20),
      linkNoStudents: linkNoStudents.slice(0, 20),
      noResponseStale: noResponseStale.slice(0, 20),
      hotNoFollowUp: hotNoFollowUp.slice(0, 20),
      counts: {
        withoutNextAction: withoutNextAction.length,
        pilotNoConfig: pilotNoConfig.length,
        configuredNoLink: configuredNoLink.length,
        linkNoStudents: linkNoStudents.length,
        noResponseStale: noResponseStale.length,
        hotNoFollowUp: hotNoFollowUp.length,
      },
    };
  },
});

export const getCrmDashboard = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const leads = await ctx.db.query("crmLeads").collect();
    const now = Date.now();
    const endToday = endOfDayMs(now);
    const startTomorrow = startOfDayMs(now) + 24 * 60 * 60 * 1000;
    const endTomorrow = endOfDayMs(startTomorrow);

    const countByStatus = (s: CrmLeadStatus) =>
      leads.filter((l) => normalizeLeadStatus(l.status, l) === s).length;

    const metrics = {
      total: leads.length,
      novo: countByStatus("novo"),
      contatado: countByStatus("contatado"),
      sem_resposta: countByStatus("sem_resposta"),
      respondeu: countByStatus("respondeu"),
      dor_identificada: countByStatus("dor_identificada"),
      piloto_aceito: countByStatus("piloto_aceito"),
      acesso_criado: countByStatus("acesso_criado"),
      ct_configurado: countByStatus("ct_configurado"),
      link_enviado_alunos: countByStatus("link_enviado_alunos"),
      alunos_cadastrados: countByStatus("alunos_cadastrados"),
      pix_real: countByStatus("pix_real"),
      cliente_pagante: countByStatus("cliente_pagante"),
    };

    const funnelSteps = [
      { key: "total", label: "Leads", count: metrics.total },
      {
        key: "respondeu",
        label: "Responderam",
        count:
          metrics.respondeu +
          metrics.dor_identificada +
          metrics.piloto_aceito +
          metrics.acesso_criado +
          metrics.ct_configurado +
          metrics.link_enviado_alunos +
          metrics.alunos_cadastrados +
          metrics.pix_real +
          metrics.cliente_pagante,
      },
      {
        key: "dor",
        label: "Dor identificada",
        count:
          metrics.dor_identificada +
          metrics.piloto_aceito +
          metrics.acesso_criado +
          metrics.ct_configurado +
          metrics.link_enviado_alunos +
          metrics.alunos_cadastrados +
          metrics.pix_real +
          metrics.cliente_pagante,
      },
      {
        key: "piloto",
        label: "Piloto aceito",
        count:
          metrics.piloto_aceito +
          metrics.acesso_criado +
          metrics.ct_configurado +
          metrics.link_enviado_alunos +
          metrics.alunos_cadastrados +
          metrics.pix_real +
          metrics.cliente_pagante,
      },
      {
        key: "configurado",
        label: "Configurado",
        count:
          metrics.ct_configurado +
          metrics.link_enviado_alunos +
          metrics.alunos_cadastrados +
          metrics.pix_real +
          metrics.cliente_pagante,
      },
      {
        key: "link",
        label: "Link enviado",
        count:
          metrics.link_enviado_alunos +
          metrics.alunos_cadastrados +
          metrics.pix_real +
          metrics.cliente_pagante,
      },
      { key: "pix", label: "Pix real", count: metrics.pix_real + metrics.cliente_pagante },
      { key: "pagante", label: "Pagante", count: metrics.cliente_pagante },
    ];

    const funnelWithRates = funnelSteps.map((step, i) => {
      const prev = i > 0 ? funnelSteps[i - 1].count : step.count;
      const rate = prev > 0 ? Math.round((step.count / prev) * 100) : 0;
      return { ...step, conversionRate: i === 0 ? 100 : rate };
    });

    const todayPending = leads.filter((l) => {
      const status = normalizeLeadStatus(l.status, l);
      if (TERMINAL_STATUSES.includes(status as CrmLeadStatus)) return false;
      if (status === "sem_interesse" || status === "perdido") return false;
      return !!l.nextAction && !!l.nextActionDate && l.nextActionDate <= endToday;
    }).length;

    const stuckPilots = leads.filter((l) => {
      const s = normalizeLeadStatus(l.status, l);
      return ["piloto_aceito", "acesso_criado"].includes(s) && !l.linkSentToStudents;
    }).length;

    const withoutNextAction = leads.filter(
      (l) =>
        !l.nextAction &&
        !TERMINAL_STATUSES.includes(normalizeLeadStatus(l.status, l) as CrmLeadStatus),
    ).length;

    const noResponseFollowUp = countByStatus("sem_resposta");

    const hotLeads = leads.filter(
      (l) => l.priority === "muito_alta" || l.priority === "alta",
    ).length;

    const linkNotSent = leads.filter((l) => {
      const s = normalizeLeadStatus(l.status, l);
      return s === "ct_configurado" && !l.linkSentToStudents;
    }).length;

    const pixReal = leads.filter(
      (l) => normalizeLeadStatus(l.status, l) === "pix_real" || l.realPixHappened,
    ).length;

    const dueTomorrow = leads.filter(
      (l) =>
        l.nextActionDate != null &&
        l.nextActionDate >= startTomorrow &&
        l.nextActionDate <= endTomorrow,
    ).length;

    return {
      metrics,
      funnelWithRates,
      summaryCards: {
        todayPending,
        stuckPilots,
        withoutNextAction,
        noResponseFollowUp,
        hotLeads,
        linkNotSent,
        pixReal,
        dueTomorrow,
      },
    };
  },
});

export const getCrmLeadFull = query({
  args: { adminPassword: v.string(), id: v.id("crmLeads") },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const lead = await ctx.db.get(args.id);
    if (!lead) return null;

    const notes = await ctx.db
      .query("crmNotes")
      .withIndex("by_lead", (q) => q.eq("leadId", args.id))
      .order("desc")
      .collect();

    const history = await ctx.db
      .query("crmStatusHistory")
      .withIndex("by_lead", (q) => q.eq("leadId", args.id))
      .order("desc")
      .collect();

    const conversations = await ctx.db
      .query("validationConversations")
      .withIndex("by_lead", (q) => q.eq("leadId", args.id))
      .order("desc")
      .collect();

    const featureRequests = await ctx.db
      .query("validationFeatureRequests")
      .withIndex("by_lead", (q) => q.eq("leadId", args.id))
      .collect();

    const onboardingBlockers = await ctx.db
      .query("validationOnboardingBlockers")
      .withIndex("by_lead", (q) => q.eq("leadId", args.id))
      .collect();

    const pilot = await getLeadPilot(ctx, args.id);
    const ctContext = await getLeadCtContext(ctx, lead);
    const convSignals = conversations.map((c) => ({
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

    const computed = computeValidationLevel(
      lead,
      convSignals,
      pilot
        ? {
            status: pilot.status,
            studentsRegistered: pilot.studentsRegistered,
            firstPixHappened: pilot.firstPixHappened,
            acceptedToPay: pilot.acceptedToPay,
          }
        : null,
      ctContext,
    );

    let invitation = null;
    let ct = null;
    let onboarding = null;
    let user = null;

    if (lead.email) {
      invitation = await ctx.db
        .query("invitations")
        .withIndex("by_email", (q) => q.eq("email", lead.email!))
        .filter((q) => q.neq(q.field("status"), "revoked"))
        .order("desc")
        .first();
      user = await findUserForLead(ctx, lead, invitation);
    }

    ct = await resolveLeadCt(ctx, lead, invitation);

    if (ct) {
      onboarding = await ctx.db
        .query("ctOnboarding")
        .withIndex("by_ct", (q) => q.eq("ctId", ct!._id))
        .unique();
    }

    const pilotJourney = computePilotJourneySteps(lead, {
      pilot,
      ct,
      onboarding,
      ctContext,
      conversations: convSignals,
    });

    return {
      ...lead,
      notes,
      history,
      conversations,
      featureRequests,
      onboardingBlockers,
      pilot,
      ct,
      onboarding,
      invitation,
      user,
      pilotJourney,
      computedValidationLevel: computed.level,
      computedValidationReasons: computed.reasons,
      suggestedPriority: suggestPriority(lead, convSignals),
      displayStatus: normalizeLeadStatus(lead.status, lead),
    };
  },
});

export const listCrmFilterOptions = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const leads = await ctx.db.query("crmLeads").collect();
    const cities = [...new Set(leads.map((l) => l.city).filter(Boolean))].sort();
    const modalities = [
      ...new Set(
        leads.flatMap((l) => [
          ...(l.modalities ?? []),
          ...(l.mainModality ? [l.mainModality] : []),
        ]),
      ),
    ].sort();
    const responsibles = [
      ...new Set(leads.map((l) => l.internalResponsible).filter(Boolean) as string[]),
    ].sort();
    return {
      cities,
      modalities,
      statuses: CRM_LEAD_STATUSES,
      responsibles,
    };
  },
});
