import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { getAuthAdminCTId, getAuthCTId } from "./utils";
import { vehicleCostCategoryValidator } from "./lib/vehicleValidators";

const costItemValidator = v.object({
  _id: v.id("vehicleCostItems"),
  _creationTime: v.number(),
  vehicleId: v.id("vehicles"),
  agencyId: v.id("cts"),
  category: vehicleCostCategoryValidator,
  description: v.string(),
  amount: v.number(),
  createdAt: v.number(),
});

async function assertVehicleAccess(
  ctx: { db: import("./_generated/server").QueryCtx["db"] },
  agencyId: import("./_generated/dataModel").Id<"cts">,
  vehicleId: import("./_generated/dataModel").Id<"vehicles">,
) {
  const vehicle = await ctx.db.get(vehicleId);
  if (!vehicle || vehicle.agencyId !== agencyId) {
    throw new Error("Veículo não encontrado.");
  }
  return vehicle;
}

export const listByVehicle = query({
  args: { token: v.string(), vehicleId: v.id("vehicles") },
  returns: v.array(costItemValidator),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const vehicle = await ctx.db.get(args.vehicleId);
    if (!vehicle || vehicle.agencyId !== agencyId) {
      return [];
    }
    return await ctx.db
      .query("vehicleCostItems")
      .withIndex("by_vehicle", (q) => q.eq("vehicleId", args.vehicleId))
      .collect();
  },
});

export const create = mutation({
  args: {
    token: v.string(),
    vehicleId: v.id("vehicles"),
    category: vehicleCostCategoryValidator,
    description: v.string(),
    amount: v.number(),
  },
  returns: v.id("vehicleCostItems"),
  handler: async (ctx, args) => {
    const agencyId = await getAuthAdminCTId(ctx, args.token);
    await assertVehicleAccess(ctx, agencyId, args.vehicleId);
    return await ctx.db.insert("vehicleCostItems", {
      vehicleId: args.vehicleId,
      agencyId,
      category: args.category,
      description: args.description,
      amount: args.amount,
      createdAt: Date.now(),
    });
  },
});

export const remove = mutation({
  args: { token: v.string(), costItemId: v.id("vehicleCostItems") },
  returns: v.null(),
  handler: async (ctx, args) => {
    const agencyId = await getAuthAdminCTId(ctx, args.token);
    const existing = await ctx.db.get(args.costItemId);
    if (!existing || existing.agencyId !== agencyId) {
      throw new Error("Item de custo não encontrado.");
    }
    await ctx.db.delete(args.costItemId);
    return null;
  },
});
