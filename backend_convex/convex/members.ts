import { v } from "convex/values";
import { paginationOptsValidator } from "convex/server";
import { mutation, query, type QueryCtx, type MutationCtx } from "./_generated/server";
import { internal } from "./_generated/api";
import { getAuthAdminCTId, getUserId, hashPassword, requireAdminRole } from "./utils";
import type { Doc, Id } from "./_generated/dataModel";
import {
  defaultStudentFinancialFields,
  getMemberByCtEmail,
  memberMatchesRoleFilter,
  requireActiveInstructorMember,
  requireAuthMember,
  resolveAuthMember,
} from "./lib/memberHelpers";
import { getInternalUser } from "./lib/authHelpers";
import {
  hasMemberRole,
  memberRoleValidator,
  memberRolesValidator,
  memberRoleToUserRole,
  mergeRoles,
  type MemberRole,
  userRoleToMemberRole,
} from "./lib/memberTypes";
import { resolveStorageRefUrl } from "./lib/storageUrl";
import { buildCtByDomainMinimal } from "./lib/ctResponses";
import { assertRateLimit } from "./lib/rateLimit";
import { enrichStudentDetail } from "./studentListEnrichment";
import { getCurrentReferenceMonth } from "./lib/referenceMonth";
import { loadLateMonthlyByStudentForCt } from "./lib/lateMonthlyPayments";
import {
  clearAdminInstructorBilling,
  ensureInstructorBilling,
  getDefaultMonthlyPlanForCt,
} from "./lib/billableMembers";
import { generateSecureToken } from "./cryptoUtils";
import { DEFAULT_STUDENT_PASSWORD } from "./constants";

const INVITE_TTL_MS = 1000 * 60 * 60 * 24;

const instructorFieldsValidator = {
  name: v.string(),
  email: v.optional(v.string()),
  phone: v.optional(v.string()),
  specialty: v.optional(v.string()),
  bio: v.optional(v.string()),
  instagram: v.optional(v.string()),
  imageStorageId: v.optional(v.union(v.id("_storage"), v.null())),
};

async function resolveCtByDomain(
  ctx: QueryCtx | MutationCtx,
  subdomain: string,
  isCustom?: boolean,
) {
  const normalizedSubdomain = subdomain.toLowerCase().trim();
  if (isCustom) {
    return await ctx.db
      .query("cts")
      .withIndex("by_custom_domain", (q) => q.eq("customDomain", normalizedSubdomain))
      .unique();
  }
  return await ctx.db
    .query("cts")
    .withIndex("by_subdomain", (q) => q.eq("subdomain", normalizedSubdomain))
    .unique();
}

async function enrichMemberWithImage(ctx: QueryCtx, member: Doc<"members">) {
  const [enriched] = await enrichMembersListBatch(ctx, [member]);
  return enriched;
}

async function enrichMembersListBatch(ctx: QueryCtx, members: Doc<"members">[]) {
  if (members.length === 0) return [];

  const storageIds = new Set<Id<"_storage">>();
  const userIds = new Set<Id<"users">>();

  for (const member of members) {
    if (member.imageStorageId) storageIds.add(member.imageStorageId);
    if (member.userId) {
      userIds.add(member.userId);
    }
  }

  const imageUrlByStorageId = new Map<Id<"_storage">, string | null>();
  await Promise.all(
    [...storageIds].map(async (storageId) => {
      imageUrlByStorageId.set(storageId, await ctx.storage.getUrl(storageId));
    }),
  );

  const userById = new Map<Id<"users">, Doc<"users"> | null>();
  await Promise.all(
    [...userIds].map(async (userId) => {
      userById.set(userId, await ctx.db.get("users", userId));
    }),
  );

  const avatarUrlByUserId = new Map<Id<"users">, string | undefined>();
  await Promise.all(
    [...userIds].map(async (userId) => {
      const user = userById.get(userId);
      if (!user?.avatarUrl) return;
      avatarUrlByUserId.set(userId, await resolveStorageRefUrl(ctx, user.avatarUrl));
    }),
  );

  return members.map((member) => {
    let imageUrl: string | null = null;
    if (member.imageStorageId) {
      imageUrl = imageUrlByStorageId.get(member.imageStorageId) ?? null;
    }

    let avatarUrl: string | null = imageUrl;
    if (member.userId) {
      avatarUrl = imageUrl ?? avatarUrlByUserId.get(member.userId) ?? null;
    }

    return {
      ...member,
      imageUrl,
      avatarUrl,
    };
  });
}

function sanitizeUser(user: Doc<"users">) {
  const { password: _password, verificationToken: _vt, ...rest } = user;
  return rest;
}

