import { v } from "convex/values";
import { action, internalMutation, internalQuery } from "./_generated/server";
import { internal, api } from "./_generated/api";
import type { Id } from "./_generated/dataModel";
import { resolveStaticPix } from "./lib/staticPix";

/**
 * Cria a cobrança Pix para uma inscrição em evento, reaproveitando o fluxo do
 * Pix estático. Pode ser invocada por aluno logado (passa `token`) ou via
 * inscrição pública (sem token, usando `subdomain`/`customDomain` para resolver
 * o CT).
 */
export const createEventPaymentCheckout = action({
  args: {
    token: v.optional(v.string()),
    subdomain: v.optional(v.string()),
    customDomain: v.optional(v.string()),
    registrationId: v.id("eventRegistrations"),
    couponCode: v.optional(v.string()),
  },
  handler: async (ctx, args): Promise<any> => {
    const data: any = await ctx.runQuery(internal.eventPayments.internalGetRegistrationContext, {
      registrationId: args.registrationId,
    });
    if (!data) {
      throw new Error("Inscrição não encontrada.");
    }

    const { registration, event, ct } = data;

    if (registration.status === "cancelled") {
      throw new Error("Inscrição cancelada.");
    }
    if (registration.status === "checked_in") {
      throw new Error("Inscrição já confirmada via check-in.");
    }
    if (!event.priceCents || event.priceCents <= 0) {
      throw new Error("Este evento é gratuito.");
    }

    // Autorização básica:
    // - Se houver token, validamos que o usuário pertence ao mesmo CT.
    // - Caso contrário, exigimos que a inscrição seja pública (guest) ou que o
    //   domain bata com o CT (no caso de portal sem login).
    if (args.token) {
      const user = await ctx.runQuery(api.auth.me, { token: args.token });
      if (!user || user.ctId !== ct._id) {
        throw new Error("Não autorizado.");
      }
    } else if (!registration.guestEmail && !registration.guestName) {
      throw new Error("Inscrição interna requer autenticação.");
    }

    const originalCents = event.priceCents;
    let amountCents = originalCents;
    let couponId: Id<"discountCoupons"> | undefined;
    let couponDiscountCents = 0;

    if (args.couponCode && event.allowCoupons && ct.couponsEnabled !== false) {
      const couponResult: any = await ctx.runQuery(
        internal.eventPayments.internalEvaluateEventCoupon,
        {
          ctId: ct._id,
          eventId: event._id,
          code: args.couponCode,
          originalAmount: originalCents / 100,
        },
      );
      if (couponResult?.valid) {
        couponId = couponResult.couponId;
        couponDiscountCents = Math.round(couponResult.discountAmount * 100);
        amountCents = Math.max(0, originalCents - couponDiscountCents);
      }
    }

    if (amountCents <= 0) {
      // Pago com desconto integral - marca registration como confirmada e retorna sem checkout.
      await ctx.runMutation(internal.eventPayments.internalConfirmFreeRegistration, {
        registrationId: registration._id,
        couponId,
      });
      return { free: true, amount: 0 };
    }

    const paymentId: Id<"payments"> = await ctx.runMutation(
      internal.eventPayments.internalCreatePendingEventPayment,
      {
        ctId: ct._id,
        eventId: event._id,
        registrationId: registration._id,
        amountCents,
        originalCents,
        couponId,
        couponDiscountCents,
        studentId: registration.studentId,
      },
    );

    const checkoutResult = await ctx.runAction(internal.mercadopago.internalPreparePixPayment, {
      paymentId,
    });

    return {
      paymentId,
      qr_code: checkoutResult.pixQrCode ?? checkoutResult.mercadopagoQrCode,
      qr_code_base64: checkoutResult.pixQrCodeBase64 ?? checkoutResult.mercadopagoQrCodeBase64,
      ticket_url: checkoutResult.mercadopagoTicketUrl,
      qrCode: checkoutResult.pixQrCode ?? checkoutResult.mercadopagoQrCode,
      qrCodeBase64: checkoutResult.pixQrCodeBase64 ?? checkoutResult.mercadopagoQrCodeBase64,
      isDynamic: checkoutResult.isDynamic,
    };
  },
});

export const internalGetRegistrationContext = internalQuery({
  args: { registrationId: v.id("eventRegistrations") },
  handler: async (ctx, args) => {
    const registration = await ctx.db.get(args.registrationId);
    if (!registration) return null;
    const event = await ctx.db.get(registration.eventId);
    if (!event) return null;
    const ct = await ctx.db.get(event.ctId);
    if (!ct) return null;
    return { registration, event, ct };
  },
});

export const internalGetStudent = internalQuery({
  args: { studentId: v.id("members") },
  handler: async (ctx, args) => ctx.db.get(args.studentId),
});

