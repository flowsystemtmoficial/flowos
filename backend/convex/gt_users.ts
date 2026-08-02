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
    const users = await ctx.db.query("users").collect();
    return users.map((u: any) => ({
      _id: u._id,
      name: u.name,
      email: u.email,
      role: u.role,
      isVerified: u.isVerified,
      createdAt: u.createdAt,
      avatarUrl: u.avatarUrl,
    }));
  },
});

export const create = mutation({
  args: {
    token: v.string(),
    name: v.string(),
    email: v.string(),
    password: v.string(),
    role: v.union(v.literal("admin"), v.literal("user"), v.literal("instructor")),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const existing = await ctx.db
      .query("users")
      .withIndex("by_email", (q: any) => q.eq("email", args.email))
      .unique();
    if (existing) throw new Error("E-mail já está em uso");
    const hashed = await hashPassword(args.password);
    return await ctx.db.insert("users", {
      name: args.name,
      email: args.email,
      password: hashed,
      role: args.role,
      isVerified: true,
      createdAt: Date.now(),
    });
  },
});

export const updateUser = mutation({
  args: {
    token: v.string(),
    id: v.id("users"),
    name: v.optional(v.string()),
    role: v.optional(
      v.union(v.literal("admin"), v.literal("user"), v.literal("instructor"))
    ),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, id, ...updates } = args;
    await ctx.db.patch(id, updates);
  },
});

export const removeUser = mutation({
  args: { token: v.string(), id: v.id("users") },
  handler: async (ctx, args) => {
    const session = await assertSession(ctx, args.token);
    if (args.id === session.userId) throw new Error("Você não pode remover sua própria conta");
    await ctx.db.delete(args.id);
  },
});
