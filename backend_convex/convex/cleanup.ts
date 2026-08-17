import { internalMutation } from "./_generated/server";

export const runDailyCleanup = internalMutation({
  args: {},
  handler: async (ctx) => {
    const now = Date.now();
    const thirtyDaysAgo = now - 30 * 24 * 60 * 60 * 1000;

    // 1. Limpar sessões expiradas
    const expiredSessions = await ctx.db
      .query("sessions")
      .withIndex("by_expires_at", (q) => q.lt("expiresAt", now))
      .collect();
    for (const session of expiredSessions) {
      await ctx.db.delete(session._id);
    }

    // 2. Limpar logs de auditoria (auditLogs) com mais de 30 dias
    const oldAuditLogs = await ctx.db
      .query("auditLogs")
      .withIndex("by_created_at", (q) => q.lt("createdAt", thirtyDaysAgo))
      .collect();
    for (const log of oldAuditLogs) {
      await ctx.db.delete(log._id);
    }

    // 3. Limpar logs de email (emailLogs) com mais de 30 dias
    const oldEmailLogs = await ctx.db
      .query("emailLogs")
      .withIndex("by_created_at", (q) => q.lt("createdAt", thirtyDaysAgo))
      .collect();
    for (const log of oldEmailLogs) {
      await ctx.db.delete(log._id);
    }

    // 4. Limpar eventos de onboarding (onboardingEvents) com mais de 30 dias
    const oldOnboardingEvents = await ctx.db
      .query("onboardingEvents")
      .withIndex("by_created_at", (q) => q.lt("createdAt", thirtyDaysAgo))
      .collect();
    for (const event of oldOnboardingEvents) {
      await ctx.db.delete(event._id);
    }

    // 5. Limpar logs de cobrança (billingReminderLogs) com mais de 30 dias
    const oldBillingReminders = await ctx.db
      .query("billingReminderLogs")
      .withIndex("by_created_at", (q) => q.lt("createdAt", thirtyDaysAgo))
      .collect();
    for (const log of oldBillingReminders) {
      await ctx.db.delete(log._id);
    }

    // 6. Limpar eventos de uso piloto (pilotUsageEvents) com mais de 30 dias
    const oldPilotEvents = await ctx.db
      .query("pilotUsageEvents")
      .withIndex("by_created_at", (q) => q.lt("createdAt", thirtyDaysAgo))
      .collect();
    for (const event of oldPilotEvents) {
      await ctx.db.delete(event._id);
    }
  },
});

export const runArchiveCleanup = internalMutation({
  args: {},
  handler: async (ctx) => {
    const now = Date.now();
    const oneYearAgo = now - 365 * 24 * 60 * 60 * 1000;
    const twoYearsAgo = now - 2 * 365 * 24 * 60 * 60 * 1000;

    // 1. Arquivar Leads Inativos (status = 'lost' ou 'unqualified' e sem contato há 1 ano)
    const oldLeads = await ctx.db
      .query("crmLeads")
      .withIndex("by_status")
      .collect();

    const leadsToArchive = oldLeads.filter(
      (l) => ((l.status as string) === "lost" || (l.status as string) === "unqualified") && (l.lastContactAt ?? l._creationTime) < oneYearAgo
    );

    for (const lead of leadsToArchive) {
      await ctx.db.insert("archivedLeads", {
        originalId: lead._id,
        name: lead.name,
        email: lead.email,
        city: lead.city,
        whatsapp: lead.whatsapp,
        status: lead.status,
        data: lead,
        archivedAt: now,
      });
      await ctx.db.delete(lead._id);
    }

    // 2. Arquivar Alunos Inativos há mais de 2 anos (status = 'paused' ou sem acesso)
    // Usamos listagem total por CT, mas como é um Cron Job no backend, é seguro iterar.
    const allMembers = await ctx.db.query("members").collect();
    const membersToArchive = allMembers.filter(
      (m) =>
        (m.studentStatus === "paused" || !m.studentStatus) &&
        (m.updatedAt ?? m.createdAt) < twoYearsAgo
    );

    for (const member of membersToArchive) {
      await ctx.db.insert("archivedMembers", {
        originalId: member._id,
        name: member.name,
        email: member.email ?? "",
        roles: member.roles,
        studentStatus: member.studentStatus,
        data: member,
        archivedAt: now,
      });
      await ctx.db.delete(member._id);
    }
  },
});
