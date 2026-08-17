import { v } from "convex/values";
import {
  mutation,
  query,
  internalMutation,
  action,
  internalQuery,
  type QueryCtx,
} from "./_generated/server";
import { getAuthCTId, getAuthAdminCTId } from "./utils";
import { internal } from "./_generated/api";
import type { Doc, Id } from "./_generated/dataModel";
import {
  applyModalityRenamesAndRemovals,
  modalitiesArraysEqual,
  rebuildCategoryDisplayName,
} from "./lib/categoryDisplayName";
import {
  buildDefaultCatchAllPayload,
  dedupeModalityNames,
  isDefaultCatchAllCategory,
} from "./lib/defaultCatchAllCategory";
import { hasMemberRole, optionalLegacyInstructorIdValidator } from "./lib/memberTypes";
import { onEnrollmentActivated, onEnrollmentDeactivated } from "./lib/enrollmentCounts";

const categoryStatValidator = v.object({
  categoryId: v.id("categories"),
  categoryName: v.string(),
  monthlyAmount: v.optional(v.number()),
  schedule: v.optional(v.string()),
  time: v.optional(v.string()),
  startTime: v.optional(v.string()),
  endTime: v.optional(v.string()),
  days: v.optional(v.array(v.number())),
  modalities: v.optional(v.array(v.string())),
  targetAudience: v.optional(v.array(v.string())),
  gender: v.optional(v.array(v.string())),
  target: v.optional(v.string()),
  iconType: v.optional(v.string()),
  instructorId: optionalLegacyInstructorIdValidator,
  instructorMemberId: v.optional(v.id("members")),
  teacher: v.optional(v.string()),
  isDefaultCatchAll: v.boolean(),
  active: v.boolean(),
  studentCount: v.number(),
  paidStudents: v.number(),
  lateStudents: v.number(),
  pendingStudents: v.number(),
  expectedRevenue: v.number(),
  receivedRevenue: v.number(),
  lateRevenue: v.number(),
  pendingRevenue: v.number(),
});

function buildCategoryStatFromMembers(cat: Doc<"categories">, catStudents: Doc<"members">[]) {
  const paidStudents = catStudents.filter((s) => s.paymentStatus === "paid");
  const lateStudents = catStudents.filter((s) => s.paymentStatus === "late");
  const pendingStudents = catStudents.filter((s) => s.paymentStatus === "pending");

  const expectedRevenue = catStudents.reduce((acc, s) => acc + (s.finalAmount ?? 0), 0);
  const receivedRevenue = paidStudents.reduce((acc, s) => acc + (s.finalAmount ?? 0), 0);
  const lateRevenue = lateStudents.reduce((acc, s) => acc + (s.finalAmount ?? 0), 0);
  const pendingRevenue = pendingStudents.reduce((acc, s) => acc + (s.finalAmount ?? 0), 0);

  return {
    categoryId: cat._id,
    categoryName: cat.name,
    monthlyAmount: cat.monthlyAmount,
    schedule: cat.schedule,
    time: cat.time,
    startTime: cat.startTime,
    endTime: cat.endTime,
    days: cat.days,
    modalities: cat.modalities,
    targetAudience: cat.targetAudience,
    gender: cat.gender,
    target: cat.target,
    iconType: cat.iconType,
    instructorId: cat.instructorId,
    instructorMemberId: cat.instructorMemberId,
    teacher: cat.teacher,
    isDefaultCatchAll: cat.isDefaultCatchAll === true,
    active: cat.active,
    studentCount: catStudents.length,
    paidStudents: paidStudents.length,
    lateStudents: lateStudents.length,
    pendingStudents: pendingStudents.length,
    expectedRevenue,
    receivedRevenue,
    lateRevenue,
    pendingRevenue,
  };
}

async function buildCategoryStat(ctx: QueryCtx, ctId: Id<"cts">, cat: Doc<"categories">) {
  const catStudents = await ctx.db
    .query("members")
    .withIndex("by_ct_category", (q) => q.eq("ctId", ctId).eq("categoryId", cat._id))
    .collect();

  return buildCategoryStatFromMembers(cat, catStudents);
}

