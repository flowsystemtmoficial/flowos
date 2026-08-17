import { v } from "convex/values";


import {
  mutation,
  query,
  internalMutation,
  internalQuery,
  type MutationCtx,
  type QueryCtx,
} from "../_generated/server";

import { internal } from "../_generated/api";

import { getAuthCTId, getUserId } from "../utils";

import { evaluateCouponInContext } from "../discountCoupons";





import type { Doc, Id } from "../_generated/dataModel";



import {
  assertRegistrationCategoriesAllowed,
  createRegistrationEnrollments,
} from "../lib/planEnrollmentLimits";

import {
  buildMonthlyDueDate,
  getCalendarDayInTimeZone,
  getCurrentReferenceMonth,
  resolveFirstMonthlyReferenceMonth,
} from "../lib/referenceMonth";



import { validatePackSessionDates } from "../lib/packSessionDates";



import { parseStorageRefId } from "../lib/storageUrl";


function isMinorFromISODate(birthDate: string): boolean {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(birthDate.trim());
  if (!m) return false;
  const y = Number(m[1]);
  const mo = Number(m[2]) - 1;
  const d = Number(m[3]);
  const born = new Date(y, mo, d);
  if (Number.isNaN(born.getTime())) return false;
  const today = new Date();
  let age = today.getFullYear() - born.getFullYear();
  const monthDiff = today.getMonth() - born.getMonth();
  if (monthDiff < 0 || (monthDiff === 0 && today.getDate() < born.getDate())) {
    age--;
  }
  return age < 18;
}

function applyPartnershipToRegistration(
  originalAmount: number,
  discountAmount: number,
  finalAmount: number,
  isPartnership?: boolean,
) {
  if (!isPartnership) {
    return {
      originalAmount,
      discountAmount,
      finalAmount,
      partnershipApprovalStatus: undefined as "pending" | "approved" | "rejected" | undefined,
      awaitingPartnershipApproval: false,
    };
  }
  return {
    originalAmount,
    discountAmount: originalAmount,
    finalAmount: 0,
    partnershipApprovalStatus: "pending" as const,
    awaitingPartnershipApproval: true,
  };
}


async function validateUserLimit(ctx: any, email: string, currentCtId: any) {
  const usersWithEmail = await ctx.db
    .query("users")
    .withIndex("by_email", (q: any) => q.eq("email", email.toLowerCase().trim()))
    .collect();

  const currentCtIdStr = String(currentCtId);

  // 1. Verificar se já existe neste CT
  const userInSameCt = usersWithEmail.find((u: any) => String(u.ctId) === currentCtIdStr);
  if (userInSameCt) {
    throw new Error("Este e-mail já está em uso nesta academia.");
  }

  // 2. Verificar limite global de 2 CTs
  const distinctCts = new Set(
    usersWithEmail.map((u: any) => String(u.ctId)).filter((id: any) => id !== "undefined"),
  );
  if (distinctCts.size >= 2) {
    throw new Error("Este e-mail já atingiu o limite de 2 academias no sistema.");
  }
}

async function loadRegistrationCategories(
  ctx: MutationCtx,
  categoryIds: Id<"categories">[],
  ctId: Id<"cts">,
  plan: Doc<"plans">,
): Promise<Doc<"categories">[]> {
  if (categoryIds.length === 0) {
    throw new Error("Selecione pelo menos uma turma.");
  }

  const categories: Doc<"categories">[] = [];
  for (const id of categoryIds) {
    const category = await ctx.db.get(id);
    if (!category) {
      throw new Error("Turma inválida.");
    }
    categories.push(category);
  }

  assertRegistrationCategoriesAllowed(plan, categories, ctId);
  return categories;
}


async function resolveCtIdForPublicRegistration(
  ctx: MutationCtx | QueryCtx,
  args: { subdomain?: string; isCustom?: boolean; inviteToken?: string },
): Promise<Id<"cts">> {
  const inviteToken = args.inviteToken?.trim();
  if (inviteToken) {
    const invite = await ctx.db
      .query("studentInvites")
      .withIndex("by_token", (q) => q.eq("token", inviteToken))
      .unique();
    if (invite) return invite.ctId;

    const ct = await ctx.db
      .query("cts")
      .withIndex("by_public_invite_token", (q) => q.eq("publicInviteToken", inviteToken))
      .unique();
    if (ct) return ct._id;

    throw new Error("Convite inválido ou expirado.");
  }

  const subdomain = args.subdomain?.trim();
  if (!subdomain) {
    throw new Error("Academia não identificada.");
  }

  const normalized = subdomain.toLowerCase();
  if (args.isCustom) {
    const ct = await ctx.db
      .query("cts")
      .withIndex("by_custom_domain", (q) => q.eq("customDomain", normalized))
      .unique();
    if (!ct) throw new Error("Academia não encontrada.");
    return ct._id;
  }

  const ct = await ctx.db
    .query("cts")
    .withIndex("by_subdomain", (q) => q.eq("subdomain", normalized))
    .unique();
  if (!ct) throw new Error("Academia não encontrada.");
  return ct._id;
}

function normalizeRegistrationEmail(email: string): string {
  return email.trim().toLowerCase();
}

