import { v } from "convex/values";
import type { Infer } from "convex/values";
import { mutation, query } from "./_generated/server";
import { getAuthCTId } from "./utils";
import { vehicleSaleStatusValidator } from "./lib/vehicleSaleValidators";
import type { InstallmentDraft } from "./lib/vehicleSaleLogic";
import {
  buildInstallmentDrafts,
  computeSaleSummary,
  deriveInstallmentStatus,
  getActiveSaleForVehicle,
  insertInstallments,
  reconcileSaleInstallments,
  refreshSaleCompletion,
} from "./lib/vehicleSaleLogic";

const saleSummaryValidator = v.object({
  totalExpected: v.number(),
  totalPaid: v.number(),
  balance: v.number(),
  pendingCount: v.number(),
  overdueCount: v.number(),
  progressPercent: v.number(),
});

const saleWithRelationsValidator = v.object({
  _id: v.id("vehicleSales"),
  _creationTime: v.number(),
  agencyId: v.id("cts"),
  vehicleId: v.id("vehicles"),
  clientId: v.id("clients"),
  totalAmount: v.number(),
  downPayment: v.optional(v.number()),
  installmentCount: v.number(),
  firstDueDate: v.string(),
  status: vehicleSaleStatusValidator,
  notes: v.optional(v.string()),
  saleDate: v.number(),
  createdAt: v.number(),
  updatedAt: v.number(),
  clientName: v.string(),
  vehicleName: v.string(),
  vehiclePlate: v.string(),
  vehicleMissing: v.boolean(),
  summary: saleSummaryValidator,
});

type SaleWithRelations = Infer<typeof saleWithRelationsValidator>;

export const create = mutation({
  args: {
    token: v.string(),
    vehicleId: v.id("vehicles"),
    clientId: v.id("clients"),
    totalAmount: v.number(),
    downPayment: v.optional(v.number()),
    installmentCount: v.number(),
    firstDueDate: v.string(),
    installmentAmounts: v.optional(v.array(v.number())),
    saleDate: v.optional(v.number()),
    notes: v.optional(v.string()),
    markVehicleSold: v.optional(v.boolean()),
  },
  returns: v.id("vehicleSales"),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const now = Date.now();

    const vehicle = await ctx.db.get(args.vehicleId);
    if (!vehicle || vehicle.agencyId !== agencyId) {
      throw new Error("Veículo não encontrado.");
    }

    const client = await ctx.db.get(args.clientId);
    if (!client || client.agencyId !== agencyId) {
      throw new Error("Cliente não encontrado.");
    }

    const existingActive = await getActiveSaleForVehicle(ctx, args.vehicleId);
    if (existingActive) {
      throw new Error("Este veículo já possui uma venda ativa.");
    }

    if (args.totalAmount <= 0) {
      throw new Error("Valor total deve ser maior que zero.");
    }

    const downPayment = args.downPayment ?? 0;
    const installmentCount = args.installmentCount;
    const remaining = args.totalAmount - downPayment;

    if (installmentCount === 0 && remaining > 0) {
      throw new Error("Informe o número de parcelas ou registre a entrada como valor total.");
    }

    const saleDate = args.saleDate ?? now;
    const drafts = buildInstallmentDrafts({
      totalAmount: args.totalAmount,
      downPayment,
      installmentCount,
      firstDueDate: args.firstDueDate,
      saleDate,
      installmentAmounts: args.installmentAmounts,
    });

    if (drafts.length === 0) {
      throw new Error("Não foi possível gerar parcelas para esta venda.");
    }

    const saleId = await ctx.db.insert("vehicleSales", {
      agencyId,
      vehicleId: args.vehicleId,
      clientId: args.clientId,
      totalAmount: args.totalAmount,
      downPayment: downPayment > 0 ? downPayment : undefined,
      installmentCount,
      firstDueDate: args.firstDueDate,
      status: "active",
      notes: args.notes,
      saleDate,
      createdAt: now,
      updatedAt: now,
    });

    await insertInstallments(ctx, {
      saleId,
      agencyId,
      vehicleId: args.vehicleId,
      clientId: args.clientId,
      drafts,
      now,
    });

    if (args.markVehicleSold !== false) {
      await ctx.db.patch(args.vehicleId, {
        status: "vendido",
        salePrice: args.totalAmount,
        saleDate,
        updatedAt: now,
      });
    }

    return saleId;
  },
});

