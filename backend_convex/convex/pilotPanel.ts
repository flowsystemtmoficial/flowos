import { v } from "convex/values";
import { query } from "./_generated/server";
import { assertAdminAccess } from "./utils";

export const getPilotActivePanel = query({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    from: v.optional(v.number()),
    to: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);

    const ct = await ctx.db.get(args.ctId);
    if (!ct) throw new Error("CT não encontrado");

    const [
      students,
      payments,
      issues,
      events,
      storeProducts,
      storeOrders,
      sponsors,
      checkins,
      usage,
    ] = await Promise.all([
      ctx.db
        .query("members")
        .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
        .collect(),
      ctx.db
        .query("payments")
        .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
        .collect(),
      ctx.db
        .query("pilotIssues")
        .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
        .collect(),
      ctx.db
        .query("events")
        .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
        .collect(),
      ctx.db
        .query("storeProducts")
        .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
        .collect(),
      ctx.db
        .query("storeOrders")
        .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
        .collect(),
      ctx.db
        .query("sponsors")
        .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
        .collect(),
      ctx.db
        .query("pilotWeeklyCheckins")
        .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
        .collect(),
      ctx.db
        .query("pilotUsageEvents")
        .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
        .collect(),
    ]);

    const from = args.from ?? 0;
    const to = args.to ?? Number.MAX_SAFE_INTEGER;

    const usageWindow = usage.filter((e) => e.createdAt >= from && e.createdAt <= to);
    const usageCounts: Record<string, number> = {};
    for (const u of usageWindow) {
      usageCounts[u.eventType] = (usageCounts[u.eventType] ?? 0) + 1;
    }

    const paymentsByStatus = {
      paid: payments.filter((p) => p.status === "paid"),
      pending: payments.filter((p) => p.status === "pending"),
      late: payments.filter((p) => p.status === "late"),
      cancelled: payments.filter((p) => p.status === "cancelled"),
    };

    const sum = (
      arr: { expectedAmount: number; paidAmount: number }[],
      field: "expectedAmount" | "paidAmount",
    ) => arr.reduce((acc, p) => acc + (p[field] ?? 0), 0);

    const received = sum(paymentsByStatus.paid as any, "paidAmount");
    const pending = sum(paymentsByStatus.pending as any, "expectedAmount");
    const late = sum(paymentsByStatus.late as any, "expectedAmount");

    const openIssues = issues.filter((i) => i.status !== "resolvido" && i.status !== "descartado");
    const openP0 = openIssues.filter((i) => i.priority === "P0").length;
    const openP1 = openIssues.filter((i) => i.priority === "P1").length;
    const resolvedTotal = issues.filter((i) => i.status === "resolvido").length;

    return {
      ct: {
        _id: ct._id,
        name: ct.name,
        pilotEnabled: ct.pilotEnabled ?? false,
        pilotStartedAt: ct.pilotStartedAt,
        pilotEndsAt: ct.pilotEndsAt,
        publicInviteTokenSet: Boolean(ct.publicInviteToken),
        subdomain: ct.subdomain,
        customDomain: ct.customDomain,
        modules: {
          eventsEnabled: ct.eventsEnabled !== false,
          storeEnabled: ct.storeEnabled ?? false,
          siteEnabled: ct.siteEnabled ?? false,
          sponsorsEnabled: ct.sponsorsEnabled !== false,
          facialAttendanceEnabled: ct.facialAttendanceEnabled ?? false,
          facialPublicRegistrationEnabled: ct.facialPublicRegistrationEnabled ?? false,
        },
      },
      students: {
        total: students.length,
        createdInWindow: students.filter((s) => s.createdAt >= from && s.createdAt <= to).length,
      },
      finance: {
        paymentsPaid: paymentsByStatus.paid.length,
        paymentsPending: paymentsByStatus.pending.length,
        paymentsLate: paymentsByStatus.late.length,
        received,
        pending,
        late,
        pixRealConfirmed: paymentsByStatus.paid.some((p) => p.paymentMethod === "pix"),
      },
      issues: {
        openTotal: openIssues.length,
        openP0,
        openP1,
        resolvedTotal,
        recent: openIssues.sort((a, b) => (b.createdAt ?? 0) - (a.createdAt ?? 0)).slice(0, 5),
      },
      usage: {
        from,
        to,
        total: usageWindow.length,
        counts: usageCounts,
      },
      modulesBeta: {
        eventsCreated: events.length,
        storeProducts: storeProducts.length,
        storeOrders: storeOrders.length,
        sponsors: sponsors.length,
      },
      weeklyCheckins: {
        total: checkins.length,
        recent: checkins.sort((a, b) => (b.date ?? 0) - (a.date ?? 0)).slice(0, 5),
      },
    };
  },
});
