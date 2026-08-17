import { v } from "convex/values";
import { paginationOptsValidator } from "convex/server";
import { mutation, query } from "./_generated/server";
import { getAuthAdminCTId } from "./utils";
import type { Id } from "./_generated/dataModel";
import { resolveMemberFk } from "./lib/memberHelpers";

async function assertFacialAttendanceForAdmin(
  ctx: Parameters<typeof getAuthAdminCTId>[0],
  token: string,
) {
  const ctId = await getAuthAdminCTId(ctx, token);
  const ct = await ctx.db.get(ctId);
  if (!ct?.facialAttendanceEnabled) {
    throw new Error("Presença facial não habilitada para este CT.");
  }
  return { ctId, ct };
}

export const getAttendanceReport = query({
  args: {
    token: v.string(),
    categoryId: v.optional(v.id("categories")),
    studentId: v.optional(v.id("members")),
    startDate: v.optional(v.number()),
    endDate: v.optional(v.number()),
    status: v.optional(v.union(v.literal("confirmed"), v.literal("manual"))),
    paginationOpts: paginationOptsValidator,
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct?.facialAttendanceEnabled) {
      return { page: [], isDone: true, continueCursor: "0" };
    }

    const paginated = await ctx.db
      .query("attendance")
      .withIndex("by_ct_timestamp", (q) => q.eq("ctId", ctId))
      .order("desc")
      .paginate(args.paginationOpts);

    const pageRecords = paginated.page.filter((a) => {
      if (args.studentId && a.studentId !== args.studentId) return false;
      if (args.startDate && a.timestamp < args.startDate) return false;
      if (args.endDate && a.timestamp > args.endDate) return false;
      if (args.status && a.status !== args.status) return false;
      return true;
    });

    const studentIds = [...new Set(pageRecords.map((a) => a.studentId))];
    const students = await Promise.all(studentIds.map((id) => ctx.db.get(id)));
    const studentById = new Map(studentIds.map((id, i) => [id, students[i]] as const));

    const categoryIds = [
      ...new Set(
        students.map((s) => s?.categoryId).filter((id): id is Id<"categories"> => id !== undefined),
      ),
    ];
    const categories = await Promise.all(categoryIds.map((id) => ctx.db.get(id)));
    const categoryById = new Map(categoryIds.map((id, i) => [id, categories[i]] as const));

    const page = pageRecords
      .map((a) => {
        const student = studentById.get(a.studentId);
        if (args.categoryId && student?.categoryId !== args.categoryId) {
          return null;
        }
        const category = student?.categoryId ? categoryById.get(student.categoryId) : null;

        return {
          ...a,
          studentName: student?.name || "Desconhecido",
          studentEmail: student?.email,
          studentPhone: student?.phone,
          studentCpf: student?.cpf,
          paymentStatus: student?.paymentStatus || "pending",
          categoryName: category?.name || "N/A",
        };
      })
      .filter((a): a is NonNullable<typeof a> => a !== null);

    return {
      page,
      isDone: paginated.isDone,
      continueCursor: paginated.continueCursor,
    };
  },
});

export const getAttendanceMetrics = query({
  args: {
    token: v.string(),
    windowStart: v.number(),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct?.facialAttendanceEnabled) {
      return {
        totalStudents: 0,
        activeStudents: 0,
        totalAttendanceLast30Days: 0,
        categoryMetrics: [],
        criticalStudents: [],
        attendanceByCategory: [],
      };
    }

    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    const attendance = await ctx.db
      .query("attendance")
      .withIndex("by_ct_timestamp", (q) => q.eq("ctId", ctId).gt("timestamp", args.windowStart))
      .collect();

    const categories = await ctx.db
      .query("categories")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    const totalStudents = students.length;
    const activeStudentList = students.filter((s) => s.studentStatus === "active");
    const activeStudents = activeStudentList.length;

    const attendanceByStudent = new Map<Id<"members">, number>();
    for (const record of attendance) {
      const memberId = resolveMemberFk(record);
      if (!memberId) continue;
      attendanceByStudent.set(memberId, (attendanceByStudent.get(memberId) ?? 0) + 1);
    }

    const categoryMetrics = categories.map((cat) => {
      const catStudents = students.filter((s) => s.categoryId === cat._id);
      const catAttendance = attendance.filter((a) => {
        const memberId = resolveMemberFk(a);
        return memberId && catStudents.some((s) => s._id === memberId);
      });
      const frequency =
        catStudents.length > 0 ? Math.round((catAttendance.length / catStudents.length) * 100) : 0;

      return {
        categoryId: cat._id,
        name: cat.name,
        studentCount: catStudents.length,
        attendanceCount: catAttendance.length,
        attendanceRate: frequency,
        frequency,
      };
    });

    const criticalStudents = activeStudentList
      .map((s) => ({
        studentId: s._id,
        name: s.name,
        paymentStatus: s.paymentStatus ?? "pending",
        count: attendanceByStudent.get(s._id) ?? 0,
      }))
      .sort((a, b) => a.count - b.count)
      .slice(0, 5);

    return {
      totalStudents,
      activeStudents,
      totalAttendanceLast30Days: attendance.length,
      categoryMetrics,
      criticalStudents,
      attendanceByCategory: categoryMetrics,
    };
  },
});

