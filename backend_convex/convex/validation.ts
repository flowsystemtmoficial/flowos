import { v } from "convex/values";
import { paginationOptsValidator } from "convex/server";
import { mutation, query } from "./_generated/server";
import { assertAdminAccess } from "./utils";
import {
  buildLeadPatchWithStatus,
  getLeadPilot,
  recordStatusHistory,
  recomputeLeadDerivedFields,
  syncLeadJourneyFromSources,
} from "./lib/crmLeadDb";
import { listAllPilotItems } from "./lib/pilotList";
import {
  crmLeadStatusValidator,
  crmNextActionValidator,
  crmPriorityValidator,
  normalizeLeadStatus,
  normalizeCrmNextAction,
  pilotStatusToLeadPatch,
  suggestNextAction,
} from "./lib/crmLeadLogic";
// --- Queries ---

export const getValidationMetrics = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);

    const leads = await ctx.db.query("crmLeads").collect();

    const metrics = {
      totalMapeados: leads.length,
      conversasRealizadas: 0,
      dorForte: leads.filter((l) => l.hasStrongPain).length,
      emPiloto: leads.filter(
        (l) =>
          normalizeLeadStatus(l.status, l) === "piloto_aceito" ||
          normalizeLeadStatus(l.status, l) === "acesso_criado" ||
          normalizeLeadStatus(l.status, l) === "configuracao_pendente",
      ).length,
      acessoCriado: leads.filter((l) => l.accessCreated).length,
      linkEnviadoAlunos: leads.filter((l) => l.linkSentToStudents).length,
      alunosCadastrados: leads.filter((l) => l.studentsRegistered).length,
      pixReal: leads.filter((l) => l.realPixHappened).length,
      aceitouPagar: leads.filter((l) => l.willingToPay).length,
    };

    // Funil por nível de validação
    const funnel = Array.from({ length: 10 }, (_, i) => ({
      level: i + 1,
      count: leads.filter((l) => (l.validationLevel || 0) >= i + 1).length,
      label: getLevelLabel(i + 1),
    }));

    return { metrics, funnel };
  },
});

function getLevelLabel(level: number) {
  const labels: Record<number, string> = {
    1: "Respondeu mensagem",
    2: "Explicou a dor",
    3: "Pediu para ver o sistema",
    4: "Aceitou piloto",
    5: "Criou acesso",
    6: "Pix configurado nos planos",
    7: "Mandou link para alunos",
    8: "Alunos se cadastraram",
    9: "Pix real aconteceu",
    10: "Aceitou pagar mensalidade",
  };
  return labels[level] || `Nível ${level}`;
}

export const listValidationLeads = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    return await ctx.db.query("crmLeads").order("desc").collect();
  },
});

export const listValidationLeadsPaginated = query({
  args: {
    adminPassword: v.string(),
    paginationOpts: paginationOptsValidator,
    search: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);

    const search = args.search?.toLowerCase().trim() ?? "";
    if (!search) {
      return await ctx.db.query("crmLeads").order("desc").paginate(args.paginationOpts);
    }

    let leads = await ctx.db.query("crmLeads").order("desc").collect();

    leads = leads.filter(
      (l) =>
        l.name.toLowerCase().includes(search) ||
        (l.ownerName?.toLowerCase().includes(search) ?? false),
    );

    const { numItems, cursor } = args.paginationOpts;
    const start = cursor ? parseInt(cursor, 10) : 0;
    const page = leads.slice(start, start + numItems);
    const nextIndex = start + numItems;

    return {
      page,
      isDone: nextIndex >= leads.length,
      continueCursor: String(nextIndex),
    };
  },
});

