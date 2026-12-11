import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { getAuthCTId } from "./utils";
import {
  vehicleInstallmentStatusValidator,
  vehiclePaymentMethodValidator,
} from "./lib/vehicleSaleValidators";
import {
  buildDueDateCascadeUpdates,
  computeSaleSummary,
  deriveInstallmentStatus,
  refreshSaleCompletion,
} from "./lib/vehicleSaleLogic";
import { buildReceivablesProjection } from "./lib/vehicleInstallmentProjection";

const installmentReturnValidator = v.object({
  _id: v.id("vehicleInstallments"),
  _creationTime: v.number(),
  saleId: v.id("vehicleSales"),
  agencyId: v.id("cts"),
  vehicleId: v.id("vehicles"),
  clientId: v.id("clients"),
  installmentNumber: v.number(),
  dueDate: v.string(),
  expectedAmount: v.number(),
  paidAmount: v.number(),
  status: vehicleInstallmentStatusValidator,
  paymentMethod: v.optional(vehiclePaymentMethodValidator),
  paidAt: v.optional(v.string()),
  paymentProofStorageId: v.optional(v.id("_storage")),
  notes: v.optional(v.string()),
  dueReminderSentFor: v.optional(v.string()),
  createdAt: v.number(),
  updatedAt: v.number(),
});

function enrichInstallments(
  installments: Array<{
    _id: import("./_generated/dataModel").Id<"vehicleInstallments">;
    _creationTime: number;
    saleId: import("./_generated/dataModel").Id<"vehicleSales">;
    agencyId: import("./_generated/dataModel").Id<"cts">;
    vehicleId: import("./_generated/dataModel").Id<"vehicles">;
    clientId: import("./_generated/dataModel").Id<"clients">;
    installmentNumber: number;
    dueDate: string;
    expectedAmount: number;
    paidAmount: number;
    status: "pending" | "paid" | "late" | "cancelled";
    paymentMethod?: "pix" | "credit_card" | "debit_card" | "cash" | "bank_transfer" | "stripe" | "other";
    paidAt?: string;
    paymentProofStorageId?: import("./_generated/dataModel").Id<"_storage">;
    notes?: string;
    createdAt: number;
    updatedAt: number;
  }>,
  today: string,
) {
  return installments
    .map((i) => ({
      ...i,
      status: deriveInstallmentStatus(i, today),
    }))
    .sort((a, b) => a.installmentNumber - b.installmentNumber);
}

export const listByVehicle = query({
  args: {
    token: v.string(),
    vehicleId: v.id("vehicles"),
    today: v.string(),
  },
  returns: v.array(installmentReturnValidator),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const vehicle = await ctx.db.get(args.vehicleId);
    if (!vehicle || vehicle.agencyId !== agencyId) {
      return [];
    }

    const installments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_vehicle", (q) => q.eq("vehicleId", args.vehicleId))
      .collect();

    return enrichInstallments(
      installments.filter((i) => i.status !== "cancelled"),
      args.today,
    );
  },
});

export const listByClient = query({
  args: {
    token: v.string(),
    clientId: v.id("clients"),
    today: v.string(),
  },
  returns: v.array(installmentReturnValidator),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const client = await ctx.db.get(args.clientId);
    if (!client || client.agencyId !== agencyId) {
      throw new Error("Cliente não encontrado.");
    }

    const installments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_client", (q) => q.eq("clientId", args.clientId))
      .collect();

    return enrichInstallments(
      installments.filter((i) => i.status !== "cancelled"),
      args.today,
    );
  },
});

