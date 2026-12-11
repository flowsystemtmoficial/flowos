import { v } from "convex/values";
import { internalMutation, internalQuery, type MutationCtx } from "./_generated/server";
import type { Id } from "./_generated/dataModel";
import { hashPassword } from "./cryptoUtils";
import { refreshSaleCompletion } from "./lib/vehicleSaleLogic";

const infinityPayAccountValidator = v.object({
  _id: v.id("infinityPayAccounts"),
  _creationTime: v.number(),
  ctId: v.id("cts"),
  status: v.union(
    v.literal("connected"),
    v.literal("disconnected"),
    v.literal("needs_reauth"),
  ),
  handle: v.string(),
  dueRemindersEnabled: v.optional(v.boolean()),
  createdAt: v.number(),
  updatedAt: v.number(),
});

export const getAccountByCt = internalQuery({
  args: { ctId: v.id("cts") },
  returns: v.union(infinityPayAccountValidator, v.null()),
  handler: async (ctx, args) => {
    return await ctx.db
      .query("infinityPayAccounts")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .unique();
  },
});

export const getInstallmentForCt = internalQuery({
  args: { ctId: v.id("cts"), installmentId: v.id("vehicleInstallments") },
  returns: v.union(
    v.object({
      _id: v.id("vehicleInstallments"),
      saleId: v.id("vehicleSales"),
      agencyId: v.id("cts"),
      clientId: v.id("clients"),
      installmentNumber: v.number(),
      expectedAmount: v.number(),
      dueDate: v.string(),
      vehicleId: v.id("vehicles"),
      status: v.union(
        v.literal("pending"),
        v.literal("paid"),
        v.literal("late"),
        v.literal("cancelled"),
      ),
    }),
    v.null(),
  ),
  handler: async (ctx, args) => {
    const installment = await ctx.db.get(args.installmentId);
    if (!installment || installment.agencyId !== args.ctId) return null;
    return {
      _id: installment._id,
      saleId: installment.saleId,
      agencyId: installment.agencyId,
      clientId: installment.clientId,
      installmentNumber: installment.installmentNumber,
      expectedAmount: installment.expectedAmount,
      dueDate: installment.dueDate,
      vehicleId: installment.vehicleId,
      status: installment.status,
    };
  },
});

export const getClientForCt = internalQuery({
  args: { ctId: v.id("cts"), clientId: v.id("clients") },
  returns: v.union(
    v.object({
      name: v.string(),
      email: v.optional(v.string()),
      phone: v.optional(v.string()),
    }),
    v.null(),
  ),
  handler: async (ctx, args) => {
    const client = await ctx.db.get(args.clientId);
    if (!client || client.agencyId !== args.ctId) return null;
    return {
      name: client.name,
      email: client.email,
      phone: client.phone,
    };
  },
});

export const createPaymentCharge = internalMutation({
  args: {
    ctId: v.id("cts"),
    installmentId: v.id("vehicleInstallments"),
    orderNsu: v.string(),
    checkoutUrl: v.string(),
    amountCents: v.number(),
    expiresInMinutes: v.optional(v.number()),
  },
  returns: v.id("paymentCharges"),
  handler: async (ctx, args) => {
    const now = Date.now();
    const amount = args.amountCents / 100;
    const expiresAt =
      args.expiresInMinutes && args.expiresInMinutes > 0
        ? now + args.expiresInMinutes * 60_000
        : undefined;

    return await ctx.db.insert("paymentCharges", {
      provider: "infinitypay",
      ctId: args.ctId,
      installmentId: args.installmentId,
      amount,
      currency: "BRL",
      expiresAt,
      status: "created",
      orderNsu: args.orderNsu,
      checkoutUrl: args.checkoutUrl,
      createdAt: now,
      updatedAt: now,
    });
  },
});

const webhookItemValidator = v.object({
  quantity: v.number(),
  price: v.number(),
  description: v.string(),
});

const webhookPayloadValidator = v.object({
  invoice_slug: v.string(),
  amount: v.number(),
  paid_amount: v.number(),
  installments: v.number(),
  capture_method: v.union(v.literal("credit_card"), v.literal("pix")),
  transaction_nsu: v.string(),
  order_nsu: v.string(),
  receipt_url: v.string(),
  items: v.array(webhookItemValidator),
});

const paymentChargeSummaryValidator = v.object({
  _id: v.id("paymentCharges"),
  orderNsu: v.string(),
  amount: v.number(),
  status: v.union(
    v.literal("created"),
    v.literal("pending"),
    v.literal("paid"),
    v.literal("expired"),
    v.literal("canceled"),
    v.literal("failed"),
  ),
  providerInvoiceSlug: v.optional(v.string()),
  providerTransactionNsu: v.optional(v.string()),
  checkoutUrl: v.string(),
  paidAt: v.optional(v.number()),
});

