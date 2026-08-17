// @ts-nocheck
import { v } from "convex/values";
import {
  mutation,
  query,
  internalMutation,
  internalQuery,
  action,
  type QueryCtx,
  type MutationCtx,
} from "./_generated/server";
import { internal, api } from "./_generated/api";
import { getAuthCTId, getAuthAdminCTId } from "./utils";
import type { Id, Doc } from "./_generated/dataModel";
import { paymentCountsTowardReceivables } from "./lib/paymentReceivables";
import {
  computeBillableFinanceBreakdown,
  loadBillableFinanceContext,
  sumBillableReceivedRevenue,
} from "./lib/billableFinance";
import {
  aggregateByCategory,
  aggregateMonthPayments,
  buildInsights,
  collectPaymentsForMonth,
  monthLabel,
  resolvePaymentOriginLabel,
  shiftReferenceMonth,
} from "./lib/financialReport";
import { getCalendarDateISO, normalizeCalendarDateIso } from "./lib/calendarDate";
import { getCurrentReferenceMonth, getCalendarDayInTimeZone } from "./lib/referenceMonth";
import { loadLateMonthlyByStudentForCt } from "./lib/lateMonthlyPayments";
import { resolveStaticPix } from "./lib/staticPix";
import { scheduleFinanceSnapshotRefresh } from "./lib/scheduleFinanceSnapshot";
import { ensureMonthlyPaymentForMember } from "./lib/ensureMonthlyPayments";
import { getPaymentDisplayStatus } from "./lib/paymentDisplayStatus";
import { reconcileStudentPaymentStatus } from "./lib/reconcileStudentStatus";

const staticPixReturnValidator = {
  paymentId: v.id("payments"),
  amount: v.number(),
  pixQrCode: v.optional(v.string()),
  pixKey: v.optional(v.string()),
  pixRecipientName: v.optional(v.string()),
  pixRecipientCpf: v.optional(v.string()),
  pixBank: v.optional(v.string()),
  pixIdentifier: v.optional(v.string()),
  pixError: v.optional(v.string()),
  hasStaticPix: v.boolean(),
  isDynamicPix: v.optional(v.boolean()),
};

export const getPaymentStatus = query({
  args: { id: v.optional(v.id("payments")) },
  handler: async (ctx, args) => {
    if (!args.id) return null;
    const payment = await ctx.db.get(args.id);
    return payment ? payment.status : null;
  },
});

export const getPaymentByIdPublic = query({
  args: {
    paymentId: v.id("payments"),
    ctId: v.id("cts"),
  },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.paymentId);
    if (!payment || payment.ctId !== args.ctId) return null;
    return payment;
  },
});

async function canAccessPayment(
  ctx: QueryCtx,
  payment: { ctId: Id<"cts">; studentId: Id<"members"> },
  token: string,
) {
  const session = await ctx.db
    .query("sessions")
    .withIndex("by_token", (q) => q.eq("token", token))
    .unique();
  if (!session) return false;

  const user = await ctx.db.get(session.userId);
  if (!user) return false;

  if (user.ctId === payment.ctId && user.role === "admin") {
    return true;
  }

  const student = await ctx.db
    .query("members")
    .withIndex("by_userId", (q) => q.eq("userId", user._id))
    .first();
  return student?._id === payment.studentId;
}

export const getPaymentConfirmationDetails = query({
  args: {
    id: v.optional(v.id("payments")),
    token: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    if (!args.id) return null;
    const payment = await ctx.db.get(args.id);
    if (!payment) return null;

    const minimal = {
      purchaseId: payment._id,
      status: payment.status,
    };

    if (!args.token) {
      return minimal;
    }

    const allowed = await canAccessPayment(ctx, payment, args.token);
    if (!allowed) {
      return minimal;
    }

    return {
      ...minimal,
      type: payment.type,
      expectedAmount: payment.expectedAmount,
      paidAmount: payment.paidAmount,
      paidAt: payment.paidAt,
      paymentMethod: payment.paymentMethod,
      referenceMonth: payment.referenceMonth,
      dueDate: payment.dueDate,
      paymentProofStorageId: payment.paymentProofStorageId,
      mercadopagoQrCode: payment.mercadopagoQrCode,
      mercadopagoQrCodeBase64: payment.mercadopagoQrCodeBase64,
      mercadopagoTicketUrl: payment.mercadopagoTicketUrl,
      mercadopagoStatus: payment.mercadopagoStatus,
    };
  },
});

export const submitMensalidadePixProof = mutation({
  args: {
    token: v.string(),
    paymentId: v.id("payments"),
    paymentProofStorageId: v.id("_storage"),
  },
  returns: v.object({ success: v.literal(true) }),
  handler: async (ctx, args) => {
    console.log(`[submitMensalidadePixProof] Starting for paymentId ${args.paymentId}`);
    const payment = await ctx.db.get(args.paymentId);
    if (!payment) {
      console.error(`[submitMensalidadePixProof] Payment ${args.paymentId} not found`);
      throw new Error("Pagamento não encontrado.");
    }

    const allowed = await canAccessPayment(ctx, payment, args.token);
    if (!allowed) {
      console.error(`[submitMensalidadePixProof] Access denied for payment ${args.paymentId}`);
      throw new Error("Acesso negado para este pagamento.");
    }

    if (payment.status !== "pending") {
      console.error(
        `[submitMensalidadePixProof] Payment ${args.paymentId} already processed, status: ${payment.status}`,
      );
      throw new Error("Este pagamento já foi processado.");
    }

    console.log(
      `[submitMensalidadePixProof] Updating payment ${args.paymentId} with proof storage ID ${args.paymentProofStorageId}`,
    );
    await ctx.db.patch(args.paymentId, {
      paymentMethod: "pix",
      paymentProofStorageId: args.paymentProofStorageId,
      notes: "Pix manual — comprovante anexado na página de mensalidades.",
      updatedAt: Date.now(),
    });
    console.log(`[submitMensalidadePixProof] Payment ${args.paymentId} updated successfully!`);

    return { success: true as const };
  },
});