export const createInternalCategory = internalMutation({
  args: {
    ctId: v.id("cts"),
    name: v.string(),
    description: v.optional(v.string()),
    monthlyAmount: v.number(),
    schedule: v.optional(v.string()),
    time: v.optional(v.string()),
    target: v.optional(v.string()),
    iconType: v.optional(v.string()),
    stripeProductId: v.optional(v.string()),
    stripePriceId: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    // Validação de duplicidade local
    const existing = await ctx.db
      .query("categories")
      .withIndex("by_ct_name", (q) => q.eq("ctId", args.ctId).eq("name", args.name))
      .first();

    if (existing) {
      console.warn(`[CategoriesDB] Plano com nome "${args.name}" já existe para este CT.`);
      throw new Error("Já existe um plano com este nome.");
    }

    return await ctx.db.insert("categories", {
      ...args,
      active: true,
      createdAt: Date.now(),
    });
  },
});

export const updateStripeInfo = internalMutation({
  args: {
    id: v.id("categories"),
    stripeProductId: v.string(),
    stripePriceId: v.string(),
  },
  handler: async (ctx, args) => {
    await ctx.db.patch(args.id, {
      stripeProductId: args.stripeProductId,
      stripePriceId: args.stripePriceId,
    });
  },
});

export const createCategory = mutation({
  args: {
    token: v.string(),
    name: v.string(),
    description: v.optional(v.string()),
    monthlyAmount: v.optional(v.number()),
    planId: v.optional(v.id("plans")),
    schedule: v.optional(v.string()),
    time: v.optional(v.string()),
    startTime: v.optional(v.string()),
    endTime: v.optional(v.string()),
    days: v.optional(v.array(v.number())),
    modalities: v.optional(v.array(v.string())),
    targetAudience: v.optional(v.array(v.string())),
    gender: v.optional(v.array(v.string())),
    target: v.optional(v.string()),
    level: v.optional(v.string()),
    maxStudents: v.optional(v.number()),
    iconType: v.optional(v.string()),
    instructorId: v.optional(v.id("members")),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const { token, instructorId, ...rest } = args;

    let teacher: string | undefined;
    if (instructorId) {
      const instructor = await ctx.db.get(instructorId);
      if (
        !instructor ||
        instructor.ctId !== ctId ||
        !hasMemberRole(instructor.roles, "instructor") ||
        instructor.instructorStatus !== "active"
      ) {
        throw new Error("Instrutor inválido para esta academia.");
      }
      teacher = instructor.name;
    }

    let monthlyAmount = rest.monthlyAmount;
    if (rest.planId && (monthlyAmount === undefined || monthlyAmount === 0)) {
      const plan = await ctx.db.get(rest.planId);
      if (plan && plan.ctId === ctId) {
        monthlyAmount = plan.amount;
      }
    }

    return await ctx.db.insert("categories", {
      ...rest,
      monthlyAmount,
      instructorId,
      instructorMemberId: instructorId,
      teacher,
      ctId,
      active: true,
      createdAt: Date.now(),
    });
  },
});