export const markAsPaid = mutation({
  args: {
    token: v.string(),
    installmentId: v.id("vehicleInstallments"),
    paidAmount: v.optional(v.number()),
    paidAt: v.optional(v.string()),
    paymentMethod: v.optional(vehiclePaymentMethodValidator),
    paymentProofStorageId: v.optional(v.id("_storage")),
    notes: v.optional(v.string()),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const installment = await ctx.db.get(args.installmentId);
    if (!installment || installment.agencyId !== agencyId) {
      throw new Error("Parcela não encontrada.");
    }
    if (installment.status === "paid") {
      throw new Error("Esta parcela já foi paga.");
    }
    if (installment.status === "cancelled") {
      throw new Error("Esta parcela foi cancelada.");
    }

    const now = Date.now();
    const paidAt = args.paidAt ?? new Date(now).toISOString();

    await ctx.db.patch(args.installmentId, {
      status: "paid",
      paidAmount: args.paidAmount ?? installment.expectedAmount,
      paidAt,
      paymentMethod: args.paymentMethod ?? "other",
      paymentProofStorageId: args.paymentProofStorageId,
      notes: args.notes ?? installment.notes,
      updatedAt: now,
    });

    await refreshSaleCompletion(ctx, installment.saleId, now);
    return null;
  },
});

export const update = mutation({
  args: {
    token: v.string(),
    installmentId: v.id("vehicleInstallments"),
    dueDate: v.optional(v.string()),
    expectedAmount: v.optional(v.number()),
    notes: v.optional(v.string()),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const installment = await ctx.db.get(args.installmentId);
    if (!installment || installment.agencyId !== agencyId) {
      throw new Error("Parcela não encontrada.");
    }
    if (installment.status === "paid" || installment.status === "cancelled") {
      throw new Error("Não é possível editar esta parcela.");
    }

    const updates: {
      dueDate?: string;
      expectedAmount?: number;
      notes?: string;
      updatedAt: number;
    } = { updatedAt: Date.now() };

    if (args.dueDate !== undefined) updates.dueDate = args.dueDate;
    if (args.expectedAmount !== undefined) {
      if (args.expectedAmount <= 0) {
        throw new Error("Valor da parcela deve ser maior que zero.");
      }
      updates.expectedAmount = args.expectedAmount;
    }
    if (args.notes !== undefined) updates.notes = args.notes;

    await ctx.db.patch(args.installmentId, updates);
    return null;
  },
});

export const updateDueDateCascade = mutation({
  args: {
    token: v.string(),
    installmentId: v.id("vehicleInstallments"),
    dueDate: v.string(),
    today: v.string(),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const installment = await ctx.db.get(args.installmentId);
    if (!installment || installment.agencyId !== agencyId) {
      throw new Error("Parcela não encontrada.");
    }

    const allInstallments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_sale", (q) => q.eq("saleId", installment.saleId))
      .collect();

    const { updates, shouldUpdateFirstDueDate } = buildDueDateCascadeUpdates({
      target: installment,
      newDueDate: args.dueDate,
      allInstallments,
      todayIso: args.today,
    });

    const now = Date.now();
    for (const update of updates) {
      await ctx.db.patch(update.installmentId, {
        dueDate: update.dueDate,
        status: update.status,
        updatedAt: now,
      });
    }

    if (shouldUpdateFirstDueDate) {
      const firstUpdate = updates.find((u) => u.installmentId === installment._id);
      if (firstUpdate) {
        await ctx.db.patch(installment.saleId, {
          firstDueDate: firstUpdate.dueDate,
          updatedAt: now,
        });
      }
    }

    return null;
  },
});

export const cancel = mutation({
  args: {
    token: v.string(),
    installmentId: v.id("vehicleInstallments"),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const installment = await ctx.db.get(args.installmentId);
    if (!installment || installment.agencyId !== agencyId) {
      throw new Error("Parcela não encontrada.");
    }
    if (installment.status === "paid") {
      throw new Error("Não é possível excluir uma parcela já paga.");
    }
    if (installment.status === "cancelled") {
      throw new Error("Esta parcela já foi excluída.");
    }

    const now = Date.now();
    await ctx.db.patch(args.installmentId, {
      status: "cancelled",
      updatedAt: now,
    });

    await refreshSaleCompletion(ctx, installment.saleId, now);
    return null;
  },
});