export const updateStripeInfo = internalMutation({
  args: {
    id: v.id("payments"),
    stripePaymentIntentId: v.string(),
    stripeStatus: v.string(),
  },
  handler: async (ctx, args) => {
    await ctx.db.patch(args.id, {
      stripePaymentIntentId: args.stripePaymentIntentId,
      stripeStatus: args.stripeStatus,
    });
  },
});

export const updateStripeTransferInfo = internalMutation({
  args: {
    id: v.id("payments"),
    stripeTransferId: v.string(),
    stripeStatus: v.string(),
  },
  handler: async (ctx, args) => {
    await ctx.db.patch(args.id, {
      stripeTransferId: args.stripeTransferId,
      stripeStatus: args.stripeStatus,
    });
  },
});

export const markPaymentCancelled = internalMutation({
  args: {
    id: v.id("payments"),
    cancelReason: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.id);
    if (!payment) return;

    if (payment.status === "paid") return;
    if (payment.status === "cancelled") return;

    await ctx.db.patch(args.id, {
      status: "cancelled",
      cancelledAt: Date.now(),
      cancelReason: args.cancelReason?.trim() || undefined,
      updatedAt: Date.now(),
    });
  },
});

/** Reabre cobrança após novo Pix estático (substitui QR cancelado/expirado). */
export const markPaymentPixRegenerated = internalMutation({
  args: {
    id: v.id("payments"),
  },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.id);
    if (!payment || payment.status === "paid") return;

    await ctx.db.patch(args.id, {
      status: "pending",
      cancelledAt: undefined,
      cancelReason: undefined,
      paymentMethod: "pix",
      updatedAt: Date.now(),
    });
  },
});

export const handleStripePaymentSucceeded = internalMutation({
  args: {
    paymentId: v.id("payments"),
    stripePaymentIntentId: v.string(),
  },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.paymentId);
    if (payment) {
      await ctx.db.patch(args.paymentId, {
        status: "paid",
        stripeStatus: "succeeded",
        paidAmount: payment.expectedAmount,
        paidAt: new Date().toISOString(),
        paymentMethod: "stripe",
        updatedAt: Date.now(),
      });

      // Atualizar o dia de vencimento do aluno se for o primeiro pagamento.
      // Pagamentos de evento criados a partir de inscrição pública (guest)
      // podem não ter `studentId` — nesse caso pulamos a atualização.
      const student = payment.studentId ? await ctx.db.get(payment.studentId) : null;
      if (student) {
        const allStudentPayments = await ctx.db
          .query("payments")
          .withIndex("by_student", (q) => q.eq("studentId", student._id))
          .collect();

        const paidPayments = allStudentPayments.filter((p) => p.status === "paid");

        // Se este for o único pagamento pago, atualizamos o dia de vencimento
        if (paidPayments.length === 1) {
          const paymentDate = new Date();
          await ctx.db.patch(student._id, {
            dueDay: paymentDate.getDate(),
            studentStatus: "active",
            updatedAt: Date.now(),
          });

          // Disparar e-mail de boas-vindas no primeiro pagamento
          await ctx.scheduler.runAfter(0, internal.emails.sendWelcomeEmail, {
            studentId: student._id,
          });
          console.log(`[Stripe] E-mail de boas-vindas agendado para o aluno: ${student._id}`);
        }

        const updatedPayment = await ctx.db.get(args.paymentId);
        if (updatedPayment) {
          await afterMonthlyPaymentMarkedPaid(ctx, updatedPayment);
        }
      }

      if (payment.type === "store") {
        await ctx.scheduler.runAfter(0, internal.store.internalMarkOrderPaid, {
          paymentId: payment._id,
          paidAt: new Date().toISOString(),
          paidAmount: payment.expectedAmount,
        });
      }
      if (payment.type === "event") {
        await ctx.runMutation(internal.eventPayments.internalMarkPaymentApprovedForEvent, {
          paymentId: payment._id,
        });
      }
    }
  },
});

export const handleMercadoPagoPaymentSucceeded = internalMutation({
  args: {
    paymentId: v.id("payments"),
    mercadopagoPaymentId: v.string(),
    paidAmount: v.number(),
    status: v.string(),
  },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.paymentId);
    if (!payment) return;

    if (payment.status !== "pending") return;

    await ctx.db.patch(args.paymentId, {
      status: "paid",
      mercadopagoStatus: args.status,
      paidAmount: args.paidAmount,
      paidAt: new Date().toISOString(),
      paymentMethod: "pix",
      updatedAt: Date.now(),
    });

    const student = payment.studentId ? await ctx.db.get(payment.studentId) : null;
    if (student) {
      const allStudentPayments = await ctx.db
        .query("payments")
        .withIndex("by_student", (q) => q.eq("studentId", student._id))
        .collect();

      const paidPayments = allStudentPayments.filter((p) => p.status === "paid");

      if (paidPayments.length === 1) {
        const paymentDate = new Date();
        await ctx.db.patch(student._id, {
          dueDay: paymentDate.getDate(),
          studentStatus: "active",
          updatedAt: Date.now(),
        });

        await ctx.scheduler.runAfter(0, internal.emails.sendWelcomeEmail, {
          studentId: student._id,
        });
        console.log(`[MercadoPago] E-mail de boas-vindas agendado para o aluno: ${student._id}`);
      }

      const updatedPayment = await ctx.db.get(args.paymentId);
      if (updatedPayment) {
        await afterMonthlyPaymentMarkedPaid(ctx, updatedPayment);
      }
    }

    if (payment.type === "store") {
      await ctx.scheduler.runAfter(0, internal.store.internalMarkOrderPaid, {
        paymentId: payment._id,
        paidAt: new Date().toISOString(),
        paidAmount: args.paidAmount,
      });
    }
    if (payment.type === "event") {
      await ctx.runMutation(internal.eventPayments.internalMarkPaymentApprovedForEvent, {
        paymentId: payment._id,
      });
    }
  },
});

