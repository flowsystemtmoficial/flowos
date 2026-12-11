import { v } from "convex/values";
import { paginationOptsValidator } from "convex/server";
import type { Doc, Id } from "./_generated/dataModel";
import { refreshAgencyDashboardSnapshot, getAgencyDashboardStats } from "./lib/agencyDashboardStats";
import { agencyAdminMutation, agencyQuery } from "./lib/customFunctions";
import { computeVehicleFinance } from "./lib/vehicleFinance";
import { upsertModelPhoto } from "./lib/vehicleModelPhotos";
import { syncSaleDateForVehicle } from "./lib/vehicleSaleLogic";
import {
  vehicleSourceTypeValidator,
  vehicleStatusValidator,
  vehicleTypeValidator,
} from "./lib/vehicleValidators";
import type { MutationCtx } from "./_generated/server";

const vehicleInputValidator = {
  name: v.string(),
  vehicleType: vehicleTypeValidator,
  plateOrChassis: v.string(),
  sourceType: vehicleSourceTypeValidator,
  sourceName: v.string(),
  purchaseDate: v.optional(v.number()),
  saleDate: v.optional(v.number()),
  fipeValue: v.optional(v.number()),
  salePrice: v.optional(v.number()),
  status: vehicleStatusValidator,
  notes: v.optional(v.string()),
  photoStorageId: v.optional(v.id("_storage")),
  fipeBrandCode: v.optional(v.string()),
  fipeModelCode: v.optional(v.string()),
  fipeYearCode: v.optional(v.string()),
};

async function maybeContributeModelPhoto(
  ctx: MutationCtx,
  agencyId: Id<"cts">,
  args: {
    name: string;
    vehicleType: "moto" | "carro";
    photoStorageId?: Id<"_storage">;
    fipeBrandCode?: string;
    fipeModelCode?: string;
  },
) {
  const brandCode = args.fipeBrandCode?.trim();
  const modelCode = args.fipeModelCode?.trim();
  if (!args.photoStorageId || !brandCode || !modelCode) {
    return;
  }

  await upsertModelPhoto(ctx, {
    vehicleType: args.vehicleType,
    fipeBrandCode: brandCode,
    fipeModelCode: modelCode,
    displayName: args.name.trim(),
    photoStorageId: args.photoStorageId,
    uploadedByAgencyId: agencyId,
  });
}

const vehicleFinanceReturnValidator = v.object({
  totalCost: v.number(),
  profit: v.union(v.number(), v.null()),
  marginPercent: v.union(v.number(), v.null()),
});

const vehicleWithFinanceValidator = v.object({
  _id: v.id("vehicles"),
  _creationTime: v.number(),
  agencyId: v.id("cts"),
  name: v.string(),
  vehicleType: vehicleTypeValidator,
  plateOrChassis: v.string(),
  sourceType: vehicleSourceTypeValidator,
  sourceName: v.string(),
  purchaseDate: v.optional(v.number()),
  saleDate: v.optional(v.number()),
  fipeValue: v.optional(v.number()),
  fipeBrandCode: v.optional(v.string()),
  fipeModelCode: v.optional(v.string()),
  fipeYearCode: v.optional(v.string()),
  salePrice: v.optional(v.number()),
  status: vehicleStatusValidator,
  notes: v.optional(v.string()),
  photoStorageId: v.optional(v.id("_storage")),
  createdAt: v.number(),
  updatedAt: v.number(),
  finance: vehicleFinanceReturnValidator,
});

async function enrichVehicleWithFinance(
  ctx: { db: import("./_generated/server").QueryCtx["db"] },
  vehicle: Doc<"vehicles">,
) {
  const costs = await ctx.db
    .query("vehicleCostItems")
    .withIndex("by_vehicle", (q) => q.eq("vehicleId", vehicle._id))
    .collect();
  return {
    ...vehicle,
    finance: computeVehicleFinance(vehicle, costs),
  };
}