export const attachPaymentProof = mutation({
  args: {
    token: v.string(),
    installmentId: v.id("vehicleInstallments"),
    paymentProofStorageId: v.id("_storage"),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const installment = await ctx.db.get(args.installmentId);
    if (!installment || installment.agencyId !== agencyId) {
      throw new Error("Parcela não encontrada.");
    }
    if (installment.status === "cancelled") {
      throw new Error("Não é possível anexar comprovante a uma parcela cancelada.");
    }

    await ctx.db.patch(args.installmentId, {
      paymentProofStorageId: args.paymentProofStorageId,
      updatedAt: Date.now(),
    });

    return null;
  },
});

export const getOverdueSummary = query({
  args: {
    token: v.string(),
    today: v.string(),
  },
  returns: v.object({
    count: v.number(),
    totalAmount: v.number(),
    clientCount: v.number(),
  }),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);

    const pending = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_agency_status", (q) =>
        q.eq("agencyId", agencyId).eq("status", "pending"),
      )
      .collect();

    const lateStored = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_agency_status", (q) =>
        q.eq("agencyId", agencyId).eq("status", "late"),
      )
      .collect();

    const all = [...pending, ...lateStored];
    const overdue = all.filter(
      (i) => deriveInstallmentStatus(i, args.today) === "late",
    );

    const clientIds = new Set(overdue.map((i) => i.clientId));

    return {
      count: overdue.length,
      totalAmount: overdue.reduce((sum, i) => sum + i.expectedAmount, 0),
      clientCount: clientIds.size,
    };
  },
});

export const getMonthlyStats = query({
  args: {
    token: v.string(),
    month: v.string(),
    today: v.string(),
  },
  returns: v.object({
    received: v.number(),
    receivedCount: v.number(),
    dueThisMonth: v.number(),
    dueThisMonthCount: v.number(),
    overdue: v.object({
      count: v.number(),
      totalAmount: v.number(),
    }),
  }),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);

    const allInstallments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_agency", (q) => q.eq("agencyId", agencyId))
      .collect();

    return processMonthlyStats(allInstallments, args.month, args.today);
  },
});

const receivablesProjectionRowValidator = v.object({
  month: v.string(),
  label: v.string(),
  amount: v.number(),
  count: v.number(),
  isCurrent: v.boolean(),
});

export const getReceivablesProjection = query({
  args: {
    token: v.string(),
    today: v.string(),
    months: v.optional(v.number()),
  },
  returns: v.object({
    history: v.array(receivablesProjectionRowValidator),
    totalInPeriod: v.number(),
    overdueRolledIntoCurrent: v.number(),
  }),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);

    const allInstallments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_agency", (q) => q.eq("agencyId", agencyId))
      .collect();

    return buildReceivablesProjection(
      allInstallments,
      args.today,
      args.months ?? 12,
    );
  },
});

function processMonthlyStats(
  allInstallments: Array<{
    dueDate: string;
    expectedAmount: number;
    paidAmount: number;
    status: "pending" | "paid" | "late" | "cancelled";
    paidAt?: string;
  }>,
  month: string,
  today: string,
) {
  const active = allInstallments.filter((i) => i.status !== "cancelled");

  const withDerived = active.map((i) => ({
    ...i,
    status: deriveInstallmentStatus(i, today),
  }));

  const received = withDerived.filter(
    (i) => i.status === "paid" && i.paidAt?.startsWith(month),
  );
  const dueThisMonth = withDerived.filter(
    (i) =>
      (i.status === "pending" || i.status === "late") &&
      i.dueDate.startsWith(month),
  );
  const overdue = withDerived.filter((i) => i.status === "late");

  return {
    received: received.reduce((sum, i) => sum + i.paidAmount, 0),
    receivedCount: received.length,
    dueThisMonth: dueThisMonth.reduce((sum, i) => sum + i.expectedAmount, 0),
    dueThisMonthCount: dueThisMonth.length,
    overdue: {
      count: overdue.length,
      totalAmount: overdue.reduce((sum, i) => sum + i.expectedAmount, 0),
    },
  };
}