export const updateCategory = mutation({
  args: {
    token: v.string(),
    id: v.id("categories"),
    name: v.optional(v.string()),
    description: v.optional(v.string()),
    monthlyAmount: v.optional(v.number()),
    planId: v.optional(v.union(v.id("plans"), v.null())),
    schedule: v.optional(v.string()),
    time: v.optional(v.string()),
    startTime: v.optional(v.string()),
    endTime: v.optional(v.string()),
    days: v.optional(v.array(v.number())),
    modalities: v.optional(v.array(v.string())),
    targetAudience: v.optional(v.array(v.string())),
    gender: v.optional(v.array(v.string())),
    target: v.optional(v.string()),
    level: v.optional(v.string()),
    maxStudents: v.optional(v.number()),
    iconType: v.optional(v.string()),
    active: v.optional(v.boolean()),
    instructorId: v.optional(v.union(v.id("members"), v.null())),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Category not found or unauthorized");

    if (isDefaultCatchAllCategory(existing)) {
      throw new Error(
        'A turma padrão só pode ser atualizada pelo botão "Atualizar turma padrão" em Turmas.',
      );
    }

    const { id, token, instructorId, planId, ...rest } = args;
    const patch: Record<string, unknown> = { ...rest };

    if (planId !== undefined) {
      if (planId === null) {
        patch.planId = undefined;
      } else {
        const plan = await ctx.db.get(planId);
        if (!plan || plan.ctId !== ctId) {
          throw new Error("Plano inválido para esta academia.");
        }
        patch.planId = planId;
        if (args.monthlyAmount === undefined) {
          patch.monthlyAmount = plan.amount;
        }
      }
    }

    if (instructorId !== undefined) {
      if (instructorId === null) {
        patch.instructorId = undefined;
        patch.instructorMemberId = undefined;
        patch.teacher = undefined;
      } else {
        const instructor = await ctx.db.get(instructorId);
        if (
          !instructor ||
          instructor.ctId !== ctId ||
          !hasMemberRole(instructor.roles, "instructor") ||
          instructor.instructorStatus !== "active"
        ) {
          throw new Error("Instrutor inválido para esta academia.");
        }
        patch.instructorId = instructorId;
        patch.instructorMemberId = instructorId;
        patch.teacher = instructor.name;
      }
    }

    await ctx.db.patch(id, patch);

    if (
      instructorId !== undefined &&
      instructorId !== null &&
      instructorId !== existing.instructorId
    ) {
      const instructor = await ctx.db.get(instructorId);
      if (instructor?.userId) {
        await ctx.scheduler.runAfter(0, internal.notifications.notifyInstructorOfClassAssignment, {
          instructorUserId: instructor.userId,
          className: existing.name,
        });
      }
    }

    // Se o valor foi alterado, sincronizar os alunos
    if (args.monthlyAmount !== undefined && args.monthlyAmount !== existing.monthlyAmount) {
      await ctx.runMutation(internal.students.syncStudentsWithCategory, {
        categoryId: id,
        newAmount: args.monthlyAmount,
      });
    }
  },
});

export const deactivateCategory = mutation({
  args: { token: v.string(), id: v.id("categories") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Category not found or unauthorized");

    await ctx.db.patch(args.id, { active: false });
  },
});

export const deleteCategory = mutation({
  args: { token: v.string(), id: v.id("categories") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Category not found or unauthorized");

    if (isDefaultCatchAllCategory(existing)) {
      throw new Error(
        "A turma padrão não pode ser excluída. Desative-a ou remova o vínculo de alunos antes, se necessário.",
      );
    }

    // Check if there are students in this category
    const students = await ctx.db
      .query("members")
      .withIndex("by_category", (q) => q.eq("categoryId", args.id))
      .first();

    if (students) {
      throw new Error("Cannot delete category with students assigned to it.");
    }

    await ctx.db.delete(args.id);
  },
});

export const listByToken = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const categories = await ctx.db
      .query("categories")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ctId).eq("active", true))
      .collect();

    return await Promise.all(
      categories.map(async (cat) => {
        const { instructorPhotoUrl, teacher } = await resolveCategoryInstructor(ctx, cat);
        return {
          ...cat,
          teacher: teacher ?? cat.teacher,
          instructorPhotoUrl,
        };
      })
    );
  },
});

async function resolveCategoryInstructor(
  ctx: QueryCtx,
  cat: Doc<"categories">,
): Promise<{ instructorPhotoUrl: string | null; teacher: string | undefined }> {
  const instructorRef = cat.instructorMemberId ?? cat.instructorId;
  if (!instructorRef) {
    return { instructorPhotoUrl: null, teacher: cat.teacher };
  }

  const instructor = await ctx.db.get(instructorRef);
  if (!instructor || instructor.ctId !== cat.ctId) {
    return { instructorPhotoUrl: null, teacher: cat.teacher };
  }

  let instructorPhotoUrl: string | null = null;
  if (instructor.imageStorageId) {
    instructorPhotoUrl = await ctx.storage.getUrl(instructor.imageStorageId);
  }

  return {
    instructorPhotoUrl,
    teacher: cat.teacher ?? instructor.name,
  };
}