export const getInternalPaymentByMonth = internalQuery({
  args: { studentId: v.id("members"), referenceMonth: v.string() },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("payments")
      .withIndex("by_student_reference_month", (q) =>
        q.eq("studentId", args.studentId).eq("referenceMonth", args.referenceMonth),
      )
      .first();
  },
});

export const getInternalPaymentById = internalQuery({
  args: { id: v.id("payments") },
  handler: async (ctx, args) => {
    return await ctx.db.get(args.id);
  },
});

export const prepareStaticPixForPayment = mutation({
  args: {
    token: v.string(),
    paymentId: v.id("payments"),
  },
  returns: v.object(staticPixReturnValidator),
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const payment = await ctx.db.get(args.paymentId);
    if (!payment || payment.ctId !== ctId) {
      throw new Error("Cobrança não encontrada.");
    }

    const student = payment.studentId ? await ctx.db.get(payment.studentId) : null;
    const plan = student?.planId ? await ctx.db.get(student.planId) : null;
    const ct = await ctx.db.get(ctId);
    const staticPix = resolveStaticPix(plan, ct, payment.expectedAmount);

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

export const handleStripeTransferFailed = internalMutation({
  args: {
    paymentId: v.id("payments"),
    error: v.string(),
  },
  handler: async (ctx, args) => {
    await ctx.db.patch(args.paymentId, {
      stripeStatus: "transfer_failed",
      notes: `Transfer error: ${args.error}`,
      updatedAt: Date.now(),
    });
  },
});

export const recordTransferAudit = internalMutation({
  args: {
    invoiceId: v.string(),
    transferId: v.string(),
    gymId: v.id("cts"),
    amount: v.number(),
    fee: v.number(),
  },
  handler: async (ctx, args) => {
    await ctx.db.insert("auditLogs", {
      action: "stripe_transfer",
      details: JSON.stringify({
        invoiceId: args.invoiceId,
        transferId: args.transferId,
        gymId: args.gymId,
        amount: args.amount,
        fee: args.fee,
      }),
      createdAt: Date.now(),
    });
  },
});

export const createPayment = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
    referenceMonth: v.string(),
    expectedAmount: v.number(),
    dueDate: v.string(),
    paymentMethod: v.optional(
      v.union(
        v.literal("pix"),
        v.literal("credit_card"),
        v.literal("debit_card"),
        v.literal("cash"),
        v.literal("bank_transfer"),
        v.literal("stripe"),
        v.literal("partnership"),
        v.literal("other"),
      ),
    ),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);

    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Student not found or unauthorized");
    }

    // Verificar se já existe um pagamento para este aluno e mês (evita duplicidade)
    const existing = await ctx.db
      .query("payments")
      .withIndex("by_student_reference_month", (q) =>
        q.eq("studentId", args.studentId).eq("referenceMonth", args.referenceMonth),
      )
      .first();

    if (existing) {
      return existing._id;
    }

    const { token, ...rest } = args;
    const plan = student.planId ? await ctx.db.get(student.planId) : null;
    const type = plan?.type || "monthly";

    const paymentId = await ctx.db.insert("payments", {
      ...rest,
      ctId,
      type,
      paidAmount: 0,
      status: "pending",
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    await scheduleFinanceSnapshotRefresh(ctx, ctId);
    return paymentId;
  },
});

export const createDailyPayment = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
    date: v.string(),
    expectedAmount: v.number(),
    status: v.optional(v.union(v.literal("paid"), v.literal("pending"))),
    paymentMethod: v.optional(
      v.union(
        v.literal("pix"),
        v.literal("credit_card"),
        v.literal("debit_card"),
        v.literal("cash"),
        v.literal("bank_transfer"),
        v.literal("stripe"),
        v.literal("partnership"),
        v.literal("other"),
      ),
    ),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);

    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado ou não autorizado");
    }

    const now = Date.now();
    const effectiveStatus = args.status ?? "pending";
    const isPaid = effectiveStatus === "paid";
    const paidAmount = isPaid ? args.expectedAmount : 0;
    const paidAt = isPaid ? new Date().toISOString() : undefined;
    const paymentMethod = isPaid ? (args.paymentMethod ?? "cash") : undefined;

    const paymentId = await ctx.db.insert("payments", {
      ctId,
      studentId: args.studentId,
      memberId: args.studentId,
      referenceMonth: args.date,
      type: "daily",
      expectedAmount: args.expectedAmount,
      paidAmount,
      dueDate: args.date,
      status: effectiveStatus,
      paidAt,
      paymentMethod,
      notes: args.notes ?? "Diária gerada pelo admin",
      createdAt: now,
      updatedAt: now,
    });

    await scheduleFinanceSnapshotRefresh(ctx, ctId);
    return paymentId;
  },
});