export const updateTerms = mutation({
  args: {
    token: v.string(),
    saleId: v.id("vehicleSales"),
    totalAmount: v.number(),
    downPayment: v.optional(v.number()),
    firstDueDate: v.string(),
    unpaidInstallments: v.array(
      v.object({
        installmentNumber: v.number(),
        expectedAmount: v.number(),
        dueDate: v.string(),
      }),
    ),
    today: v.string(),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const now = Date.now();

    const sale = await ctx.db.get(args.saleId);
    if (!sale || sale.agencyId !== agencyId) {
      throw new Error("Venda não encontrada.");
    }

    if (args.totalAmount <= 0) {
      throw new Error("Valor total deve ser maior que zero.");
    }

    const downPayment = args.downPayment ?? 0;
    if (downPayment < 0) {
      throw new Error("Entrada não pode ser negativa");
    }
    if (downPayment > args.totalAmount) {
      throw new Error("Entrada não pode ser maior que o valor total");
    }

    for (const installment of args.unpaidInstallments) {
      if (installment.expectedAmount <= 0) {
        throw new Error("Cada parcela deve ter valor maior que zero.");
      }
    }

    const drafts: InstallmentDraft[] = [];
    if (downPayment > 0) {
      const saleIso = new Date(sale.saleDate).toISOString().slice(0, 10);
      drafts.push({
        installmentNumber: 0,
        dueDate: saleIso,
        expectedAmount: downPayment,
      });
    }

    for (const installment of args.unpaidInstallments) {
      drafts.push({
        installmentNumber: installment.installmentNumber,
        dueDate: installment.dueDate,
        expectedAmount: installment.expectedAmount,
      });
    }

    if (drafts.length === 0) {
      throw new Error("Não foi possível gerar parcelas para esta venda.");
    }

    const installments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_sale", (q) => q.eq("saleId", args.saleId))
      .collect();

    await reconcileSaleInstallments(ctx, {
      sale,
      installments,
      drafts,
      totalAmount: args.totalAmount,
      now,
      todayIso: args.today,
    });

    const installmentCount = Math.max(
      0,
      ...installments
        .filter((i) => i.status === "paid" && i.installmentNumber > 0)
        .map((i) => i.installmentNumber),
      ...args.unpaidInstallments.map((i) => i.installmentNumber),
    );

    await ctx.db.patch(args.saleId, {
      totalAmount: args.totalAmount,
      downPayment: downPayment > 0 ? downPayment : undefined,
      installmentCount,
      firstDueDate: args.firstDueDate,
      updatedAt: now,
      ...(sale.status === "cancelled" ? { status: "active" as const } : {}),
    });

    const vehicle = await ctx.db.get(sale.vehicleId);
    if (vehicle && vehicle.agencyId === agencyId) {
      await ctx.db.patch(sale.vehicleId, {
        salePrice: args.totalAmount,
        updatedAt: now,
      });
    }

    await refreshSaleCompletion(ctx, args.saleId, now);
    return null;
  },
});

export const getByVehicle = query({
  args: {
    token: v.string(),
    vehicleId: v.id("vehicles"),
    today: v.string(),
  },
  returns: v.union(saleWithRelationsValidator, v.null()),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const vehicle = await ctx.db.get(args.vehicleId);
    if (!vehicle || vehicle.agencyId !== agencyId) {
      return null;
    }

    const sales = await ctx.db
      .query("vehicleSales")
      .withIndex("by_vehicle", (q) => q.eq("vehicleId", args.vehicleId))
      .order("desc")
      .collect();

    const sale = sales.find((s) => s.status !== "cancelled");
    if (!sale) return null;

    const client = await ctx.db.get(sale.clientId);
    const installments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_sale", (q) => q.eq("saleId", sale._id))
      .collect();

    const withDerivedStatus = installments.map((i) => ({
      ...i,
      status: deriveInstallmentStatus(i, args.today),
    }));

    return {
      ...sale,
      clientName: client?.name ?? "—",
      vehicleName: vehicle.name,
      vehiclePlate: vehicle.plateOrChassis,
      vehicleMissing: false,
      summary: computeSaleSummary(withDerivedStatus),
    };
  },
});