export const list = agencyQuery({
  args: {
    token: v.string(),
    vehicleType: v.optional(vehicleTypeValidator),
    status: v.optional(vehicleStatusValidator),
    search: v.optional(v.string()),
    paginationOpts: paginationOptsValidator,
  },
  returns: v.object({
    page: v.array(vehicleWithFinanceValidator),
    isDone: v.boolean(),
    continueCursor: v.string(),
  }),
  handler: async (ctx, args) => {
    const agencyId = ctx.agencyId;

    const result =
      args.vehicleType && args.status
        ? await ctx.db
            .query("vehicles")
            .withIndex("by_agency_type_status", (q) =>
              q
                .eq("agencyId", agencyId)
                .eq("vehicleType", args.vehicleType!)
                .eq("status", args.status!),
            )
            .order("desc")
            .paginate(args.paginationOpts)
        : args.vehicleType
          ? await ctx.db
              .query("vehicles")
              .withIndex("by_agency_type", (q) =>
                q.eq("agencyId", agencyId).eq("vehicleType", args.vehicleType!),
              )
              .order("desc")
              .paginate(args.paginationOpts)
          : args.status
            ? await ctx.db
                .query("vehicles")
                .withIndex("by_agency_status", (q) =>
                  q.eq("agencyId", agencyId).eq("status", args.status!),
                )
                .order("desc")
                .paginate(args.paginationOpts)
            : await ctx.db
                .query("vehicles")
                .withIndex("by_agency", (q) => q.eq("agencyId", agencyId))
                .order("desc")
                .paginate(args.paginationOpts);

    let page = result.page;

    if (args.search) {
      const term = args.search.toLowerCase();
      page = page.filter(
        (vehicle) =>
          vehicle.name.toLowerCase().includes(term) ||
          vehicle.plateOrChassis.toLowerCase().includes(term) ||
          vehicle.sourceName.toLowerCase().includes(term),
      );
    }

    const enriched = await Promise.all(
      page.map((vehicle) => enrichVehicleWithFinance(ctx, vehicle)),
    );
    return {
      page: enriched,
      isDone: result.isDone,
      continueCursor: result.continueCursor,
    };
  },
});

export const getById = agencyQuery({
  args: { token: v.string(), vehicleId: v.id("vehicles") },
  returns: v.union(vehicleWithFinanceValidator, v.null()),
  handler: async (ctx, args) => {
    const vehicle = await ctx.db.get(args.vehicleId);
    if (!vehicle || vehicle.agencyId !== ctx.agencyId) {
      return null;
    }
    return enrichVehicleWithFinance(ctx, vehicle);
  },
});

export const create = agencyAdminMutation({
  args: { token: v.string(), ...vehicleInputValidator },
  returns: v.id("vehicles"),
  handler: async (ctx, args) => {
    const now = Date.now();
    const { token: _token, ...vehicleData } = args;
    const vehicleId = await ctx.db.insert("vehicles", {
      agencyId: ctx.agencyId,
      ...vehicleData,
      createdAt: now,
      updatedAt: now,
    });
    try {
      await maybeContributeModelPhoto(ctx, ctx.agencyId, vehicleData);
    } catch (error) {
      console.error("Failed to contribute model photo:", error);
    }
    await refreshAgencyDashboardSnapshot(ctx, ctx.agencyId, now);
    return vehicleId;
  },
});

export const update = agencyAdminMutation({
  args: {
    token: v.string(),
    vehicleId: v.id("vehicles"),
    ...vehicleInputValidator,
  },
  returns: v.id("vehicles"),
  handler: async (ctx, args) => {
    const existing = await ctx.db.get(args.vehicleId);
    if (!existing || existing.agencyId !== ctx.agencyId) {
      throw new Error("Veículo não encontrado.");
    }
    const { token: _token, vehicleId, ...vehicleData } = args;
    const now = Date.now();
    await ctx.db.patch(vehicleId, { ...vehicleData, updatedAt: now });

    if (
      vehicleData.status === "vendido" &&
      vehicleData.saleDate !== undefined &&
      vehicleData.saleDate !== existing.saleDate
    ) {
      await syncSaleDateForVehicle(ctx, vehicleId, vehicleData.saleDate, now);
    }

    await maybeContributeModelPhoto(ctx, ctx.agencyId, vehicleData);
    await refreshAgencyDashboardSnapshot(ctx, ctx.agencyId, now);
    return vehicleId;
  },
});

