import { v } from "convex/values";


import {
  mutation,
  internalMutation,
  type MutationCtx,
} from "../_generated/server";

import { internal } from "../_generated/api";

import { getAuthCTId, getAuthAdminCTId } from "../utils";

import { evaluateCouponInContext, resolveStudentCouponContext } from "../discountCoupons";





import type { Doc, Id } from "../_generated/dataModel";

import { resolvePrimaryDailyPack } from "../lib/dailyPack";

import {
  ensureMonthlyPaymentsForCt,
  ensureMonthlyPaymentForMember,
  backfillNextMonthlyPaymentsForMember,
} from "../lib/ensureMonthlyPayments";


import {
  buildMonthlyDueDate,
  getCurrentReferenceMonth,
} from "../lib/referenceMonth";



import { validatePackSessionDates } from "../lib/packSessionDates";










async function syncDailyPaymentsForStudent(
  ctx: MutationCtx,
  ctId: Id<"cts">,
  studentId: Id<"members">,
  status: "paid" | "pending" | "late",
) {
  const now = Date.now();
  const paidAt = new Date().toISOString();
  const allPayments = await ctx.db
    .query("payments")
    .withIndex("by_student", (q) => q.eq("studentId", studentId))
    .collect();
  const daily = allPayments.filter((p) => p.type === "daily" && p.ctId === ctId);
  if (daily.length === 0) return;

  const processedPackIds = new Set<string>();

  for (const payment of daily) {
    if (!payment.packId || processedPackIds.has(payment.packId)) continue;
    processedPackIds.add(payment.packId);

    const inPack = daily.filter((p) => p.packId === payment.packId);
    const lead =
      inPack.find((p) => p.packRole === "lead") ??
      inPack.reduce((a, b) => (a.expectedAmount >= b.expectedAmount ? a : b));

    for (const packPayment of inPack) {
      const patch: {
        status: typeof status;
        updatedAt: number;
        paidAt?: string;
        paidAmount: number;
        paymentMethod?: Doc<"payments">["paymentMethod"];
      } = { status, updatedAt: now, paidAmount: 0 };

      if (status === "paid") {
        patch.paidAt = paidAt;
        patch.paymentMethod = packPayment.paymentMethod ?? "other";
        patch.paidAmount = packPayment._id === lead._id ? lead.expectedAmount : 0;
      }

      await ctx.db.patch(packPayment._id, patch);
    }
  }

  for (const payment of daily) {
    if (payment.packId) continue;
    const patch: {
      status: typeof status;
      updatedAt: number;
      paidAt?: string;
      paidAmount: number;
      paymentMethod?: Doc<"payments">["paymentMethod"];
    } = { status, updatedAt: now, paidAmount: 0 };

    if (status === "paid") {
      patch.paidAt = paidAt;
      patch.paidAmount = payment.expectedAmount;
      patch.paymentMethod = payment.paymentMethod ?? "other";
    }

    await ctx.db.patch(payment._id, patch);
  }
}


function normalizeRegistrationEmail(email: string): string {
  return email.trim().toLowerCase();
}


async function revertCouponUsesForPayment(ctx: MutationCtx, paymentId: Id<"payments">) {
  const uses = await ctx.db
    .query("discountCouponUses")
    .withIndex("by_payment", (q) => q.eq("paymentId", paymentId))
    .collect();

  for (const use of uses) {
    const coupon = await ctx.db.get(use.couponId);
    if (coupon && coupon.usedCount > 0) {
      await ctx.db.patch(use.couponId, {
        usedCount: coupon.usedCount - 1,
        updatedAt: Date.now(),
      });
    }
    await ctx.db.delete(use._id);
  }
}