export const listByCTPaginated = query({
  args: {
    token: v.string(),
    paginationOpts: paginationOptsValidator,
    search: v.optional(v.string()),
    roleFilter: v.optional(memberRoleValidator),
    /** Status de instrutor (pending/active/inactive) quando roleFilter=instructor */
    instructorStatus: v.optional(v.string()),
    /** Status de aluno quando roleFilter=student */
    studentStatus: v.optional(v.string()),
    paymentStatus: v.optional(v.string()),
  },
  returns: v.object({
    page: v.array(v.any()),
    isDone: v.boolean(),
    continueCursor: v.string(),
  }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const search = args.search?.toLowerCase().trim() ?? "";

    const lateStudentIdsForPending =
      args.paymentStatus === "pending"
        ? new Set((await loadLateMonthlyByStudentForCt(ctx, ctId)).keys())
        : null;

    const needsFullScan =
      Boolean(search) ||
      Boolean(args.roleFilter === "admin") ||
      Boolean(
        args.roleFilter && args.roleFilter !== "student" && args.roleFilter !== "instructor",
      ) ||
      Boolean(
        args.roleFilter &&
          !args.studentStatus &&
          !args.instructorStatus &&
          !(args.paymentStatus && args.paymentStatus !== "Todos"),
      );

    if (!needsFullScan) {
      let paginated;

      if (args.paymentStatus && args.paymentStatus !== "Todos") {
        paginated = await ctx.db
          .query("members")
          .withIndex("by_ct_payment_status", (q) =>
            q
              .eq("ctId", ctId)
              .eq("paymentStatus", args.paymentStatus as Doc<"members">["paymentStatus"]),
          )
          .order("desc")
          .paginate(args.paginationOpts);
      } else if (
        args.roleFilter === "student" &&
        args.studentStatus &&
        args.studentStatus !== "Todos"
      ) {
        paginated = await ctx.db
          .query("members")
          .withIndex("by_ct_student_status", (q) =>
            q
              .eq("ctId", ctId)
              .eq("studentStatus", args.studentStatus as Doc<"members">["studentStatus"]),
          )
          .order("desc")
          .paginate(args.paginationOpts);
      } else if (
        args.roleFilter === "instructor" &&
        args.instructorStatus &&
        args.instructorStatus !== "Todos"
      ) {
        paginated = await ctx.db
          .query("members")
          .withIndex("by_ct_instructor_status", (q) =>
            q
              .eq("ctId", ctId)
              .eq("instructorStatus", args.instructorStatus as Doc<"members">["instructorStatus"]),
          )
          .order("desc")
          .paginate(args.paginationOpts);
      } else {
        paginated = await ctx.db
          .query("members")
          .withIndex("by_ct", (q) => q.eq("ctId", ctId))
          .order("desc")
          .paginate(args.paginationOpts);
      }

      let page = paginated.page;

      if (args.roleFilter) {
        page = page.filter((m) => memberMatchesRoleFilter(m, args.roleFilter));
      } else {
        page = page.filter((m) => !(m.roles.length === 1 && m.roles[0] === "admin"));
      }
      if (args.instructorStatus && args.instructorStatus !== "Todos") {
        page = page.filter(
          (m) =>
            hasMemberRole(m.roles, "instructor") && m.instructorStatus === args.instructorStatus,
        );
      }
      if (args.studentStatus && args.studentStatus !== "Todos") {
        page = page.filter(
          (m) => hasMemberRole(m.roles, "student") && m.studentStatus === args.studentStatus,
        );
      }
      if (lateStudentIdsForPending) {
        page = page.filter((m) => !lateStudentIdsForPending.has(m._id));
      }

      const enriched = await enrichMembersListBatch(ctx, page);

      return {
        page: enriched,
        isDone: paginated.isDone,
        continueCursor: paginated.continueCursor,
      };
    }

    let members = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    if (search) {
      members = members.filter(
        (m) =>
          m.name.toLowerCase().includes(search) ||
          (m.phone && m.phone.includes(search)) ||
          (m.email && m.email.toLowerCase().includes(search)) ||
          (m.specialty && m.specialty.toLowerCase().includes(search)) ||
          (m.cpf && m.cpf.includes(search)),
      );
    }

    if (args.roleFilter) {
      members = members.filter((m) => memberMatchesRoleFilter(m, args.roleFilter));
    } else {
      members = members.filter((m) => !(m.roles.length === 1 && m.roles[0] === "admin"));
    }

    if (args.instructorStatus && args.instructorStatus !== "Todos") {
      members = members.filter(
        (m) => hasMemberRole(m.roles, "instructor") && m.instructorStatus === args.instructorStatus,
      );
    }

    if (args.studentStatus && args.studentStatus !== "Todos") {
      members = members.filter(
        (m) => hasMemberRole(m.roles, "student") && m.studentStatus === args.studentStatus,
      );
    }

    if (args.paymentStatus && args.paymentStatus !== "Todos") {
      members = members.filter((m) => {
        const isBillable =
          hasMemberRole(m.roles, "student") ||
          (hasMemberRole(m.roles, "instructor") && !hasMemberRole(m.roles, "student"));
        if (!isBillable || m.paymentStatus !== args.paymentStatus) return false;
        if (lateStudentIdsForPending?.has(m._id)) return false;
        return true;
      });
    }

    members.sort((a, b) => b.createdAt - a.createdAt);

    const { numItems, cursor } = args.paginationOpts;
    const start = cursor ? parseInt(cursor, 10) : 0;
    const slice = members.slice(start, start + numItems);
    const enriched = await enrichMembersListBatch(ctx, slice);
    const nextIndex = start + numItems;

    return {
      page: enriched,
      isDone: nextIndex >= members.length,
      continueCursor: String(nextIndex),
    };
  },
});

export const countByCT = query({
  args: {
    token: v.string(),
    roleFilter: v.optional(memberRoleValidator),
  },
  returns: v.number(),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const members = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();
    if (!args.roleFilter) return members.length;
    return members.filter((m) => memberMatchesRoleFilter(m, args.roleFilter)).length;
  },
});

export const getOverviewCounts = query({
  args: { token: v.string() },
  returns: v.object({
    total: v.number(),
    students: v.object({
      total: v.number(),
      active: v.number(),
      late: v.number(),
    }),
    instructors: v.object({
      total: v.number(),
      active: v.number(),
      pending: v.number(),
    }),
    admins: v.object({
      total: v.number(),
      pendingInvites: v.number(),
    }),
  }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const [allMembers, invitations] = await Promise.all([
      ctx.db
        .query("members")
        .withIndex("by_ct", (q) => q.eq("ctId", ctId))
        .collect(),
      ctx.db
        .query("invitations")
        .withIndex("by_ct", (q) => q.eq("ctId", ctId))
        .collect(),
    ]);

    const allStudents = allMembers.filter((m) => hasMemberRole(m.roles, "student"));
    const allInstructors = allMembers.filter((m) => hasMemberRole(m.roles, "instructor"));
    const admins = allMembers.filter((m) => hasMemberRole(m.roles, "admin"));

    const studentsActive = allStudents.filter((m) => m.studentStatus === "active");
    const lateStudentRows = allStudents.filter((m) => m.paymentStatus === "late");
    const instructorsActive = allInstructors.filter((m) => m.instructorStatus === "active");
    const pendingInstructorRows = allInstructors.filter((m) => m.instructorStatus === "pending");

    const pendingAdminInvites = invitations.filter(
      (inv) => inv.role === "admin" && inv.status === "pending",
    ).length;

    return {
      total: allStudents.length + allInstructors.length + admins.length,
      students: {
        total: allStudents.length,
        active: studentsActive.length,
        late: lateStudentRows.length,
      },
      instructors: {
        total: allInstructors.length,
        active: instructorsActive.length,
        pending: pendingInstructorRows.length,
      },
      admins: {
        total: admins.length,
        pendingInvites: pendingAdminInvites,
      },
    };
  },
});