export const getByClient = query({
  args: {
    token: v.string(),
    clientId: v.id("clients"),
    today: v.string(),
  },
  returns: v.array(saleWithRelationsValidator),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const client = await ctx.db.get(args.clientId);
    if (!client || client.agencyId !== agencyId) {
      throw new Error("Cliente não encontrado.");
    }

    const sales = await ctx.db
      .query("vehicleSales")
      .withIndex("by_client", (q) => q.eq("clientId", args.clientId))
      .order("desc")
      .collect();

    const results: SaleWithRelations[] = [];
    for (const sale of sales) {
      if (sale.status === "cancelled") continue;
      const vehicle = await ctx.db.get(sale.vehicleId);
      const installments = await ctx.db
        .query("vehicleInstallments")
        .withIndex("by_sale", (q) => q.eq("saleId", sale._id))
        .collect();

      const withDerivedStatus = installments.map((i) => ({
        ...i,
        status: deriveInstallmentStatus(i, args.today),
      }));

      results.push({
        ...sale,
        clientName: client.name,
        vehicleName: vehicle?.name ?? "Veículo removido",
        vehiclePlate: vehicle?.plateOrChassis ?? "—",
        vehicleMissing: !vehicle,
        summary: computeSaleSummary(withDerivedStatus),
      });
    }

    return results;
  },
});

export const reassignSaleClient = mutation({
  args: {
    token: v.string(),
    saleId: v.id("vehicleSales"),
    clientId: v.id("clients"),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const sale = await ctx.db.get(args.saleId);
    if (!sale || sale.agencyId !== agencyId) {
      throw new Error("Contrato não encontrado.");
    }
    if (sale.status === "cancelled") {
      throw new Error("Não é possível vincular um contrato cancelado.");
    }

    const client = await ctx.db.get(args.clientId);
    if (!client || client.agencyId !== agencyId) {
      throw new Error("Cliente não encontrado.");
    }

    if (sale.clientId === args.clientId) {
      throw new Error("Este contrato já está vinculado a este cliente.");
    }

    const now = Date.now();
    await ctx.db.patch(args.saleId, {
      clientId: args.clientId,
      updatedAt: now,
    });

    const installments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_sale", (q) => q.eq("saleId", args.saleId))
      .collect();

    for (const installment of installments) {
      await ctx.db.patch(installment._id, {
        clientId: args.clientId,
        updatedAt: now,
      });
    }

    return null;
  },
});

export const relinkVehicle = mutation({
  args: {
    token: v.string(),
    saleId: v.id("vehicleSales"),
    vehicleId: v.id("vehicles"),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const sale = await ctx.db.get(args.saleId);
    if (!sale || sale.agencyId !== agencyId) {
      throw new Error("Contrato não encontrado.");
    }
    if (sale.status === "cancelled") {
      throw new Error("Não é possível vincular veículo a um contrato cancelado.");
    }

    const oldVehicle = await ctx.db.get(sale.vehicleId);
    if (oldVehicle) {
      throw new Error("Este contrato já possui um veículo vinculado.");
    }

    const newVehicle = await ctx.db.get(args.vehicleId);
    if (!newVehicle || newVehicle.agencyId !== agencyId) {
      throw new Error("Veículo não encontrado.");
    }

    const existingActive = await getActiveSaleForVehicle(ctx, args.vehicleId);
    if (existingActive && existingActive._id !== args.saleId) {
      throw new Error("Este veículo já possui uma venda ativa.");
    }

    const now = Date.now();
    await ctx.db.patch(args.saleId, {
      vehicleId: args.vehicleId,
      updatedAt: now,
    });

    const installments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_sale", (q) => q.eq("saleId", args.saleId))
      .collect();

    for (const installment of installments) {
      await ctx.db.patch(installment._id, {
        vehicleId: args.vehicleId,
        updatedAt: now,
      });
    }

    if (sale.status === "active") {
      await ctx.db.patch(args.vehicleId, {
        status: "vendido",
        salePrice: sale.totalAmount,
        saleDate: sale.saleDate,
        updatedAt: now,
      });
    }

    return null;
  },
});