export const applyCouponToStudent = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
    couponCode: v.string(),
  },
  returns: v.object({
    discountAmount: v.number(),
    finalAmount: v.number(),
    couponId: v.id("discountCoupons"),
  }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado.");
    }

    if ((student.discountAmount ?? 0) > 0 || student.discountCouponId) {
      throw new Error("Este aluno já possui desconto aplicado.");
    }

    const couponContext = await resolveStudentCouponContext(ctx, student);

    const code = args.couponCode.trim();
    if (!code) {
      throw new Error("Informe o código do cupom.");
    }

    const evaluated = await evaluateCouponInContext(ctx, {
      ctId,
      code,
      planId: couponContext.planId,
      categoryId: couponContext.categoryId,
      originalAmount: couponContext.originalAmount,
      studentId: args.studentId,
    });

    if (!evaluated.valid) {
      throw new Error(evaluated.reason);
    }

    const { discountAmount, finalAmount, couponId } = evaluated;
    const originalAmount = couponContext.originalAmount;
    const activatedByFullCoupon = originalAmount > 0 && finalAmount === 0;

    await ctx.db.patch(args.studentId, {
      monthlyAmount: originalAmount,
      discountAmount,
      finalAmount,
      discountCouponId: couponId,
      activatedByFullCoupon: activatedByFullCoupon ? true : undefined,
      updatedAt: Date.now(),
    });

    const referenceMonth = getCurrentReferenceMonth();
    const currentPayment = await ctx.db
      .query("payments")
      .withIndex("by_student_reference_month", (q) =>
        q.eq("studentId", args.studentId).eq("referenceMonth", referenceMonth),
      )
      .first();

    let paymentId: Id<"payments"> | undefined;
    if (currentPayment) {
      paymentId = currentPayment._id;
      await ctx.db.patch(currentPayment._id, {
        expectedAmount: finalAmount,
        discountCouponId: couponId,
        originalExpectedAmount: originalAmount,
        couponDiscountAmount: discountAmount,
        updatedAt: Date.now(),
      });
    }

    await ctx.db.insert("discountCouponUses", {
      ctId,
      couponId,
      studentId: args.studentId,
      paymentId,
      originalAmount,
      discountAmount,
      finalAmount,
      usedAt: Date.now(),
    });

    const couponDoc = await ctx.db.get(couponId);
    if (couponDoc) {
      await ctx.db.patch(couponId, {
        usedCount: couponDoc.usedCount + 1,
        updatedAt: Date.now(),
      });
    }

    return { discountAmount, finalAmount, couponId };
  },
});

export const updatePaymentStatus = mutation({
  args: {
    token: v.string(),
    id: v.id("members"),
    status: v.union(v.literal("paid"), v.literal("pending"), v.literal("late")),
    referenceMonth: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Student not found or unauthorized");

    const patchData: { paymentStatus: "paid" | "pending" | "late"; updatedAt: number } = {
      paymentStatus: args.status,
      updatedAt: Date.now(),
    };

    const plan = existing.planId ? await ctx.db.get(existing.planId) : null;
    const planType = plan?.type ?? "monthly";

    if (planType === "daily") {
      await syncDailyPaymentsForStudent(ctx, ctId, args.id, args.status);
      await ctx.db.patch(args.id, patchData);
      return;
    }

    await ctx.db.patch(args.id, patchData);

    const now = new Date();
    const referenceMonth = args.referenceMonth ?? getCurrentReferenceMonth(now);

    const currentPayment = await ctx.db
      .query("payments")
      .withIndex("by_student_reference_month", (q) =>
        q.eq("studentId", args.id).eq("referenceMonth", referenceMonth),
      )
      .first();

    if (currentPayment) {
      const paymentPatch: {
        status: typeof args.status;
        updatedAt: number;
        paidAmount: number;
        paidAt?: string;
        cashApprovalStatus?: "approved";
        paymentMethod?: any;
      } = {
        status: args.status,
        updatedAt: Date.now(),
        paidAmount: 0,
      };

      if (args.status === "paid") {
        paymentPatch.paidAmount = currentPayment.expectedAmount;
        paymentPatch.paidAt = now.toISOString();
        if (currentPayment.cashApprovalStatus === "pending") {
          paymentPatch.cashApprovalStatus = "approved";
          paymentPatch.paymentMethod = currentPayment.paymentMethod ?? "cash";
        }
      }

      await ctx.db.patch(currentPayment._id, paymentPatch);
    } else {
      const dueDay = existing.dueDay ?? 1;
      const dueDate = buildMonthlyDueDate(referenceMonth, dueDay);

      await ctx.db.insert("payments", {
        ctId,
        studentId: args.id,
        referenceMonth,
        type: "monthly",
        expectedAmount: existing.finalAmount ?? 0,
        paidAmount: args.status === "paid" ? (existing.finalAmount ?? 0) : 0,
        dueDate,
        status: args.status,
        paidAt: args.status === "paid" ? now.toISOString() : undefined,
        createdAt: Date.now(),
        updatedAt: Date.now(),
      });
    }

    if (args.status === "paid") {
      const student = await ctx.db.get(args.id);
      if (student) {
        await ensureMonthlyPaymentForMember(ctx, student, referenceMonth);
      }
    }
  },
});

