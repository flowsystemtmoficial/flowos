import { v } from "convex/values";
import { action, internalMutation, internalQuery, query } from "./_generated/server";
import { validateCTAccess } from "./utils";

export const startDomainPixPayment = action({
  args: {
    token: v.string(),
    domain: v.string(),
  },
  handler: async () => {
    throw new Error("Pagamento de domínio via Pix automático não está disponível no momento.");
  },
});

export const getMyDomainPayment = query({
  args: {
    token: v.string(),
    domainPaymentId: v.id("domainPayments"),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const payment = await ctx.db.get(args.domainPaymentId);
    if (!payment) return null;
    if (payment.ctId !== ctId) throw new Error("Acesso negado");
    return payment;
  },
});

export const getInternalDomainPayment = internalQuery({
  args: {
    domainPaymentId: v.id("domainPayments"),
  },
  handler: async (ctx, args) => {
    return await ctx.db.get(args.domainPaymentId);
  },
});

export const createPendingDomainPayment = internalMutation({
  args: {
    ctId: v.id("cts"),
    domain: v.string(),
    amount: v.number(),
  },
  handler: async (ctx, args) => {
    const id = await ctx.db.insert("domainPayments", {
      ctId: args.ctId,
      domain: args.domain,
      amount: args.amount,
      status: "pending",
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    await ctx.db.patch(args.ctId, {
      customDomainPaymentStatus: "pending",
      customDomainPaymentId: id,
      customDomainPaidAt: undefined,
    });

    return id;
  },
});

export const attachPixData = internalMutation({
  args: {
    domainPaymentId: v.id("domainPayments"),
    qr_code: v.optional(v.string()),
    qr_code_base64: v.optional(v.string()),
    ticket_url: v.optional(v.string()),
    external_reference: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await ctx.db.patch(args.domainPaymentId, {
      qr_code: args.qr_code,
      qr_code_base64: args.qr_code_base64,
      ticket_url: args.ticket_url,
      external_reference: args.external_reference,
      updatedAt: Date.now(),
    });
  },
});

export const updateDomainPaymentFromWebhook = internalMutation({
  args: {
    ctId: v.id("cts"),
    domainPaymentId: v.id("domainPayments"),
    status: v.string(),
  },
  handler: async (ctx, args) => {
    const isPaid = args.status === "approved";
    await ctx.db.patch(args.domainPaymentId, {
      status: isPaid ? "paid" : "pending",
      paidAt: isPaid ? Date.now() : undefined,
      updatedAt: Date.now(),
    });

    if (isPaid) {
      await ctx.db.patch(args.ctId, {
        customDomainPaymentStatus: "paid",
        customDomainPaidAt: Date.now(),
      });
    }

    await ctx.db.insert("auditLogs", {
      action: isPaid ? "domain_payment_confirmed" : "domain_payment_status_updated",
      details: isPaid
        ? `Pagamento de domínio confirmado (${args.domainPaymentId})`
        : `Pagamento de domínio ${args.domainPaymentId} atualizado para ${args.status}`,
      createdAt: Date.now(),
    });
  },
});

export const logDomainPaymentEvent = internalMutation({
  args: {
    action: v.string(),
    details: v.string(),
    userId: v.optional(v.id("users")),
  },
  handler: async (ctx, args) => {
    await ctx.db.insert("auditLogs", {
      action: args.action,
      details: args.details,
      userId: args.userId,
      createdAt: Date.now(),
    });
  },
});