export const getById = query({
  args: {
    token: v.string(),
    id: v.id("members"),
    referenceMonth: v.optional(v.string()),
  },
  returns: v.union(v.any(), v.null()),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.id);
    if (!member || member.ctId !== ctId) return null;

    if (hasMemberRole(member.roles, "student")) {
      const referenceMonth = args.referenceMonth ?? getCurrentReferenceMonth(new Date());
      return await enrichStudentDetail(ctx, member, referenceMonth);
    }

    const enriched = await enrichMemberWithImage(ctx, member);
    if (hasMemberRole(member.roles, "instructor")) {
      const plan = member.planId ? await ctx.db.get(member.planId) : null;
      return {
        ...enriched,
        planName: plan?.name,
        planType: plan?.type,
      };
    }

    return enriched;
  },
});

export const getMe = query({
  args: { token: v.optional(v.string()) },
  returns: v.union(v.any(), v.null()),
  handler: async (ctx, args) => {
    if (!args.token) return null;

    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token!))
      .unique();

    if (!session || session.expiresAt <= Date.now()) return null;

    const user = await ctx.db.get(session.userId);
    if (!user) return null;

    const member = await resolveAuthMember(ctx, user);
    if (!member) {
      if (user.role === "admin") {
        const ct = user.ctId ? await ctx.db.get(user.ctId) : null;
        const enrichedCt = ct ? await buildCtByDomainMinimal(ctx, ct) : null;
        const resolvedAvatarUrl = user.avatarUrl ? await resolveStorageRefUrl(ctx, user.avatarUrl) : undefined;
        return {
          sessionExpiresAt: session.expiresAt,
          user: sanitizeUser(user),
          member: {
            _id: user._id,
            ctId: user.ctId,
            userId: user._id,
            name: user.name,
            email: user.email,
            phone: user.phone || ct?.phone,
            roles: ["admin"],
            avatarUrl: resolvedAvatarUrl,
            instagram: ct?.instagram,
            ct: enrichedCt,
            classCount: 0,
            createdAt: user.createdAt,
            updatedAt: Date.now(),
          },
        };
      }
      return { sessionExpiresAt: session.expiresAt, user: null, member: null };
    }

    const ct = await ctx.db.get(member.ctId);
    const enrichedCt = ct ? await buildCtByDomainMinimal(ctx, ct) : null;
    const enriched = await enrichMemberWithImage(ctx, member);

    let classCount = 0;
    if (hasMemberRole(member.roles, "instructor")) {
      const categories = await ctx.db
        .query("categories")
        .withIndex("by_instructor_member", (q) => q.eq("instructorMemberId", member._id))
        .filter((q) => q.eq(q.field("active"), true))
        .collect();
      classCount = categories.length;
    }

    const category =
      hasMemberRole(member.roles, "student") && member.categoryId
        ? await ctx.db.get(member.categoryId)
        : null;

    return {
      sessionExpiresAt: session.expiresAt,
      user: sanitizeUser(user),
      member: {
        ...enriched,
        category,
        ct: enrichedCt,
        classCount,
      },
    };
  },
});

export const checkEmailAvailability = query({
  args: {
    email: v.string(),
    ctId: v.optional(v.id("cts")),
    token: v.optional(v.string()),
    /** Em edição, ignora o próprio membro (e o userId vinculado). */
    excludeMemberId: v.optional(v.id("members")),
  },
  returns: v.object({
    available: v.boolean(),
    reason: v.optional(v.union(v.literal("already_in_ct"), v.literal("limit_reached"))),
    message: v.optional(v.string()),
    existsInOtherCt: v.optional(v.boolean()),
  }),
  handler: async (ctx, args) => {
    const email = args.email.toLowerCase().trim();
    if (!email) return { available: true };

    let targetCtId = args.ctId;
    if (!targetCtId && args.token) {
      targetCtId = await getAuthAdminCTId(ctx, args.token);
    }
    if (!targetCtId) {
      throw new Error("CT não identificado para verificação.");
    }

    const excludeMember = args.excludeMemberId ? await ctx.db.get(args.excludeMemberId) : null;

    const memberInSameCt = await ctx.db
      .query("members")
      .withIndex("by_ct_email", (q) => q.eq("ctId", targetCtId).eq("email", email))
      .first();

    const usersWithEmail = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", email))
      .collect();

    const targetCtIdStr = String(targetCtId);
    const userInSameCt = usersWithEmail.find((u) => u.ctId && String(u.ctId) === targetCtIdStr);

    const memberConflict =
      memberInSameCt && (!excludeMember || memberInSameCt._id !== excludeMember._id);

    const userConflict =
      userInSameCt && (!excludeMember || excludeMember.userId !== userInSameCt._id);

    if (memberConflict || userConflict) {
      return {
        available: false,
        reason: "already_in_ct" as const,
        message: "Este e-mail já está vinculado a uma conta nesta academia.",
      };
    }

    if (usersWithEmail.length === 0) {
      return { available: true };
    }

    const distinctCts = new Set(
      usersWithEmail
        .map((u) => (u.ctId ? String(u.ctId) : undefined))
        .filter((id): id is string => id !== undefined),
    );

    if (distinctCts.size >= 2) {
      return {
        available: false,
        reason: "limit_reached" as const,
        message: "Este e-mail já atingiu o limite de 2 academias cadastradas no sistema.",
      };
    }

    return { available: true, existsInOtherCt: true };
  },
});

const memberFieldsValidator = {
  name: v.string(),
  email: v.optional(v.string()),
  cpf: v.optional(v.string()),
  phone: v.optional(v.string()),
  birthDate: v.optional(v.string()),
  guardianName: v.optional(v.string()),
  guardianCpf: v.optional(v.string()),
  guardianPhone: v.optional(v.string()),
  roles: memberRolesValidator,
  categoryId: v.optional(v.id("categories")),
  planId: v.optional(v.id("plans")),
  monthlyAmount: v.optional(v.number()),
  discountAmount: v.optional(v.number()),
  finalAmount: v.optional(v.number()),
  specialty: v.optional(v.string()),
  bio: v.optional(v.string()),
  instagram: v.optional(v.string()),
  imageStorageId: v.optional(v.union(v.id("_storage"), v.null())),
  instructorStatus: v.optional(
    v.union(v.literal("pending"), v.literal("active"), v.literal("inactive")),
  ),
  studentStatus: v.optional(
    v.union(v.literal("active"), v.literal("paused"), v.literal("inactive")),
  ),
  notes: v.optional(v.string()),
  modalities: v.optional(v.array(v.string())),
};