function assertPublicRegistrationCancellable(
  student: Doc<"members">,
  payment: Doc<"payments">,
  email: string,
) {
  const normalizedEmail = normalizeRegistrationEmail(email);
  const studentEmail = student.email ? normalizeRegistrationEmail(student.email) : "";
  if (!studentEmail || studentEmail !== normalizedEmail) {
    throw new Error("E-mail não confere com o cadastro.");
  }

  if (student.activatedByFullCoupon && payment.status === "paid") {
    throw new Error(
      "Esta matrícula já foi concluída com cupom integral. Entre em contato com a academia.",
    );
  }

  const partnershipPending =
    student.partnershipApprovalStatus === "pending" && student.finalAmount === 0;

  const studentPending = student.paymentStatus === "pending" || partnershipPending;

  if (!studentPending) {
    throw new Error("Não é possível cancelar: a matrícula já está ativa.");
  }

  if (payment.status === "paid" && !partnershipPending) {
    throw new Error("Não é possível cancelar: o pagamento já foi confirmado.");
  }

  if (
    payment.status !== "pending" &&
    payment.status !== "cancelled" &&
    !(payment.status === "paid" && partnershipPending)
  ) {
    throw new Error("Situação do pagamento não permite cancelar o cadastro.");
  }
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

async function revertStudentInviteIfCompleted(
  ctx: MutationCtx,
  ctId: Id<"cts">,
  studentId: Id<"members">,
) {
  const invites = await ctx.db
    .query("studentInvites")
    .withIndex("by_ct", (q) => q.eq("ctId", ctId))
    .collect();

  for (const invite of invites) {
    if (invite.studentId === studentId && invite.status === "completed") {
      await ctx.db.patch(invite._id, {
        status: "pending",
        studentId: undefined,
        completedAt: undefined,
      });
    }
  }
}

async function deleteStudentRelatedRecords(
  ctx: MutationCtx,
  student: Doc<"members">,
  options?: { blockIfPaidPayment?: boolean; blockIfUserHasPassword?: boolean },
) {
  const studentId = student._id;
  const blockIfPaid = options?.blockIfPaidPayment ?? false;
  const blockIfPassword = options?.blockIfUserHasPassword ?? false;

  const payments = await ctx.db
    .query("payments")
    .withIndex("by_student", (q) => q.eq("studentId", studentId))
    .collect();
  for (const payment of payments) {
    if (
      blockIfPaid &&
      payment.status === "paid" &&
      student.partnershipApprovalStatus !== "pending"
    ) {
      throw new Error("Não é possível cancelar: há pagamento confirmado.");
    }
    await revertCouponUsesForPayment(ctx, payment._id);
    await ctx.db.delete(payment._id);
  }

  const charges = await ctx.db
    .query("charges")
    .withIndex("by_student", (q) => q.eq("studentId", studentId))
    .collect();
  for (const charge of charges) {
    await ctx.db.delete(charge._id);
  }

  const attendance = await ctx.db
    .query("attendance")
    .withIndex("by_student", (q) => q.eq("studentId", studentId))
    .collect();
  for (const record of attendance) {
    await ctx.db.delete(record._id);
  }

  const enrollments = await ctx.db
    .query("enrollments")
    .withIndex("by_student", (q) => q.eq("studentId", studentId))
    .collect();
  for (const enrollment of enrollments) {
    await ctx.db.delete(enrollment._id);
  }

  const testimonials = await ctx.db
    .query("studentTestimonials")
    .withIndex("by_student", (q) => q.eq("studentId", studentId))
    .collect();
  for (const testimonial of testimonials) {
    await ctx.db.delete(testimonial._id);
  }

  if (student.userId) {
    const user = await ctx.db.get(student.userId);
    if (blockIfPassword && user?.password) {
      throw new Error(
        "Esta conta já possui senha definida. Entre em contato com a academia para cancelar.",
      );
    }
    if (user && user.role === "user") {
      const sessions = await ctx.db
        .query("sessions")
        .withIndex("by_user", (q) => q.eq("userId", student.userId!))
        .collect();
      for (const session of sessions) {
        await ctx.db.delete(session._id);
      }

      const notifications = await ctx.db
        .query("notifications")
        .withIndex("by_user", (q) => q.eq("userId", student.userId!))
        .collect();
      for (const notification of notifications) {
        await ctx.db.delete(notification._id);
      }

      await ctx.db.delete(student.userId);
    }
  }

  await ctx.db.delete(studentId);
}

export const checkEmailAvailability = query({
  args: {
    email: v.string(),
    ctId: v.optional(v.id("cts")),
    token: v.optional(v.string()), // Pode vir token (admin) ou ctId (público)
    /** Em edição, ignora o próprio aluno (e o userId vinculado). */
    excludeStudentId: v.optional(v.id("members")),
  },
  handler: async (ctx, args) => {
    const email = args.email.toLowerCase().trim();
    if (!email) return { available: true };

    let targetCtId: Id<"cts"> | undefined;

    if (args.ctId) {
      targetCtId = args.ctId;
    } else if (args.token) {
      targetCtId = await getAuthCTId(ctx, args.token);
    }

    if (!targetCtId) {
      throw new Error("CT não identificado para verificação.");
    }

    const excludeStudent = args.excludeStudentId ? await ctx.db.get(args.excludeStudentId) : null;

    // 1. Verificar se o e-mail já existe no mesmo CT (na tabela students e na tabela users)
    const studentInSameCt = await ctx.db
      .query("members")
      .withIndex("by_ct_email", (q) => q.eq("ctId", targetCtId!).eq("email", email))
      .first();

    const usersWithEmail = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", email))
      .collect();

    const targetCtIdStr = String(targetCtId);
    const userInSameCt = usersWithEmail.find((u) => u.ctId && String(u.ctId) === targetCtIdStr);

    const studentConflict =
      studentInSameCt && (!excludeStudent || studentInSameCt._id !== excludeStudent._id);

    const userConflict =
      userInSameCt && (!excludeStudent || excludeStudent.userId !== userInSameCt._id);

    if (studentConflict || userConflict) {
      return {
        available: false,
        reason: "already_in_ct",
        message: "Este e-mail já está vinculado a uma conta nesta academia.",
      };
    }

    // 2. Verificar se o e-mail já existe no sistema globalmente (limite de 2 CTs)
    // Se o e-mail não existe em nenhum lugar, está livre
    if (usersWithEmail.length === 0) {
      return { available: true };
    }

    // Calcular quantos CTs distintos este e-mail já ocupa
    const distinctCts = new Set(
      usersWithEmail.map((u: any) => String(u.ctId)).filter((id: any) => id !== "undefined"),
    );

    if (distinctCts.size >= 2) {
      return {
        available: false,
        reason: "limit_reached",
        message: "Este e-mail já atingiu o limite de 2 academias cadastradas no sistema.",
      };
    }

    // Se chegou aqui, o e-mail existe no sistema mas em menos de 2 CTs e não no atual.
    return { available: true, existsInOtherCt: true };
  },
});

export const createStudent = mutation({
  args: {
    token: v.string(),
    name: v.string(),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    categoryId: v.optional(v.id("categories")),
    planId: v.optional(v.id("plans")),
    monthlyAmount: v.number(),
    discountAmount: v.number(),
    dueDay: v.optional(v.number()),
    studentStatus: v.optional(
      v.union(v.literal("active"), v.literal("paused"), v.literal("inactive")),
    ),
    paymentStatus: v.optional(v.union(v.literal("paid"), v.literal("pending"), v.literal("late"))),
    paymentMethod: v.optional(v.union(v.literal("cash"), v.literal("pix"), v.literal("other"))),
    cpf: v.optional(v.string()),
    birthDate: v.optional(v.string()),
    guardianName: v.optional(v.string()),
    guardianCpf: v.optional(v.string()),
    guardianPhone: v.optional(v.string()),
    notes: v.optional(v.string()),
    password: v.optional(v.string()),
    sessionDates: v.optional(v.array(v.string())),
    certificateStorageId: v.optional(v.union(v.id("_storage"), v.null())),
    imageStorageId: v.optional(v.union(v.id("_storage"), v.null())),
    modalities: v.optional(v.array(v.string())),
  },
  handler: async (ctx, args) => {
    const hashPassword = async (password: string) => {
      const encoder = new TextEncoder();
      const data = encoder.encode(password);
      const hashBuffer = await crypto.subtle.digest("SHA-256", data);
      const hashArray = Array.from(new Uint8Array(hashBuffer));
      return hashArray.map((b) => b.toString(16).padStart(2, "0")).join("");
    };

    const ctId = await getAuthCTId(ctx, args.token);

    // Verificação de duplicidade por e-mail ou CPF no mesmo CT
    if (args.email) {
      const existingEmail = await ctx.db
        .query("members")
        .withIndex("by_ct_email", (q) => q.eq("ctId", ctId).eq("email", args.email))
        .first();
      if (existingEmail) throw new Error("Este e-mail já está cadastrado nesta academia.");
    }

    if (args.cpf) {
      const cleanCpf = args.cpf.replace(/\D/g, "");
      const students = await ctx.db
        .query("members")
        .withIndex("by_ct", (q) => q.eq("ctId", ctId))
        .collect();

      const existingCpf = students.find((s) => s.cpf?.replace(/\D/g, "") === cleanCpf);
      if (existingCpf) throw new Error("Este CPF já está cadastrado nesta academia.");
    }

    // Se forneceu email, cria o usuário para login (senha padrão se não informada)
    const DEFAULT_STUDENT_PASSWORD = "aluno123";
    const effectivePassword = args.password ?? (args.email ? DEFAULT_STUDENT_PASSWORD : undefined);

    let userId: Id<"users"> | undefined;
    if (args.email && effectivePassword) {
      await validateUserLimit(ctx, args.email, ctId);

      const hashedPassword = await hashPassword(effectivePassword);
      userId = await ctx.db.insert("users", {
        name: args.name,
        email: args.email,
        password: hashedPassword,
        ctId: ctId,
        role: "user",
        isVerified: true,
        birthDate: args.birthDate,
        cpf: args.cpf,
        avatarUrl: args.imageStorageId ?? undefined,
        createdAt: Date.now(),
      });
    }

    const { token, studentStatus, paymentStatus, password, sessionDates, ...rest } = args;

    if (args.birthDate && isMinorFromISODate(args.birthDate)) {
      if (!args.guardianName || !args.guardianPhone) {
        throw new Error("Alunos menores de idade devem ter um responsável cadastrado.");
      }
    }

    if (args.monthlyAmount < 0 || args.discountAmount < 0) {
      throw new Error("Valores de mensalidade ou desconto não podem ser negativos.");
    }
    const now = new Date();
    const nowMs = Date.now();
    const effectivePaymentStatus = paymentStatus ?? "pending";

    const plan = args.planId ? await ctx.db.get(args.planId) : null;
    const planType = plan?.type || "monthly";
    const isDaily = planType === "daily";

    let validatedSessionDates: string[] | undefined;
    let dailyTotalAmount: number | undefined;
    if (isDaily) {
      if (!plan) {
        throw new Error("Plano inválido para matrícula diária.");
      }
      if (plan.amount < 0) {
        throw new Error("Plano com valor inválido.");
      }
      if (!sessionDates || sessionDates.length === 0) {
        throw new Error("Informe as datas das aulas do pacote diário.");
      }
      validatedSessionDates = validatePackSessionDates(sessionDates);
      dailyTotalAmount = validatedSessionDates.length * plan.amount;
    }

    const finalAmount = isDaily
      ? Math.max(0, (dailyTotalAmount ?? 0) - args.discountAmount)
      : Math.max(0, args.monthlyAmount - args.discountAmount);

    const effectiveDueDay = args.dueDay ?? getCalendarDayInTimeZone(now);
    const dueDay = Math.min(31, Math.max(1, Math.floor(effectiveDueDay)));

    const referenceMonth = isDaily
      ? validatedSessionDates![0]!
      : resolveFirstMonthlyReferenceMonth(now, dueDay);
    const monthlyDueDate = buildMonthlyDueDate(referenceMonth, dueDay);

    const studentId = await ctx.db.insert("members", {
      roles: ["student"],
      ctId,
      userId,
      finalAmount,
      studentStatus: studentStatus ?? "active",
      paymentStatus: effectivePaymentStatus,
      ...rest,
      monthlyAmount: isDaily ? (dailyTotalAmount ?? 0) : args.monthlyAmount,
      createdAt: nowMs,
      updatedAt: nowMs,
    });

    if (isDaily && validatedSessionDates) {
      const packId = crypto.randomUUID();
      const leadDate = validatedSessionDates[0]!;
      const datesLabel = validatedSessionDates.join(", ");
      const paidAt = effectivePaymentStatus === "paid" ? now.toISOString() : undefined;

      for (const date of validatedSessionDates) {
        const isLead = date === leadDate;
        const expectedAmount = isLead ? (dailyTotalAmount ?? 0) : 0;
        await ctx.db.insert("payments", {
          ctId,
          studentId,
          memberId: studentId,
          referenceMonth: date,
          type: "daily",
          expectedAmount,
          paidAmount: effectivePaymentStatus === "paid" ? expectedAmount : 0,
          dueDate: date,
          status: effectivePaymentStatus,
          paidAt,
          packId,
          packRole: isLead ? "lead" : "session",
          notes: isLead
            ? `Admin - pacote diárias (${validatedSessionDates.length} aulas): ${datesLabel}`
            : `Admin - pacote diárias (aula ${date})`,
          createdAt: nowMs,
          updatedAt: nowMs,
        });
      }
    } else {
      const isAdminCashPayment = args.paymentMethod === "cash" && effectivePaymentStatus === "paid";
      await ctx.db.insert("payments", {
        ctId,
        studentId,
        memberId: studentId,
        referenceMonth,
        type: planType,
        expectedAmount: finalAmount,
        paidAmount: effectivePaymentStatus === "paid" ? finalAmount : 0,
        dueDate: monthlyDueDate,
        status: effectivePaymentStatus,
        paidAt: effectivePaymentStatus === "paid" ? now.toISOString() : undefined,
        paymentMethod: isAdminCashPayment ? "cash" : undefined,
        cashApprovalStatus: isAdminCashPayment ? "approved" : undefined,
        createdAt: nowMs,
        updatedAt: nowMs,
      });
    }

    return studentId;
  },
});

export const registerFromInvite = mutation({
  args: {
    inviteToken: v.string(),
    name: v.string(),
    email: v.string(),
    phone: v.optional(v.string()),
    cpf: v.optional(v.string()),
    birthDate: v.string(),
    categoryIds: v.array(v.id("categories")),
    planId: v.id("plans"),
    dueDay: v.optional(v.number()),
    couponCode: v.optional(v.string()),
    guardianName: v.optional(v.string()),
    guardianCpf: v.optional(v.string()),
    guardianPhone: v.optional(v.string()),
    faceDescriptors: v.optional(v.array(v.array(v.number()))),
    paymentMethod: v.optional(v.union(v.literal("pix"), v.literal("cash"))),
    paymentProofStorageId: v.optional(v.id("_storage")),
    avatarStorageId: v.optional(v.id("_storage")),
    isPartnership: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const registrationPaymentMethod = args.paymentMethod ?? "pix";
    const primaryCategoryId = args.categoryIds[0];

    // 1. Tentar encontrar convite específico (individual)
    let ctId: Id<"cts"> | undefined;
    let inviteId: Id<"studentInvites"> | undefined;

    const invite = await ctx.db
      .query("studentInvites")
      .withIndex("by_token", (q) => q.eq("token", args.inviteToken))
      .unique();

    if (invite) {
      if (invite.status !== "pending") throw new Error("Convite já utilizado");
      if (invite.expiresAt < Date.now()) throw new Error("Convite expirado");
      ctId = invite.ctId;
      inviteId = invite._id;
    } else {
      // 2. Se não for individual, tentar encontrar como link público da academia
      const ct = await ctx.db
        .query("cts")
        .withIndex("by_public_invite_token", (q) => q.eq("publicInviteToken", args.inviteToken))
        .unique();

      if (!ct) throw new Error("Convite inválido ou expirado");
      ctId = ct._id;
    }

    const ct = await ctx.db.get(ctId);
    if (!ct) throw new Error("Centro de Treinamento não encontrado.");
    const allowPublicFaceRegistration =
      Boolean(ct.facialAttendanceEnabled) && Boolean(ct.facialPublicRegistrationEnabled);
    const faceDescriptors = allowPublicFaceRegistration ? args.faceDescriptors : undefined;

    // Verificação de duplicidade por e-mail no mesmo CT
    const existingEmail = await ctx.db
        .query("members")
        .withIndex("by_ct_email", (q) => q.eq("ctId", ctId).eq("email", args.email))
        .first();
    if (existingEmail) throw new Error("Este e-mail já está cadastrado nesta academia.");

    // Verificação de duplicidade de Usuário globalmente (ou pelo menos no sistema de auth)
    await validateUserLimit(ctx, args.email, ctId);

    if (args.cpf) {
      const cleanCpf = args.cpf.replace(/\D/g, "");
      const students = await ctx.db
        .query("members")
        .withIndex("by_ct", (q) => q.eq("ctId", ctId))
        .collect();

      const existingCpf = students.find((s) => s.cpf?.replace(/\D/g, "") === cleanCpf);
      if (existingCpf) throw new Error("Este CPF já está cadastrado nesta academia.");
    }

    const plan = await ctx.db.get(args.planId);
    if (!plan || plan.ctId !== ctId) {
      throw new Error("Plano inválido para esta academia.");
    }
    if (!plan.active) throw new Error("Plano indisponível.");
    if (plan.type === "daily") {
      throw new Error("Planos diários não estão disponíveis na matrícula.");
    }
    if (plan.amount < 0) throw new Error("Plano com valor inválido.");

    const registrationCategories = await loadRegistrationCategories(
      ctx,
      args.categoryIds,
      ctId,
      plan,
    );

    let guardianName: string | undefined;
    let guardianPhone: string | undefined;
    if (isMinorFromISODate(args.birthDate)) {
      const gn = args.guardianName?.trim();
      const gp = args.guardianPhone?.trim();
      if (!gn || !gp) {
        throw new Error(
          "Menores de 18 anos devem ter um responsável legal cadastrado (nome completo e WhatsApp do responsável).",
        );
      }
      guardianName = gn;
      guardianPhone = gp;
    }

    const originalAmount = plan.amount;
    let discountAmount = 0;
    let finalAmount = originalAmount;
    let couponId: Id<"discountCoupons"> | undefined;
    let appliedCoupon = false;

    const code = args.couponCode?.trim();
    if (code) {
      const evaluated = await evaluateCouponInContext(ctx, {
        ctId,
        code,
        planId: args.planId,
        categoryId: primaryCategoryId,
        originalAmount,
      });
      if (!evaluated.valid) {
        throw new Error(evaluated.reason);
      }
      discountAmount = evaluated.discountAmount;
      finalAmount = evaluated.finalAmount;
      couponId = evaluated.couponId;
      appliedCoupon = true;
    }

    const partnership = applyPartnershipToRegistration(
      originalAmount,
      discountAmount,
      finalAmount,
      args.isPartnership,
    );
    discountAmount = partnership.discountAmount;
    finalAmount = partnership.finalAmount;
    const partnershipApprovalStatus = partnership.partnershipApprovalStatus;
    const awaitingPartnershipApproval = partnership.awaitingPartnershipApproval;

    const now = new Date();
    const planType = (plan?.type as "monthly" | "daily" | undefined) ?? "monthly";

    const effectiveDueDay = args.dueDay ?? getCalendarDayInTimeZone(now);
    const dueDay = Math.min(31, Math.max(1, Math.floor(effectiveDueDay)));

    const referenceMonth =
      planType === "daily"
        ? now.toISOString().split("T")[0]
        : resolveFirstMonthlyReferenceMonth(now, dueDay);
    const dueDate =
      planType === "daily" ? referenceMonth : buildMonthlyDueDate(referenceMonth, dueDay);

    const activatedByFullCoupon =
      appliedCoupon && originalAmount > 0 && finalAmount === 0 && !awaitingPartnershipApproval;

    const isCashRegistration =
      !awaitingPartnershipApproval && registrationPaymentMethod === "cash" && finalAmount > 0;

    const isManualPixRegistration =
      !awaitingPartnershipApproval && registrationPaymentMethod === "pix" && finalAmount > 0;

    if (isManualPixRegistration && !args.paymentProofStorageId) {
      throw new Error("Anexe o comprovante do Pix para concluir a matrícula.");
    }

    const isRegistrationPaid = finalAmount === 0 || isManualPixRegistration;

    // 3. Criar Usuário para Autenticação (sem senha — definida no primeiro acesso via /login)
    const userId = await ctx.db.insert("users", {
      name: args.name,
      email: args.email,
      ctId: ctId,
      role: "user",
      isVerified: true,
      birthDate: args.birthDate,
      cpf: args.cpf,
      ...(args.avatarStorageId ? { avatarUrl: args.avatarStorageId } : {}),
      createdAt: Date.now(),
    });

    const studentId = await ctx.db.insert("members", {
      roles: ["student"],
      ctId,
      userId,
      name: args.name,
      email: args.email,
      phone: args.phone,
      cpf: args.cpf,
      birthDate: args.birthDate,
      guardianName: guardianName ?? args.guardianName,
      guardianCpf: args.guardianCpf,
      guardianPhone: guardianPhone ?? args.guardianPhone,
      categoryId: primaryCategoryId,
      planId: args.planId,
      monthlyAmount: originalAmount,
      discountAmount,
      finalAmount,
      discountCouponId: couponId,
      activatedByFullCoupon: activatedByFullCoupon ? true : undefined,
      partnershipApprovalStatus,
      dueDay: dueDay,
      studentStatus: "active",
      paymentStatus: isRegistrationPaid ? "paid" : "pending",
      faceDescriptors,
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    const registrationApprovalType = isCashRegistration
      ? ("cash" as const)
      : !isRegistrationPaid
        ? ("pending" as const)
        : undefined;

    await createRegistrationEnrollments(ctx, studentId, ctId, registrationCategories, {
      source: "invite",
      approvalType: registrationApprovalType,
    });

    const paymentNotes = awaitingPartnershipApproval
      ? "Parceria — aguardando aprovação do CT."
      : finalAmount === 0 && appliedCoupon
        ? "Mensalidade zerada por cupom de desconto (100%)."
        : isCashRegistration
          ? "Pagamento em dinheiro — aguardando confirmação na recepção."
          : isManualPixRegistration
            ? "Pix manual — comprovante anexado no cadastro."
            : undefined;

    const paymentId = await ctx.db.insert("payments", {
      ctId,
      studentId,
      memberId: studentId,
      referenceMonth,
      type: planType,
      expectedAmount: finalAmount,
      paidAmount: isRegistrationPaid ? finalAmount : 0,
      dueDate,
      status: isRegistrationPaid ? "paid" : "pending",
      paidAt: isRegistrationPaid ? now.toISOString() : undefined,
      paymentMethod: awaitingPartnershipApproval
        ? "partnership"
        : finalAmount === 0
          ? "other"
          : isCashRegistration
            ? "cash"
            : isManualPixRegistration
              ? "pix"
              : undefined,
      cashApprovalStatus: isCashRegistration ? "pending" : undefined,
      paymentProofStorageId: isManualPixRegistration ? args.paymentProofStorageId : undefined,
      notes: paymentNotes,
      discountCouponId: couponId,
      originalExpectedAmount: appliedCoupon ? originalAmount : undefined,
      couponDiscountAmount: appliedCoupon ? discountAmount : undefined,
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    if (appliedCoupon && couponId) {
      await ctx.db.insert("discountCouponUses", {
        ctId,
        couponId,
        studentId,
        paymentId,
        originalAmount,
        discountAmount,
        finalAmount,
        usedAt: Date.now(),
      });

      const couponDoc = await ctx.db.get(couponId);
      if (couponDoc) {
        await ctx.db.patch(couponId, {
          usedCount: couponDoc.usedCount + 1,
          updatedAt: Date.now(),
        });
      }
    }

    if (inviteId) {
      await ctx.db.patch(inviteId, {
        status: "completed",
        completedAt: Date.now(),
        studentId,
      });
    }

    await ctx.db.insert("auditLogs", {
      action: "STUDENT_REGISTERED_VIA_INVITE",
      details: `Aluno ${args.name} se cadastrou via link de convite.${
        appliedCoupon ? ` Cupom aplicado (desconto R$ ${discountAmount.toFixed(2)}).` : ""
      }${awaitingPartnershipApproval ? " Parceria (aguardando aprovação)." : ""}${
        isManualPixRegistration ? " Pix manual com comprovante." : ""
      }`,
      createdAt: Date.now(),
    });

    await ctx.scheduler.runAfter(0, internal.notifications.notifyAdminsOfNewStudent, {
      ctId,
      studentId,
      studentName: args.name,
      source: "invite",
      approvalType: registrationApprovalType,
    });

    if (activatedByFullCoupon || isManualPixRegistration) {
      await ctx.scheduler.runAfter(0, internal.emails.sendWelcomeEmail, {
        studentId,
      });
    }

    // Sem auto-login: o aluno define a senha no /login via primeiro acesso.
    return {
      studentId,
      paymentId,
      ctId,
      finalAmount,
      originalAmount,
      discountAmount,
      paymentStatus: isRegistrationPaid ? ("paid" as const) : ("pending" as const),
      activatedByFullCoupon,
      couponId,
      paymentMethod: registrationPaymentMethod,
      awaitingCashApproval: isCashRegistration,
      awaitingPartnershipApproval,
    };
  },
});

export const registerFromDomain = mutation({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    name: v.string(),
    email: v.string(),
    phone: v.optional(v.string()),
    cpf: v.optional(v.string()),
    birthDate: v.string(),
    categoryIds: v.array(v.id("categories")),
    planId: v.id("plans"),
    dueDay: v.optional(v.number()),
    couponCode: v.optional(v.string()),
    guardianName: v.optional(v.string()),
    guardianCpf: v.optional(v.string()),
    guardianPhone: v.optional(v.string()),
    faceDescriptors: v.optional(v.array(v.array(v.number()))),
    paymentMethod: v.optional(v.union(v.literal("pix"), v.literal("cash"))),
    paymentProofStorageId: v.optional(v.id("_storage")),
    avatarStorageId: v.optional(v.id("_storage")),
    isPartnership: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const registrationPaymentMethod = args.paymentMethod ?? "pix";
    const primaryCategoryId = args.categoryIds[0];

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

    if (!ct) throw new Error("Academia não encontrada.");

    const ctId = ct._id;
    const allowPublicFaceRegistration =
      Boolean(ct.facialAttendanceEnabled) && Boolean(ct.facialPublicRegistrationEnabled);
    const faceDescriptors = allowPublicFaceRegistration ? args.faceDescriptors : undefined;

    const existingEmail = await ctx.db
        .query("members")
        .withIndex("by_ct_email", (q) => q.eq("ctId", ctId).eq("email", args.email))
        .first();
    if (existingEmail) throw new Error("Este e-mail já está cadastrado nesta academia.");

    await validateUserLimit(ctx, args.email, ctId);

    if (args.cpf) {
      const cleanCpf = args.cpf.replace(/\D/g, "");
      const students = await ctx.db
        .query("members")
        .withIndex("by_ct", (q) => q.eq("ctId", ctId))
        .collect();

      const existingCpf = students.find((s) => s.cpf?.replace(/\D/g, "") === cleanCpf);
      if (existingCpf) throw new Error("Este CPF já está cadastrado nesta academia.");
    }

    const plan = await ctx.db.get(args.planId);
    if (!plan || plan.ctId !== ctId) {
      throw new Error("Plano inválido para esta academia.");
    }
    if (!plan.active) throw new Error("Plano indisponível.");
    if (plan.type === "daily") {
      throw new Error("Planos diários não estão disponíveis na matrícula.");
    }
    if (plan.amount < 0) throw new Error("Plano com valor inválido.");

    const registrationCategories = await loadRegistrationCategories(
      ctx,
      args.categoryIds,
      ctId,
      plan,
    );

    let guardianName: string | undefined;
    let guardianPhone: string | undefined;
    if (isMinorFromISODate(args.birthDate)) {
      const gn = args.guardianName?.trim();
      const gp = args.guardianPhone?.trim();
      if (!gn || !gp) {
        throw new Error(
          "Menores de 18 anos devem ter um responsável legal cadastrado (nome completo e WhatsApp do responsável).",
        );
      }
      guardianName = gn;
      guardianPhone = gp;
    }

    const originalAmount = plan.amount;
    let discountAmount = 0;
    let finalAmount = originalAmount;
    let couponId: Id<"discountCoupons"> | undefined;
    let appliedCoupon = false;

    const code = args.couponCode?.trim();
    if (code) {
      const evaluated = await evaluateCouponInContext(ctx, {
        ctId,
        code,
        planId: args.planId,
        categoryId: primaryCategoryId,
        originalAmount,
      });
      if (!evaluated.valid) {
        throw new Error(evaluated.reason);
      }
      discountAmount = evaluated.discountAmount;
      finalAmount = evaluated.finalAmount;
      couponId = evaluated.couponId;
      appliedCoupon = true;
    }

    const partnership = applyPartnershipToRegistration(
      originalAmount,
      discountAmount,
      finalAmount,
      args.isPartnership,
    );
    discountAmount = partnership.discountAmount;
    finalAmount = partnership.finalAmount;
    const partnershipApprovalStatus = partnership.partnershipApprovalStatus;
    const awaitingPartnershipApproval = partnership.awaitingPartnershipApproval;

    const now = new Date();
    const planType = (plan?.type as "monthly" | "daily" | undefined) ?? "monthly";

    const effectiveDueDay = args.dueDay ?? getCalendarDayInTimeZone(now);
    const dueDay = Math.min(31, Math.max(1, Math.floor(effectiveDueDay)));

    const referenceMonth =
      planType === "daily"
        ? now.toISOString().split("T")[0]
        : resolveFirstMonthlyReferenceMonth(now, dueDay);
    const dueDate =
      planType === "daily" ? referenceMonth : buildMonthlyDueDate(referenceMonth, dueDay);

    const activatedByFullCoupon =
      appliedCoupon && originalAmount > 0 && finalAmount === 0 && !awaitingPartnershipApproval;

    const isCashRegistration =
      !awaitingPartnershipApproval && registrationPaymentMethod === "cash" && finalAmount > 0;

    const isManualPixRegistration =
      !awaitingPartnershipApproval && registrationPaymentMethod === "pix" && finalAmount > 0;

    if (isManualPixRegistration && !args.paymentProofStorageId) {
      throw new Error("Anexe o comprovante do Pix para concluir a matrícula.");
    }

    const isRegistrationPaid = finalAmount === 0 || isManualPixRegistration;

    const userId = await ctx.db.insert("users", {
      name: args.name,
      email: args.email,
      ctId: ctId,
      role: "user",
      isVerified: true,
      birthDate: args.birthDate,
      cpf: args.cpf,
      ...(args.avatarStorageId ? { avatarUrl: args.avatarStorageId } : {}),
      createdAt: Date.now(),
    });

    const studentId = await ctx.db.insert("members", {
      roles: ["student"],
      ctId,
      userId,
      name: args.name,
      email: args.email,
      phone: args.phone,
      cpf: args.cpf,
      birthDate: args.birthDate,
      guardianName: guardianName ?? args.guardianName,
      guardianCpf: args.guardianCpf,
      guardianPhone: guardianPhone ?? args.guardianPhone,
      categoryId: primaryCategoryId,
      planId: args.planId,
      monthlyAmount: originalAmount,
      discountAmount,
      finalAmount,
      discountCouponId: couponId,
      activatedByFullCoupon: activatedByFullCoupon ? true : undefined,
      partnershipApprovalStatus,
      dueDay: dueDay,
      studentStatus: "active",
      paymentStatus: isRegistrationPaid ? "paid" : "pending",
      faceDescriptors,
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    const registrationApprovalType = isCashRegistration
      ? ("cash" as const)
      : !isRegistrationPaid
        ? ("pending" as const)
        : undefined;

    await createRegistrationEnrollments(ctx, studentId, ctId, registrationCategories, {
      source: "domain",
      approvalType: registrationApprovalType,
    });

    const paymentNotes = awaitingPartnershipApproval
      ? "Parceria — aguardando aprovação do CT."
      : finalAmount === 0 && appliedCoupon
        ? "Mensalidade zerada por cupom de desconto (100%)."
        : isCashRegistration
          ? "Pagamento em dinheiro — aguardando confirmação na recepção."
          : isManualPixRegistration
            ? "Pix manual — comprovante anexado no cadastro."
            : undefined;

    const paymentId = await ctx.db.insert("payments", {
      ctId,
      studentId,
      memberId: studentId,
      referenceMonth,
      type: planType,
      expectedAmount: finalAmount,
      paidAmount: isRegistrationPaid ? finalAmount : 0,
      dueDate,
      status: isRegistrationPaid ? "paid" : "pending",
      paidAt: isRegistrationPaid ? now.toISOString() : undefined,
      paymentMethod: awaitingPartnershipApproval
        ? "partnership"
        : finalAmount === 0
          ? "other"
          : isCashRegistration
            ? "cash"
            : isManualPixRegistration
              ? "pix"
              : undefined,
      cashApprovalStatus: isCashRegistration ? "pending" : undefined,
      paymentProofStorageId: isManualPixRegistration ? args.paymentProofStorageId : undefined,
      notes: paymentNotes,
      discountCouponId: couponId,
      originalExpectedAmount: appliedCoupon ? originalAmount : undefined,
      couponDiscountAmount: appliedCoupon ? discountAmount : undefined,
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    if (appliedCoupon && couponId) {
      await ctx.db.insert("discountCouponUses", {
        ctId,
        couponId,
        studentId,
        paymentId,
        originalAmount,
        discountAmount,
        finalAmount,
        usedAt: Date.now(),
      });

      const couponDoc = await ctx.db.get(couponId);
      if (couponDoc) {
        await ctx.db.patch(couponId, {
          usedCount: couponDoc.usedCount + 1,
          updatedAt: Date.now(),
        });
      }
    }

    await ctx.db.insert("auditLogs", {
      action: "STUDENT_REGISTERED_VIA_DOMAIN",
      details: `Aluno ${args.name} se cadastrou via link público (domínio: ${args.subdomain}).${
        appliedCoupon ? ` Cupom aplicado (desconto R$ ${discountAmount.toFixed(2)}).` : ""
      }${awaitingPartnershipApproval ? " Parceria (aguardando aprovação)." : ""}${
        isManualPixRegistration ? " Pix manual com comprovante." : ""
      }`,
      createdAt: Date.now(),
    });

    await ctx.scheduler.runAfter(0, internal.notifications.notifyAdminsOfNewStudent, {
      ctId,
      studentId,
      studentName: args.name,
      source: "domain",
      approvalType: registrationApprovalType,
    });

    if (activatedByFullCoupon || isManualPixRegistration) {
      await ctx.scheduler.runAfter(0, internal.emails.sendWelcomeEmail, {
        studentId,
      });
    }

    // Sem auto-login: o aluno define a senha no /login via primeiro acesso.
    return {
      studentId,
      paymentId,
      ctId,
      finalAmount,
      originalAmount,
      discountAmount,
      paymentStatus: isRegistrationPaid ? ("paid" as const) : ("pending" as const),
      activatedByFullCoupon,
      couponId,
      paymentMethod: registrationPaymentMethod,
      awaitingCashApproval: isCashRegistration,
      awaitingPartnershipApproval,
    };
  },
});

export const updateStudentAvatarByStudentId = mutation({
  args: {
    token: v.optional(v.string()),
    studentId: v.id("members"),
    storageId: v.string(),
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const student = await ctx.db.get(args.studentId);
    if (!student) throw new Error("Aluno não encontrado.");

    const storageId = parseStorageRefId(args.storageId);
    if (!storageId) throw new Error("Arquivo de foto inválido.");

    if (args.token) {
      const session = await ctx.db
        .query("sessions")
        .withIndex("by_token", (q) => q.eq("token", args.token!))
        .unique();

      if (!session || session.expiresAt <= Date.now()) {
        throw new Error("Sessão inválida ou expirada.");
      }

      const user = await ctx.db.get(session.userId);
      if (!user) throw new Error("Não autorizado.");

      const isAdmin = user.role === "admin" && user.ctId === student.ctId;
      const isSelf = student.userId === user._id;
      if (!isAdmin && !isSelf) {
        throw new Error("Não autorizado.");
      }
    } else {
      const isRecent = student.updatedAt > Date.now() - 1000 * 60 * 30;
      if (!isRecent) {
        throw new Error(
          "Tempo limite para upload de foto expirou. Faça login para alterar sua foto.",
        );
      }
    }

    const now = Date.now();

    await ctx.db.patch(student._id, {
      imageStorageId: storageId,
      updatedAt: now,
    });

    if (student.userId) {
      await ctx.db.patch(student.userId, {
        avatarUrl: storageId,
      });
    }

    return { success: true };
  },
});

export const removeStudentAvatarByStudentId = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const student = await ctx.db.get(args.studentId);
    if (!student) throw new Error("Aluno não encontrado.");

    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!session || session.expiresAt <= Date.now()) {
      throw new Error("Sessão inválida ou expirada.");
    }

    const sessionUser = await ctx.db.get(session.userId);
    if (!sessionUser) throw new Error("Não autorizado.");

    const isAdmin = sessionUser.role === "admin" && sessionUser.ctId === student.ctId;
    const isSelf = student.userId === sessionUser._id;
    if (!isAdmin && !isSelf) {
      throw new Error("Não autorizado.");
    }

    if (student.imageStorageId) {
      try {
        await ctx.storage.delete(student.imageStorageId);
      } catch {
        // Arquivo já removido ou referência inválida.
      }
    }

    if (student.userId) {
      const user = await ctx.db.get(student.userId);
      if (user?.avatarUrl) {
        const storageId = parseStorageRefId(user.avatarUrl);
        if (storageId && storageId !== student.imageStorageId) {
          try {
            await ctx.storage.delete(storageId);
          } catch {
            // Arquivo já removido ou referência inválida — segue limpando o campo.
          }
        }
        await ctx.db.patch(student.userId, { avatarUrl: undefined });
      }
    }

    await ctx.db.patch(student._id, {
      imageStorageId: undefined,
      updatedAt: Date.now(),
    });

    return { success: true };
  },
});

export const updateStudent = mutation({
  args: {
    token: v.string(),
    id: v.id("members"),
    name: v.optional(v.string()),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    categoryId: v.optional(v.id("categories")),
    planId: v.optional(v.id("plans")),
    monthlyAmount: v.optional(v.number()),
    discountAmount: v.optional(v.number()),
    dueDay: v.optional(v.number()),
    studentStatus: v.optional(
      v.union(v.literal("active"), v.literal("paused"), v.literal("inactive")),
    ),
    paymentStatus: v.optional(v.union(v.literal("paid"), v.literal("pending"), v.literal("late"))),
    cpf: v.optional(v.string()),
    birthDate: v.optional(v.string()),
    guardianName: v.optional(v.string()),
    guardianCpf: v.optional(v.string()),
    guardianPhone: v.optional(v.string()),
    notes: v.optional(v.string()),
    faceDescriptors: v.optional(v.array(v.array(v.number()))),
    certificateStorageId: v.optional(v.union(v.id("_storage"), v.null())),
    imageStorageId: v.optional(v.union(v.id("_storage"), v.null())),
    modalities: v.optional(v.array(v.string())),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const { id, token, ...rest } = args;
    const existing = await ctx.db.get(id);
    if (!existing || existing.ctId !== ctId) throw new Error("Student not found or unauthorized");

    let finalAmount = existing.finalAmount;
    if (args.monthlyAmount !== undefined || args.discountAmount !== undefined) {
      const monthly = args.monthlyAmount ?? existing.monthlyAmount ?? 0;
      const discount = args.discountAmount ?? existing.discountAmount ?? 0;
      if (monthly < 0 || discount < 0) {
        throw new Error("Valores de mensalidade ou desconto não podem ser negativos.");
      }
      finalAmount = Math.max(0, monthly - discount);
    }

    await ctx.db.patch(id, {
      ...rest,
      finalAmount,
      updatedAt: Date.now(),
    });

    if (existing.userId && args.imageStorageId !== undefined) {
      await ctx.db.patch(existing.userId, {
        avatarUrl: args.imageStorageId || undefined,
      });
    }

    // Se valor ou vencimento mudou, alinhar cobrança do mês atual (pendente ou paga).
    if (
      args.monthlyAmount !== undefined ||
      args.discountAmount !== undefined ||
      args.dueDay !== undefined
    ) {
      const referenceMonth = getCurrentReferenceMonth();

      const currentPayment = await ctx.db
        .query("payments")
        .withIndex("by_student_reference_month", (q) =>
          q.eq("studentId", id).eq("referenceMonth", referenceMonth),
        )
        .first();

      if (currentPayment) {
        const paymentPatch: {
          updatedAt: number;
          expectedAmount?: number;
          dueDate?: string;
        } = { updatedAt: Date.now() };
        if (args.monthlyAmount !== undefined || args.discountAmount !== undefined) {
          paymentPatch.expectedAmount = finalAmount;
        }
        if (args.dueDay !== undefined) {
          const effectiveDueDay = Math.min(31, Math.max(1, Math.floor(args.dueDay)));
          paymentPatch.dueDate = buildMonthlyDueDate(referenceMonth, effectiveDueDay);
        }
        await ctx.db.patch(currentPayment._id, paymentPatch);
      }
    }
  },
});

export const updateStudentStatus = mutation({
  args: {
    token: v.string(),
    id: v.id("members"),
    status: v.union(v.literal("active"), v.literal("paused"), v.literal("inactive")),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Student not found or unauthorized");

    await ctx.db.patch(args.id, {
      studentStatus: args.status,
      updatedAt: Date.now(),
    });
  },
});

export const deactivateStudent = mutation({
  args: { token: v.string(), id: v.id("members") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Student not found or unauthorized");

    await ctx.db.patch(args.id, {
      studentStatus: "inactive",
      updatedAt: Date.now(),
    });
  },
});

export const getPublicRegistrationCancelContext = internalQuery({
  args: {
    studentId: v.id("members"),
    paymentId: v.id("payments"),
    email: v.string(),
    subdomain: v.optional(v.string()),
    isCustom: v.optional(v.boolean()),
    inviteToken: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    if (!args.subdomain?.trim() && !args.inviteToken?.trim()) {
      throw new Error("Academia não identificada.");
    }

    const ctId = await resolveCtIdForPublicRegistration(ctx, {
      subdomain: args.subdomain,
      isCustom: args.isCustom,
      inviteToken: args.inviteToken,
    });

    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Cadastro não encontrado.");
    }

    const payment = await ctx.db.get(args.paymentId);
    if (!payment || payment.studentId !== args.studentId || payment.ctId !== ctId) {
      throw new Error("Pagamento não encontrado para este cadastro.");
    }

    assertPublicRegistrationCancellable(student, payment, args.email);

    return {
      ctId,
      studentName: student.name,
    };
  },
});

export const rollbackPublicStudentRegistration = internalMutation({
  args: {
    studentId: v.id("members"),
    paymentId: v.id("payments"),
    email: v.string(),
    ctId: v.id("cts"),
    subdomain: v.optional(v.string()),
    isCustom: v.optional(v.boolean()),
    inviteToken: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const resolvedCtId = await resolveCtIdForPublicRegistration(ctx, {
      subdomain: args.subdomain,
      isCustom: args.isCustom,
      inviteToken: args.inviteToken,
    });
    if (resolvedCtId !== args.ctId) {
      throw new Error("Academia não confere com o cadastro.");
    }

    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== args.ctId) {
      throw new Error("Cadastro não encontrado.");
    }

    const payment = await ctx.db.get(args.paymentId);
    if (!payment || payment.studentId !== args.studentId) {
      throw new Error("Pagamento não encontrado.");
    }

    assertPublicRegistrationCancellable(student, payment, args.email);

    await revertStudentInviteIfCompleted(ctx, args.ctId, args.studentId);
    await deleteStudentRelatedRecords(ctx, student, {
      blockIfPaidPayment: true,
      blockIfUserHasPassword: true,
    });

    await ctx.db.insert("auditLogs", {
      action: "PUBLIC_REGISTRATION_CANCELLED",
      details: `Cadastro público cancelado pelo usuário: ${student.name} (${args.email.trim()}).`,
      createdAt: Date.now(),
    });

    return { ok: true as const };
  },
});

export const deleteStudent = mutation({
  args: { token: v.string(), id: v.id("members") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Student not found or unauthorized");

    await deleteStudentRelatedRecords(ctx, existing, { blockIfPaidPayment: false });
  },
});

export const updateMyFaceID = mutation({
  args: {
    token: v.string(),
    faceDescriptors: v.array(v.array(v.number())),
  },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      throw new Error("Sessão expirada ou inválida.");
    }

    // Buscar o perfil de aluno vinculado a este usuário
    const studentDoc = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", session.userId))
      .first();

    if (!studentDoc) {
      throw new Error("Perfil de aluno não encontrado para este usuário.");
    }

    await ctx.db.patch(studentDoc._id, {
      faceDescriptors: args.faceDescriptors,
      updatedAt: Date.now(),
    });

    return studentDoc._id;
  },
});