export const markAsPaid = mutation({
  args: {
    token: v.string(),
    id: v.id("payments"),
    paidAmount: v.optional(v.number()),
    paidAt: v.optional(v.string()),
    paymentMethod: v.optional(
      v.union(
        v.literal("pix"),
        v.literal("credit_card"),
        v.literal("debit_card"),
        v.literal("cash"),
        v.literal("bank_transfer"),
        v.literal("stripe"),
        v.literal("partnership"),
        v.literal("other"),
      ),
    ),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Payment not found or unauthorized");

    const paidAt = args.paidAt ?? new Date().toISOString();
    const paymentMethod = args.paymentMethod ?? existing.paymentMethod ?? "other";
    const cashApproved =
      paymentMethod === "cash" && existing.cashApprovalStatus === "pending"
        ? { cashApprovalStatus: "approved" as const }
        : {};

    if (existing.packId) {
      const packPayments = await ctx.db
        .query("payments")
        .withIndex("by_student", (q) => q.eq("studentId", existing.studentId))
        .collect();

      for (const packPayment of packPayments) {
        if (packPayment.packId !== existing.packId || packPayment.ctId !== existing.ctId) {
          continue;
        }
        await ctx.db.patch(packPayment._id, {
          status: "paid",
          paidAmount:
            packPayment._id === args.id
              ? (args.paidAmount ?? packPayment.expectedAmount)
              : packPayment.packRole === "lead"
                ? packPayment.expectedAmount
                : 0,
          paidAt,
          paymentMethod,
          ...cashApproved,
          updatedAt: Date.now(),
        });
      }
    } else {
      await ctx.db.patch(args.id, {
        status: "paid",
        paidAmount: args.paidAmount ?? existing.expectedAmount,
        paidAt,
        paymentMethod,
        ...cashApproved,
        updatedAt: Date.now(),
      });
    }

    // Atualizar o dia de vencimento do aluno se for o primeiro pagamento
    const student = await ctx.db.get(existing.studentId);
    if (student) {
      const allStudentPayments = await ctx.db
        .query("payments")
        .withIndex("by_student", (q) => q.eq("studentId", student._id))
        .collect();

      const paidPayments = allStudentPayments.filter((p) => p.status === "paid");

      if (paidPayments.length === 1) {
        const paymentDate = args.paidAt ? new Date(args.paidAt) : new Date();
        await ctx.db.patch(student._id, {
          dueDay: paymentDate.getDate(),
          studentStatus: "active",
          updatedAt: Date.now(),
        });

        // Disparar e-mail de boas-vindas no primeiro pagamento
        await ctx.scheduler.runAfter(0, internal.emails.sendWelcomeEmail, {
          studentId: student._id,
        });
        console.log(`[Manual] E-mail de boas-vindas agendado para o aluno: ${student._id}`);
      }

      const updatedPayment = await ctx.db.get(args.id);
      if (updatedPayment) {
        await afterMonthlyPaymentMarkedPaid(ctx, updatedPayment);
      }
    }

    if (existing.type === "store") {
      await ctx.scheduler.runAfter(0, internal.store.internalMarkOrderPaid, {
        paymentId: existing._id,
        paidAt,
        paidAmount: args.paidAmount ?? existing.expectedAmount,
      });
    }
    if (existing.type === "event") {
      await ctx.runMutation(internal.eventPayments.internalMarkPaymentApprovedForEvent, {
        paymentId: existing._id,
      });
    }

    if (existing.studentId) {
      await reconcileStudentPaymentStatus(ctx, existing.studentId);
    }

    await scheduleFinanceSnapshotRefresh(ctx, ctId);
  },
});

export const markAsPending = mutation({
  args: { token: v.string(), id: v.id("payments") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Payment not found or unauthorized");

    await ctx.db.patch(args.id, {
      status: "pending",
      paidAmount: 0,
      paidAt: undefined,
      updatedAt: Date.now(),
    });

    if (existing.studentId) {
      await reconcileStudentPaymentStatus(ctx, existing.studentId);
    }

    await scheduleFinanceSnapshotRefresh(ctx, ctId);
  },
});

export const markAsLate = mutation({
  args: { token: v.string(), id: v.id("payments") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Payment not found or unauthorized");

    await ctx.db.patch(args.id, {
      status: "late",
      updatedAt: Date.now(),
    });

    if (existing.studentId) {
      await reconcileStudentPaymentStatus(ctx, existing.studentId);
    }

    await scheduleFinanceSnapshotRefresh(ctx, ctId);
  },
});

export const updatePayment = mutation({
  args: {
    token: v.string(),
    id: v.id("payments"),
    expectedAmount: v.optional(v.number()),
    paidAmount: v.optional(v.number()),
    dueDate: v.optional(v.string()),
    paidAt: v.optional(v.string()),
    paymentMethod: v.optional(
      v.union(
        v.literal("pix"),
        v.literal("credit_card"),
        v.literal("debit_card"),
        v.literal("cash"),
        v.literal("bank_transfer"),
        v.literal("stripe"),
        v.literal("partnership"),
        v.literal("other"),
      ),
    ),
    status: v.optional(
      v.union(v.literal("paid"), v.literal("pending"), v.literal("late"), v.literal("cancelled")),
    ),
    notes: v.optional(v.string()),
    clearPaymentMethod: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Payment not found or unauthorized");

    const { id, token, dueDate: rawDueDate, clearPaymentMethod, ...rest } = args;
    const dueDate = rawDueDate !== undefined ? normalizeCalendarDateIso(rawDueDate) : undefined;

    const patch: Record<string, unknown> = {
      ...rest,
      updatedAt: Date.now(),
    };

    if (dueDate !== undefined) {
      patch.dueDate = dueDate;
    }

    if (clearPaymentMethod) {
      patch.paymentMethod = undefined;
      patch.cashApprovalStatus = undefined;
      if (existing.notes?.includes("Parceria")) {
        patch.notes = undefined;
      }
    }

    await ctx.db.patch(id, patch);

    if ((clearPaymentMethod || dueDate !== undefined) && existing.studentId) {
      await reconcileStudentPaymentStatus(ctx, existing.studentId);
    }

    if (clearPaymentMethod || dueDate !== undefined) {
      await scheduleFinanceSnapshotRefresh(ctx, ctId);
    }
  },
});

