import { v } from "convex/values";
import { paginationOptsValidator } from "convex/server";
import { mutation, query, type MutationCtx } from "./_generated/server";
import type { Id } from "./_generated/dataModel";
import {
  getAuthAdminCTId,
  getAuthCTId,
} from "./utils";
import {
  clientTypeValidator,
  pipelineStageValidator,
} from "./lib/realEstateValidators";
import {
  computeSaleSummary,
  deriveInstallmentStatus,
} from "./lib/vehicleSaleLogic";

async function deleteClientWithRelations(
  ctx: MutationCtx,
  agencyId: Id<"cts">,
  clientId: Id<"clients">,
) {
  const now = Date.now();

  const installments = await ctx.db
    .query("vehicleInstallments")
    .withIndex("by_client", (q) => q.eq("clientId", clientId))
    .collect();

  for (const installment of installments) {
    const charges = await ctx.db
      .query("paymentCharges")
      .withIndex("by_installment", (q) => q.eq("installmentId", installment._id))
      .collect();
    for (const charge of charges) {
      await ctx.db.delete(charge._id);
    }
    await ctx.db.delete(installment._id);
  }

  const sales = await ctx.db
    .query("vehicleSales")
    .withIndex("by_client", (q) => q.eq("clientId", clientId))
    .collect();

  for (const sale of sales) {
    if (sale.status !== "cancelled") {
      const vehicle = await ctx.db.get(sale.vehicleId);
      if (vehicle && vehicle.agencyId === agencyId) {
        const vehicleSales = await ctx.db
          .query("vehicleSales")
          .withIndex("by_vehicle", (q) => q.eq("vehicleId", sale.vehicleId))
          .collect();
        const otherActive = vehicleSales.filter(
          (s) => s._id !== sale._id && s.status !== "cancelled",
        );
        if (otherActive.length === 0) {
          await ctx.db.patch(sale.vehicleId, {
            status: "em_estoque",
            salePrice: undefined,
            saleDate: undefined,
            updatedAt: now,
          });
        }
      }
    }
    await ctx.db.delete(sale._id);
  }

  await ctx.db.delete(clientId);
}

const clientInputValidator = {
  name: v.string(),
  email: v.optional(v.string()),
  phone: v.optional(v.string()),
  cpf: v.optional(v.string()),
  type: clientTypeValidator,
  pipelineStage: pipelineStageValidator,
  budget: v.optional(v.number()),
  preferences: v.optional(v.string()),
  notes: v.optional(v.string()),
};

export const list = query({
  args: {
    token: v.string(),
    stage: v.optional(pipelineStageValidator),
    type: v.optional(clientTypeValidator),
    search: v.optional(v.string()),
    paginationOpts: paginationOptsValidator,
  },
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);

    const result = await ctx.db
      .query("clients")
      .withIndex("by_agency", (q) => q.eq("agencyId", agencyId))
      .order("desc")
      .paginate(args.paginationOpts);

    let page = result.page;
    if (args.stage) {
      page = page.filter((c) => c.pipelineStage === args.stage);
    }
    if (args.type) {
      page = page.filter((c) => c.type === args.type);
    }
    if (args.search) {
      const term = args.search.toLowerCase();
      page = page.filter(
        (c) =>
          c.name.toLowerCase().includes(term) ||
          c.email?.toLowerCase().includes(term) ||
          c.phone?.includes(term),
      );
    }
    return { ...result, page };
  },
});

export const getById = query({
  args: {
    token: v.string(),
    clientId: v.id("clients"),
    today: v.string(),
  },
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const client = await ctx.db.get(args.clientId);
    if (!client || client.agencyId !== agencyId) {
      throw new Error("Cliente não encontrado.");
    }

    const today = args.today;
    const installments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_client", (q) => q.eq("clientId", args.clientId))
      .collect();

    const activeInstallments = installments
      .filter((i) => i.status !== "cancelled")
      .map((i) => ({
        ...i,
        status: deriveInstallmentStatus(i, today),
      }));

    return {
      ...client,
      financeSummary: computeSaleSummary(activeInstallments),
    };
  },
});

export const create = mutation({
  args: { token: v.string(), ...clientInputValidator },
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);
    const now = Date.now();
    const { token: _token, ...data } = args;
    return await ctx.db.insert("clients", {
      agencyId,
      ...data,
      createdAt: now,
      updatedAt: now,
    });
  },
});

export const remove = mutation({
  args: { token: v.string(), clientId: v.id("clients") },
  returns: v.null(),
  handler: async (ctx, args) => {
    const agencyId = await getAuthAdminCTId(ctx, args.token);
    const existing = await ctx.db.get(args.clientId);
    if (!existing || existing.agencyId !== agencyId) {
      throw new Error("Cliente não encontrado.");
    }

    await deleteClientWithRelations(ctx, agencyId, args.clientId);
    return null;
  },
});

export const listOverdueFlags = query({
  args: { token: v.string(), today: v.string() },
  returns: v.record(v.string(), v.boolean()),
  handler: async (ctx, args) => {
    const agencyId = await getAuthCTId(ctx, args.token);

    const pending = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_agency_status", (q) =>
        q.eq("agencyId", agencyId).eq("status", "pending"),
      )
      .collect();

    const late = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_agency_status", (q) =>
        q.eq("agencyId", agencyId).eq("status", "late"),
      )
      .collect();

    const flags: Record<string, boolean> = {};
    for (const installment of [...pending, ...late]) {
      if (deriveInstallmentStatus(installment, args.today) === "late") {
        flags[installment.clientId] = true;
      }
    }
    return flags;
  },
});