export const getStudentsForPhotoRecognition = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const { ctId } = await assertFacialAttendanceForAdmin(ctx, args.token);

    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .filter((q) => q.neq(q.field("faceDescriptors"), undefined))
      .collect();

    return students.map((s) => ({
      _id: s._id,
      name: s.name,
      paymentStatus: s.paymentStatus ?? "pending",
    }));
  },
});

export const getAdminBiometricDatabase = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const { ctId } = await assertFacialAttendanceForAdmin(ctx, args.token);

    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .filter((q) => q.neq(q.field("faceDescriptors"), undefined))
      .collect();

    return students.map((s) => ({
      _id: s._id,
      faceDescriptors: s.faceDescriptors!,
    }));
  },
});

export const registerAttendanceFromPhoto = mutation({
  args: {
    token: v.string(),
    studentIds: v.array(v.id("members")),
  },
  handler: async (ctx, args) => {
    const { ctId } = await assertFacialAttendanceForAdmin(ctx, args.token);

    const now = Date.now();
    const oneHourAgo = now - 1000 * 60 * 60;

    const registered: Id<"members">[] = [];
    const skippedExisting: Id<"members">[] = [];
    const invalid: Id<"members">[] = [];

    const uniqueStudentIds = [...new Set(args.studentIds)];

    for (const studentId of uniqueStudentIds) {
      const student = await ctx.db.get(studentId);
      if (!student || student.ctId !== ctId) {
        invalid.push(studentId);
        continue;
      }

      const existing = await ctx.db
        .query("attendance")
        .withIndex("by_ct_student_timestamp", (q) =>
          q.eq("ctId", ctId).eq("studentId", studentId).gt("timestamp", oneHourAgo),
        )
        .first();

      if (existing) {
        skippedExisting.push(studentId);
        continue;
      }

      await ctx.db.insert("attendance", {
        ctId,
        studentId,
        timestamp: now,
        status: "confirmed",
      });
      registered.push(studentId);
    }

    return { registered, skippedExisting, invalid };
  },
});

export const registerManualAttendance = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado.");
    }

    const now = Date.now();
    const oneHourAgo = now - 1000 * 60 * 60;

    const existing = await ctx.db
      .query("attendance")
      .withIndex("by_ct_student_timestamp", (q) =>
        q.eq("ctId", ctId).eq("studentId", args.studentId).gt("timestamp", oneHourAgo),
      )
      .first();

    if (existing) {
      return existing._id;
    }

    return await ctx.db.insert("attendance", {
      ctId,
      studentId: args.studentId,
      timestamp: now,
      status: "manual",
    });
  },
});

export const getCategoryAttendanceToday = query({
  args: {
    token: v.string(),
    categoryId: v.id("categories"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    
    const startOfDay = new Date();
    startOfDay.setHours(0, 0, 0, 0);
    const startTimestamp = startOfDay.getTime();

    const attendance = await ctx.db
      .query("attendance")
      .withIndex("by_ct_timestamp", (q) => q.eq("ctId", ctId).gt("timestamp", startTimestamp))
      .collect();

    const students = await ctx.db
      .query("members")
      .withIndex("by_ct_category", (q) => q.eq("ctId", ctId).eq("categoryId", args.categoryId))
      .collect();

    const studentIds = new Set(students.map((s) => s._id));

    return attendance
      .filter((a) => studentIds.has(a.studentId))
      .map((a) => a.studentId);
  },
});