export const listByCT = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthCTId(ctx, args.token);
    return await ctx.db
      .query("payments")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();
  },
});

export const listPaidByCT = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const payments = await ctx.db
      .query("payments")
      .withIndex("by_ct_status", (q) => q.eq("ctId", ctId).eq("status", "paid"))
      .collect();

    const filtered = payments.filter((p) => p.packRole !== "session");

    const results = await Promise.all(
      filtered.map(async (p) => {
        const student = p.studentId ? await ctx.db.get(p.studentId) : null;
        return {
          ...p,
          studentName: student?.name ?? "Aluno removido",
        };
      }),
    );

    return results.sort((a, b) => {
      const dateA = a.paidAt ? new Date(a.paidAt).getTime() : 0;
      const dateB = b.paidAt ? new Date(b.paidAt).getTime() : 0;
      return dateB - dateA;
    });
  },
});

export const listCashPendingByCT = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const lateStudentIds = new Set((await loadLateMonthlyByStudentForCt(ctx, ctId)).keys());

    const pending = await ctx.db
      .query("payments")
      .withIndex("by_ct_status", (q) => q.eq("ctId", ctId).eq("status", "pending"))
      .collect();

    const cashPending = pending.filter(
      (p) =>
        p.paymentMethod === "cash" &&
        p.cashApprovalStatus === "pending" &&
        p.packRole !== "session" &&
        (!p.studentId || !lateStudentIds.has(p.studentId)),
    );

    const results = await Promise.all(
      cashPending.map(async (p) => {
        const student = p.studentId ? await ctx.db.get(p.studentId) : null;
        if (student) {
          return { ...p, studentName: student.name };
        }
        const registration = p.eventRegistrationId ? await ctx.db.get(p.eventRegistrationId) : null;
        return {
          ...p,
          studentName: registration?.guestName ?? "Inscrição pública",
        };
      }),
    );

    return results.sort((a, b) => b.createdAt - a.createdAt);
  },
});

export const approveCashPayment = mutation({
  args: {
    token: v.string(),
    paymentId: v.id("payments"),
  },
  handler: async (ctx, args) => {
    console.log(`[approveCashPayment] Starting for paymentId ${args.paymentId}`);
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const payment = await ctx.db.get(args.paymentId);
    if (!payment || payment.ctId !== ctId) {
      console.error(
        `[approveCashPayment] Payment ${args.paymentId} not found or not allowed for ctId ${ctId}`,
      );
      throw new Error("Pagamento não encontrado ou sem permissão");
    }

    if (payment.paymentMethod !== "cash" || payment.cashApprovalStatus !== "pending") {
      console.error(
        `[approveCashPayment] Payment ${args.paymentId} not eligible: method=${payment.paymentMethod}, approvalStatus=${payment.cashApprovalStatus}`,
      );
      throw new Error("Este pagamento não está aguardando aprovação em dinheiro.");
    }
    if (payment.status !== "pending") {
      console.error(
        `[approveCashPayment] Payment ${args.paymentId} not pending: status=${payment.status}`,
      );
      throw new Error("Somente pagamentos pendentes podem ser aprovados.");
    }

    const now = new Date();
    const paidAt = now.toISOString();
    console.log(`[approveCashPayment] Approving payment ${args.paymentId} with paidAt ${paidAt}`);

    await ctx.db.patch(args.paymentId, {
      status: "paid",
      paidAmount: payment.expectedAmount,
      paidAt,
      paymentMethod: "cash",
      cashApprovalStatus: "approved",
      updatedAt: Date.now(),
    });
    console.log(`[approveCashPayment] Payment ${args.paymentId} status updated to paid!`);

    // Se este pagamento estiver vinculado a um pedido de loja, marca o pedido como pago.
    if (payment.type === "store") {
      console.log(`[approveCashPayment] Marking store order for payment ${args.paymentId} as paid`);
      await ctx.scheduler.runAfter(0, internal.store.internalMarkOrderPaid, {
        paymentId: args.paymentId,
        paidAt,
        paidAmount: payment.expectedAmount,
      });
    }

    if (payment.type === "event") {
      console.log(`[approveCashPayment] Marking event registration for payment ${args.paymentId} as paid`);
      await ctx.runMutation(internal.eventPayments.internalMarkPaymentApprovedForEvent, {
        paymentId: payment._id,
      });
    }

    if (payment.studentId) {
      console.log(`[approveCashPayment] Updating student ${payment.studentId} status and dueDay`);
      await ctx.db.patch(payment.studentId, {
        studentStatus: "active",
        dueDay: now.getDate(),
        updatedAt: Date.now(),
      });
      const updatedPayment = await ctx.db.get(args.paymentId);
      if (updatedPayment) {
        await afterMonthlyPaymentMarkedPaid(ctx, updatedPayment);
      }
    }
    console.log(`[approveCashPayment] Successfully completed for paymentId ${args.paymentId}!`);
  },
});

async function deletePaymentAndRelated(ctx: MutationCtx, paymentId: Id<"payments">) {
  const couponUses = await ctx.db
    .query("discountCouponUses")
    .withIndex("by_payment", (q) => q.eq("paymentId", paymentId))
    .collect();
  for (const use of couponUses) {
    await ctx.db.delete(use._id);
  }

  const payment = await ctx.db.get(paymentId);
  if (!payment) return;

  // Cobranças associadas só existem quando o pagamento tem aluno
  // (pagamentos de evento via inscrição pública não criam charges).
  if (payment.studentId) {
    const charges = await ctx.db
      .query("charges")
      .withIndex("by_student", (q) => q.eq("studentId", payment.studentId!))
      .collect();
    for (const charge of charges) {
      if (charge.paymentId === paymentId) {
        await ctx.db.delete(charge._id);
      }
    }
  }

  await ctx.db.delete(paymentId);
}

