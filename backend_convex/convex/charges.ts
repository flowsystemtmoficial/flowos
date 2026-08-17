import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { getAuthCTId } from "./utils";

export const createCharge = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
    paymentId: v.optional(v.id("payments")),
    message: v.string(),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);

    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Student not found or unauthorized");
    }

    if (args.paymentId) {
      const payment = await ctx.db.get(args.paymentId);
      if (!payment || payment.ctId !== ctId) {
        throw new Error("Payment not found or unauthorized");
      }
    }

    const { token, ...rest } = args;
    return await ctx.db.insert("charges", {
      ...rest,
      ctId,
      status: "not_sent",
      createdAt: Date.now(),
    });
  },
});

export const markChargeAsSent = mutation({
  args: { token: v.string(), id: v.id("charges") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Charge not found or unauthorized");

    await ctx.db.patch(args.id, {
      status: "sent",
      sentAt: Date.now(),
    });
  },
});

export const markChargeAsAnswered = mutation({
  args: { token: v.string(), id: v.id("charges") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Charge not found or unauthorized");

    await ctx.db.patch(args.id, { status: "answered" });
  },
});

export const markChargeAsPaid = mutation({
  args: { token: v.string(), id: v.id("charges") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Charge not found or unauthorized");

    await ctx.db.patch(args.id, { status: "paid" });
  },
});

export const listByCT = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthCTId(ctx, args.token);
    return await ctx.db
      .query("charges")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();
  },
});

export const listByStudent = query({
  args: { token: v.string(), studentId: v.id("members") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) throw new Error("Student not found or unauthorized");

    return await ctx.db
      .query("charges")
      .withIndex("by_student", (q) => q.eq("studentId", args.studentId))
      .collect();
  },
});

export const listPendingByCT = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthCTId(ctx, args.token);
    return await ctx.db
      .query("charges")
      .withIndex("by_ct_status", (q) => q.eq("ctId", ctId).eq("status", "not_sent"))
      .collect();
  },
});
