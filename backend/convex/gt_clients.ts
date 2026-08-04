import { v } from "convex/values";
import { mutation, query } from "./_generated/server";

export const list = query({
  args: {},
  handler: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) {
      console.error("[gt_clients:list] Unauthorized - No identity");
      throw new Error("Unauthorized");
    }

    // Auto-sync token identifier for the logged in user if they are a client
    const clientByEmail = await ctx.db
      .query("gt_clients")
      .filter((q) => q.eq(q.field("email"), identity.email))
      .first();

    if (clientByEmail && clientByEmail.tokenIdentifier !== identity.tokenIdentifier) {
      console.log("[gt_clients:list] Auto-syncing token for client:", clientByEmail.name);
      await ctx.db.patch(clientByEmail._id, { tokenIdentifier: identity.tokenIdentifier });
    }

    return await ctx.db.query("gt_clients").order("desc").collect();
  },
});

export const get = query({
  args: { id: v.id("gt_clients") },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");
    return await ctx.db.get(args.id);
  },
});

export const create = mutation({
  args: {
    name: v.string(),
    document: v.string(),
    email: v.string(),
    phone: v.string(),
    notes: v.optional(v.string()),
    tokenIdentifier: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");
    
    return await ctx.db.insert("gt_clients", {
      name: args.name,
      document: args.document,
      email: args.email,
      phone: args.phone,
      notes: args.notes,
      tokenIdentifier: args.tokenIdentifier,
      status: "active",
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
  },
});

export const update = mutation({
  args: {
    id: v.id("gt_clients"),
    name: v.optional(v.string()),
    document: v.optional(v.string()),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    status: v.optional(v.union(v.literal("active"), v.literal("inactive"))),
    notes: v.optional(v.string()),
    tokenIdentifier: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");
    
    const { id, ...updates } = args;
    await ctx.db.patch(id, { ...updates, updatedAt: Date.now() });
  },
});

export const remove = mutation({
  args: { id: v.id("gt_clients") },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");
    
    await ctx.db.delete(args.id);
  },
});

export const requestPasswordReset = mutation({
  args: { email: v.string() },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");

    // Como o Convex não envia e-mails diretamente via Firebase Auth Client SDK,
    // esta mutation serve para registrar a intenção de reset ou
    // retornar sucesso para que o Frontend (que tem o Firebase SDK) execute a ação.
    // Em uma arquitetura real com Node.js/Admin SDK, faríamos o reset via Action.

    return { success: true, email: args.email };
  },
});
