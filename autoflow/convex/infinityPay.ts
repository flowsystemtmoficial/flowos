import { v } from "convex/values";
import { action, mutation, query } from "./_generated/server";
import { internal } from "./_generated/api";
import type { Id } from "./_generated/dataModel";
import { getAuthCTId, validateCTAccessAction } from "./utils";
import { checkInfinityPayPayment, verifyInfinityPayHandle } from "./lib/infinityPayApi";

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

export const getMyAccount = query({
  args: { token: v.string() },
  returns: v.union(infinityPayAccountValidator, v.null()),
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    return await ctx.db
      .query("infinityPayAccounts")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();
  },
});

export const getLatestChargeForInstallment = query({
  args: {
    token: v.string(),
    installmentId: v.id("vehicleInstallments"),
  },
  returns: v.union(paymentChargeSummaryValidator, v.null()),
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const installment = await ctx.db.get(args.installmentId);
    if (!installment || installment.agencyId !== ctId) {
      throw new Error("Parcela não encontrada.");
    }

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

export const upsertMyAccount = mutation({
  args: {
    token: v.string(),
    handle: v.string(),
  },
  returns: infinityPayAccountValidator,
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const handle = args.handle.replace(/^\$/, "").toLowerCase().trim();
    if (!handle) {
      throw new Error("Handle inválido.");
    }

    const now = Date.now();
    const existing = await ctx.db
      .query("infinityPayAccounts")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();

    if (existing) {
      await ctx.db.patch(existing._id, {
        handle,
        status: "connected",
        updatedAt: now,
      });
      const updated = await ctx.db.get(existing._id);
      if (!updated) throw new Error("Falha ao atualizar conta InfinityPay.");
      return updated;
    }

    const id = await ctx.db.insert("infinityPayAccounts", {
      ctId,
      status: "connected",
      handle,
      dueRemindersEnabled: true,
      createdAt: now,
      updatedAt: now,
    });
    const created = await ctx.db.get(id);
    if (!created) throw new Error("Falha ao criar conta InfinityPay.");
    return created;
  },
});

export const verifyHandle = action({
  args: {
    token: v.string(),
    handle: v.string(),
  },
  returns: v.object({ valid: v.boolean() }),
  handler: async (ctx, args): Promise<{ valid: boolean }> => {
    await validateCTAccessAction(ctx, args.token);
    await verifyInfinityPayHandle(args.handle);
    return { valid: true };
  },
});

type CreatePixCheckoutResult = {
  paymentChargeId: Id<"paymentCharges">;
  checkoutUrl: string;
  orderNsu: string;
};

export const createPixCheckoutForInstallment = action({
  args: {
    token: v.string(),
    installmentId: v.id("vehicleInstallments"),
    redirectUrl: v.optional(v.string()),
    expiresInMinutes: v.optional(v.number()),
  },
  returns: v.object({
    paymentChargeId: v.id("paymentCharges"),
    checkoutUrl: v.string(),
    orderNsu: v.string(),
  }),
  handler: async (ctx, args): Promise<CreatePixCheckoutResult> => {
    const ctId = await validateCTAccessAction(ctx, args.token);

    return await ctx.runAction(internal.installmentCheckoutInternal.ensureCheckoutForInstallment, {
      ctId,
      installmentId: args.installmentId,
      redirectUrl: args.redirectUrl,
      expiresInMinutes: args.expiresInMinutes,
    });
  },
});

export const setDueRemindersEnabled = mutation({
  args: {
    token: v.string(),
    enabled: v.boolean(),
  },
  returns: infinityPayAccountValidator,
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db
      .query("infinityPayAccounts")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();

    if (!existing) {
      throw new Error("InfinityPay não conectado.");
    }

    await ctx.db.patch(existing._id, {
      dueRemindersEnabled: args.enabled,
      updatedAt: Date.now(),
    });

    const updated = await ctx.db.get(existing._id);
    if (!updated) throw new Error("Falha ao atualizar lembretes.");
    return updated;
  },
});

type RefreshPaymentStatusResult = {
  paid: boolean;
  chargeStatus: string;
  installmentPaid: boolean;
};

export const refreshPaymentStatusForInstallment = action({
  args: {
    token: v.string(),
    installmentId: v.id("vehicleInstallments"),
  },
  returns: v.object({
    paid: v.boolean(),
    chargeStatus: v.string(),
    installmentPaid: v.boolean(),
  }),
  handler: async (ctx, args): Promise<RefreshPaymentStatusResult> => {
    const ctId = await validateCTAccessAction(ctx, args.token);

    const account = await ctx.runQuery(internal.infinityPayInternal.getAccountByCt, {
      ctId,
    });
    if (!account) {
      throw new Error("InfinityPay não conectado para este CT.");
    }

    const charge = await ctx.runQuery(
      internal.infinityPayInternal.getLatestChargeForInstallment,
      { installmentId: args.installmentId },
    );
    if (!charge) {
      throw new Error("Nenhuma cobrança InfinityPay encontrada para esta parcela.");
    }

    if (charge.status === "paid") {
      const installment = await ctx.runQuery(
        internal.infinityPayInternal.getInstallmentForCt,
        { ctId, installmentId: args.installmentId },
      );
      return {
        paid: true,
        chargeStatus: "paid",
        installmentPaid: installment?.status === "paid",
      };
    }

    const installment = await ctx.runQuery(
      internal.infinityPayInternal.getInstallmentForCt,
      { ctId, installmentId: args.installmentId },
    );

    const check = await checkInfinityPayPayment({
      handle: account.handle,
      orderNsu: charge.orderNsu,
      transactionNsu: charge.providerTransactionNsu,
      slug: charge.providerInvoiceSlug,
    });

    if (!check.paid) {
      return {
        paid: false,
        chargeStatus: charge.status,
        installmentPaid: installment?.status === "paid",
      };
    }

    const paidAmountCents =
      check.paidAmount ??
      check.amount ??
      Math.round(charge.amount * 100);

    await ctx.runMutation(internal.infinityPayInternal.applyPaymentCheckResult, {
      chargeId: charge._id,
      paidAmountCents,
      captureMethod: check.captureMethod ?? "pix",
      transactionNsu: check.transactionNsu,
      receiptUrl: check.receiptUrl,
    });

    const installmentAfter = await ctx.runQuery(
      internal.infinityPayInternal.getInstallmentForCt,
      { ctId, installmentId: args.installmentId },
    );

    return {
      paid: true,
      chargeStatus: "paid",
      installmentPaid: installmentAfter?.status === "paid",
    };
  },
});
