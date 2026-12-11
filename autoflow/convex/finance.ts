import { v } from "convex/values";
import { paginationOptsValidator } from "convex/server";
import type { Doc } from "./_generated/dataModel";
import type { QueryCtx } from "./_generated/server";
import { agencyQuery } from "./lib/customFunctions";
import { buildCashFlowReport } from "./lib/cashFlow";
import { buildAgingReport } from "./lib/installmentAging";
import {
  computeSaleSummary,
  deriveInstallmentStatus,
} from "./lib/vehicleSaleLogic";
import { vehicleSaleStatusValidator, vehicleInstallmentStatusValidator, vehiclePaymentMethodValidator } from "./lib/vehicleSaleValidators";

const installmentStatusFilterValidator = v.union(
  v.literal("pending"),
  v.literal("late"),
  v.literal("paid"),
  v.literal("all"),
);

const saleStatusFilterValidator = v.union(
  v.literal("active"),
  v.literal("completed"),
  v.literal("cancelled"),
  v.literal("all"),
);

const saleSummaryValidator = v.object({
  totalExpected: v.number(),
  totalPaid: v.number(),
  balance: v.number(),
  pendingCount: v.number(),
  overdueCount: v.number(),
  progressPercent: v.number(),
});

const installmentListItemValidator = v.object({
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
  derivedStatus: vehicleInstallmentStatusValidator,
  paymentMethod: v.optional(vehiclePaymentMethodValidator),
  paidAt: v.optional(v.string()),
  paymentProofStorageId: v.optional(v.id("_storage")),
  notes: v.optional(v.string()),
  dueReminderSentFor: v.optional(v.string()),
  createdAt: v.number(),
  updatedAt: v.number(),
  clientName: v.string(),
  clientPhone: v.optional(v.string()),
  vehicleLabel: v.string(),
});

