import { v } from "convex/values";

import { paginationOptsValidator } from "convex/server";

import {
  query,
  type MutationCtx,
} from "../_generated/server";


import { getAuthCTId, getAuthAdminCTId, getUserId } from "../utils";


import {
  compareStudentsByPaymentPriorityThenNewest,
  enrichStudentsListBatch,
  enrichStudentDetail,
  filterStudentsForList,
} from "../studentListEnrichment";


import { isEligibleForMonthlyBilling } from "../lib/billableMembers";


import type { Doc, Id } from "../_generated/dataModel";




import {
  getCurrentReferenceMonth,
} from "../lib/referenceMonth";


import {
  collectOldestLateMonthlyByStudent,
  loadOpenPaymentsForCt,
  loadPendingMonthlyStudentsForInbox,
} from "../lib/lateMonthlyPayments";


import { enrichStudentWithAvatar } from "../lib/studentAvatar";

import { hasMemberRole } from "../lib/memberTypes";


const turmaStudentListItemValidator = v.object({
  _id: v.id("members"),
  name: v.string(),
  email: v.optional(v.string()),
  phone: v.optional(v.string()),
  roles: v.optional(v.array(v.string())),
  paymentStatus: v.optional(v.union(v.literal("paid"), v.literal("pending"), v.literal("late"), v.literal("cancelled_month"))),
  avatarUrl: v.optional(v.union(v.string(), v.null())),
});








function normalizeRegistrationEmail(email: string): string {
  return email.trim().toLowerCase();
}


async function revertCouponUsesForPayment(ctx: MutationCtx, paymentId: Id<"payments">) {
  const uses = await ctx.db
    .query("discountCouponUses")
    .withIndex("by_payment", (q) => q.eq("paymentId", paymentId))
    .collect();

  for (const use of uses) {
    const coupon = await ctx.db.get(use.couponId);
    if (coupon && coupon.usedCount > 0) {
      await ctx.db.patch(use.couponId, {
        usedCount: coupon.usedCount - 1,
        updatedAt: Date.now(),
      });
    }
    await ctx.db.delete(use._id);
  }
}



export const getStudentByUserId = query({
  args: { token: v.string(), userId: v.id("users") },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    if (user._id !== args.userId && user.role !== "admin") {
      throw new Error("Acesso negado");
    }
    const student = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", args.userId))
      .first();
    if (!student) return null;
    if (user.role === "admin" && user.ctId && student.ctId !== user.ctId) {
      throw new Error("Acesso negado");
    }
    return student;
  },
});

export const listByCT = query({
  args: {
    token: v.optional(v.string()),
    referenceMonth: v.string(),
  },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    const enriched = await enrichStudentsListBatch(ctx, students, args.referenceMonth);
    enriched.sort(compareStudentsByPaymentPriorityThenNewest);
    return enriched;
  },
});