export const completeStudentOnboarding = mutation({
  args: {
    token: v.string(),
    birthDate: v.string(),
    planId: v.id("plans"),
    categoryIds: v.array(v.id("categories")),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const student = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", user._id))
      .unique();
    if (!student) {
      throw new Error("Cadastro de aluno não encontrado para este usuário.");
    }

    const ctId = student.ctId;

    // Validate plan
    const plan = await ctx.db.get(args.planId);
    if (!plan || plan.ctId !== ctId || !plan.active) {
      throw new Error("Plano inválido para este Centro de Treinamento.");
    }

    // Validate categories
    const primaryCategoryId = args.categoryIds[0];
    const loadedCategories: Doc<"categories">[] = [];
    for (const catId of args.categoryIds) {
      const category = await ctx.db.get(catId);
      if (!category || category.ctId !== ctId || !category.active) {
        throw new Error("Turma inválida para este Centro de Treinamento.");
      }
      loadedCategories.push(category);
    }

    // Check limits
    assertRegistrationCategoriesAllowed(plan, loadedCategories, ctId);

    const now = Date.now();

    // Update user
    await ctx.db.patch(user._id, {
      birthDate: args.birthDate,
      onboardingCompleted: true,
    });

    // Update student member
    await ctx.db.patch(student._id, {
      birthDate: args.birthDate,
      categoryId: primaryCategoryId,
      planId: args.planId,
      monthlyAmount: plan.amount,
      discountAmount: 0,
      finalAmount: plan.amount,
      dueDay: new Date().getDate(),
      updatedAt: now,
    });

    // Create enrollments
    await createRegistrationEnrollments(ctx, student._id, ctId, loadedCategories);

    // Create first payment if plan has value
    if (plan.amount > 0) {
      const currentDate = new Date();
      const referenceMonth = `${currentDate.getFullYear()}-${String(currentDate.getMonth() + 1).padStart(2, "0")}`;
      
      const existingPayment = await ctx.db
        .query("payments")
        .withIndex("by_student_reference_month", (q) =>
          q.eq("studentId", student._id).eq("referenceMonth", referenceMonth),
        )
        .first();

      if (!existingPayment) {
        const monthlyDueDate = `${referenceMonth}-${String(currentDate.getDate()).padStart(2, "0")}`;
        await ctx.db.insert("payments", {
          ctId,
          studentId: student._id,
          memberId: student._id,
          referenceMonth,
          type: "monthly",
          expectedAmount: plan.amount,
          paidAmount: 0,
          dueDate: monthlyDueDate,
          status: "pending",
          createdAt: now,
          updatedAt: now,
        });
      }
    }

    return { success: true };
  },
});