export const listConversationsPaginated = query({
  args: {
    adminPassword: v.string(),
    paginationOpts: paginationOptsValidator,
    leadId: v.optional(v.id("crmLeads")),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);

    let conversations = args.leadId
      ? await ctx.db
          .query("validationConversations")
          .withIndex("by_lead", (q) => q.eq("leadId", args.leadId!))
          .order("desc")
          .collect()
      : await ctx.db.query("validationConversations").order("desc").collect();

    const leadIds = [...new Set(conversations.map((c) => c.leadId))];
    const leads = await Promise.all(leadIds.map((id) => ctx.db.get(id)));
    const leadNameById = new Map(
      leadIds.map((id, i) => [id, leads[i]?.name || "Desconhecido"] as const),
    );

    const enriched = conversations.map((c) => ({
      ...c,
      leadName: leadNameById.get(c.leadId) ?? "Desconhecido",
    }));

    const { numItems, cursor } = args.paginationOpts;
    const start = cursor ? parseInt(cursor, 10) : 0;
    const page = enriched.slice(start, start + numItems);
    const nextIndex = start + numItems;

    return {
      page,
      isDone: nextIndex >= enriched.length,
      continueCursor: String(nextIndex),
    };
  },
});

export const listConversations = query({
  args: { adminPassword: v.string(), leadId: v.optional(v.id("crmLeads")) },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);

    const conversations = args.leadId
      ? await ctx.db
          .query("validationConversations")
          .withIndex("by_lead", (q) => q.eq("leadId", args.leadId!))
          .order("desc")
          .collect()
      : await ctx.db.query("validationConversations").order("desc").collect();

    const leadIds = [...new Set(conversations.map((c) => c.leadId))];
    const leads = await Promise.all(leadIds.map((id) => ctx.db.get(id)));
    const leadNameById = new Map(
      leadIds.map((id, i) => [id, leads[i]?.name || "Desconhecido"] as const),
    );

    return conversations.map((c) => ({
      ...c,
      leadName: leadNameById.get(c.leadId) ?? "Desconhecido",
    }));
  },
});

export const listFeatureRequests = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const requests = await ctx.db.query("validationFeatureRequests").order("desc").collect();
    const leadIds = [...new Set(requests.map((r) => r.leadId))];
    const leads = await Promise.all(leadIds.map((id) => ctx.db.get(id)));
    const leadNameById = new Map(
      leadIds.map((id, i) => [id, leads[i]?.name || "Desconhecido"] as const),
    );
    return requests.map((r) => ({
      ...r,
      leadName: leadNameById.get(r.leadId) ?? "Desconhecido",
    }));
  },
});

export const listLearnings = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    return await ctx.db.query("validationLearnings").order("desc").collect();
  },
});

export const listScripts = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    return await ctx.db.query("validationScripts").order("desc").collect();
  },
});

export const listDecisions = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    return await ctx.db.query("validationDecisions").order("desc").collect();
  },
});

export const listPilots = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    return await listAllPilotItems(ctx);
  },
});

export const listOnboardingBlockers = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const blockers = await ctx.db.query("validationOnboardingBlockers").order("desc").collect();
    const leadIds = [...new Set(blockers.map((b) => b.leadId))];
    const leads = await Promise.all(leadIds.map((id) => ctx.db.get(id)));
    const leadNameById = new Map(
      leadIds.map((id, i) => [id, leads[i]?.name || "Desconhecido"] as const),
    );
    return blockers.map((b) => ({
      ...b,
      leadName: leadNameById.get(b.leadId) ?? "Desconhecido",
    }));
  },
});

// --- Mutations ---