export const listByCTPaginated = query({
  args: {
    token: v.string(),
    referenceMonth: v.string(),
    paginationOpts: paginationOptsValidator,
    search: v.optional(v.string()),
    categoryId: v.optional(v.string()),
    paymentStatus: v.optional(v.string()),
    studentStatus: v.optional(v.string()),
    planType: v.optional(v.union(v.literal("monthly"), v.literal("daily"))),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const search = args.search?.toLowerCase().trim() ?? "";
    const needsFullScan =
      Boolean(search) ||
      Boolean(args.planType) ||
      Boolean(args.paymentStatus && args.paymentStatus !== "Todos");

    if (!needsFullScan) {
      let paginated;
      if (args.categoryId && args.categoryId !== "Todos") {
        paginated = await ctx.db.query("members").withIndex("by_ct_category", (q) =>
          q.eq("ctId", ctId).eq("categoryId", args.categoryId as Id<"categories">),
        ).order("desc").paginate(args.paginationOpts);
      } else if (args.studentStatus && args.studentStatus !== "Todos") {
        paginated = await ctx.db.query("members").withIndex("by_ct_student_status", (q) =>
          q
            .eq("ctId", ctId)
            .eq("studentStatus", args.studentStatus as Doc<"members">["studentStatus"]),
        ).order("desc").paginate(args.paginationOpts);
      } else {
        paginated = await ctx.db.query("members").withIndex("by_ct", (q) => q.eq("ctId", ctId)).order("desc").paginate(args.paginationOpts);
      }
      const enriched = await enrichStudentsListBatch(ctx, paginated.page, args.referenceMonth);
      enriched.sort(compareStudentsByPaymentPriorityThenNewest);

      return {
        page: enriched,
        isDone: paginated.isDone,
        continueCursor: paginated.continueCursor,
      };
    }

    let students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    if (search) {
      students = students.filter(
        (s) => s.name.toLowerCase().includes(search) || (s.phone && s.phone.includes(search)),
      );
    }
    if (args.categoryId && args.categoryId !== "Todos") {
      students = students.filter((s) => s.categoryId === args.categoryId);
    }
    if (args.studentStatus && args.studentStatus !== "Todos") {
      students = students.filter((s) => s.studentStatus === args.studentStatus);
    }

    const lightEnriched = await enrichStudentsListBatch(ctx, students, args.referenceMonth, { skipAvatars: true });
    const filtered = filterStudentsForList(lightEnriched, {
      paymentStatus: args.paymentStatus,
      planType: args.planType,
    });
    filtered.sort(compareStudentsByPaymentPriorityThenNewest);

    const { numItems, cursor } = args.paginationOpts;
    const start = cursor ? parseInt(cursor, 10) : 0;
    const page = filtered.slice(start, start + numItems);
    const nextIndex = start + numItems;

    const pageIds = new Set(page.map((p) => p._id));
    const pageStudentsBase = students.filter((s) => pageIds.has(s._id));
    const pageEnriched = await enrichStudentsListBatch(ctx, pageStudentsBase, args.referenceMonth);

    const pageEnrichedMap = new Map(pageEnriched.map((s) => [s._id, s]));
    const finalPage = page
      .map((p) => pageEnrichedMap.get(p._id))
      .filter((s): s is NonNullable<typeof s> => !!s);

    return {
      page: finalPage,
      isDone: nextIndex >= filtered.length,
      continueCursor: String(nextIndex),
    };
  },
});

export const listActiveByCT = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthCTId(ctx, args.token);
    const students = await ctx.db
      .query("members")
      .withIndex("by_ct_student_status", (q) => q.eq("ctId", ctId).eq("studentStatus", "active"))
      .collect();

    return await Promise.all(students.map((s) => enrichStudentWithAvatar(ctx, s)));
  },
});

export const listLateByCT = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const students = await ctx.db
      .query("members")
      .withIndex("by_ct_payment_status", (q) => q.eq("ctId", ctId).eq("paymentStatus", "late"))
      .collect();

    return await Promise.all(students.map((s) => enrichStudentWithAvatar(ctx, s)));
  },
});

export const getOlderUnpaidMonthlyPayment = query({
  args: {
    token: v.string(),
    studentId: v.id("members"),
    referenceMonth: v.string(),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) return null;

    const payments = await ctx.db
      .query("payments")
      .withIndex("by_student", (q) => q.eq("studentId", args.studentId))
      .collect();

    const olderUnpaid = payments
      .filter(
        (p) =>
          p.type === "monthly" && p.status !== "paid" && p.referenceMonth < args.referenceMonth,
      )
      .sort((a, b) => a.referenceMonth.localeCompare(b.referenceMonth));

    const oldest = olderUnpaid[0];
    if (!oldest) return null;

    return {
      referenceMonth: oldest.referenceMonth,
      expectedAmount: oldest.expectedAmount,
      dueDate: oldest.dueDate,
    };
  },
});

