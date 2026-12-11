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

    const [clients, issues, checkins, usage, vehicles, installments] =
      await Promise.all([
        ctx.db.query("clients").withIndex("by_agency", (q) => q.eq("agencyId", args.ctId)).collect(),
        ctx.db.query("pilotIssues").withIndex("by_ct", (q) => q.eq("ctId", args.ctId)).collect(),
        ctx.db.query("pilotWeeklyCheckins").withIndex("by_ct", (q) => q.eq("ctId", args.ctId)).collect(),
        ctx.db.query("pilotUsageEvents").withIndex("by_ct", (q) => q.eq("ctId", args.ctId)).collect(),
        ctx.db.query("vehicles").withIndex("by_agency", (q) => q.eq("agencyId", args.ctId)).collect(),
        ctx.db.query("vehicleInstallments").withIndex("by_agency", (q) => q.eq("agencyId", args.ctId)).collect(),
      ]);

    const from = args.from ?? 0;
    const to = args.to ?? Number.MAX_SAFE_INTEGER;

    const usageWindow = usage.filter((e) => e.createdAt >= from && e.createdAt <= to);
    const usageCounts: Record<string, number> = {};
    for (const u of usageWindow) {
      usageCounts[u.eventType] = (usageCounts[u.eventType] ?? 0) + 1;
    }

    const vehiclesInStock = vehicles.filter((v) => v.status === "em_estoque");

    const openIssues = issues.filter((i) => i.status !== "resolvido" && i.status !== "descartado");
    const openP0 = openIssues.filter((i) => i.priority === "P0").length;
    const openP1 = openIssues.filter((i) => i.priority === "P1").length;
    const resolvedTotal = issues.filter((i) => i.status === "resolvido").length;

    const paidInstallments = installments.filter((i) => i.status === "paid");
    const pendingInstallments = installments.filter((i) => i.status === "pending");
    const overdueInstallments = installments.filter((i) => i.status === "late");
    const pixPaidInstallments = paidInstallments.filter((i) => i.paymentMethod === "pix");
    const received = paidInstallments.reduce(
      (sum, installment) => sum + (installment.paidAmount || installment.expectedAmount || 0),
      0,
    );

    return {
      ct: {
        _id: ct._id,
        name: ct.name,
        pilotEnabled: ct.pilotEnabled ?? false,
        pilotStartedAt: ct.pilotStartedAt,
        pilotEndsAt: ct.pilotEndsAt,
        publicInviteTokenSet: Boolean(ct.publicInviteToken),
        subdomain: ct.subdomain,
        modules: {
          publicSiteEnabled: true,
        },
      },
      clients: {
        total: clients.length,
        createdInWindow: clients.filter((c) => c.createdAt >= from && c.createdAt <= to).length,
      },
      finance: {
        paymentsPaid: paidInstallments.length,
        paymentsPending: pendingInstallments.length,
        paymentsLate: overdueInstallments.length,
        received,
        pixRealConfirmed: pixPaidInstallments.length > 0,
      },
      vehicles: {
        total: vehicles.length,
        inStock: vehiclesInStock.length,
        createdInWindow: vehicles.filter((v) => v.createdAt >= from && v.createdAt <= to).length,
      },
      issues: {
        openTotal: openIssues.length,
        openP0,
        openP1,
        resolvedTotal,
        recent: openIssues
          .sort((a, b) => (b.createdAt ?? 0) - (a.createdAt ?? 0))
          .slice(0, 5),
      },
      usage: {
        from,
        to,
        total: usageWindow.length,
        counts: usageCounts,
      },
      weeklyCheckins: {
        total: checkins.length,
        recent: checkins.sort((a, b) => (b.date ?? 0) - (a.date ?? 0)).slice(0, 5),
      },
    };
  },
});