export const updateDailySessionDates = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
    sessionDates: v.array(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado.");
    }

    const plan = student.planId ? await ctx.db.get(student.planId) : null;
    if (plan?.type !== "daily") {
      throw new Error("Este aluno não está no plano diário.");
    }
    if (plan.amount < 0) {
      throw new Error("Plano com valor inválido.");
    }

    const sessionDates = validatePackSessionDates(args.sessionDates);
    const unitAmount = plan.amount;
    const now = Date.now();

    const allPayments = await ctx.db
      .query("payments")
      .withIndex("by_student", (q) => q.eq("studentId", args.studentId))
      .collect();
    const daily = allPayments.filter((p) => p.type === "daily" && p.ctId === ctId);

    const { packId: existingPackId, packPayments } = resolvePrimaryDailyPack(daily);
    if (packPayments.length === 0) {
      throw new Error("Nenhuma cobrança de diária encontrada para este aluno.");
    }
    if (packPayments.every((p) => p.status === "paid")) {
      throw new Error("Pacote já está pago. Não é possível alterar as datas.");
    }

    const packId = existingPackId ?? crypto.randomUUID();
    const datesLabel = sessionDates.join(", ");
    const totalAmount = sessionDates.length * unitAmount;
    const newLeadDate = sessionDates[0]!;
    const packStatus = packPayments.find((p) => p.status !== "paid")?.status ?? "pending";

    const oldByDate = new Map(packPayments.map((p) => [p.referenceMonth, p]));

    for (const payment of packPayments) {
      if (payment.status === "paid" && !sessionDates.includes(payment.referenceMonth)) {
        throw new Error(
          `Não é possível remover a data ${payment.referenceMonth}: cobrança já paga.`,
        );
      }
    }

    for (const payment of packPayments) {
      if (!sessionDates.includes(payment.referenceMonth) && payment.status !== "paid") {
        await ctx.db.delete(payment._id);
      }
    }

    for (const date of sessionDates) {
      if (oldByDate.has(date)) continue;

      const conflict = await ctx.db
        .query("payments")
        .withIndex("by_student_reference_month", (q) =>
          q.eq("studentId", args.studentId).eq("referenceMonth", date),
        )
        .first();
      if (conflict) {
        throw new Error(`Já existe cobrança para a data ${date}.`);
      }

      await ctx.db.insert("payments", {
        ctId,
        studentId: args.studentId,
        memberId: args.studentId,
        referenceMonth: date,
        type: "daily",
        expectedAmount: 0,
        paidAmount: 0,
        dueDate: date,
        status: packStatus,
        packId,
        packRole: date === newLeadDate ? "lead" : "session",
        notes: `Admin - pacote diárias (aula ${date})`,
        createdAt: now,
        updatedAt: now,
      });
    }

    const refreshed = await ctx.db
      .query("payments")
      .withIndex("by_student", (q) => q.eq("studentId", args.studentId))
      .collect();
    const inPack = refreshed.filter((p) => {
      if (p.type !== "daily" || p.ctId !== ctId) return false;
      if (!sessionDates.includes(p.referenceMonth)) return false;
      return p.packId === packId || packPayments.some((old) => old._id === p._id);
    });

    for (const payment of inPack) {
      const isLead = payment.referenceMonth === newLeadDate;
      await ctx.db.patch(payment._id, {
        packId,
        packRole: isLead ? "lead" : "session",
        expectedAmount: isLead ? totalAmount : 0,
        dueDate: payment.referenceMonth,
        notes: isLead
          ? `Admin - pacote diárias (${sessionDates.length} aulas): ${datesLabel}`
          : `Admin - pacote diárias (aula ${payment.referenceMonth})`,
        updatedAt: now,
      });
    }

    await ctx.db.patch(args.studentId, {
      finalAmount: totalAmount,
      updatedAt: now,
    });
  },
});

