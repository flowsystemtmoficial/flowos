import { v } from "convex/values";
import { mutation, query, internalMutation } from "./_generated/server";

export const getConfigs = query({
  args: {},
  handler: async (ctx) => {
    return await ctx.db.query("system_configs").collect();
  },
});

export const getConfigByEcosystem = query({
  args: { ecosystem: v.string() },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("system_configs")
      .withIndex("by_ecosystem", (q) => q.eq("ecosystem", args.ecosystem as any))
      .unique();
  },
});

export const updateConfig = mutation({
  args: {
    id: v.id("system_configs"),
    convexUrl: v.string(),
    clerkPublishableKey: v.optional(v.string()),
    googleMapsKey: v.optional(v.string()),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");

    const { id, ...updates } = args;
    await ctx.db.patch(id, {
      ...updates,
      updatedAt: Date.now(),
    });
  },
});

export const manualSeed = mutation({
  args: {},
  handler: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");

    const existing = await ctx.db.query("system_configs").collect();
    if (existing.length > 0) return { success: true, message: "Configs already exist" };

    const initial = [
      {
        ecosystem: "guardian_tracker",
        convexUrl: "https://adjoining-kookabura-362.convex.cloud",
        googleMapsKey: "AIzaSyDMd6E1EffyWCQG9lCOrnRxI3hB_r5WzSA",
        notes: "Configuração oficial de rastreamento",
      },
      {
        ecosystem: "barber_flow",
        convexUrl: "https://admired-jellyfish-684.convex.cloud",
        notes: "Configuração para barbearias",
      },
      {
        ecosystem: "grill_flow",
        convexUrl: "https://focused-possum-404.convex.cloud",
        notes: "Configuração para restaurantes",
      },
      {
        ecosystem: "flowos_admin",
        convexUrl: "https://rosy-condor-239.convex.cloud",
        notes: "Banco master do Admin",
      }
    ];

    for (const config of initial) {
      await ctx.db.insert("system_configs", {
        ...config,
        updatedAt: Date.now(),
      } as any);
    }
    return { success: true, message: "Initial configs seeded" };
  }
});

export const seedInitialConfigs = internalMutation({
  args: {},
  handler: async (ctx) => {
    const existing = await ctx.db.query("system_configs").collect();
    if (existing.length > 0) return;

    const initial = [
      {
        ecosystem: "guardian_tracker",
        convexUrl: "https://adjoining-kookabura-362.convex.cloud",
        googleMapsKey: "AIzaSyDMd6E1EffyWCQG9lCOrnRxI3hB_r5WzSA",
        notes: "Configuração oficial de rastreamento",
      },
      {
        ecosystem: "barber_flow",
        convexUrl: "https://admired-jellyfish-684.convex.cloud",
        notes: "Configuração para barbearias",
      },
      {
        ecosystem: "grill_flow",
        convexUrl: "https://focused-possum-404.convex.cloud",
        notes: "Configuração para restaurantes",
      },
      {
        ecosystem: "flowos_admin",
        convexUrl: "https://rosy-condor-239.convex.cloud",
        notes: "Banco master do Admin",
      }
    ];

    for (const config of initial) {
      await ctx.db.insert("system_configs", {
        ...config,
        updatedAt: Date.now(),
      } as any);
    }
  }
});