export const bulkCreateStudents = mutation({
  args: {
    token: v.string(),
    students: v.array(
      v.object({
        name: v.string(),
        email: v.optional(v.string()),
        phone: v.optional(v.string()),
        categoryId: v.optional(v.id("categories")),
        planId: v.optional(v.id("plans")),
        monthlyAmount: v.number(),
        discountAmount: v.number(),
        dueDay: v.optional(v.number()),
        studentStatus: v.union(v.literal("active"), v.literal("paused"), v.literal("inactive")),
        paymentStatus: v.union(v.literal("paid"), v.literal("pending"), v.literal("late")),
      }),
    ),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);

    const hashPassword = async (password: string) => {
      const encoder = new TextEncoder();
      const data = encoder.encode(password);
      const hashBuffer = await crypto.subtle.digest("SHA-256", data);
      const hashArray = Array.from(new Uint8Array(hashBuffer));
      return hashArray.map((b) => b.toString(16).padStart(2, "0")).join("");
    };

    const DEFAULT_STUDENT_PASSWORD = "aluno123";
    const now = new Date();
    const nowMs = Date.now();
    const created: { studentId: Id<"members">; name: string }[] = [];
    const skipped: { name: string; reason: string }[] = [];

    for (const s of args.students) {
      try {
        if (s.monthlyAmount < 0 || s.discountAmount < 0) {
          throw new Error("Valores de mensalidade ou desconto não podem ser negativos.");
        }
        const finalAmount = Math.max(0, s.monthlyAmount - s.discountAmount);

        const plan = s.planId ? await ctx.db.get(s.planId) : null;
        if (plan?.type === "daily") {
          throw new Error("Importação em lote não suporta planos diários.");
        }
        const planType = plan?.type || "monthly";

        const normalizedEmail = s.email?.toLowerCase().trim() || undefined;
        let userId: Id<"users"> | undefined;
        if (normalizedEmail) {
          const existingStudent = await ctx.db
            .query("members")
            .withIndex("by_ct_email", (q) => q.eq("ctId", ctId).eq("email", normalizedEmail))
            .first();
          if (existingStudent) {
            throw new Error("E-mail já cadastrado nesta academia.");
          }

          await validateUserLimit(ctx, normalizedEmail, ctId);
          const hashedPassword = await hashPassword(DEFAULT_STUDENT_PASSWORD);
          userId = await ctx.db.insert("users", {
            name: s.name,
            email: normalizedEmail,
            password: hashedPassword,
            ctId,
            role: "user",
            isVerified: true,
            createdAt: nowMs,
          });
        }

        const effectiveDueDay = s.dueDay ?? getCalendarDayInTimeZone(now);
        const dueDay = Math.min(31, Math.max(1, Math.floor(effectiveDueDay)));
        const referenceMonth = resolveFirstMonthlyReferenceMonth(now, dueDay);

        const studentId = await ctx.db.insert("members", {
          roles: ["student"],
          ...s,
          email: normalizedEmail,
          userId,
          ctId,
          finalAmount,
          createdAt: nowMs,
          updatedAt: nowMs,
        });

        const dueDate = buildMonthlyDueDate(referenceMonth, dueDay);

        await ctx.db.insert("payments", {
          ctId,
          studentId,
          memberId: studentId,
          referenceMonth,
          type: planType,
          expectedAmount: finalAmount,
          paidAmount: s.paymentStatus === "paid" ? finalAmount : 0,
          dueDate,
          status: s.paymentStatus,
          paidAt: s.paymentStatus === "paid" ? now.toISOString() : undefined,
          createdAt: nowMs,
          updatedAt: nowMs,
        });

        created.push({ studentId, name: s.name });
      } catch (error: unknown) {
        const reason = error instanceof Error ? error.message : "Erro desconhecido";
        skipped.push({ name: s.name, reason });
      }
    }

    return { created, skipped };
  },
});