export const createMember = mutation({
  args: {
    token: v.string(),
    password: v.optional(v.string()),
    ...memberFieldsValidator,
  },
  returns: v.id("members"),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const email = args.email?.toLowerCase().trim();
    const now = Date.now();

    if (email) {
      const existing = await getMemberByCtEmail(ctx, ctId, email);
      if (existing) {
        throw new Error("Este e-mail já está cadastrado nesta academia.");
      }
    }

    if (args.roles.length === 0) {
      throw new Error("Selecione ao menos um papel para o membro.");
    }

    let userId: Id<"users"> | undefined;
    if (email && args.password) {
      userId = await ctx.db.insert("users", {
        name: args.name.trim(),
        email,
        password: await hashPassword(args.password),
        ctId,
        role: memberRoleToUserRole(args.roles as MemberRole[]),
        isVerified: true,
        createdAt: now,
      });
    }

    const studentDefaults = hasMemberRole(args.roles as MemberRole[], "student")
      ? defaultStudentFinancialFields()
      : {
          monthlyAmount: undefined,
          discountAmount: undefined,
          finalAmount: undefined,
          studentStatus: undefined,
          paymentStatus: undefined,
        };

    const instructorStatus = hasMemberRole(args.roles as MemberRole[], "instructor")
      ? (args.instructorStatus ?? "active")
      : undefined;

    return await ctx.db.insert("members", {
      ctId,
      userId,
      name: args.name.trim(),
      email: email || undefined,
      cpf: args.cpf?.trim() || undefined,
      phone: args.phone?.trim() || undefined,
      birthDate: args.birthDate?.trim() || undefined,
      guardianName: args.guardianName?.trim() || undefined,
      guardianCpf: args.guardianCpf?.trim() || undefined,
      guardianPhone: args.guardianPhone?.trim() || undefined,
      roles: args.roles,
      categoryId: args.categoryId,
      planId: args.planId,
      monthlyAmount: args.monthlyAmount ?? studentDefaults.monthlyAmount,
      discountAmount: args.discountAmount ?? studentDefaults.discountAmount,
      finalAmount: args.finalAmount ?? studentDefaults.finalAmount,
      studentStatus: args.studentStatus ?? studentDefaults.studentStatus,
      paymentStatus: studentDefaults.paymentStatus,
      specialty: args.specialty?.trim() || undefined,
      bio: args.bio?.trim() || undefined,
      instagram: args.instagram?.trim() || undefined,
      imageStorageId: args.imageStorageId,
      instructorStatus,
      showOnLanding: false,
      notes: args.notes?.trim() || undefined,
      modalities: args.modalities,
      createdAt: now,
      updatedAt: now,
    });
  },
});

export const updateMember = mutation({
  args: {
    token: v.string(),
    id: v.id("members"),
    ...memberFieldsValidator,
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.id);
    if (!member || member.ctId !== ctId) {
      throw new Error("Membro não encontrado.");
    }

    const email = args.email?.toLowerCase().trim();
    if (email) {
      const existing = await getMemberByCtEmail(ctx, ctId, email);
      if (existing && existing._id !== args.id) {
        throw new Error("Este e-mail já está cadastrado nesta academia.");
      }
    }

    await ctx.db.patch(args.id, {
      name: args.name.trim(),
      email: email || undefined,
      cpf: args.cpf?.trim() || undefined,
      phone: args.phone?.trim() || undefined,
      birthDate: args.birthDate?.trim() || undefined,
      guardianName: args.guardianName?.trim() || undefined,
      guardianCpf: args.guardianCpf?.trim() || undefined,
      guardianPhone: args.guardianPhone?.trim() || undefined,
      roles: args.roles,
      categoryId: args.categoryId,
      planId: args.planId,
      monthlyAmount: args.monthlyAmount,
      discountAmount: args.discountAmount,
      finalAmount: args.finalAmount,
      studentStatus: args.studentStatus,
      specialty: args.specialty?.trim() || undefined,
      bio: args.bio?.trim() || undefined,
      instagram: args.instagram?.trim() || undefined,
      imageStorageId: args.imageStorageId,
      instructorStatus: args.instructorStatus,
      notes: args.notes?.trim() || undefined,
      modalities: args.modalities,
      updatedAt: Date.now(),
    });

    if (member.userId && args.name) {
      await ctx.db.patch(member.userId, { name: args.name.trim() });
    }

    return { success: true };
  },
});

export const addRole = mutation({
  args: {
    token: v.string(),
    id: v.id("members"),
    role: memberRoleValidator,
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.id);
    if (!member || member.ctId !== ctId) {
      throw new Error("Membro não encontrado.");
    }

    const roles = mergeRoles(member.roles, args.role);
    const patch: Partial<Doc<"members">> = {
      roles,
      updatedAt: Date.now(),
    };

    if (args.role === "student" && !hasMemberRole(member.roles, "student")) {
      Object.assign(patch, defaultStudentFinancialFields());
    }
    if (args.role === "instructor" && !hasMemberRole(member.roles, "instructor")) {
      patch.instructorStatus = "pending";
      patch.showOnLanding = false;
    }

    await ctx.db.patch(args.id, patch);

    if (args.role === "admin" && member.userId) {
      await ctx.db.patch(member.userId, { role: "admin" });
    }

    const updated = await ctx.db.get(args.id);
    if (updated && args.role === "admin") {
      await clearAdminInstructorBilling(ctx, args.id);
    }

    return { success: true };
  },
});