export const internalUpdatePaymentStatus = internalMutation({
  args: {
    id: v.id("members"),
    status: v.union(v.literal("paid"), v.literal("pending"), v.literal("late")),
    stripeSubscriptionId: v.optional(v.string()),
    stripePaymentIntentId: v.optional(v.string()),
    categoryId: v.optional(v.id("categories")),
    planId: v.optional(v.id("plans")),
    amount: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const existing = await ctx.db.get(args.id);
    if (!existing) throw new Error("Student not found");

    // 1. Atualizar status do aluno
    const now = new Date();
    const patchData: any = {
      paymentStatus: args.status,
      updatedAt: Date.now(),
    };

    if (args.stripeSubscriptionId) {
      patchData.stripeSubscriptionId = args.stripeSubscriptionId;
    }

    // Vincular à categoria se fornecido e se o aluno ainda não estiver matriculado nela
    if (args.categoryId && existing.categoryId !== args.categoryId) {
      patchData.categoryId = args.categoryId;
    }

    // Vincular ao plano se fornecido
    if (args.planId && existing.planId !== args.planId) {
      patchData.planId = args.planId;
    }

    // Atualizar valor da mensalidade se o valor atual for 0 e recebermos um valor real do Stripe
    const finalPaidAmount = args.amount !== undefined ? args.amount : (existing.finalAmount ?? 0);    if (
      finalPaidAmount > 0 &&
      (existing.finalAmount === 0 || existing.finalAmount !== finalPaidAmount)
    ) {
      patchData.monthlyAmount = finalPaidAmount;
      patchData.finalAmount = finalPaidAmount;
      patchData.discountAmount = 0;
    }

    // SEMPRE atualizar o dia de vencimento para o dia do pagamento atual
    patchData.dueDay = now.getDate();

    await ctx.db.patch(args.id, patchData);

    // 2. Se o status for "paid", garantir que existe um registro na tabela 'payments'
    if (args.status === "paid") {
      const plan = existing.planId ? await ctx.db.get(existing.planId) : null;
      const planType = plan?.type || "monthly";

      const currentMonth =
        planType === "daily" ? now.toISOString().split("T")[0] : getCurrentReferenceMonth(now);

      // Procurar pagamento pendente ou atrasado mais antigo para este aluno (apenas para mensais)
      let oldestUnpaidPayment = null;
      let paidReferenceMonth: string | null = null;
      if (planType === "monthly") {
        oldestUnpaidPayment = await ctx.db
          .query("payments")
          .withIndex("by_student", (q) => q.eq("studentId", args.id))
          .filter((q) => q.or(q.eq(q.field("status"), "pending"), q.eq(q.field("status"), "late")))
          .first();
      }

      if (oldestUnpaidPayment) {
        // Se já existe um pagamento pendente/atrasado, atualizar para pago
        await ctx.db.patch(oldestUnpaidPayment._id, {
          status: "paid",
          paidAmount: finalPaidAmount,
          paidAt: now.toISOString(),
          paymentMethod: args.stripePaymentIntentId
            ? "stripe"
            : (oldestUnpaidPayment.paymentMethod ?? "other"),
          stripePaymentIntentId: args.stripePaymentIntentId,
          stripeStatus: "succeeded",
          updatedAt: Date.now(),
        });
        paidReferenceMonth = oldestUnpaidPayment.referenceMonth;
        console.log(
          `[InternalUpdate] Pagamento existente ${oldestUnpaidPayment._id} (Mês: ${oldestUnpaidPayment.referenceMonth}) marcado como pago.`,
        );
      } else {
        // Se não existe nenhum pendente, verificar se já existe um pago para este mês/dia
        const currentMonthPayment = await ctx.db
          .query("payments")
          .withIndex("by_student_reference_month", (q) =>
            q.eq("studentId", args.id).eq("referenceMonth", currentMonth),
          )
          .first();

        if (!currentMonthPayment) {
          // Se não houver nenhum pagamento para este mês/dia, criar um novo registro de pagamento pago
          const dueDate =
            planType === "daily"
              ? currentMonth
              : buildMonthlyDueDate(currentMonth, existing.dueDay ?? 1);

          await ctx.db.insert("payments", {
            ctId: existing.ctId,
            studentId: args.id,
            referenceMonth: currentMonth,
            type: planType,
            expectedAmount: finalPaidAmount,
            paidAmount: finalPaidAmount,
            dueDate,
            paidAt: now.toISOString(),
            status: "paid",
            paymentMethod: args.stripePaymentIntentId ? "stripe" : "other",
            stripePaymentIntentId: args.stripePaymentIntentId,
            stripeStatus: "succeeded",
            createdAt: Date.now(),
            updatedAt: Date.now(),
          });
          if (planType === "monthly") {
            paidReferenceMonth = currentMonth;
          }
          console.log(
            `[InternalUpdate] Novo registro de pagamento criado para ${currentMonth} (${planType}).`,
          );
        }
      }

      if (paidReferenceMonth) {
        const student = await ctx.db.get(args.id);
        if (student) {
          await ensureMonthlyPaymentForMember(ctx, student, paidReferenceMonth);
        }
      }

      // Verificação de Primeiro Pagamento para envio de e-mail de Boas-vindas
      const allStudentPayments = await ctx.db
        .query("payments")
        .withIndex("by_student", (q) => q.eq("studentId", args.id))
        .collect();

      const paidPaymentsCount = allStudentPayments.filter((p) => p.status === "paid").length;

      if (paidPaymentsCount === 1) {
        // Disparar e-mail de boas-vindas no primeiro pagamento
        await ctx.scheduler.runAfter(0, internal.emails.sendWelcomeEmail, {
          studentId: args.id,
        });
        console.log(`[InternalUpdate] E-mail de boas-vindas agendado para o aluno: ${args.id}`);
      }
    }
  },
});