export const updateLeadValidation = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("crmLeads"),
    name: v.optional(v.string()),
    ownerName: v.optional(v.string()),
    whatsapp: v.optional(v.string()),
    city: v.optional(v.string()),
    mainModality: v.optional(v.string()),
    estimatedStudents: v.optional(v.number()),
    leadOrigin: v.optional(v.string()),
    status: v.optional(crmLeadStatusValidator),
    validationLevel: v.optional(v.number()),
    validationLevelIsManual: v.optional(v.boolean()),
    nextAction: v.optional(crmNextActionValidator),
    nextActionDate: v.optional(v.number()),
    nextActionNotes: v.optional(v.string()),
    priority: v.optional(crmPriorityValidator),
    painIntensity: v.optional(v.union(v.literal("fraca"), v.literal("média"), v.literal("forte"))),
    mainPain: v.optional(v.string()),
    currentTool: v.optional(v.string()),
    generalNotes: v.optional(v.string()),
    nextStep: v.optional(v.string()),
    nextStepDate: v.optional(v.number()),
    internalResponsible: v.optional(v.string()),
    hasStrongPain: v.optional(v.boolean()),
    commitmentScore: v.optional(v.number()),
    willingToPay: v.optional(v.boolean()),
    accessCreated: v.optional(v.boolean()),
    linkSentToStudents: v.optional(v.boolean()),
    studentsRegistered: v.optional(v.boolean()),
    realPixHappened: v.optional(v.boolean()),
    pilotStartedAt: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, id, ...updates } = args;
    const existing = await ctx.db.get(id);
    if (!existing) throw new Error("Lead não encontrado");

    const patch: Record<string, unknown> = { ...updates, updatedAt: Date.now() };
    if (updates.status) {
      const normalized = normalizeLeadStatus(updates.status, existing);
      patch.status = normalized;
      if (normalized !== existing.status) {
        await recordStatusHistory(ctx, id, existing.status, normalized);
      }
    }

    if (updates.nextAction !== undefined) {
      patch.nextAction = normalizeCrmNextAction(updates.nextAction);
    }

    await ctx.db.patch(id as any, patch as any);
    await recomputeLeadDerivedFields(ctx, id);
  },
});

export const createValidationLead = mutation({
  args: {
    adminPassword: v.string(),
    name: v.string(),
    ownerName: v.optional(v.string()),
    whatsapp: v.string(),
    city: v.string(),
    mainModality: v.optional(v.string()),
    estimatedStudents: v.optional(v.number()),
    leadOrigin: v.optional(v.string()),
    status: v.optional(crmLeadStatusValidator),
    validationLevel: v.optional(v.number()),
    painIntensity: v.optional(v.union(v.literal("fraca"), v.literal("média"), v.literal("forte"))),
    mainPain: v.optional(v.string()),
    currentTool: v.optional(v.string()),
    generalNotes: v.optional(v.string()),
    nextStep: v.optional(v.string()),
    nextStepDate: v.optional(v.number()),
    internalResponsible: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, ...data } = args;
    const status = normalizeLeadStatus(data.status ?? "novo");
    const leadId = await ctx.db.insert("crmLeads", {
      ...data,
      status,
      instagram: "",
      modalities: data.mainModality ? [data.mainModality] : [],
      nextAction: suggestNextAction(status),
      nextActionDate: Date.now(),
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
    await recordStatusHistory(ctx, leadId, undefined, status);
    await recomputeLeadDerivedFields(ctx, leadId);
    return leadId;
  },
});

export const getLeadDetails = query({
  args: { adminPassword: v.string(), leadId: v.id("crmLeads") },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const lead = await ctx.db.get(args.leadId);
    if (!lead) return null;

    const conversations = await ctx.db
      .query("validationConversations")
      .withIndex("by_lead", (q) => q.eq("leadId", args.leadId))
      .order("desc")
      .collect();

    const featureRequests = await ctx.db
      .query("validationFeatureRequests")
      .withIndex("by_lead", (q) => q.eq("leadId", args.leadId))
      .collect();

    const onboardingBlockers = await ctx.db
      .query("validationOnboardingBlockers")
      .withIndex("by_lead", (q) => q.eq("leadId", args.leadId))
      .collect();

    return {
      ...lead,
      conversations,
      featureRequests,
      onboardingBlockers,
    };
  },
});