export const removeRole = mutation({
  args: {
    token: v.string(),
    id: v.id("members"),
    role: memberRoleValidator,
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.id);
    if (!member || member.ctId !== ctId) {
      throw new Error("Membro não encontrado.");
    }

    const roles = member.roles.filter((r) => r !== args.role);
    if (roles.length === 0) {
      throw new Error("O membro precisa ter ao menos um papel.");
    }

    await ctx.db.patch(args.id, { roles, updatedAt: Date.now() });

    if (args.role === "admin" && member.userId) {
      await ctx.db.patch(member.userId, {
        role: memberRoleToUserRole(roles as MemberRole[]),
      });
    }

    return { success: true };
  },
});

export const approveInstructor = mutation({
  args: { token: v.string(), id: v.id("members") },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.id);
    if (!member || member.ctId !== ctId || !hasMemberRole(member.roles, "instructor")) {
      throw new Error("Instrutor não encontrado.");
    }
    await ctx.db.patch(args.id, {
      instructorStatus: "active",
      updatedAt: Date.now(),
    });
    await ensureInstructorBilling(ctx, args.id);
    return { success: true };
  },
});

export const rejectInstructor = mutation({
  args: { token: v.string(), id: v.id("members") },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.id);
    if (!member || member.ctId !== ctId || !hasMemberRole(member.roles, "instructor")) {
      throw new Error("Instrutor não encontrado.");
    }
    await ctx.db.patch(args.id, {
      instructorStatus: "inactive",
      showOnLanding: false,
      updatedAt: Date.now(),
    });
    return { success: true };
  },
});

async function unassignInstructorFromCategories(
  ctx: MutationCtx,
  instructorMemberId: Id<"members">,
) {
  const categories = await ctx.db
    .query("categories")
    .withIndex("by_instructor_member", (q) => q.eq("instructorMemberId", instructorMemberId))
    .collect();
  for (const category of categories) {
    await ctx.db.patch(category._id, {
      instructorId: undefined,
      instructorMemberId: undefined,
      teacher: undefined,
    });
  }
}

async function invalidateUserSessions(ctx: MutationCtx, userId: Id<"users">) {
  const sessions = await ctx.db
    .query("sessions")
    .withIndex("by_user", (q) => q.eq("userId", userId))
    .collect();
  for (const session of sessions) {
    await ctx.db.delete(session._id);
  }
}

async function deleteInstructorUserAccount(ctx: MutationCtx, userId: Id<"users">) {
  await invalidateUserSessions(ctx, userId);

  const notifications = await ctx.db
    .query("notifications")
    .withIndex("by_user", (q) => q.eq("userId", userId))
    .collect();
  for (const notification of notifications) {
    await ctx.db.delete(notification._id);
  }

  await ctx.db.delete(userId);
}

export const deleteInstructor = mutation({
  args: { token: v.string(), id: v.id("members") },
  returns: v.object({
    success: v.boolean(),
    outcome: v.union(v.literal("deleted"), v.literal("role_removed")),
  }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.id);
    if (!member || member.ctId !== ctId || !hasMemberRole(member.roles, "instructor")) {
      throw new Error("Instrutor não encontrado.");
    }

    await unassignInstructorFromCategories(ctx, member._id);

    const roles = member.roles.filter((r) => r !== "instructor") as MemberRole[];

    if (roles.length === 0) {
      if (member.userId) {
        await deleteInstructorUserAccount(ctx, member.userId);
      }
      await ctx.db.delete(member._id);
      return { success: true, outcome: "deleted" as const };
    }

    await ctx.db.patch(args.id, {
      roles,
      instructorStatus: undefined,
      specialty: undefined,
      showOnLanding: undefined,
      landingOrder: undefined,
      updatedAt: Date.now(),
    });

    if (member.userId) {
      await ctx.db.patch(member.userId, { role: memberRoleToUserRole(roles) });
      await invalidateUserSessions(ctx, member.userId);
    }

    return { success: true, outcome: "role_removed" as const };
  },
});

export const updateInstructorStatus = mutation({
  args: {
    token: v.string(),
    id: v.id("members"),
    status: v.union(v.literal("active"), v.literal("inactive"), v.literal("pending")),
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.id);
    if (!member || member.ctId !== ctId || !hasMemberRole(member.roles, "instructor")) {
      throw new Error("Instrutor não encontrado.");
    }
    const patch: Partial<Doc<"members">> = {
      instructorStatus: args.status,
      updatedAt: Date.now(),
    };
    if (args.status !== "active") {
      patch.showOnLanding = false;
    }
    await ctx.db.patch(args.id, patch);
    return { success: true };
  },
});

export const setShowOnLanding = mutation({
  args: {
    token: v.string(),
    id: v.id("members"),
    showOnLanding: v.boolean(),
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.id);
    if (!member || member.ctId !== ctId || !hasMemberRole(member.roles, "instructor")) {
      throw new Error("Instrutor não encontrado.");
    }
    if (args.showOnLanding && member.instructorStatus !== "active") {
      throw new Error("Só é possível exibir no site instrutores com status ativo.");
    }
    await ctx.db.patch(args.id, {
      showOnLanding: args.showOnLanding,
      updatedAt: Date.now(),
    });
    return { success: true };
  },
});

export const deleteMember = mutation({
  args: { token: v.string(), id: v.id("members") },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.id);
    if (!member || member.ctId !== ctId) {
      throw new Error("Membro não encontrado.");
    }
    await ctx.db.delete(args.id);
    return { success: true };
  },
});

export const listForExport = query({
  args: {
    token: v.string(),
    roleFilter: v.optional(memberRoleValidator),
  },
  returns: v.array(v.any()),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    let members = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    if (args.roleFilter) {
      members = members.filter((m) => memberMatchesRoleFilter(m, args.roleFilter));
    }

    return members.map((m) => ({
      name: m.name,
      email: m.email,
      phone: m.phone,
    }));
  },
});

export const listActiveInstructors = query({
  args: { token: v.string() },
  returns: v.array(v.any()),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const members = await ctx.db
      .query("members")
      .withIndex("by_ct_instructor_status", (q) =>
        q.eq("ctId", ctId).eq("instructorStatus", "active"),
      )
      .collect();
    return members
      .filter((m) => hasMemberRole(m.roles, "instructor"))
      .map((m) => ({
        _id: m._id,
        name: m.name,
        specialty: m.specialty,
        showOnLanding: m.showOnLanding === true,
      }));
  },
});