export const listActivePublic = query({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => {
    const categories = await ctx.db
      .query("categories")
      .withIndex("by_ct_active", (q) => q.eq("ctId", args.ctId).eq("active", true))
      .collect();

    const publicCategories = categories.filter((c) => !isDefaultCatchAllCategory(c));

    const activeEnrollments = await ctx.db
      .query("enrollments")
      .withIndex("by_ct_status", (q) => q.eq("ctId", args.ctId).eq("status", "active"))
      .collect();

    const enrolledCountByCategory = new Map<string, number>();
    for (const enrollment of activeEnrollments) {
      const key = enrollment.categoryId as string;
      enrolledCountByCategory.set(key, (enrolledCountByCategory.get(key) ?? 0) + 1);
    }

    const categoriesWithCount = await Promise.all(
      publicCategories.map(async (cat) => {
        const enrolledCount =
          cat.activeEnrollmentCount ?? enrolledCountByCategory.get(cat._id as string) ?? 0;

        const { instructorPhotoUrl, teacher } = await resolveCategoryInstructor(ctx, cat);

        return {
          ...cat,
          teacher,
          instructorPhotoUrl,
          enrolledCount,
        };
      }),
    );

    return categoriesWithCount;
  },
});

export const canEnrollInClasses = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return { allowed: false, reason: "not_authenticated" as const };

    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token!))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      return { allowed: false, reason: "session_expired" as const };
    }

    const student = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", session.userId))
      .first();

    if (!student) {
      return { allowed: false, reason: "student_not_found" as const };
    }

    const firstPaidPayment = await ctx.db
      .query("payments")
      .withIndex("by_student_status", (q) => q.eq("studentId", student._id).eq("status", "paid"))
      .first();

    if (!firstPaidPayment) {
      return { allowed: false, reason: "payment_required" as const };
    }

    return { allowed: true as const };
  },
});

export const enrollStudent = mutation({
  args: {
    token: v.string(),
    categoryId: v.id("categories"),
  },
  handler: async (ctx, args) => {
    // 1. Validar sessão e obter aluno
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      throw new Error("Sessão expirada ou inválida.");
    }

    const user = await ctx.db.get(session.userId);
    if (!user) throw new Error("Usuário não encontrado.");

    const student = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", user._id))
      .unique();

    if (!student) throw new Error("Registro de aluno não encontrado.");

    // Regra de negócio: só permite matrícula após o primeiro pagamento confirmado
    const firstPaidPayment = await ctx.db
      .query("payments")
      .withIndex("by_student_status", (q) => q.eq("studentId", student._id).eq("status", "paid"))
      .first();

    if (!firstPaidPayment) {
      throw new Error(
        "Para se matricular em uma turma, finalize o pagamento da primeira mensalidade.",
      );
    }

    // 2. Validar categoria e CT
    const category = await ctx.db.get(args.categoryId);
    if (!category || !category.active) {
      throw new Error("Turma não disponível.");
    }

    if (category.ctId !== student.ctId) {
      throw new Error("Turma pertence a outro Centro de Treinamento.");
    }

    // 3. Verificar duplicidade
    const existing = await ctx.db
      .query("enrollments")
      .withIndex("by_student_category", (q) =>
        q.eq("studentId", student._id).eq("categoryId", args.categoryId),
      )
      .filter((q) => q.eq(q.field("status"), "active"))
      .unique();

    if (existing) {
      throw new Error("Você já está matriculado nesta turma.");
    }

    // 4. Verificar limite de vagas
    if (category.maxStudents) {
      const enrollments = await ctx.db
        .query("enrollments")
        .withIndex("by_category_status", (q) => q.eq("categoryId", args.categoryId).eq("status", "active"))
        .collect();

      if (enrollments.length >= category.maxStudents) {
        throw new Error("Esta turma já atingiu o limite máximo de alunos.");
      }
    }

    // 5. Criar matrícula
    await ctx.db.insert("enrollments", {
      studentId: student._id,
      categoryId: args.categoryId,
      ctId: category.ctId,
      status: "active",
      createdAt: Date.now(),
    });

    await onEnrollmentActivated(ctx, args.categoryId);

    await ctx.scheduler.runAfter(0, internal.notifications.notifyInstructorOfClassEnrollment, {
      ctId: category.ctId,
      categoryId: args.categoryId,
      studentId: student._id,
      source: "self_enroll",
    });

    // 6. Atualizar a categoria principal do aluno se ele não tiver uma
    if (!student.categoryId) {
      await ctx.db.patch(student._id, {
        categoryId: args.categoryId,
        updatedAt: Date.now(),
      });
    }

    return { success: true };
  },
});