export const createConversation = mutation({
  args: {
    adminPassword: v.string(),
    leadId: v.id("crmLeads"),
    notes: v.string(),
    painsIdentified: v.array(v.string()),
    commitmentGiven: v.optional(v.string()),
    avoidedCompliments: v.boolean(),
    askedGoodQuestions: v.boolean(),
    nextSteps: v.optional(v.string()),
    date: v.optional(v.number()),
    // Novos campos detalhados
    channel: v.optional(v.string()),
    type: v.optional(v.string()),
    exactQuotes: v.optional(v.string()),
    howControlsPayments: v.optional(v.string()),
    howChargesLates: v.optional(v.string()),
    lastProblemDate: v.optional(v.string()),
    timeLost: v.optional(v.string()),
    moneyStalled: v.optional(v.string()),
    triedTools: v.optional(v.string()),
    whatWorked: v.optional(v.string()),
    whatDidntWork: v.optional(v.string()),
    whoDecidesPayment: v.optional(v.string()),
    whereMoneyComesFrom: v.optional(v.string()),
    objections: v.optional(v.string()),
    fakeComplimentSignals: v.optional(v.string()),
    concreteFacts: v.optional(v.string()),
    validationStrength: v.optional(
      v.union(v.literal("fraca"), v.literal("média"), v.literal("forte")),
    ),
    strategicInterpretation: v.optional(v.string()),
    salesImpact: v.optional(v.string()),
    productImpact: v.optional(v.string()),
    // Checklist booleano
    talkedRealFacts: v.optional(v.boolean()),
    toldLastProblem: v.optional(v.boolean()),
    triedToResolve: v.optional(v.boolean()),
    lostMoney: v.optional(v.boolean()),
    lostTime: v.optional(v.boolean()),
    askedAboutPrice: v.optional(v.boolean()),
    askedToSeeSystem: v.optional(v.boolean()),
    acceptedPilot: v.optional(v.boolean()),
    scheduledSetup: v.optional(v.boolean()),
    createdAccess: v.optional(v.boolean()),
    configuredPixOnPlans: v.optional(v.boolean()),
    sentLinkToStudents: v.optional(v.boolean()),
    hadRealPix: v.optional(v.boolean()),
    acceptedToPay: v.optional(v.boolean()),
    onlyComplimented: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, ...data } = args;

    const conversationId = await ctx.db.insert("validationConversations", {
      ...(data as any),
      date: data.date || Date.now(),
      createdAt: Date.now(),
    });

    const lead = await ctx.db.get(data.leadId);
    if (!lead) throw new Error("Lead não encontrado");

    const leadUpdates: Record<string, unknown> = {
      lastContactAt: data.date || Date.now(),
      updatedAt: Date.now(),
    };
    if (data.acceptedPilot) leadUpdates.status = "piloto_aceito";
    if (data.acceptedToPay) leadUpdates.willingToPay = true;
    if (data.createdAccess) {
      leadUpdates.accessCreated = true;
      leadUpdates.status = "acesso_criado";
    }
    if (data.sentLinkToStudents) {
      leadUpdates.linkSentToStudents = true;
      leadUpdates.status = "link_enviado_alunos";
    }
    if (data.hadRealPix) {
      leadUpdates.realPixHappened = true;
      leadUpdates.status = "pix_real";
    }
    if (data.askedToSeeSystem) leadUpdates.status = "pediu_demo";
    if (data.talkedRealFacts || (data.painsIdentified && data.painsIdentified.length > 0)) {
      leadUpdates.status = "dor_identificada";
    }

    if (leadUpdates.status && leadUpdates.status !== lead.status) {
      await recordStatusHistory(ctx, data.leadId, lead.status, leadUpdates.status as string);
    }

    await ctx.db.patch(data.leadId as any, leadUpdates as any);
    await recomputeLeadDerivedFields(ctx, data.leadId);

    return conversationId;
  },
});