export const listMyCategories = query({
  args: { token: v.optional(v.string()) },
  returns: v.array(v.any()),
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const user = await getUserId(ctx, args.token);
    const member = await requireActiveInstructorMember(ctx, user);
    const categories = await ctx.db
      .query("categories")
      .withIndex("by_instructor_member", (q) => q.eq("instructorMemberId", member._id))
      .collect();
    return categories.filter((c) => c.active);
  },
});

export const updateMyProfile = mutation({
  args: {
    token: v.string(),
    name: v.optional(v.string()),
    phone: v.optional(v.string()),
    cpf: v.optional(v.string()),
    birthDate: v.optional(v.string()),
    specialty: v.optional(v.string()),
    bio: v.optional(v.string()),
    instagram: v.optional(v.string()),
    imageStorageId: v.optional(v.union(v.id("_storage"), v.null())),
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const member = await resolveAuthMember(ctx, user);

    if (!member) {
      if (user.role === "admin") {
        const userUpdates: Partial<Doc<"users">> = {};
        if (args.name !== undefined) userUpdates.name = args.name.trim();
        if (args.phone !== undefined) userUpdates.phone = args.phone.trim() || undefined;
        if (args.cpf !== undefined) userUpdates.cpf = args.cpf.trim() || undefined;
        if (args.birthDate !== undefined) userUpdates.birthDate = args.birthDate.trim() || undefined;
        if (args.imageStorageId !== undefined) userUpdates.avatarUrl = args.imageStorageId || undefined;

        if (Object.keys(userUpdates).length > 0) {
          await ctx.db.patch(user._id, userUpdates);
        }

        if (user.ctId) {
          const ctUpdates: Partial<Doc<"cts">> = {};
          if (args.name !== undefined) ctUpdates.ownerName = args.name.trim();
          if (args.phone !== undefined) ctUpdates.phone = args.phone.trim() || undefined;
          if (args.instagram !== undefined) ctUpdates.instagram = args.instagram.trim() || undefined;

          if (Object.keys(ctUpdates).length > 0) {
            await ctx.db.patch(user.ctId, ctUpdates);
          }
        }

        return { success: true };
      }
      throw new Error("Registro de membro não encontrado para esta conta.");
    }

    const updates: Partial<Doc<"members">> = { updatedAt: Date.now() };
    if (args.name !== undefined) updates.name = args.name.trim();
    if (args.phone !== undefined) updates.phone = args.phone.trim() || undefined;
    if (args.cpf !== undefined) updates.cpf = args.cpf.trim() || undefined;
    if (args.birthDate !== undefined) updates.birthDate = args.birthDate.trim() || undefined;
    if (args.specialty !== undefined) updates.specialty = args.specialty.trim() || undefined;
    if (args.bio !== undefined) updates.bio = args.bio.trim() || undefined;
    if (args.instagram !== undefined) updates.instagram = args.instagram.trim() || undefined;
    if (args.imageStorageId !== undefined) updates.imageStorageId = args.imageStorageId;

    await ctx.db.patch(member._id, updates);

    const userUpdates: Partial<Doc<"users">> = {};
    if (args.name !== undefined) userUpdates.name = args.name.trim();
    if (args.phone !== undefined) userUpdates.phone = args.phone.trim() || undefined;
    if (args.cpf !== undefined) userUpdates.cpf = args.cpf.trim() || undefined;
    if (args.birthDate !== undefined) userUpdates.birthDate = args.birthDate.trim() || undefined;
    if (args.imageStorageId !== undefined) {
      userUpdates.avatarUrl = args.imageStorageId || undefined;
    }
    if (Object.keys(userUpdates).length > 0) {
      await ctx.db.patch(user._id, userUpdates);
    }

    return { success: true };
  },
});

// --- Admin management (from ctAdmins) ---

export const listAdmins = query({
  args: { token: v.string() },
  returns: v.object({
    admins: v.array(v.any()),
    pendingInvitations: v.array(v.any()),
  }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const members = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    const adminMembers = members
      .filter((m) => hasMemberRole(m.roles, "admin"))
      .sort((a, b) => b.createdAt - a.createdAt);

    const seenUserIds = new Set<string>();
    const admins: any[] = [];

    for (const m of adminMembers) {
      if (m.userId) {
        seenUserIds.add(m.userId);
      }
      const user = m.userId ? await ctx.db.get(m.userId) : null;
      admins.push({
        memberId: m._id,
        user: user ? sanitizeUser(user) : null,
        name: m.name,
        email: m.email,
        roles: m.roles,
        createdAt: m.createdAt,
      });
    }

    const adminUsers = await ctx.db
      .query("users")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .filter((q) => q.eq(q.field("role"), "admin"))
      .collect();

    for (const u of adminUsers) {
      if (seenUserIds.has(u._id)) continue;
      admins.push({
        memberId: u._id,
        user: sanitizeUser(u),
        name: u.name,
        email: u.email,
        roles: ["admin"],
        createdAt: u.createdAt,
      });
    }

    const invitations = await ctx.db
      .query("invitations")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    const pendingInvitations = invitations
      .filter((inv) => inv.role === "admin" && inv.status === "pending")
      .sort((a, b) => b.createdAt - a.createdAt)
      .map(({ token: inviteToken, ...rest }) => ({
        ...rest,
        inviteToken,
      }));

    return { admins, pendingInvitations };
  },
});

export const listPromotableMembers = query({
  args: { token: v.string() },
  returns: v.array(v.any()),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const members = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    return members
      .filter((m) => !hasMemberRole(m.roles, "admin") && m.userId)
      .map((m) => ({
        _id: m._id,
        userId: m.userId,
        name: m.name,
        email: m.email,
        roles: m.roles,
        createdAt: m.createdAt,
      }))
      .sort((a, b) => b.createdAt - a.createdAt);
  },
});

export const promoteAdmin = mutation({
  args: { token: v.string(), memberId: v.id("members") },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.memberId);
    if (!member || member.ctId !== ctId || !member.userId) {
      throw new Error("Membro não encontrado ou sem conta de login.");
    }

    await ctx.db.patch(args.memberId, {
      roles: mergeRoles(member.roles, "admin"),
      updatedAt: Date.now(),
    });
    await ctx.db.patch(member.userId, { role: "admin" });

    await clearAdminInstructorBilling(ctx, args.memberId);

    return { success: true };
  },
});