const saleListItemValidator = v.object({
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

const cashFlowRowValidator = v.object({
  month: v.string(),
  label: v.string(),
  inflows: v.number(),
  outflows: v.number(),
  net: v.number(),
  isCurrent: v.boolean(),
});

const agingBucketValidator = v.object({
  id: v.union(
    v.literal("1-30"),
    v.literal("31-60"),
    v.literal("61-90"),
    v.literal("90+"),
  ),
  label: v.string(),
  count: v.number(),
  totalAmount: v.number(),
});

const installmentDocValidator = v.object({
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

const agingInstallmentValidator = v.object({
  installmentId: v.id("vehicleInstallments"),
  clientId: v.id("clients"),
  vehicleId: v.id("vehicles"),
  installmentNumber: v.number(),
  dueDate: v.string(),
  expectedAmount: v.number(),
  daysOverdue: v.number(),
  bucketId: v.union(
    v.literal("1-30"),
    v.literal("31-60"),
    v.literal("61-90"),
    v.literal("90+"),
  ),
  clientName: v.string(),
  clientPhone: v.optional(v.string()),
  vehicleLabel: v.string(),
});

function lastDayOfMonth(monthKey: string): string {
  const [year, month] = monthKey.split("-").map(Number);
  const lastDay = new Date(Date.UTC(year, month, 0)).getUTCDate();
  return `${monthKey}-${String(lastDay).padStart(2, "0")}`;
}

function formatVehicleLabel(vehicle: Doc<"vehicles"> | null): string {
  if (!vehicle) return "Veículo removido";
  return `${vehicle.name} · ${vehicle.plateOrChassis}`;
}

function matchesInstallmentFilters(
  installment: Doc<"vehicleInstallments">,
  derivedStatus: Doc<"vehicleInstallments">["status"],
  statusFilter: "pending" | "late" | "paid" | "all",
  dueMonth?: string,
): boolean {
  if (dueMonth && !installment.dueDate.startsWith(dueMonth)) {
    return false;
  }
  if (statusFilter === "all") return true;
  return derivedStatus === statusFilter;
}

async function enrichInstallmentRow(
  ctx: QueryCtx,
  installment: Doc<"vehicleInstallments">,
  today: string,
) {
  const derivedStatus = deriveInstallmentStatus(installment, today);
  const client = await ctx.db.get(installment.clientId);
  const vehicle = await ctx.db.get(installment.vehicleId);

  return {
    ...installment,
    derivedStatus,
    clientName: client?.name ?? "—",
    clientPhone: client?.phone,
    vehicleLabel: formatVehicleLabel(vehicle),
  };
}

async function enrichSaleRow(
  ctx: QueryCtx,
  sale: Doc<"vehicleSales">,
  today: string,
) {
  const client = await ctx.db.get(sale.clientId);
  const vehicle = await ctx.db.get(sale.vehicleId);
  const installments = await ctx.db
    .query("vehicleInstallments")
    .withIndex("by_sale", (q) => q.eq("saleId", sale._id))
    .collect();

  const withDerivedStatus = installments.map((i) => ({
    ...i,
    status: deriveInstallmentStatus(i, today),
  }));

  return {
    ...sale,
    clientName: client?.name ?? "—",
    vehicleName: vehicle?.name ?? "Veículo removido",
    vehiclePlate: vehicle?.plateOrChassis ?? "—",
    vehicleMissing: !vehicle,
    summary: computeSaleSummary(withDerivedStatus),
  };
}

export const listInstallmentsByAgency = agencyQuery({
  args: {
    token: v.string(),
    paginationOpts: paginationOptsValidator,
    status: v.optional(installmentStatusFilterValidator),
    dueMonth: v.optional(v.string()),
    today: v.string(),
  },
  returns: v.object({
    page: v.array(installmentListItemValidator),
    isDone: v.boolean(),
    continueCursor: v.string(),
  }),
  handler: async (ctx, args) => {
    const statusFilter = args.status ?? "all";

    let queryBuilder = ctx.db
      .query("vehicleInstallments")
      .withIndex("by_agency", (q) => q.eq("agencyId", ctx.agencyId));

    if (args.dueMonth) {
      const start = `${args.dueMonth}-01`;
      const end = lastDayOfMonth(args.dueMonth);
      queryBuilder = ctx.db
        .query("vehicleInstallments")
        .withIndex("by_agency_dueDate", (q) =>
          q.eq("agencyId", ctx.agencyId).gte("dueDate", start).lte("dueDate", end),
        );
    } else if (statusFilter === "paid") {
      queryBuilder = ctx.db
        .query("vehicleInstallments")
        .withIndex("by_agency_status", (q) =>
          q.eq("agencyId", ctx.agencyId).eq("status", "paid"),
        );
    }

    const result = await queryBuilder.order("desc").paginate(args.paginationOpts);

    const enriched = await Promise.all(
      result.page.map((installment) => enrichInstallmentRow(ctx, installment, args.today)),
    );

    const page = enriched.filter((row) =>
      matchesInstallmentFilters(
        row,
        row.derivedStatus,
        statusFilter,
        args.dueMonth,
      ),
    );

    return {
      page,
      isDone: result.isDone,
      continueCursor: result.continueCursor,
    };
  },
});

export const listSalesByAgency = agencyQuery({
  args: {
    token: v.string(),
    paginationOpts: paginationOptsValidator,
    status: v.optional(saleStatusFilterValidator),
    today: v.string(),
  },
  returns: v.object({
    page: v.array(saleListItemValidator),
    isDone: v.boolean(),
    continueCursor: v.string(),
  }),
  handler: async (ctx, args) => {
    const statusFilter = args.status ?? "all";

    let queryBuilder = ctx.db
      .query("vehicleSales")
      .withIndex("by_agency", (q) => q.eq("agencyId", ctx.agencyId));

    if (statusFilter !== "all") {
      queryBuilder = ctx.db
        .query("vehicleSales")
        .withIndex("by_agency_status", (q) =>
          q.eq("agencyId", ctx.agencyId).eq("status", statusFilter),
        );
    }

    const result = await queryBuilder.order("desc").paginate(args.paginationOpts);

    const page = await Promise.all(
      result.page.map((sale) => enrichSaleRow(ctx, sale, args.today)),
    );

    return {
      page,
      isDone: result.isDone,
      continueCursor: result.continueCursor,
    };
  },
});

export const getCashFlow = agencyQuery({
  args: {
    token: v.string(),
    today: v.string(),
    months: v.optional(v.number()),
  },
  returns: v.object({
    history: v.array(cashFlowRowValidator),
    totalInflows: v.number(),
    totalOutflows: v.number(),
    totalNet: v.number(),
  }),
  handler: async (ctx, args) => {
    const installments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_agency", (q) => q.eq("agencyId", ctx.agencyId))
      .collect();

    const costs = await ctx.db
      .query("vehicleCostItems")
      .withIndex("by_agency", (q) => q.eq("agencyId", ctx.agencyId))
      .collect();

    return buildCashFlowReport(installments, costs, args.today, args.months ?? 12);
  },
});

export const getAgingReport = agencyQuery({
  args: {
    token: v.string(),
    today: v.string(),
  },
  returns: v.object({
    buckets: v.array(agingBucketValidator),
    installments: v.array(agingInstallmentValidator),
    installmentDocs: v.array(installmentDocValidator),
    totalOverdue: v.number(),
    totalCount: v.number(),
  }),
  handler: async (ctx, args) => {
    const allInstallments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_agency", (q) => q.eq("agencyId", ctx.agencyId))
      .collect();

    const report = buildAgingReport(allInstallments, args.today);
    const installmentById = new Map(
      allInstallments.map((installment) => [installment._id, installment]),
    );

    const enrichedInstallments = await Promise.all(
      report.installments.map(async (row) => {
        const client = await ctx.db.get(row.clientId);
        const vehicle = await ctx.db.get(row.vehicleId);
        return {
          ...row,
          clientName: client?.name ?? "—",
          clientPhone: client?.phone,
          vehicleLabel: formatVehicleLabel(vehicle),
        };
      }),
    );

    const installmentDocs = report.installments
      .map((row) => installmentById.get(row.installmentId))
      .filter((doc): doc is Doc<"vehicleInstallments"> => doc !== undefined);

    return {
      ...report,
      installments: enrichedInstallments,
      installmentDocs,
    };
  },
});

export const getOperationalSummary = agencyQuery({
  args: { token: v.string() },
  returns: v.object({
    vehiclesTotal: v.number(),
    vehiclesInStock: v.number(),
    vehiclesSold: v.number(),
    clientsTotal: v.number(),
  }),
  handler: async (ctx) => {
    const vehicles = await ctx.db
      .query("vehicles")
      .withIndex("by_agency", (q) => q.eq("agencyId", ctx.agencyId))
      .collect();

    const clients = await ctx.db
      .query("clients")
      .withIndex("by_agency", (q) => q.eq("agencyId", ctx.agencyId))
      .collect();

    return {
      vehiclesTotal: vehicles.length,
      vehiclesInStock: vehicles.filter((v) => v.status === "em_estoque").length,
      vehiclesSold: vehicles.filter((v) => v.status === "vendido").length,
      clientsTotal: clients.length,
    };
  },
});

export {
  installmentListItemValidator,
  saleListItemValidator,
};