export const createFeatureRequest = mutation({
  args: {
    adminPassword: v.string(),
    leadId: v.id("crmLeads"),
    conversationId: v.optional(v.id("validationConversations")),
    featureName: v.string(),
    exactQuotes: v.optional(v.string()),
    category: v.string(),
    motivation: v.string(),
    realProblem: v.string(),
    howDoesToday: v.string(),
    preventsPurchase: v.boolean(),
    preventsUse: v.boolean(),
    savesTime: v.boolean(),
    recoversMoney: v.boolean(),
    urgency: v.string(),
    frequency: v.string(),
    decision: v.string(),
    decisionJustification: v.optional(v.string()),
    status: v.string(),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, ...data } = args;
    return await ctx.db.insert("validationFeatureRequests", {
      ...(data as any),
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
  },
});

export const createLearning = mutation({
  args: {
    adminPassword: v.string(),
    title: v.string(),
    type: v.string(),
    description: v.string(),
    evidences: v.string(),
    leadIds: v.optional(v.array(v.id("crmLeads"))),
    conversationIds: v.optional(v.array(v.id("validationConversations"))),
    evidenceStrength: v.string(),
    generatedDecision: v.optional(v.string()),
    recommendedAction: v.optional(v.string()),
    deadline: v.optional(v.number()),
    status: v.string(),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, ...data } = args;
    return await ctx.db.insert("validationLearnings", {
      ...(data as any),
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
  },
});

export const updateFeatureRequest = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("validationFeatureRequests"),
    status: v.optional(v.string()),
    decision: v.optional(v.string()),
    decisionJustification: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, id, ...updates } = args;
    await ctx.db.patch(id, { ...(updates as any), updatedAt: Date.now() });
  },
});

export const updateLearning = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("validationLearnings"),
    status: v.optional(v.string()),
    generatedDecision: v.optional(v.string()),
    recommendedAction: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, id, ...updates } = args;
    await ctx.db.patch(id, { ...(updates as any), updatedAt: Date.now() });
  },
});

export const createScript = mutation({
  args: {
    adminPassword: v.string(),
    title: v.string(),
    questions: v.array(v.string()),
    targetAudience: v.string(),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    return await ctx.db.insert("validationScripts", {
      title: args.title,
      questions: args.questions,
      targetAudience: args.targetAudience,
      createdAt: Date.now(),
    });
  },
});

export const createDecision = mutation({
  args: {
    adminPassword: v.string(),
    title: v.string(),
    type: v.string(),
    description: v.string(),
    evidenceUsed: v.string(),
    evidenceLevel: v.string(),
    expectedImpact: v.string(),
    estimatedEffort: v.string(),
    priority: v.string(),
    rationale: v.string(),
    status: v.string(),
    finalDecisionText: v.optional(v.string()),
    relatedConversationIds: v.optional(v.array(v.id("validationConversations"))),
    relatedLeadIds: v.optional(v.array(v.id("crmLeads"))),
    relatedFeatureRequestIds: v.optional(v.array(v.id("validationFeatureRequests"))),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, ...data } = args;
    return await ctx.db.insert("validationDecisions", {
      ...(data as any),
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
  },
});

export const updateDecision = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("validationDecisions"),
    status: v.optional(v.string()),
    finalDecisionText: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, id, ...updates } = args;
    await ctx.db.patch(id, { ...(updates as any), updatedAt: Date.now() });
  },
});