export const removeAdmin = mutation({
  args: { token: v.string(), memberId: v.id("members") },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.memberId);
    if (!member || member.ctId !== ctId || !hasMemberRole(member.roles, "admin")) {
      throw new Error("Administrador não encontrado.");
    }

    const adminCount = (
      await ctx.db
        .query("members")
        .withIndex("by_ct", (q) => q.eq("ctId", ctId))
        .collect()
    ).filter((m) => hasMemberRole(m.roles, "admin")).length;

    if (adminCount <= 1) {
      throw new Error("Não é possível remover o último administrador da academia.");
    }

    const roles = member.roles.filter((r) => r !== "admin") as MemberRole[];
    if (roles.length === 0) {
      throw new Error("Não é possível remover o único papel deste membro.");
    }

    await ctx.db.patch(args.memberId, { roles, updatedAt: Date.now() });

    if (member.userId) {
      await ctx.db.patch(member.userId, { role: memberRoleToUserRole(roles) });
      const sessions = await ctx.db
        .query("sessions")
        .withIndex("by_user", (q) => q.eq("userId", member.userId!))
        .collect();
      for (const session of sessions) {
        await ctx.db.delete(session._id);
      }
    }

    return { success: true };
  },
});

export const inviteAdmin = mutation({
  args: {
    token: v.string(),
    email: v.string(),
    phone: v.optional(v.string()),
  },
  returns: v.object({ invitationId: v.id("invitations") }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const email = args.email.toLowerCase().trim();
    const now = Date.now();

    const existingMember = await getMemberByCtEmail(ctx, ctId, email);
    if (existingMember?.roles.includes("admin")) {
      throw new Error("Este e-mail já é administrador desta academia.");
    }

    const inviteToken = generateSecureToken();
    const invitationId = await ctx.db.insert("invitations", {
      email,
      phone: args.phone?.trim() || undefined,
      token: inviteToken,
      role: "admin",
      ctId,
      status: "pending",
      expiresAt: now + INVITE_TTL_MS,
      createdAt: now,
    });

    await ctx.scheduler.runAfter(0, internal.invitations.sendInviteAction, {
      email,
      token: inviteToken,
    });

    return { invitationId };
  },
});

export const resetMemberPassword = mutation({
  args: {
    token: v.string(),
    memberId: v.id("members"),
  },
  returns: v.object({ success: v.literal(true) }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.memberId);

    if (!member || member.ctId !== ctId) {
      throw new Error("Membro não encontrado.");
    }

    if (!member.userId || !member.email) {
      throw new Error("Este membro não possui conta de login vinculada.");
    }

    const user = await ctx.db.get(member.userId);
    if (!user) {
      throw new Error("Usuário não encontrado.");
    }

    const hashedPassword = await hashPassword(DEFAULT_STUDENT_PASSWORD);
    await ctx.db.patch(member.userId, {
      password: hashedPassword,
      mustChangePassword: true,
      failedLoginAttempts: 0,
      lockUntil: undefined,
    });

    const sessions = await ctx.db
      .query("sessions")
      .withIndex("by_user", (q) => q.eq("userId", member.userId!))
      .collect();
    for (const session of sessions) {
      await ctx.db.delete(session._id);
    }

    const adminUser = await getUserId(ctx, args.token);
    await ctx.db.insert("auditLogs", {
      action: "MEMBER_PASSWORD_RESET",
      details: `Senha redefinida para ${member.name} (${member.email}).`,
      userId: adminUser._id,
      createdAt: Date.now(),
    });

    return { success: true as const };
  },
});

export const resetAllStudentsPasswords = mutation({
  args: {
    token: v.string(),
  },
  returns: v.object({ success: v.literal(true), count: v.number() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const members = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    const students = members.filter(
      (m) => hasMemberRole(m.roles, "student") && m.userId && m.email
    );

    const hashedPassword = await hashPassword(DEFAULT_STUDENT_PASSWORD);
    let count = 0;

    for (const student of students) {
      const user = await ctx.db.get(student.userId!);
      if (!user) continue;

      await ctx.db.patch(student.userId!, {
        password: hashedPassword,
        mustChangePassword: true,
        failedLoginAttempts: 0,
        lockUntil: undefined,
      });

      const sessions = await ctx.db
        .query("sessions")
        .withIndex("by_user", (q) => q.eq("userId", student.userId!))
        .collect();
      for (const session of sessions) {
        await ctx.db.delete(session._id);
      }
      count++;
    }

    const adminUser = await getUserId(ctx, args.token);
    await ctx.db.insert("auditLogs", {
      action: "ALL_STUDENTS_PASSWORD_RESET",
      details: `Senha de todos os alunos (${count}) redefinida pelo administrador.`,
      userId: adminUser._id,
      createdAt: Date.now(),
    });

    return { success: true as const, count };
  },
});


export const registerFromDomain = mutation({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    name: v.string(),
    email: v.string(),
    phone: v.optional(v.string()),
    specialty: v.optional(v.string()),
    bio: v.optional(v.string()),
    instagram: v.optional(v.string()),
    imageStorageId: v.optional(v.id("_storage")),
  },
  returns: v.object({
    instructorId: v.id("members"),
    memberId: v.id("members"),
    userId: v.id("users"),
  }),
  handler: async (ctx, args) => {
    const ct = await resolveCtByDomain(ctx, args.subdomain, args.isCustom);
    if (!ct) throw new Error("Academia não encontrada.");
    const email = args.email.toLowerCase().trim();
    const existing = await getMemberByCtEmail(ctx, ct._id, email);
    if (existing) throw new Error("Este e-mail já está cadastrado nesta academia.");

    const now = Date.now();
    const userId = await ctx.db.insert("users", {
      name: args.name.trim(),
      email,
      ctId: ct._id,
      role: "instructor",
      isVerified: true,
      createdAt: now,
    });

    const instructorId = await ctx.db.insert("members", {
      ctId: ct._id,
      userId,
      name: args.name.trim(),
      email,
      phone: args.phone?.trim() || undefined,
      specialty: args.specialty?.trim() || undefined,
      bio: args.bio?.trim() || undefined,
      instagram: args.instagram?.trim() || undefined,
      imageStorageId: args.imageStorageId,
      roles: ["instructor"],
      instructorStatus: "pending",
      showOnLanding: false,
      createdAt: now,
      updatedAt: now,
    });
    return { instructorId, memberId: instructorId, userId };
  },
});