export const cancelEnrollment = mutation({
  args: {
    token: v.string(),
    enrollmentId: v.id("enrollments"),
  },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      throw new Error("Sessão expirada ou inválida.");
    }

    const enrollment = await ctx.db.get(args.enrollmentId);
    if (!enrollment) throw new Error("Matrícula não encontrada.");

    // Verificar se o aluno é dono da matrícula
    const student = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", session.userId))
      .unique();

    if (!student || enrollment.studentId !== student._id) {
      throw new Error("Não autorizado.");
    }

    await ctx.db.patch(args.enrollmentId, {
      status: "cancelled",
    });

    if (enrollment.status === "active") {
      await onEnrollmentDeactivated(ctx, enrollment.categoryId);
    }

    return { success: true };
  },
});

export const listMyEnrollments = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];

    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token!))
      .unique();

    if (!session || session.expiresAt < Date.now()) return [];

    const student = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", session.userId))
      .unique();

    if (!student) return [];

    const enrollments = await ctx.db
      .query("enrollments")
      .withIndex("by_student_status", (q) => q.eq("studentId", student._id).eq("status", "active"))
      .collect();

    return await Promise.all(
      enrollments.map(async (e) => {
        const category = await ctx.db.get(e.categoryId);
        if (!category) {
          return { ...e, category: null };
        }
        const { instructorPhotoUrl, teacher } = await resolveCategoryInstructor(ctx, category);
        return {
          ...e,
          category: {
            ...category,
            instructorPhotoUrl,
            teacher,
          },
        };
      }),
    );
  },
});

export const listByCT = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthCTId(ctx, args.token);
    return await ctx.db
      .query("categories")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();
  },
});

export const syncCategoriesWithModalityChanges = mutation({
  args: {
    token: v.string(),
    renames: v.array(v.object({ from: v.string(), to: v.string() })),
    removed: v.array(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const categories = await ctx.db
      .query("categories")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    let updatedCount = 0;

    for (const cat of categories) {
      const newModalities = applyModalityRenamesAndRemovals(
        cat.modalities,
        args.renames,
        args.removed,
      );
      const newName = rebuildCategoryDisplayName({
        modalities: newModalities,
        targetAudience: cat.targetAudience,
        gender: cat.gender,
      });

      const modalitiesChanged = !modalitiesArraysEqual(cat.modalities ?? [], newModalities);
      const nameChanged = cat.name !== newName;

      if (!modalitiesChanged && !nameChanged) continue;

      await ctx.db.patch(cat._id, {
        modalities: newModalities,
        name: newName,
      });
      updatedCount += 1;
    }

    return { updatedCount };
  },
});

export const listActiveByCT = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthCTId(ctx, args.token);
    return await ctx.db
      .query("categories")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ctId).eq("active", true))
      .collect();
  },
});

export const listActiveByCTPublic = query({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("categories")
      .withIndex("by_ct_active", (q) => q.eq("ctId", args.ctId).eq("active", true))
      .collect();
  },
});

function mapCategoryForPublicRegistration(cat: Doc<"categories">) {
  return {
    _id: cat._id,
    name: cat.name,
    schedule: cat.schedule,
    time: cat.time,
    startTime: cat.startTime,
    endTime: cat.endTime,
    days: cat.days,
    modalities: cat.modalities,
    targetAudience: cat.targetAudience,
    gender: cat.gender,
    target: cat.target,
    iconType: cat.iconType,
    isDefaultCatchAll: cat.isDefaultCatchAll === true,
  };
}

export const updateDefaultCatchAllModalities = mutation({
  args: {
    token: v.string(),
    modalities: v.array(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const categories = await ctx.db
      .query("categories")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    const existing = categories.find((c) => isDefaultCatchAllCategory(c) && c.active !== false);
    if (!existing) {
      throw new Error('Turma padrão não encontrada. Crie-a com "Criar turma padrão".');
    }

    const modalities = dedupeModalityNames(args.modalities);
    if (modalities.length === 0) {
      throw new Error("Selecione pelo menos uma modalidade.");
    }

    await ctx.db.patch(existing._id, { modalities });
    return { categoryId: existing._id };
  },
});

export const upsertDefaultCatchAllCategory = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) throw new Error("Centro de Treinamento não encontrado.");

    const allActive = await ctx.db
      .query("categories")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ctId).eq("active", true))
      .collect();

    const payload = buildDefaultCatchAllPayload(allActive, ct.modalities);

    if (payload.modalities.length === 0) {
      throw new Error(
        "Cadastre pelo menos uma modalidade (nas turmas ou nas configurações da academia) antes de criar a turma padrão.",
      );
    }

    const existing = allActive.find((c) => isDefaultCatchAllCategory(c));

    const duplicates = allActive.filter(
      (c) => isDefaultCatchAllCategory(c) && c._id !== existing?._id,
    );
    for (const dup of duplicates) {
      await ctx.db.patch(dup._id, { active: false });
    }

    const fields = {
      ...payload,
      ctId,
      active: true,
      isDefaultCatchAll: true,
    };

    if (existing) {
      await ctx.db.patch(existing._id, fields);
      return { categoryId: existing._id, created: false as const };
    }

    const categoryId = await ctx.db.insert("categories", {
      ...fields,
      createdAt: Date.now(),
    });
    return { categoryId, created: true as const };
  },
});