export const createPilot = mutation({
  args: {
    adminPassword: v.string(),
    leadId: v.id("crmLeads"),
    objective: v.string(),
    minGoal: v.string(),
    limitDate: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, ...data } = args;

    const lead = await ctx.db.get(data.leadId);
    if (!lead) throw new Error("Lead não encontrado");

    const existingPilot = await getLeadPilot(ctx, data.leadId);
    if (existingPilot) {
      return existingPilot._id;
    }

    const newStatus = "piloto_aceito";
    if (normalizeLeadStatus(lead.status, lead) !== newStatus) {
      await recordStatusHistory(ctx, data.leadId, lead.status, newStatus);
      await ctx.db.patch(data.leadId as any, {
        ...buildLeadPatchWithStatus(lead, newStatus),
      });
    }

    const pilotId = await ctx.db.insert("validationPilots", {
      ...data,
      status: "piloto_aceito",
      startDate: Date.now(),
      registeredStudentsCount: 0,
      pixPaymentsCount: 0,
      totalProcessedValue: 0,
      receivedInvite: true,
      createdAccess: false,
      enteredPanel: false,
      configuredPixOnPlans: false,
      configuredPlans: false,
      copiedLink: false,
      sentLinkToStudents: false,
      studentsRegistered: false,
      firstPixHappened: false,
      understoodPanel: false,
      acceptedToPay: false,
      lastInteractionAt: Date.now(),
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
    await recomputeLeadDerivedFields(ctx, data.leadId);
    return pilotId;
  },
});

export const updatePilot = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("validationPilots"),
    status: v.optional(v.string()),
    registeredStudentsCount: v.optional(v.number()),
    pixPaymentsCount: v.optional(v.number()),
    totalProcessedValue: v.optional(v.number()),
    mainBlocker: v.optional(v.string()),
    nextStep: v.optional(v.string()),
    pilotResult: v.optional(v.string()),
    finalDecision: v.optional(v.string()),
    receivedInvite: v.optional(v.boolean()),
    createdAccess: v.optional(v.boolean()),
    enteredPanel: v.optional(v.boolean()),
    configuredPixOnPlans: v.optional(v.boolean()),
    configuredPlans: v.optional(v.boolean()),
    copiedLink: v.optional(v.boolean()),
    sentLinkToStudents: v.optional(v.boolean()),
    studentsRegistered: v.optional(v.boolean()),
    firstPixHappened: v.optional(v.boolean()),
    understoodPanel: v.optional(v.boolean()),
    acceptedToPay: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, id, ...updates } = args;

    const pilot = await ctx.db.get(id);
    if (!pilot) throw new Error("Piloto não encontrado");

    await ctx.db.patch(id, {
      ...(updates as any),
      lastInteractionAt: Date.now(),
      updatedAt: Date.now(),
    });

    if (updates.status) {
      const lead = await ctx.db.get(pilot.leadId);
      if (lead) {
        const leadPatch = pilotStatusToLeadPatch(updates.status);
        if (leadPatch.status && leadPatch.status !== lead.status) {
          await recordStatusHistory(ctx, pilot.leadId, lead.status, leadPatch.status);
        }
        await ctx.db.patch(pilot.leadId, {
          ...leadPatch,
          updatedAt: Date.now(),
        });
      }
    }

    await syncLeadJourneyFromSources(ctx, pilot.leadId);
    await recomputeLeadDerivedFields(ctx, pilot.leadId);
  },
});

export const createOnboardingBlocker = mutation({
  args: {
    adminPassword: v.string(),
    leadId: v.id("crmLeads"),
    step: v.string(),
    description: v.string(),
    probableReason: v.string(),
    impact: v.string(),
    askedForHelp: v.boolean(),
    assistedOnboardingNeeded: v.boolean(),
    needsProductChange: v.boolean(),
    needsMessageChange: v.boolean(),
    needsTutorialChange: v.boolean(),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, ...data } = args;
    return await ctx.db.insert("validationOnboardingBlockers", {
      ...(data as any),
      status: "aberto",
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
  },
});

export const updateBlockerStatus = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("validationOnboardingBlockers"),
    status: v.string(),
    solutionApplied: v.optional(v.string()),
    timeToResolve: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, id, ...updates } = args;
    await ctx.db.patch(id, { ...(updates as any), updatedAt: Date.now() });
  },
});