export const generatePublicStudentUploadUrl = mutation({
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
    if (!ct) throw new Error("Academia não encontrada.");
    return await ctx.storage.generateUploadUrl();
  },
});

export const generatePublicStudentUploadUrlByInviteToken = mutation({
  args: {
    inviteToken: v.string(),
  },
  handler: async (ctx, args) => {
    const token = args.inviteToken.trim();
    if (!token) throw new Error("Token inválido.");

    const invite = await ctx.db
      .query("studentInvites")
      .withIndex("by_token", (q) => q.eq("token", token))
      .unique();

    if (invite) {
      if (invite.expiresAt < Date.now()) {
        throw new Error("Convite expirado.");
      }
      if (invite.status !== "pending") {
        throw new Error("Convite indisponível.");
      }
      const ct = await ctx.db.get(invite.ctId);
      if (!ct) throw new Error("Academia não encontrada.");
      return await ctx.storage.generateUploadUrl();
    }

    const ct = await ctx.db
      .query("cts")
      .withIndex("by_public_invite_token", (q) => q.eq("publicInviteToken", token))
      .unique();

    if (!ct) throw new Error("Academia não encontrada.");
    return await ctx.storage.generateUploadUrl();
  },
});

export const getCTDataByDomain = query({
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

    if (!ct) return null;

    return {
      _id: ct._id,
      name: ct.name,
      subdomain: ct.subdomain,
      customDomain: ct.customDomain,
      logo: ct.logo,
      primaryColor: ct.primaryColor,
      phone: ct.phone,
      address: ct.address,
      email: ct.email,
      facialAttendanceEnabled: ct.facialAttendanceEnabled,
      facialPublicRegistrationEnabled: ct.facialPublicRegistrationEnabled,
      couponsEnabled: ct.couponsEnabled !== false,
    };
  },
});