async function afterMonthlyPaymentMarkedPaid(ctx: MutationCtx, payment: Doc<"payments">) {
  if (payment.type !== "monthly" || payment.packId || !payment.studentId) {
    return;
  }
  if (payment.status !== "paid") {
    return;
  }

  const student = await ctx.db.get(payment.studentId);
  if (!student) return;

  await ensureMonthlyPaymentForMember(ctx, student, payment.referenceMonth);
  await reconcileStudentPaymentStatus(ctx, student._id);
}

export const deletePayment = mutation({
  args: {
    token: v.string(),
    id: v.id("payments"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) {
      throw new Error("Pagamento não encontrado ou sem permissão");
    }
    const studentId = existing.studentId;
    const idsToDelete: Id<"payments">[] = [];

    if (existing.packId) {
      const packPayments = await ctx.db
        .query("payments")
        .withIndex("by_student", (q) => q.eq("studentId", studentId))
        .collect();
      for (const p of packPayments) {
        if (p.packId === existing.packId && p.ctId === ctId) {
          idsToDelete.push(p._id);
        }
      }
    } else {
      idsToDelete.push(args.id);
    }

    for (const paymentId of idsToDelete) {
      await deletePaymentAndRelated(ctx, paymentId);
    }

    await reconcileStudentPaymentStatus(ctx, studentId);
  },
});

async function listByStudentInternal(
  ctx: QueryCtx,
  args: { token: string; studentId: Id<"members"> },
) {
  const ctId = await getAuthCTId(ctx, args.token);
  const student = await ctx.db.get(args.studentId);
  if (!student || student.ctId !== ctId) throw new Error("Student not found or unauthorized");

  return await ctx.db
    .query("payments")
    .withIndex("by_student", (q) => q.eq("studentId", args.studentId))
    .collect();
}

export const listByStudent = query({
  args: { token: v.string(), studentId: v.id("members") },
  handler: async (ctx, args) => {
    return await listByStudentInternal(ctx, args);
  },
});

export const listByStudentId = query({
  args: { token: v.string(), studentId: v.id("members") },
  handler: async (ctx, args) => {
    return await listByStudentInternal(ctx, args);
  },
});

export const getPaymentById = query({
  args: {
    token: v.string(),
    id: v.id("payments"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const payment = await ctx.db.get(args.id);
    if (!payment || payment.ctId !== ctId) {
      throw new Error("Pagamento não encontrado ou sem permissão");
    }
    return payment;
  },
});



export const listMyPayments = query({
  args: {
    token: v.optional(v.string()),
    referenceMonth: v.optional(v.string()),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    if (!args.token) return [];

    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token!))
      .unique();

    if (!session || session.expiresAt <= Date.now()) return [];

    const user = await ctx.db.get(session.userId);
    if (!user) return [];

    let student = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", user._id))
      .first();

    if (!student && user.ctId) {
      student = await ctx.db
        .query("members")
        .withIndex("by_ct_email", (q) => q.eq("ctId", user.ctId!).eq("email", user.email))
        .first();
    }

    if (!student) return [];

    if (args.referenceMonth) {
      return await ctx.db
        .query("payments")
        .withIndex("by_student_reference_month", (q) =>
          q.eq("studentId", student!._id).eq("referenceMonth", args.referenceMonth!),
        )
        .collect();
    }

    const payments = await ctx.db
      .query("payments")
      .withIndex("by_student", (q) => q.eq("studentId", student!._id))
      .order("desc")
      .collect();

    const maxItems = args.limit ?? payments.length;
    return payments.slice(0, maxItems);
  },
});

export const listByReferenceMonth = query({
  args: { token: v.string(), referenceMonth: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    return await ctx.db
      .query("payments")
      .withIndex("by_ct_reference_month", (q) =>
        q.eq("ctId", ctId).eq("referenceMonth", args.referenceMonth),
      )
      .collect();
  },
});

export const listLateByCT = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthCTId(ctx, args.token);
    return await ctx.db
      .query("payments")
      .withIndex("by_ct_status", (q) => q.eq("ctId", ctId).eq("status", "late"))
      .collect();
  },
});

