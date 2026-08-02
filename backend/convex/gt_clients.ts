import { v } from "convex/values";
import { mutation, query } from "./_generated/server";

import { hashPassword } from "./cryptoUtils";

async function assertSession(ctx: any, token: string) {
  const session = await ctx.db
    .query("sessions")
    .withIndex("by_token", (q: any) => q.eq("token", token))
    .unique();
  if (!session || session.expiresAt < Date.now()) throw new Error("Unauthorized");
  return session;
}

export const list = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    return await ctx.db.query("gt_clients").order("desc").collect();
  },
});

export const get = query({
  args: { token: v.string(), id: v.id("gt_clients") },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    return await ctx.db.get(args.id);
  },
});

export const create = mutation({
  args: {
    token: v.string(),
    name: v.string(),
    document: v.string(),
    email: v.string(),
    phone: v.string(),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    
    // Check if user with this email already exists
    const existingUser = await ctx.db
      .query("users")
      .withIndex("by_email", (q: any) => q.eq("email", args.email.trim()))
      .unique();

    if (!existingUser) {
      // Auto-create user with default password "123456" for immediate testing
      const defaultPasswordHash = await hashPassword("123456");
      await ctx.db.insert("users", {
        name: args.name,
        email: args.email.trim(),
        password: defaultPasswordHash,
        role: "user",
        isVerified: true,
        createdAt: Date.now(),
      });
    }

    const { token, ...clientData } = args;
    return await ctx.db.insert("gt_clients", {
      ...clientData,
      status: "active",
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
  },
});

export const update = mutation({
  args: {
    token: v.string(),
    id: v.id("gt_clients"),
    name: v.optional(v.string()),
    document: v.optional(v.string()),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    status: v.optional(v.union(v.literal("active"), v.literal("inactive"))),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, id, ...updates } = args;
    await ctx.db.patch(id, { ...updates, updatedAt: Date.now() });
  },
});

export const remove = mutation({
  args: { token: v.string(), id: v.id("gt_clients") },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    await ctx.db.delete(args.id);
  },
});
