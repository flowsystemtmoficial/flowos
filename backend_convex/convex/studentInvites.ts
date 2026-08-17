import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { getAuthCTId, generateSecureToken } from "./utils";

export const createInvite = mutation({
  args: {
    token: v.string(), // Auth token
    studentName: v.string(),
    studentPhone: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);

    const inviteToken = generateSecureToken();
    const expiresAt = Date.now() + 7 * 24 * 60 * 60 * 1000; // 7 days

    const inviteId = await ctx.db.insert("studentInvites", {
      ctId,
      studentName: args.studentName,
      studentPhone: args.studentPhone,
      token: inviteToken,
      status: "pending",
      expiresAt,
      createdAt: Date.now(),
    });

    return { inviteId, inviteToken };
  },
});

export const listByCT = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);

    return await ctx.db
      .query("studentInvites")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .order("desc")
      .collect();
  },
});

export const getByToken = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    // 1. Tentar convite individual
    const invite = await ctx.db
      .query("studentInvites")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (invite) {
      if (invite.expiresAt < Date.now()) {
        return { error: "Invite expired" as const };
      }
      if (invite.status !== "pending") {
        return { error: "Invite already used" as const };
      }

      const ct = await ctx.db.get(invite.ctId);
      return {
        ctName: ct?.name ?? "Academia",
        subdomain: ct?.subdomain,
        studentName: invite.studentName,
        studentPhone: invite.studentPhone,
        couponsEnabled: ct?.couponsEnabled !== false,
      };
    }

    // 2. Tentar convite público da academia
    const ct = await ctx.db
      .query("cts")
      .withIndex("by_public_invite_token", (q) => q.eq("publicInviteToken", args.token))
      .unique();

    if (ct) {
      return {
        ctName: ct.name,
        subdomain: ct.subdomain,
        studentName: "",
        studentPhone: "",
        couponsEnabled: ct.couponsEnabled !== false,
      };
    }

    return null;
  },
});

export const deleteInvite = mutation({
  args: { token: v.string(), id: v.id("studentInvites") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);

    if (!existing || existing.ctId !== ctId) {
      throw new Error("Invite not found or unauthorized");
    }

    await ctx.db.delete(args.id);
  },
});
