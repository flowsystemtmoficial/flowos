import { v } from "convex/values";
import { internalMutation, mutation, query } from "./_generated/server";
import type { MutationCtx, QueryCtx } from "./_generated/server";
import type { Doc, Id } from "./_generated/dataModel";
import { getAuthAdminCTId } from "./utils";
import {
  buildMonthlyDueDate,
  getCurrentReferenceMonth,
  getPaymentDisplayStatus,
} from "./lib/sponsorVisibility";

async function reconcileSponsorPaymentStatus(ctx: MutationCtx, sponsorId: Id<"sponsors">) {
  const sponsor = await ctx.db.get(sponsorId);
  if (!sponsor || sponsor.source !== "supporter") return;

  const referenceMonth = getCurrentReferenceMonth();
  const payments = await ctx.db
    .query("payments")
    .withIndex("by_sponsor", (q) => q.eq("sponsorId", sponsorId))
    .collect();

  const monthPayment = payments.find(
    (p) => p.referenceMonth === referenceMonth && p.type === "sponsor",
  );

  let paymentStatus: "paid" | "pending" | "late" = "pending";

  if (monthPayment) {
    paymentStatus = getPaymentDisplayStatus(monthPayment);
  } else {
    const anyLate = payments.some((p) => getPaymentDisplayStatus(p) === "late");
    if (anyLate) paymentStatus = "late";
  }

  await ctx.db.patch(sponsorId, {
    paymentStatus,
    updatedAt: Date.now(),
  });
}

export const listByCt = query({
  args: {
    token: v.string(),
    referenceMonth: v.optional(v.string()),
    status: v.optional(v.union(v.literal("paid"), v.literal("pending"), v.literal("late"))),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const month = args.referenceMonth ?? getCurrentReferenceMonth();

    let payments = await ctx.db
      .query("payments")
      .withIndex("by_ct_reference_month", (q) => q.eq("ctId", ctId).eq("referenceMonth", month))
      .collect();

    payments = payments.filter((p) => p.type === "sponsor");

    if (args.status) {
      payments = payments.filter((p) => getPaymentDisplayStatus(p) === args.status);
    }

    return Promise.all(
      payments.map(async (p) => {
        const sponsor = p.sponsorId ? await ctx.db.get(p.sponsorId) : null;
        const plan = sponsor?.planId ? await ctx.db.get(sponsor.planId) : null;
        return {
          ...p,
          displayStatus: getPaymentDisplayStatus(p),
          sponsor,
          planName: plan?.name,
        };
      }),
    );
  },
});

export const markAsPaid = mutation({
  args: {
    token: v.string(),
    id: v.id("payments"),
    paymentMethod: v.optional(
      v.union(
        v.literal("pix"),
        v.literal("credit_card"),
        v.literal("cash"),
        v.literal("bank_transfer"),
        v.literal("other"),
      ),
    ),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const payment = await ctx.db.get(args.id);
    if (!payment || payment.ctId !== ctId || payment.type !== "sponsor") {
      throw new Error("Pagamento não encontrado.");
    }

    const paidAt = new Date().toISOString();
    await ctx.db.patch(args.id, {
      status: "paid",
      paidAmount: payment.expectedAmount,
      paidAt,
      paymentMethod: args.paymentMethod ?? "cash",
      updatedAt: Date.now(),
    });

    if (payment.sponsorId) {
      const sponsor = await ctx.db.get(payment.sponsorId);
      if (sponsor) {
        const patch: Partial<Doc<"sponsors">> = {
          paymentStatus: "paid",
          status: "active",
          updatedAt: Date.now(),
        };
        if (!sponsor.dueDay) {
          patch.dueDay = new Date().getDate();
        }
        await ctx.db.patch(payment.sponsorId, patch);
      }
    }
  },
});

export const markAsLate = mutation({
  args: { token: v.string(), id: v.id("payments") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const payment = await ctx.db.get(args.id);
    if (!payment || payment.ctId !== ctId || payment.type !== "sponsor") {
      throw new Error("Pagamento não encontrado.");
    }

    await ctx.db.patch(args.id, {
      status: "late",
      updatedAt: Date.now(),
    });

    if (payment.sponsorId) {
      await ctx.db.patch(payment.sponsorId, {
        paymentStatus: "late",
        updatedAt: Date.now(),
      });
    }
  },
});

export const generateMonthly = mutation({
  args: {
    token: v.string(),
    referenceMonth: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const referenceMonth = args.referenceMonth ?? getCurrentReferenceMonth();
    return await generateMonthlyForCt(ctx, ctId, referenceMonth);
  },
});

async function generateMonthlyForCt(ctx: MutationCtx, ctId: Id<"cts">, referenceMonth: string) {
  const supporters = await ctx.db
    .query("sponsors")
    .withIndex("by_ct", (q) => q.eq("ctId", ctId))
    .filter((q) =>
      q.and(q.eq(q.field("source"), "supporter"), q.neq(q.field("status"), "inactive")),
    )
    .collect();

  let created = 0;
  const now = Date.now();

  for (const sponsor of supporters) {
    if (!sponsor.planId) continue;
    const plan = await ctx.db.get(sponsor.planId);
    if (!plan?.active) continue;

    const existing = await ctx.db
      .query("payments")
      .withIndex("by_sponsor_reference_month", (q) =>
        q.eq("sponsorId", sponsor._id).eq("referenceMonth", referenceMonth),
      )
      .first();

    if (existing) continue;

    const dueDate = buildMonthlyDueDate(referenceMonth, sponsor.dueDay);
    await ctx.db.insert("payments", {
      ctId,
      sponsorId: sponsor._id,
      referenceMonth,
      type: "sponsor",
      expectedAmount: plan.amount,
      paidAmount: 0,
      dueDate,
      status: "pending",
      notes: `Apoio - ${plan.name}`,
      createdAt: now,
      updatedAt: now,
    });
    created++;
  }

  return { created };
}

export const dailyReconcile = internalMutation({
  args: {},
  handler: async (ctx) => {
    const referenceMonth = getCurrentReferenceMonth();
    const cts = await ctx.db
      .query("cts")
      .withIndex("by_status", (q) => q.eq("status", "active"))
      .collect();

    let paymentsCreated = 0;
    let sponsorsUpdated = 0;

    for (const ct of cts) {
      const result = await generateMonthlyForCt(ctx, ct._id, referenceMonth);
      paymentsCreated += result.created;

      const supporters = await ctx.db
        .query("sponsors")
        .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
        .filter((q) => q.eq(q.field("source"), "supporter"))
        .collect();

      for (const sponsor of supporters) {
        if (sponsor.status === "inactive") continue;
        await reconcileSponsorPaymentStatus(ctx, sponsor._id);
        sponsorsUpdated++;
      }
    }

    return { paymentsCreated, sponsorsUpdated };
  },
});

export const reconcileSponsorAfterPayment = internalMutation({
  args: { sponsorId: v.id("sponsors"), paymentId: v.id("payments") },
  handler: async (ctx, args) => {
    const sponsor = await ctx.db.get(args.sponsorId);
    if (!sponsor) return;

    const paidAt = new Date().toISOString();
    await ctx.db.patch(args.sponsorId, {
      status: "active",
      paymentStatus: "paid",
      dueDay: sponsor.dueDay ?? new Date().getDate(),
      updatedAt: Date.now(),
    });
  },
});

export async function reconcileSponsorFromPayment(ctx: MutationCtx, payment: Doc<"payments">) {
  if (payment.type !== "sponsor" || !payment.sponsorId) return;
  await reconcileSponsorPaymentStatus(ctx, payment.sponsorId);
}