export const getMonthlyRevenueStats = query({
  args: { token: v.optional(v.string()), referenceMonth: v.string() },
  handler: async (ctx, args) => {
    if (!args.token) return null;
    const ctId = await getAuthAdminCTId(ctx, args.token);

    // Get payments for the selected month
    const currentMonthPayments = await ctx.db
      .query("payments")
      .withIndex("by_ct_reference_month", (q) =>
        q.eq("ctId", ctId).eq("referenceMonth", args.referenceMonth),
      )
      .collect();

    const { billableMemberById } = await loadBillableFinanceContext(ctx, ctId);
    const countsTowardReceivables = (p: { studentId?: Id<"members">; expectedAmount: number }) =>
      paymentCountsTowardReceivables(p, billableMemberById);

    const currentReceived = sumBillableReceivedRevenue(currentMonthPayments, billableMemberById);

    const currentPending = currentMonthPayments
      .filter((p) => p.status === "pending" && countsTowardReceivables(p))
      .reduce((acc, p) => acc + p.expectedAmount, 0);

    const currentLate = currentMonthPayments
      .filter((p) => p.status === "late" && countsTowardReceivables(p))
      .reduce((acc, p) => acc + p.expectedAmount, 0);

    // Get last month for comparison
    const [year, month] = args.referenceMonth.split("-").map(Number);
    const lastMonthDate = new Date(year, month - 2, 1);
    const lastMonthStr = `${lastMonthDate.getFullYear()}-${String(
      lastMonthDate.getMonth() + 1,
    ).padStart(2, "0")}`;

    const lastMonthPayments = await ctx.db
      .query("payments")
      .withIndex("by_ct_reference_month", (q) =>
        q.eq("ctId", ctId).eq("referenceMonth", lastMonthStr),
      )
      .collect();

    const lastReceived = sumBillableReceivedRevenue(lastMonthPayments, billableMemberById);

    const trend = lastReceived > 0 ? ((currentReceived - lastReceived) / lastReceived) * 100 : 0;

    // Get last 5 months for the chart
    const history: { name: string; value: number; isCurrent: boolean }[] = [];
    for (let i = 4; i >= 0; i--) {
      const d = new Date(year, month - 1 - i, 1);
      const mStr = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}`;
      const mLabel = d.toLocaleDateString("pt-BR", { month: "short" });

      const mPayments = await ctx.db
        .query("payments")
        .withIndex("by_ct_reference_month", (q) => q.eq("ctId", ctId).eq("referenceMonth", mStr))
        .collect();

      const mReceived = sumBillableReceivedRevenue(mPayments, billableMemberById);

      history.push({
        name: mLabel.charAt(0).toUpperCase() + mLabel.slice(1, 3),
        value: mReceived,
        isCurrent: mStr === args.referenceMonth,
      });
    }

    return {
      receivedRevenue: currentReceived,
      pendingRevenue: currentPending,
      lateRevenue: currentLate,
      trend,
      history,
    };
  },
});

export const getRecentCharges = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const recentPayments = await ctx.db
      .query("payments")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .order("desc")
      .take(5);

    const results = await Promise.all(
      recentPayments.map(async (p) => {
        const student = p.studentId ? await ctx.db.get(p.studentId) : null;
        return {
          ...p,
          studentName: (student as any)?.name || "Aluno Removido",
        };
      }),
    );

    return results;
  },
});

export const getFinancialReport = query({
  args: {
    token: v.optional(v.string()),
    referenceMonth: v.string(),
    historyMonths: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    if (!args.token) return null;
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const historyMonths = Math.max(3, Math.min(12, args.historyMonths ?? 12));

    const { billableMemberById, expectedRevenue } = await loadBillableFinanceContext(ctx, ctId);

    const currentPayments = await collectPaymentsForMonth(ctx, ctId, args.referenceMonth);

    const { summary, byType, byMethod } = aggregateMonthPayments(
      currentPayments,
      billableMemberById,
      expectedRevenue,
    );

    const byCategory = await aggregateByCategory(
      ctx,
      currentPayments,
      billableMemberById,
      summary.receivedRevenue,
    );

    const lastMonth = shiftReferenceMonth(args.referenceMonth, -1);
    const lastMonthPayments = await collectPaymentsForMonth(ctx, ctId, lastMonth);
    const lastReceived = sumBillableReceivedRevenue(lastMonthPayments, billableMemberById);

    const trendPercent =
      lastReceived > 0 ? ((summary.receivedRevenue - lastReceived) / lastReceived) * 100 : 0;

    const insights = buildInsights({
      receivedRevenue: summary.receivedRevenue,
      expectedRevenue,
      trendPercent,
      byType,
      byMethod,
      byCategory,
    });

    const [refYear, refMonth] = args.referenceMonth.split("-").map(Number);
    const history: {
      month: string;
      label: string;
      total: number;
      byType: Record<string, number>;
      isCurrent: boolean;
    }[] = [];

    for (let i = historyMonths - 1; i >= 0; i--) {
      const d = new Date(refYear, refMonth - 1 - i, 1);
      const mStr = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}`;
      const mPayments = await collectPaymentsForMonth(ctx, ctId, mStr);
      const total = mPayments
        .filter((p) => p.status === "paid")
        .reduce((acc, p) => acc + p.paidAmount, 0);

      const byTypeMap: Record<string, number> = {};
      for (const p of mPayments) {
        if (p.status !== "paid") continue;
        byTypeMap[p.type] = (byTypeMap[p.type] ?? 0) + p.paidAmount;
      }

      history.push({
        month: mStr,
        label: monthLabel(mStr),
        total,
        byType: byTypeMap,
        isCurrent: mStr === args.referenceMonth,
      });
    }

    const exportRows = await Promise.all(
      currentPayments.map(async (p) => ({
        paidAt: p.paidAt,
        originLabel: await resolvePaymentOriginLabel(ctx, p),
        type: p.type,
        paymentMethod: p.paymentMethod,
        paidAmount: p.status === "paid" ? p.paidAmount : p.expectedAmount,
        status: p.status,
        referenceMonth: p.referenceMonth,
      })),
    );

    const monthlyReceived = currentPayments
      .filter((p) => p.type === "monthly" && p.status === "paid")
      .reduce((acc, p) => acc + p.paidAmount, 0);

    const realizationRate = expectedRevenue > 0 ? (monthlyReceived / expectedRevenue) * 100 : 0;

    const averageTicket = summary.paidCount > 0 ? summary.receivedRevenue / summary.paidCount : 0;

    return {
      referenceMonth: args.referenceMonth,
      summary: {
        ...summary,
        realizationRate,
        averageTicket,
        openRevenue: summary.pendingRevenue + summary.lateRevenue,
      },
      funnel: {
        expected: expectedRevenue,
        pending: summary.pendingRevenue,
        late: summary.lateRevenue,
        received: summary.receivedRevenue,
      },
      byType,
      byMethod,
      byCategory,
      history,
      insights,
      trendPercent,
      exportRows,
    };
  },
});