/** Turmas ativas apenas para quem possui convite pendente válido (cadastro público). */
export const listActiveByInviteToken = query({
  args: { inviteToken: v.string() },
  handler: async (ctx, args) => {
    // 1. Tentar convite individual
    const invite = await ctx.db
      .query("studentInvites")
      .withIndex("by_token", (q) => q.eq("token", args.inviteToken))
      .unique();

    if (invite) {
      if (invite.status !== "pending" || invite.expiresAt < Date.now()) {
        return [];
      }
      const categories = await ctx.db
        .query("categories")
        .withIndex("by_ct_active", (q) => q.eq("ctId", invite.ctId).eq("active", true))
        .collect();
      return categories.map(mapCategoryForPublicRegistration);
    }

    // 2. Tentar convite público da academia
    const ct = await ctx.db
      .query("cts")
      .withIndex("by_public_invite_token", (q) => q.eq("publicInviteToken", args.inviteToken))
      .unique();

    if (ct) {
      const categories = await ctx.db
        .query("categories")
        .withIndex("by_ct_active", (q) => q.eq("ctId", ct._id).eq("active", true))
        .collect();
      return categories.map(mapCategoryForPublicRegistration);
    }

    return [];
  },
});

export const getInternalByCategoryByPriceId = internalQuery({
  args: { stripePriceId: v.string() },
  handler: async (ctx, args) => {
    const category = await ctx.db
      .query("categories")
      .withIndex("by_stripe_price", (q) => q.eq("stripePriceId", args.stripePriceId))
      .unique();

    if (!category) return null;

    const ct = await ctx.db.get(category.ctId);
    return { category, ct };
  },
});

export const getCategoryStats = query({
  args: { token: v.optional(v.string()) },
  returns: v.array(categoryStatValidator),
  handler: async (ctx, args) => {
    if (!args.token) return [];
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const [categories, allMembers] = await Promise.all([
      ctx.db
        .query("categories")
        .withIndex("by_ct", (q) => q.eq("ctId", ctId))
        .collect(),
      ctx.db
        .query("members")
        .withIndex("by_ct", (q) => q.eq("ctId", ctId))
        .collect(),
    ]);

    const membersByCategory = new Map<Id<"categories">, Doc<"members">[]>();
    for (const member of allMembers) {
      if (!member.categoryId) continue;
      const bucket = membersByCategory.get(member.categoryId) ?? [];
      bucket.push(member);
      membersByCategory.set(member.categoryId, bucket);
    }

    return categories.map((cat) =>
      buildCategoryStatFromMembers(cat, membersByCategory.get(cat._id) ?? []),
    );
  },
});

export const getCategoryDetail = query({
  args: {
    token: v.string(),
    categoryId: v.id("categories"),
  },
  returns: v.union(categoryStatValidator, v.null()),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const cat = await ctx.db.get("categories", args.categoryId);
    if (!cat || cat.ctId !== ctId) return null;
    return await buildCategoryStat(ctx, ctId, cat);
  },
});

export const listActiveByDomain = query({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const normalizedSubdomain = args.subdomain.toLowerCase().trim();

    let ct;
    if (args.isCustom) {
      ct = await ctx.db
        .query("cts")
        .withIndex("by_custom_domain", (q) => q.eq("customDomain", normalizedSubdomain))
        .unique();
    } else {
      ct = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", normalizedSubdomain))
        .unique();
    }

    if (!ct) return [];

    const categories = await ctx.db
      .query("categories")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ct._id).eq("active", true))
      .collect();

    return categories.map(mapCategoryForPublicRegistration);
  },
});