export const listLateWithPayments = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const openPayments = await loadOpenPaymentsForCt(ctx, ctId);

    const lateByStudent = collectOldestLateMonthlyByStudent(openPayments);

    const results = await Promise.all(
      [...lateByStudent.entries()].map(async ([studentId, payment]) => {
        const student = await ctx.db.get("members", studentId);
        if (student && isEligibleForMonthlyBilling(student)) {
          const enriched = await enrichStudentWithAvatar(ctx, student);
          return {
            ...enriched,
            latePayment: payment,
          };
        }
        return null;
      }),
    );

    return results.filter((r) => r !== null);
  },
});

export const listPendingWithPayments = query({
  args: {
    token: v.optional(v.string()),
    referenceMonth: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const referenceMonth = args.referenceMonth ?? getCurrentReferenceMonth(new Date());

    const { pendingByStudent } = await loadPendingMonthlyStudentsForInbox(
      ctx,
      ctId,
      referenceMonth,
    );

    const results = await Promise.all(
      [...pendingByStudent.entries()].map(async ([studentId, payment]) => {
        const student = await ctx.db.get("members", studentId);
        if (student && isEligibleForMonthlyBilling(student)) {
          const enriched = await enrichStudentWithAvatar(ctx, student);
          return {
            ...enriched,
            pendingPayment: payment,
          };
        }
        return null;
      }),
    );

    return results.filter((r) => r !== null);
  },
});

export const getById = query({
  args: {
    token: v.string(),
    id: v.id("members"),
    referenceMonth: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const student = await ctx.db.get(args.id);
    if (!student || student.ctId !== ctId) return null;

    const referenceMonth = args.referenceMonth ?? getCurrentReferenceMonth(new Date());

    return await enrichStudentDetail(ctx, student, referenceMonth);
  },
});

export const getMe = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return null;

    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token!))
      .unique();

    if (!session || session.expiresAt <= Date.now()) return null;

    const user = await ctx.db.get(session.userId);
    if (!user) return null;

    let student = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", user._id))
      .first();

    if (!student && user.ctId) {
      student = await ctx.db
        .query("members")
        .withIndex("by_ct_email", (q) => q.eq("ctId", user.ctId!).eq("email", user.email))
        .first();
    }

    if (!student) {
      return { sessionExpiresAt: session.expiresAt, user: null };
    }

    const category = student.categoryId ? await ctx.db.get(student.categoryId) : null;
    const ct = await ctx.db.get(student.ctId);
    const enriched = await enrichStudentWithAvatar(ctx, student);

    return {
      sessionExpiresAt: session.expiresAt,
      user: {
        ...enriched,
        category,
        ct,
      },
    };
  },
});

export const searchByName = query({
  args: { token: v.string(), name: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();
    return students.filter((s) => s.name.toLowerCase().includes(args.name.toLowerCase()));
  },
});

export const listByCategory = query({
  args: { token: v.string(), categoryId: v.id("categories") },
  returns: v.array(turmaStudentListItemValidator),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const category = await ctx.db.get("categories", args.categoryId);
    if (!category || category.ctId !== ctId) return [];

    const members = await ctx.db
      .query("members")
      .withIndex("by_ct_category", (q) => q.eq("ctId", ctId).eq("categoryId", args.categoryId))
      .collect();

    const students = members.filter((m) => hasMemberRole(m.roles, "student"));
    students.sort((a, b) => a.name.localeCompare(b.name, "pt-BR"));

    return await Promise.all(
      students.map(async (student) => {
        const enriched = await enrichStudentWithAvatar(ctx, student);
        return {
          _id: student._id,
          name: student.name,
          email: student.email,
          phone: student.phone,
          roles: student.roles,
          paymentStatus: student.paymentStatus,
          avatarUrl: enriched.avatarUrl ?? null,
        };
      }),
    );
  },
});

export const listByPaymentStatus = query({
  args: {
    token: v.string(),
    status: v.union(v.literal("paid"), v.literal("pending"), v.literal("late")),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    return await ctx.db
      .query("members")
      .withIndex("by_ct_payment_status", (q) => q.eq("ctId", ctId).eq("paymentStatus", args.status))
      .collect();
  },
});