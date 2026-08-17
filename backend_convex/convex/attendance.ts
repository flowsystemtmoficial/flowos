import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import type { Id } from "./_generated/dataModel";
import { assertFacialAttendanceDomainAccess, getAuthAdminCTId } from "./utils";
import { resolveStorageRefUrl } from "./lib/storageUrl";

export const registerAttendance = mutation({
  args: {
    ctId: v.id("cts"),
    studentId: v.id("members"),
    status: v.union(v.literal("confirmed"), v.literal("manual")),
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    await assertFacialAttendanceDomainAccess(ctx, args.ctId, args.subdomain, args.isCustom);

    const student = await ctx.db.get("members", args.studentId);
    if (!student || student.ctId !== args.ctId) {
      throw new Error("Aluno não pertence a este CT.");
    }

    const now = Date.now();

    const oneHourAgo = now - 1000 * 60 * 60;
    const existing = await ctx.db
      .query("attendance")
      .withIndex("by_ct_student_timestamp", (q) =>
        q.eq("ctId", args.ctId).eq("studentId", args.studentId).gt("timestamp", oneHourAgo),
      )
      .first();

    if (existing) {
      return existing._id;
    }

    return await ctx.db.insert("attendance", {
      ctId: args.ctId,
      studentId: args.studentId,
      timestamp: now,
      status: args.status,
    });
  },
});

export const getRecentAttendance = query({
  args: {
    ctId: v.id("cts"),
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertFacialAttendanceDomainAccess(ctx, args.ctId, args.subdomain, args.isCustom);

    const list = await ctx.db
      .query("attendance")
      .withIndex("by_ct_timestamp", (q) => q.eq("ctId", args.ctId))
      .order("desc")
      .take(args.limit ?? 20);

    const studentIds = [...new Set(list.map((item) => item.studentId))];
    const students = await Promise.all(
      studentIds.map((id) => ctx.db.get("members", id as Id<"members">)),
    );
    const studentById = new Map(studentIds.map((id, i) => [id, students[i]] as const));

    const userIds = [
      ...new Set(
        students.map((s) => s?.userId).filter((id): id is Id<"users"> => id !== undefined),
      ),
    ];
    const users = await Promise.all(userIds.map((id) => ctx.db.get("users", id)));
    const userById = new Map(userIds.map((id, i) => [id, users[i]] as const));

    return await Promise.all(
      list.map(async (item) => {
        const student = studentById.get(item.studentId);

        let avatarUrl: string | undefined;
        if (student?.userId) {
          const user = userById.get(student.userId);
          if (user?.avatarUrl) {
            avatarUrl = await resolveStorageRefUrl(ctx, user.avatarUrl);
          }
        }

        return {
          ...item,
          studentName: student?.name || "Desconhecido",
          paymentStatus: student?.paymentStatus || "pending",
          avatarUrl,
        };
      }),
    );
  },
});

export const getStudentsForRecognition = query({
  args: {
    ctId: v.id("cts"),
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    await assertFacialAttendanceDomainAccess(ctx, args.ctId, args.subdomain, args.isCustom);

    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .filter((q) => q.neq(q.field("faceDescriptors"), undefined))
      .collect();

    return students.map((s) => ({
      _id: s._id,
      name: s.name,
      paymentStatus: s.paymentStatus,
    }));
  },
});

export const getBiometricDatabase = query({
  args: {
    ctId: v.id("cts"),
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    await assertFacialAttendanceDomainAccess(ctx, args.ctId, args.subdomain, args.isCustom);

    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .filter((q) => q.neq(q.field("faceDescriptors"), undefined))
      .collect();

    return students.map((s) => ({
      _id: s._id,
      faceDescriptors: s.faceDescriptors,
    }));
  },
});

export const getMyAttendance = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!session || session.expiresAt <= Date.now()) {
      return [];
    }

    const user = await ctx.db.get(session.userId);
    if (!user) return [];

    const member = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", user._id))
      .first();

    if (!member) return [];

    const list = await ctx.db
      .query("attendance")
      .withIndex("by_ct_member", (q) => q.eq("ctId", member.ctId).eq("memberId", member._id))
      .order("desc")
      .collect();

    return list;
  },
});

export const listByStudentId = query({
  args: { token: v.string(), studentId: v.id("members") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado ou não autorizado.");
    }

    return await ctx.db
      .query("attendance")
      .withIndex("by_ct_student", (q) => q.eq("ctId", ctId).eq("studentId", args.studentId))
      .order("desc")
      .collect();
  },
});

