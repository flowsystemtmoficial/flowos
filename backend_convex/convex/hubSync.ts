import { v } from "convex/values";
import { internalQuery, mutation } from "./_generated/server";
import { internal } from "./_generated/api";
import { assertAdminAccess } from "./utils";

export const buildHubSyncPayload = internalQuery({
  args: { leadId: v.id("crmLeads") },
  returns: v.union(v.any(), v.null()),
  handler: async (ctx, args) => {
    const lead = await ctx.db.get("crmLeads", args.leadId);
    if (!lead) return null;

    const notes = await ctx.db
      .query("crmNotes")
      .withIndex("by_lead", (q) => q.eq("leadId", args.leadId))
      .collect();

    const statusHistory = await ctx.db
      .query("crmStatusHistory")
      .withIndex("by_lead", (q) => q.eq("leadId", args.leadId))
      .collect();

    const conversations = await ctx.db
      .query("validationConversations")
      .withIndex("by_lead", (q) => q.eq("leadId", args.leadId))
      .collect();

    const pilots = await ctx.db
      .query("validationPilots")
      .withIndex("by_lead", (q) => q.eq("leadId", args.leadId))
      .collect();

    const blockers = await ctx.db
      .query("validationOnboardingBlockers")
      .withIndex("by_lead", (q) => q.eq("leadId", args.leadId))
      .collect();

    const featureRequests = await ctx.db
      .query("validationFeatureRequests")
      .withIndex("by_lead", (q) => q.eq("leadId", args.leadId))
      .collect();

    return {
      lead: {
        fightflowLeadId: `${lead._id}`,
        name: lead.name,
        email: lead.email,
        whatsapp: lead.whatsapp,
        status: lead.status,
        city: lead.city,
        instagram: lead.instagram,
        modalities: lead.modalities,
        mainModality: lead.mainModality,
        ownerName: lead.ownerName,
        estimatedStudents: lead.estimatedStudents,
        leadOrigin: lead.leadOrigin,
        painIntensity: lead.painIntensity,
        mainPain: lead.mainPain,
        currentTool: lead.currentTool,
        generalNotes: lead.generalNotes,
        nextAction: lead.nextAction,
        nextActionDate: lead.nextActionDate,
        priority: lead.priority,
        validationLevel: lead.validationLevel,
        validationLevelIsManual: lead.validationLevelIsManual,
        hasStrongPain: lead.hasStrongPain,
        commitmentScore: lead.commitmentScore,
        willingToPay: lead.willingToPay,
        accessCreated: lead.accessCreated,
        linkSentToStudents: lead.linkSentToStudents,
        studentsRegistered: lead.studentsRegistered,
        realPixHappened: lead.realPixHappened,
        approachChannel: lead.approachChannel,
        internalResponsible: lead.internalResponsible,
        lastContactAt: lead.lastContactAt,
        subdomain: lead.subdomain,
        company: lead.city,
        message: lead.generalNotes,
        createdAt: lead.createdAt,
        updatedAt: lead.updatedAt,
      },
      notes: notes.map((note) => ({
        fightflowNoteId: `${note._id}`,
        body: note.content,
        createdAt: note.createdAt,
      })),
      statusHistory: statusHistory.map((entry) => ({
        fightflowRecordId: `${entry._id}`,
        fromStatus: entry.oldStatus,
        toStatus: entry.newStatus,
        changedAt: entry.createdAt,
      })),
      conversations: conversations.map((conversation) => ({
        fightflowRecordId: `${conversation._id}`,
        date: conversation.date,
        notes: conversation.notes,
        channel: conversation.channel,
        type: conversation.type,
        validationStrength: conversation.validationStrength,
        payload: conversation,
        createdAt: conversation.createdAt,
      })),
      pilots: pilots.map((pilot) => ({
        fightflowRecordId: `${pilot._id}`,
        status: pilot.status,
        startDate: pilot.startDate,
        objective: pilot.objective,
        registeredStudentsCount: pilot.registeredStudentsCount,
        pixPaymentsCount: pilot.pixPaymentsCount,
        totalProcessedValue: pilot.totalProcessedValue,
        pilotResult: pilot.pilotResult,
        payload: pilot,
        createdAt: pilot.createdAt,
        updatedAt: pilot.updatedAt,
      })),
      blockers: blockers.map((blocker) => ({
        fightflowRecordId: `${blocker._id}`,
        step: blocker.step,
        description: blocker.description,
        probableReason: blocker.probableReason,
        payload: blocker,
        createdAt: blocker.createdAt,
      })),
      featureRequests: featureRequests.map((request) => ({
        fightflowRecordId: `${request._id}`,
        featureName: request.featureName,
        category: request.category,
        status: request.status,
        urgency: request.urgency,
        motivation: request.motivation,
        payload: request,
        createdAt: request.createdAt,
        updatedAt: request.updatedAt,
      })),
    };
  },
});

export const syncAllLeadsToHub = mutation({
  args: { adminPassword: v.string() },
  returns: v.object({ scheduled: v.number() }),
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);

    const leads = await ctx.db.query("crmLeads").collect();
    for (const lead of leads) {
      await ctx.scheduler.runAfter(0, internal.hubSyncActions.syncLeadToHub, {
        leadId: lead._id,
      });
    }

    return { scheduled: leads.length };
  },
});