export const remove = agencyAdminMutation({
  args: { token: v.string(), vehicleId: v.id("vehicles") },
  returns: v.null(),
  handler: async (ctx, args) => {
    const existing = await ctx.db.get(args.vehicleId);
    if (!existing || existing.agencyId !== ctx.agencyId) {
      throw new Error("Veículo não encontrado.");
    }

    const costs = await ctx.db
      .query("vehicleCostItems")
      .withIndex("by_vehicle", (q) => q.eq("vehicleId", args.vehicleId))
      .collect();
    for (const cost of costs) {
      await ctx.db.delete(cost._id);
    }

    await ctx.db.delete(args.vehicleId);
    const now = Date.now();
    await refreshAgencyDashboardSnapshot(ctx, ctx.agencyId, now);
    return null;
  },
});

const importCostValidator = v.object({
  category: v.union(v.literal("custos"), v.literal("pecas"), v.literal("outros")),
  description: v.string(),
  amount: v.number(),
});

const importVehicleValidator = v.object({
  name: v.string(),
  vehicleType: vehicleTypeValidator,
  plateOrChassis: v.string(),
  sourceType: vehicleSourceTypeValidator,
  sourceName: v.string(),
  purchaseDate: v.optional(v.number()),
  saleDate: v.optional(v.number()),
  fipeValue: v.optional(v.number()),
  salePrice: v.optional(v.number()),
  status: vehicleStatusValidator,
  notes: v.optional(v.string()),
  costs: v.array(importCostValidator),
});

export const importBatch = agencyAdminMutation({
  args: {
    token: v.string(),
    vehicles: v.array(importVehicleValidator),
  },
  returns: v.object({
    imported: v.number(),
    vehicleIds: v.array(v.id("vehicles")),
  }),
  handler: async (ctx, args) => {
    const now = Date.now();
    const vehicleIds: Id<"vehicles">[] = [];

    for (const row of args.vehicles) {
      const { costs, ...vehicleData } = row;
      const vehicleId = await ctx.db.insert("vehicles", {
        agencyId: ctx.agencyId,
        ...vehicleData,
        createdAt: now,
        updatedAt: now,
      });
      vehicleIds.push(vehicleId);

      for (const cost of costs) {
        if (cost.amount <= 0 && !cost.description.trim()) continue;
        await ctx.db.insert("vehicleCostItems", {
          vehicleId,
          agencyId: ctx.agencyId,
          category: cost.category,
          description: cost.description.trim() || "Sem descrição",
          amount: cost.amount,
          createdAt: now,
        });
      }
    }

    await refreshAgencyDashboardSnapshot(ctx, ctx.agencyId, now);
    return { imported: vehicleIds.length, vehicleIds };
  },
});

const monthlyProfitRowValidator = v.object({
  month: v.string(),
  label: v.string(),
  profit: v.number(),
  soldCount: v.number(),
  isCurrent: v.boolean(),
});

export const getDashboardStats = agencyQuery({
  args: { token: v.string(), nowMs: v.number() },
  returns: v.object({
    total: v.number(),
    emEstoque: v.number(),
    vendidos: v.number(),
    motos: v.object({
      total: v.number(),
      emEstoque: v.number(),
      vendidos: v.number(),
      investimento: v.number(),
      lucro: v.number(),
    }),
    carros: v.object({
      total: v.number(),
      emEstoque: v.number(),
      vendidos: v.number(),
      investimento: v.number(),
      lucro: v.number(),
    }),
    investimentoTotal: v.number(),
    lucroTotal: v.number(),
    estoque: v.object({
      custos: v.number(),
      fipe: v.number(),
      comFipe: v.number(),
      semFipe: v.number(),
    }),
    monthlyProfit: v.object({
      history: v.array(monthlyProfitRowValidator),
      totalInPeriod: v.number(),
    }),
  }),
  handler: async (ctx, args) => {
    return await getAgencyDashboardStats(ctx, ctx.agencyId, args.nowMs);
  },
});