export const approveCashPayment = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado.");
    }

    const now = new Date();

    const payments = await ctx.db
      .query("payments")
      .withIndex("by_student", (q) => q.eq("studentId", args.studentId))
      .collect();

    const openPayments = payments.filter((p) => p.status !== "paid");

    if (openPayments.length === 0) {
      throw new Error("Não há pagamentos pendentes para este aluno.");
    }

    openPayments.sort((a, b) => {
      const monthA = a.referenceMonth || "";
      const monthB = b.referenceMonth || "";
      return monthA.localeCompare(monthB);
    });

    const targetPayment = openPayments[0];

    const paidAt = now.toISOString();
    const paymentPatch: {
      cashApprovalStatus: "approved";
      paymentMethod: "cash";
      updatedAt: number;
      status?: "paid";
      paidAmount?: number;
      paidAt?: string;
    } = {
      cashApprovalStatus: "approved",
      paymentMethod: "cash",
      updatedAt: Date.now(),
    };

    if (targetPayment.status !== "paid") {
      paymentPatch.status = "paid";
      paymentPatch.paidAmount = targetPayment.expectedAmount;
      paymentPatch.paidAt = paidAt;
    }

    await ctx.db.patch(targetPayment._id, paymentPatch);

    await ctx.db.patch(student._id, {
      paymentStatus: "paid",
      dueDay: now.getDate(),
      studentStatus: "active",
      updatedAt: Date.now(),
    });

    const paidPaymentsCount = payments.filter((p) => p.status === "paid").length;
    if (paidPaymentsCount === 0) {
      await ctx.scheduler.runAfter(0, internal.emails.sendWelcomeEmail, {
        studentId: student._id,
      });
    }

    await ctx.db.insert("auditLogs", {
      action: "CASH_PAYMENT_APPROVED",
      details: `Pagamento em dinheiro aprovado para o aluno ${student.name}.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const ensureMonthlyPayments = mutation({
  args: {
    token: v.string(),
    referenceMonth: v.string(),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    return await ensureMonthlyPaymentsForCt(ctx, ctId, args.referenceMonth);
  },
});

export const generateNextMonthlyPayments = mutation({
  args: {
    token: v.string(),
    memberId: v.id("members"),
  },
  returns: v.object({
    created: v.number(),
    skipped: v.number(),
    createdMonths: v.array(v.string()),
  }),
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const member = await ctx.db.get(args.memberId);
    if (!member || member.ctId !== ctId) {
      throw new Error("Membro não encontrado ou sem permissão");
    }

    return await backfillNextMonthlyPaymentsForMember(ctx, args.memberId);
  },
});

export const syncStudentsWithPlan = internalMutation({
  args: {
    planId: v.id("plans"),
    newAmount: v.number(),
  },
  handler: async (ctx, args) => {
    const students = await ctx.db
      .query("members")
      .withIndex("by_plan", (q) => q.eq("planId", args.planId))
      .collect();

    for (const student of students) {
      const finalAmount = Math.max(0, args.newAmount - (student.discountAmount ?? 0));      await ctx.db.patch(student._id, {
        monthlyAmount: args.newAmount,
        finalAmount,
        updatedAt: Date.now(),
      });
    }
  },
});

export const syncStudentsWithCategory = internalMutation({
  args: {
    categoryId: v.id("categories"),
    newAmount: v.number(),
  },
  handler: async (ctx, args) => {
    const students = await ctx.db
      .query("members")
      .withIndex("by_category", (q) => q.eq("categoryId", args.categoryId))
      .collect();

    for (const student of students) {
      // Se o aluno tiver um plano, o plano tem prioridade sobre a categoria para o valor
      if (student.planId) continue;

      const finalAmount = Math.max(0, args.newAmount - (student.discountAmount ?? 0));      await ctx.db.patch(student._id, {
        monthlyAmount: args.newAmount,
        finalAmount,
        updatedAt: Date.now(),
      });
    }
  },
});