export const generatePublicUploadUrl = mutation({
  args: { subdomain: v.string(), isCustom: v.optional(v.boolean()) },
  returns: v.string(),
  handler: async (ctx, args) => {
    const ct = await resolveCtByDomain(ctx, args.subdomain, args.isCustom);
    if (!ct) throw new Error("Academia não encontrada.");
    await assertRateLimit(ctx, `public-upload:member:${ct._id}`, {
      maxPerWindow: 20,
      message: "Limite de uploads atingido. Tente novamente em alguns minutos.",
    });
    return await ctx.storage.generateUploadUrl();
  },
});

export const createInstructor = mutation({
  args: {
    token: v.string(),
    password: v.optional(v.string()),
    planId: v.optional(v.id("plans")),
    dueDay: v.optional(v.number()),
    ...instructorFieldsValidator,
  },
  returns: v.id("members"),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const email = args.email?.toLowerCase().trim();
    if (email) {
      const existing = await getMemberByCtEmail(ctx, ctId, email);
      if (existing) throw new Error("Este e-mail já está cadastrado nesta academia.");
    }
    const now = Date.now();
    let userId: Id<"users"> | undefined;
    if (email && args.password) {
      userId = await ctx.db.insert("users", {
        name: args.name.trim(),
        email,
        password: await hashPassword(args.password),
        ctId,
        role: "instructor",
        isVerified: true,
        createdAt: now,
      });
    }
    const memberId = await ctx.db.insert("members", {
      ctId,
      userId,
      name: args.name.trim(),
      email: email || undefined,
      phone: args.phone?.trim() || undefined,
      specialty: args.specialty?.trim() || undefined,
      bio: args.bio?.trim() || undefined,
      instagram: args.instagram?.trim() || undefined,
      imageStorageId: args.imageStorageId,
      roles: ["instructor"],
      instructorStatus: "active",
      showOnLanding: false,
      createdAt: now,
      updatedAt: now,
    });

    const resolvedPlanId = args.planId ?? (await getDefaultMonthlyPlanForCt(ctx, ctId))?._id;
    if (!resolvedPlanId) {
      throw new Error(
        "Nenhum plano mensal configurado. Crie um plano antes de cadastrar instrutores.",
      );
    }
    await ensureInstructorBilling(ctx, memberId, resolvedPlanId, { dueDay: args.dueDay });

    return memberId;
  },
});

export const updateInstructor = mutation({
  args: { token: v.string(), id: v.id("members"), ...instructorFieldsValidator },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const member = await ctx.db.get(args.id);
    if (!member || member.ctId !== ctId || !hasMemberRole(member.roles, "instructor")) {
      throw new Error("Instrutor não encontrado.");
    }
    const email = args.email?.toLowerCase().trim();
    if (email) {
      const existing = await getMemberByCtEmail(ctx, ctId, email);
      if (existing && existing._id !== args.id) {
        throw new Error("Este e-mail já está cadastrado nesta academia.");
      }
    }
    await ctx.db.patch(args.id, {
      name: args.name.trim(),
      email: email || undefined,
      phone: args.phone?.trim() || undefined,
      specialty: args.specialty?.trim() || undefined,
      bio: args.bio?.trim() || undefined,
      instagram: args.instagram?.trim() || undefined,
      imageStorageId: args.imageStorageId,
      updatedAt: Date.now(),
    });
    if (member.userId && args.name) {
      await ctx.db.patch(member.userId, { name: args.name.trim() });
    }
    return { success: true };
  },
});

export const listAllActiveStudents = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const [activeMembers, pausedMembers] = await Promise.all([
      ctx.db
        .query("members")
        .withIndex("by_ct_student_status", (q) =>
          q.eq("ctId", ctId).eq("studentStatus", "active"),
        )
        .collect(),
      ctx.db
        .query("members")
        .withIndex("by_ct_student_status", (q) =>
          q.eq("ctId", ctId).eq("studentStatus", "paused"),
        )
        .collect(),
    ]);

    const combined = [...activeMembers, ...pausedMembers];
    const uniqueMembers = Array.from(
      new Map(combined.map((m) => [m._id, m])).values(),
    );

    const students = uniqueMembers.filter((m) =>
      hasMemberRole(m.roles, "student"),
    );

    const enriched = await Promise.all(
      students.map(async (m) => {
        let avatarUrl: string | null = null;
        if (m.imageStorageId) {
          avatarUrl = (await resolveStorageRefUrl(ctx, m.imageStorageId)) ?? null;
        } else if (m.userId) {
          const user = await ctx.db.get(m.userId);
          if (user?.avatarUrl) {
            avatarUrl = (await resolveStorageRefUrl(ctx, user.avatarUrl)) ?? null;
          }
        }
        return {
          _id: m._id,
          name: m.name,
          email: m.email,
          phone: m.phone,
          avatarUrl,
        };
      }),
    );

    return enriched.sort((a, b) => a.name.localeCompare(b.name, "pt-BR"));
  },
});

export const listActiveByCT = listActiveInstructors;
export const updateStatus = updateInstructorStatus;
export const getStudentById = getById;

// Operações de aluno (implementação em students.ts).
export {
  applyCouponToStudent,
  approveCashPayment,
  approvePartnership,
  bulkCreateStudents,
  convertToPartnership,
  createStudent,
  deleteStudent,
  ensureMonthlyPayments,
  generateNextMonthlyPayments,
  generatePublicStudentUploadUrl,
  generatePublicStudentUploadUrlByInviteToken,
  getCTDataByDomain,
  getDashboardStats,
  getLateStats,
  getSidebarFinanceSummary,
  listByCategory,
  listLateWithPayments,
  listPendingWithPayments,
  registerFromDomain as registerStudentFromDomain,
  registerFromInvite,
  rejectPartnership,
  updateDailySessionDates,
  updateMyFaceID,
  updatePaymentStatus,
  updateStudent,
  updateStudentAvatarByStudentId,
  removeStudentAvatarByStudentId,
  updateStudentStatus,
} from "./students";