export const getLatestChargeForInstallment = internalQuery({
  args: { installmentId: v.id("vehicleInstallments") },
  returns: v.union(paymentChargeSummaryValidator, v.null()),
  handler: async (ctx, args) => {
    const charges = await ctx.db
      .query("paymentCharges")
      .withIndex("by_installment", (q) => q.eq("installmentId", args.installmentId))
      .collect();

    if (charges.length === 0) return null;

    const latest = charges.sort((a, b) => b.createdAt - a.createdAt)[0];
    if (!latest) return null;

    return {
      _id: latest._id,
      orderNsu: latest.orderNsu,
      amount: latest.amount,
      status: latest.status,
      providerInvoiceSlug: latest.providerInvoiceSlug,
      providerTransactionNsu: latest.providerTransactionNsu,
      checkoutUrl: latest.checkoutUrl,
      paidAt: latest.paidAt,
    };
  },
});

async function markChargeAndInstallmentPaid(
  ctx: MutationCtx,
  chargeId: Id<"paymentCharges">,
  details: {
    paidAmountCents: number;
    captureMethod: "pix" | "credit_card";
    providerInvoiceSlug?: string;
    providerTransactionNsu?: string;
    receiptUrl?: string;
    rawLastEvent?: string;
  },
) {
  const charge = await ctx.db.get(chargeId);
  if (!charge) return { updated: false as const };

  const now = Date.now();
  const paidAt = now;

  if (charge.status !== "paid") {
    await ctx.db.patch(chargeId, {
      status: "paid",
      providerInvoiceSlug:
        details.providerInvoiceSlug ?? charge.providerInvoiceSlug,
      providerTransactionNsu:
        details.providerTransactionNsu ?? charge.providerTransactionNsu,
      receiptUrl: details.receiptUrl ?? charge.receiptUrl,
      captureMethod: details.captureMethod,
      paidAmount: details.paidAmountCents / 100,
      paidAt,
      rawLastEvent: details.rawLastEvent,
      updatedAt: now,
    });
  }

  if (charge.installmentId) {
    const installment = await ctx.db.get(charge.installmentId);
    if (installment && installment.status !== "paid") {
      const paidAtIso = new Date(paidAt).toISOString();
      await ctx.db.patch(charge.installmentId, {
        status: "paid",
        paidAmount: details.paidAmountCents / 100,
        paidAt: paidAtIso,
        paymentMethod: details.captureMethod === "pix" ? "pix" : "credit_card",
        updatedAt: now,
      });
      await refreshSaleCompletion(ctx, installment.saleId, now);
    }
  }

  return { updated: true as const };
}

export const applyPaymentCheckResult = internalMutation({
  args: {
    chargeId: v.id("paymentCharges"),
    paidAmountCents: v.number(),
    captureMethod: v.union(v.literal("pix"), v.literal("credit_card")),
    transactionNsu: v.optional(v.string()),
    receiptUrl: v.optional(v.string()),
  },
  returns: v.object({ updated: v.boolean() }),
  handler: async (ctx, args) => {
    return await markChargeAndInstallmentPaid(ctx, args.chargeId, {
      paidAmountCents: args.paidAmountCents,
      captureMethod: args.captureMethod,
      providerTransactionNsu: args.transactionNsu,
      receiptUrl: args.receiptUrl,
      rawLastEvent: JSON.stringify(args),
    });
  },
});

export const ingestWebhook = internalMutation({
  args: {
    raw: v.string(),
    payload: webhookPayloadValidator,
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const receivedAt = Date.now();
    const eventId = await hashPassword(args.raw);

    const existing = await ctx.db
      .query("paymentWebhookEvents")
      .withIndex("by_provider_event", (q) =>
        q.eq("provider", "infinitypay").eq("eventId", eventId),
      )
      .unique();

    if (existing) {
      return null;
    }

    const webhookEventId = await ctx.db.insert("paymentWebhookEvents", {
      provider: "infinitypay",
      eventId,
      receivedAt,
      status: "received",
      raw: args.raw,
    });

    const charge = await ctx.db
      .query("paymentCharges")
      .withIndex("by_order_nsu", (q) => q.eq("orderNsu", args.payload.order_nsu))
      .unique();

    if (!charge) {
      await ctx.db.patch(webhookEventId, {
        status: "ignored",
        processedAt: Date.now(),
      });
      return null;
    }

    const captureMethod =
      args.payload.capture_method === "pix" ? "pix" : "credit_card";

    await markChargeAndInstallmentPaid(ctx, charge._id, {
      paidAmountCents: args.payload.paid_amount,
      captureMethod,
      providerInvoiceSlug: args.payload.invoice_slug,
      providerTransactionNsu: args.payload.transaction_nsu,
      receiptUrl: args.payload.receipt_url,
      rawLastEvent: args.raw,
    });

    await ctx.db.patch(webhookEventId, {
      status: "processed",
      processedAt: Date.now(),
    });

    return null;
  },
});