export const internalCreatePendingEventPayment = internalMutation({
  args: {
    ctId: v.id("cts"),
    eventId: v.id("events"),
    registrationId: v.id("eventRegistrations"),
    amountCents: v.number(),
    originalCents: v.number(),
    couponId: v.optional(v.id("discountCoupons")),
    couponDiscountCents: v.number(),
    studentId: v.optional(v.id("members")),
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const referenceMonth = new Date(now).toISOString().slice(0, 7); // "YYYY-MM"
    const dueDate = new Date(now + 30 * 60 * 1000).toISOString().slice(0, 10);

    const expectedAmount = args.amountCents / 100;
    // Para inscrições internas (aluno logado) gravamos `studentId`; para
    // inscrições públicas (guest) deixamos `studentId` undefined e
    // identificamos o pagador via `eventRegistrationId` +
    // `eventRegistrations.guestName/Email/Phone`. O schema permite
    // `studentId` opcional.

    const paymentId = await ctx.db.insert("payments", {
      ctId: args.ctId,
      studentId: args.studentId,
      referenceMonth,
      type: "event",
      eventId: args.eventId,
      eventRegistrationId: args.registrationId,
      expectedAmount,
      paidAmount: 0,
      dueDate,
      status: "pending",
      discountCouponId: args.couponId,
      originalExpectedAmount: args.originalCents / 100,
      couponDiscountAmount: args.couponDiscountCents / 100,
      createdAt: now,
      updatedAt: now,
    });

    await ctx.db.patch(args.registrationId, {
      paymentId,
      discountCouponId: args.couponId,
      amountPaid: args.amountCents,
      updatedAt: now,
    });

    return paymentId;
  },
});

export const internalConfirmFreeRegistration = internalMutation({
  args: {
    registrationId: v.id("eventRegistrations"),
    couponId: v.optional(v.id("discountCoupons")),
  },
  handler: async (ctx, args) => {
    const reg = await ctx.db.get(args.registrationId);
    if (!reg) return;
    const event = await ctx.db.get(reg.eventId);
    const requiresApproval = event?.requiresApproval ?? false;
    const now = Date.now();
    await ctx.db.patch(reg._id, {
      status: requiresApproval ? "pending" : "confirmed",
      confirmedAt: requiresApproval ? reg.confirmedAt : now,
      discountCouponId: args.couponId,
      amountPaid: 0,
      updatedAt: now,
    });
  },
});

export const internalEvaluateEventCoupon = internalQuery({
  args: {
    ctId: v.id("cts"),
    eventId: v.id("events"),
    code: v.string(),
    originalAmount: v.number(),
  },
  handler: async (ctx, args) => {
    const { evaluateCouponForEvent } = await import("./discountCoupons");
    return await evaluateCouponForEvent(ctx, args);
  },
});

/**
 * Encontra a registration vinculada a um pagamento (via eventRegistrationId).
 * Usado para confirmar a inscrição após o pagamento.
 */
export const internalMarkPaymentApprovedForEvent = internalMutation({
  args: { paymentId: v.id("payments") },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.paymentId);
    if (!payment || payment.type !== "event" || !payment.eventRegistrationId) {
      return;
    }
    const reg = await ctx.db.get(payment.eventRegistrationId);
    if (!reg) return;
    if (reg.status === "cancelled" || reg.status === "checked_in") return;
    const event = await ctx.db.get(reg.eventId);
    const requiresApproval = event?.requiresApproval ?? false;
    const now = Date.now();
    await ctx.db.patch(reg._id, {
      status: requiresApproval ? "pending" : "confirmed",
      confirmedAt: requiresApproval ? reg.confirmedAt : now,
      updatedAt: now,
    });

    if (payment.discountCouponId) {
      const coupon = await ctx.db.get(payment.discountCouponId);
      if (coupon) {
        await ctx.db.patch(coupon._id, {
          usedCount: (coupon.usedCount ?? 0) + 1,
          updatedAt: now,
        });
        if (reg.studentId) {
          await ctx.db.insert("discountCouponUses", {
            couponId: coupon._id,
            ctId: coupon.ctId,
            studentId: reg.studentId,
            paymentId: payment._id,
            originalAmount: payment.originalExpectedAmount ?? payment.expectedAmount,
            discountAmount: payment.couponDiscountAmount ?? 0,
            finalAmount: payment.expectedAmount,
            usedAt: now,
          });
        }
      }
    }
  },
});

export const internalPrepareStaticPixForEventPayment = internalMutation({
  args: {
    paymentId: v.id("payments"),
  },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.paymentId);
    if (!payment) {
      throw new Error("Cobrança não encontrada.");
    }
    const ct = await ctx.db.get(payment.ctId);
    const staticPix = resolveStaticPix(null, ct, payment.expectedAmount);

    if (staticPix.hasStaticPix && !staticPix.pixError) {
      await ctx.db.patch(payment._id, {
        paymentMethod: "pix",
        updatedAt: Date.now(),
      });
    }

    return {
      paymentId: payment._id,
      amount: payment.expectedAmount,
      ...staticPix,
    };
  },
});