const billableFinanceBreakdownValidator = v.object({
  studentsExpected: v.number(),
  instructorsExpected: v.number(),
  combinedExpected: v.number(),
  studentsReceived: v.number(),
  instructorsReceived: v.number(),
  combinedReceived: v.number(),
  studentsPending: v.number(),
  instructorsPending: v.number(),
  studentsLate: v.number(),
  instructorsLate: v.number(),
});

export const getBillableFinanceBreakdown = query({
  args: {
    token: v.optional(v.string()),
    referenceMonth: v.string(),
  },
  returns: v.union(billableFinanceBreakdownValidator, v.null()),
  handler: async (ctx, args) => {
    if (!args.token) return null;
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const { billableMembers } = await loadBillableFinanceContext(ctx, ctId);
    const monthPayments = await collectPaymentsForMonth(ctx, ctId, args.referenceMonth);

    return computeBillableFinanceBreakdown(billableMembers, monthPayments);
  },
});

export const generateMonthlyPaymentsForCT = mutation({
  args: { token: v.string(), referenceMonth: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const students = await ctx.db
      .query("members")
      .withIndex("by_ct_student_status", (q) => q.eq("ctId", ctId).eq("studentStatus", "active"))
      .collect();

    for (const student of students) {
      if (
        student.partnershipApprovalStatus === "pending" ||
        student.partnershipApprovalStatus === "approved"
      ) {
        continue;
      }

      // Check if payment already exists
      const existing = await ctx.db
        .query("payments")
        .withIndex("by_student_reference_month", (q) =>
          q.eq("studentId", student._id).eq("referenceMonth", args.referenceMonth),
        )
        .first();

      if (!existing) {
        const dueDate = `${args.referenceMonth}-${String(student.dueDay).padStart(2, "0")}`;
        await ctx.db.insert("payments", {
          ctId,
          studentId: student._id,
          referenceMonth: args.referenceMonth,
          type: "monthly",
          expectedAmount: student.finalAmount,
          paidAmount: 0,
          dueDate,
          status: "pending",
          createdAt: Date.now(),
          updatedAt: Date.now(),
        });
      }
    }
  },
});

export const cancelPayment = mutation({
  args: {
    token: v.string(),
    id: v.id("payments"),
    cancelReason: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();
    if (!session || session.expiresAt <= Date.now()) {
      throw new Error("Sessão expirada.");
    }
    const user = await ctx.db.get(session.userId);
    if (!user) throw new Error("Usuário não encontrado.");

    const payment = await ctx.db.get(args.id);
    if (!payment) throw new Error("Pagamento não encontrado.");

    // Permitido se for admin do CT do pagamento
    if (user.ctId !== payment.ctId || user.role !== "admin") {
      throw new Error("Não autorizado.");
    }

    if (payment.status === "paid") {
      throw new Error("Não é possível cancelar uma fatura já paga.");
    }

    await ctx.db.patch(args.id, {
      status: "cancelled",
      cancelledAt: Date.now(),
      cancelReason: args.cancelReason?.trim() || "Aluno não frequentará este mês",
      updatedAt: Date.now(),
    });

    if (payment.studentId) {
      await reconcileStudentPaymentStatus(ctx, payment.studentId);
    }
    await scheduleFinanceSnapshotRefresh(ctx, payment.ctId);
  },
});

export const restartPayment = mutation({
  args: {
    token: v.string(),
    id: v.id("payments"),
  },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();
    if (!session || session.expiresAt <= Date.now()) {
      throw new Error("Sessão expirada.");
    }
    const user = await ctx.db.get(session.userId);
    if (!user) throw new Error("Usuário não encontrado.");

    const payment = await ctx.db.get(args.id);
    if (!payment) throw new Error("Pagamento não encontrado.");

    // Se for aluno, verificar se é o próprio aluno do pagamento
    if (user.role !== "admin") {
      const student = await ctx.db
        .query("members")
        .withIndex("by_userId", (q) => q.eq("userId", user._id))
        .first();
      if (!student || student._id !== payment.studentId) {
        throw new Error("Não autorizado.");
      }
    } else {
      // Se for admin, certificar que é do mesmo CT
      if (user.ctId !== payment.ctId) {
        throw new Error("Não autorizado.");
      }
    }

    if (payment.status !== "cancelled") {
      throw new Error("Somente faturas canceladas podem ser reiniciadas.");
    }

    const todayDateIso = getCalendarDateISO();
    const currentRefMonth = getCurrentReferenceMonth();
    const currentDay = getCalendarDayInTimeZone();

    await ctx.db.patch(args.id, {
      status: "pending",
      referenceMonth: currentRefMonth,
      dueDate: todayDateIso,
      cancelledAt: undefined,
      cancelReason: undefined,
      updatedAt: Date.now(),
    });

    if (payment.studentId) {
      await ctx.db.patch(payment.studentId, {
        dueDay: currentDay,
        updatedAt: Date.now(),
      });
      await reconcileStudentPaymentStatus(ctx, payment.studentId);
    }

    await scheduleFinanceSnapshotRefresh(ctx, payment.ctId);

    return { success: true };
  },
});

/**
 * Mutation de reparo: re-reconcilia o paymentStatus de todos os alunos
 * ativos do CT. Use quando o status estiver desatualizado no banco.
 */
export const repairStudentPaymentStatuses = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    let count = 0;
    for (const student of students) {
      await reconcileStudentPaymentStatus(ctx, student._id);
      count++;
    }

    await scheduleFinanceSnapshotRefresh(ctx, ctId);

    return { repaired: count };
  },
});

