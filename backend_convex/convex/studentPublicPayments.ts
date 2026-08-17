// @ts-nocheck
import { v } from "convex/values";
import { action, internalMutation, internalQuery, query } from "./_generated/server";
import type { MutationCtx, QueryCtx } from "./_generated/server";
import { api, internal } from "./_generated/api";
import type { Id } from "./_generated/dataModel";
import { resolveCtByDomain } from "./utils";
import { getCalendarDateISO } from "./lib/calendarDate";
import { getPaymentDisplayStatus } from "./lib/paymentDisplayStatus";
import { buildMonthlyDueDate, getCurrentReferenceMonth } from "./lib/referenceMonth";
import { isEligibleForMonthlyBilling } from "./lib/billableMembers";
import { validatePackSessionDates } from "./lib/packSessionDates";
import { mapPlanForPublicEnrollment } from "./lib/planEnrollmentLimits";
import {
  resolveStaticPix,
  pickStaticPixFromCt,
  staticPixResultValidator,
  hasDynamicPixConfig,
} from "./lib/staticPix";

function isEnrollmentPlan(plan: { type?: "monthly" | "daily" }) {
  return plan.type !== "daily";
}

async function buildOnboardingBandageForPortal(
  ctx: QueryCtx,
  ct: {
    _id: Id<"cts">;
    storeEnabled?: boolean;
    onboardingBandageProductId?: Id<"storeProducts">;
    onboardingBandageTutorialId?: Id<"ctTutorials">;
  },
) {
  if (!ct.onboardingBandageTutorialId) return null;

  const tutorial = await ctx.db.get(ct.onboardingBandageTutorialId);
  if (!tutorial || tutorial.ctId !== ct._id || !tutorial.active) return null;

  const result: {
    tutorialId: Id<"ctTutorials">;
    tutorialTitle: string;
    productId?: Id<"storeProducts">;
    productName?: string;
    productPriceCents?: number;
    productImageUrl?: string;
  } = {
    tutorialId: tutorial._id,
    tutorialTitle: tutorial.title,
  };

  if (ct.onboardingBandageProductId && ct.storeEnabled) {
    const product = await ctx.db.get(ct.onboardingBandageProductId);
    if (product && product.ctId === ct._id && product.active) {
      result.productId = product._id;
      result.productName = product.name;
      result.productPriceCents = product.priceCents;

      const imageIds = product.imageStorageIds?.length
        ? product.imageStorageIds
        : product.imageStorageId
          ? [product.imageStorageId]
          : [];
      if (imageIds[0]) {
        try {
          result.productImageUrl =
            (await ctx.storage.getUrl(imageIds[0] as Id<"_storage">)) ?? undefined;
        } catch {
          /* storage id inválido */
        }
      }
    }
  }

  return result;
}

const MAX_LOOKUP_RESULTS = 8;

function normalizeNameForSearch(name: string): string {
  return name
    .trim()
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "");
}

function getTodayReferenceDay(): string {
  return getCalendarDateISO();
}

function normalizePhoneDigits(phone?: string): string | undefined {
  const digits = phone?.replace(/\D/g, "") ?? "";
  return digits.length >= 8 ? digits : undefined;
}

function maskPhone(phone?: string): string | undefined {
  const digits = normalizePhoneDigits(phone);
  if (!digits) return undefined;
  const last4 = digits.slice(-4);
  return `***${last4}`;
}

async function assertActiveCategoryForCt(
  ctx: MutationCtx,
  ctId: Id<"cts">,
  categoryId: Id<"categories">,
) {
  const category = await ctx.db.get(categoryId);
  if (!category || category.ctId !== ctId || !category.active) {
    throw new Error("Turma indisponível. Escolha outra opção.");
  }
  return category;
}

async function findOrCreateDayPassStudent(
  ctx: MutationCtx,
  args: {
    ctId: Id<"cts">;
    planId: Id<"plans">;
    categoryId: Id<"categories">;
    name: string;
    phone?: string;
    unitAmount: number;
  },
): Promise<{ studentId: Id<"members">; createdStudent: boolean }> {
  const trimmedName = args.name.trim();
  const phoneDigits = normalizePhoneDigits(args.phone);
  const now = Date.now();

  if (phoneDigits) {
    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .collect();

    const existing = students.find(
      (s) =>
        s.notes === "public_day_pass" &&
        s.studentStatus === "active" &&
        normalizePhoneDigits(s.phone) === phoneDigits,
    );

    if (existing) {
      await ctx.db.patch(existing._id, {
        name: trimmedName,
        phone: args.phone?.trim() || existing.phone,
        planId: args.planId,
        categoryId: args.categoryId,
        updatedAt: now,
      });
      return { studentId: existing._id, createdStudent: false };
    }
  }

  const studentId = await ctx.db.insert("members", {
    roles: ["student"],
    ctId: args.ctId,
    name: trimmedName,
    phone: args.phone?.trim() || undefined,
    planId: args.planId,
    categoryId: args.categoryId,
    monthlyAmount: args.unitAmount,
    discountAmount: 0,
    finalAmount: args.unitAmount,
    studentStatus: "active",
    paymentStatus: "pending",
    notes: "public_day_pass",
    createdAt: now,
    updatedAt: now,
  });

  return { studentId, createdStudent: true };
}

async function assertStudentBelongsToCt(
  ctx: MutationCtx,
  args: { ctId: Id<"cts">; studentId: Id<"members"> },
) {
  const student = await ctx.db.get(args.studentId);
  if (!student || student.ctId !== args.ctId) {
    throw new Error("Aluno não encontrado nesta academia.");
  }
  return student;
}

async function assertStudentEligibleForDayPass(
  ctx: MutationCtx,
  args: { ctId: Id<"cts">; studentId: Id<"members"> },
) {
  const student = await assertStudentBelongsToCt(ctx, args);
  if (student.studentStatus !== "active") {
    throw new Error("Sua matrícula não está ativa. Fale com a recepção da academia.");
  }
  const dailyPlan = await getActiveDailyPlanForCt(ctx, args.ctId);
  if (!dailyPlan) {
    throw new Error("Plano de diária indisponível no momento.");
  }
  return { student, plan: dailyPlan };
}

type LookupPaymentState =
  | "paid"
  | "pending"
  | "late"
  | "missing"
  | "daily_plan"
  | "inactive_student";

async function getActiveDailyPlanForCt(ctx: QueryCtx | MutationCtx, ctId: Id<"cts">) {
  const plans = await ctx.db
    .query("plans")
    .withIndex("by_ct_active", (q) => q.eq("ctId", ctId).eq("active", true))
    .collect();
  return (
    plans.filter((p) => p.type === "daily").sort((a, b) => (a.order ?? 0) - (b.order ?? 0))[0] ??
    null
  );
}

async function resolvePortalLookupPaymentState(
  ctx: QueryCtx,
  student: {
    _id: Id<"members">;
    studentStatus: string;
    paymentStatus?: string;
    notes?: string;
    planId?: Id<"plans">;
    finalAmount: number;
  },
  plan: { type?: string } | null,
): Promise<{
  paymentState: LookupPaymentState;
  referenceMonth?: string;
  amount?: number;
}> {
  if (student.studentStatus !== "active") {
    return { paymentState: "inactive_student" };
  }

  const planType = plan?.type ?? "monthly";
  const isPublicDayPass = student.notes === "public_day_pass";

  if (planType === "daily" && !isPublicDayPass) {
    if (student.paymentStatus === "paid") return { paymentState: "paid" };
    if (student.paymentStatus === "late") return { paymentState: "late" };
    if (student.paymentStatus === "pending") return { paymentState: "pending" };
    return { paymentState: "daily_plan" };
  }

  if (isPublicDayPass) {
    return { paymentState: "daily_plan" };
  }

  const referenceMonth = getCurrentReferenceMonth();
  const payment = await ctx.db
    .query("payments")
    .withIndex("by_student_reference_month", (q) =>
      q.eq("studentId", student._id).eq("referenceMonth", referenceMonth),
    )
    .first();

  if (!payment) {
    return {
      paymentState: "missing",
      referenceMonth,
      amount: student.finalAmount,
    };
  }

  return {
    paymentState: getPaymentDisplayStatus(payment),
    referenceMonth: payment.referenceMonth,
    amount: payment.expectedAmount,
  };
}

export const getPortalContext = query({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ct = await resolveCtByDomain(ctx, args.subdomain, args.isCustom);
    if (!ct) return null;

    const plans = await ctx.db
      .query("plans")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ct._id).eq("active", true))
      .collect();

    const ctPix = pickStaticPixFromCt(ct);

    const dailyPlans = plans
      .filter((p) => p.type === "daily")
      .sort((a, b) => (a.order ?? 0) - (b.order ?? 0))
      .map((p) => ({
        _id: p._id,
        name: p.name,
        amount: p.amount,
        description: p.description,
        pixCopiaECola: p.pixCopiaECola?.trim() || ctPix.pixCopiaECola,
      }));

    const enrollmentPlans = plans
      .filter(isEnrollmentPlan)
      .sort((a, b) => (a.order ?? 0) - (b.order ?? 0))
      .map((plan) => mapPlanForPublicEnrollment(plan, pickStaticPixFromCt(ct)));

    let logoUrl: string | undefined = ct.logoUrl;
    if (ct.logo) {
      if (ct.logo.startsWith("http://") || ct.logo.startsWith("https://")) {
        logoUrl = ct.logo;
      } else {
        try {
          logoUrl = (await ctx.storage.getUrl(ct.logo as Id<"_storage">)) || logoUrl;
        } catch {
          /* storage id inválido — usa fallback */
        }
      }
    }

    const categories = await ctx.db
      .query("categories")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ct._id).eq("active", true))
      .collect();

    const activeTutorials = await ctx.db
      .query("ctTutorials")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ct._id).eq("active", true))
      .collect();

    const sponsorPlansRaw = await ctx.db
      .query("sponsorPlans")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ct._id).eq("active", true))
      .collect();

    const sponsorPlans = sponsorPlansRaw
      .sort((a, b) => (a.order ?? 0) - (b.order ?? 0))
      .map((p) => ({
        _id: p._id,
        name: p.name,
        amount: p.amount,
        description: p.description,
        benefits: p.benefits,
      }));

    const onboardingBandage = await buildOnboardingBandageForPortal(ctx, ct);

    return {
      ctId: ct._id,
      name: ct.name,
      logoUrl,
      customDomain: ct.customDomain,
      primaryColor: ct.primaryColor,
      phone: ct.phone,
      address: ct.address,
      storeEnabled: !!ct.storeEnabled,
      tutorialsCount: activeTutorials.length,
      onboardingBandage,
      ctPix: {
        ...ctPix,
        hasDynamicPix: hasDynamicPixConfig(ct),
      },
      dailyPlans,
      enrollmentPlans,
      sponsorPlans,
      categories: categories
        .sort((a, b) => a.name.localeCompare(b.name, "pt-BR"))
        .map((c) => ({
          _id: c._id,
          name: c.name,
          schedule: c.schedule,
          time: c.time,
          startTime: c.startTime,
          endTime: c.endTime,
          days: c.days,
          modalities: c.modalities,
          targetAudience: c.targetAudience,
          gender: c.gender,
          target: c.target,
          isDefaultCatchAll: c.isDefaultCatchAll === true,
        })),
    };
  },
});

async function resolveCtIdForPixPreview(
  ctx: QueryCtx,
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

  const ct = await resolveCtByDomain(ctx, subdomain, args.isCustom);
  if (!ct) throw new Error("Academia não encontrada.");
  return ct._id;
}

export const resolvePixCheckout = internalQuery({
  args: {
    ctId: v.id("cts"),
    planId: v.optional(v.id("plans")),
    amount: v.number(),
  },
  returns: staticPixResultValidator,
  handler: async (ctx, args) => {
    const ct = await ctx.db.get(args.ctId);
    const plan = args.planId ? await ctx.db.get(args.planId) : null;
    if (plan && plan.ctId !== args.ctId) {
      throw new Error("Plano inválido para esta academia.");
    }
    return resolveStaticPix(plan, ct, args.amount, {
      notConfiguredMessage:
        "Pix ainda não configurado. Configure em Financeiro → Banco ou fale com a recepção.",
    });
  },
});

export const previewAmountPix = query({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    amount: v.number(),
  },
  returns: staticPixResultValidator,
  handler: async (ctx, args) => {
    const ct = await resolveCtByDomain(ctx, args.subdomain, args.isCustom);
    if (!ct) throw new Error("Academia não encontrada.");
    const result = resolveStaticPix(null, ct, args.amount, {
      notConfiguredMessage: "Pix ainda não configurado. Fale com a recepção da academia.",
    });
    if (
      !result.hasStaticPix &&
      result.pixError === "Plano não encontrado para gerar Pix estático."
    ) {
      return {
        ...result,
        pixError: "Pix ainda não configurado. Fale com a recepção da academia.",
      };
    }
    return result;
  },
});

export const previewEnrollmentPix = query({
  args: {
    subdomain: v.optional(v.string()),
    isCustom: v.optional(v.boolean()),
    inviteToken: v.optional(v.string()),
    planId: v.id("plans"),
    amount: v.number(),
  },
  returns: staticPixResultValidator,
  handler: async (ctx, args) => {
    const ctId = await resolveCtIdForPixPreview(ctx, args);
    const plan = await ctx.db.get(args.planId);
    if (!plan || plan.ctId !== ctId || !plan.active) {
      throw new Error("Plano indisponível.");
    }
    const ct = await ctx.db.get(ctId);
    return resolveStaticPix(plan, ct, args.amount, {
      notConfiguredMessage:
        "Pix ainda não configurado para este plano. Fale com a recepção da academia.",
    });
  },
});

export const lookupStudentsByName = query({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    name: v.string(),
  },
  handler: async (ctx, args) => {
    const ct = await resolveCtByDomain(ctx, args.subdomain, args.isCustom);
    if (!ct) return { error: "ct_not_found" as const, matches: [] };

    const needle = normalizeNameForSearch(args.name);
    if (needle.length < 2) {
      return { error: "name_too_short" as const, matches: [] };
    }

    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
      .collect();

    const referenceMonth = getCurrentReferenceMonth();

    const matches = [];
    for (const student of students) {
      if (!normalizeNameForSearch(student.name).includes(needle)) continue;

      const plan = student.planId ? await ctx.db.get(student.planId) : null;
      const planType = plan?.type ?? "monthly";

      let categoryLabel: string | undefined;
      if (student.categoryId) {
        const category = await ctx.db.get(student.categoryId);
        categoryLabel = category?.name;
      }

      if (planType === "daily") {
        matches.push({
          studentId: student._id,
          displayName: student.name,
          categoryLabel,
          studentStatus: student.studentStatus,
          paymentState: "daily_plan" as const,
        });
        if (matches.length >= MAX_LOOKUP_RESULTS) break;
        continue;
      }

      if (student.studentStatus !== "active") {
        matches.push({
          studentId: student._id,
          displayName: student.name,
          categoryLabel,
          studentStatus: student.studentStatus,
          paymentState: "inactive_student" as const,
        });
        if (matches.length >= MAX_LOOKUP_RESULTS) break;
        continue;
      }

      const payment = await ctx.db
        .query("payments")
        .withIndex("by_student_reference_month", (q) =>
          q.eq("studentId", student._id).eq("referenceMonth", referenceMonth),
        )
        .first();

      if (!payment) {
        matches.push({
          studentId: student._id,
          displayName: student.name,
          categoryLabel,
          studentStatus: student.studentStatus,
          paymentState: "missing" as const,
          referenceMonth,
          amount: student.finalAmount,
        });
      } else {
        const displayStatus = getPaymentDisplayStatus(payment);
        matches.push({
          studentId: student._id,
          displayName: student.name,
          categoryLabel,
          studentStatus: student.studentStatus,
          paymentState: displayStatus,
          referenceMonth: payment.referenceMonth,
          amount: payment.expectedAmount,
          paymentId: payment._id,
        });
      }

      if (matches.length >= MAX_LOOKUP_RESULTS) break;
    }

    return { error: null, matches };
  },
});

export const lookupDayPassStudentsByName = query({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    name: v.string(),
  },
  handler: async (ctx, args) => {
    const ct = await resolveCtByDomain(ctx, args.subdomain, args.isCustom);
    if (!ct) return { error: "ct_not_found" as const, matches: [] };

    const needle = normalizeNameForSearch(args.name);
    if (needle.length < 2) {
      return { error: "name_too_short" as const, matches: [] };
    }

    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
      .collect();

    const matches = [];
    for (const student of students) {
      if (!normalizeNameForSearch(student.name).includes(needle)) continue;

      const plan = student.planId ? await ctx.db.get(student.planId) : null;

      let categoryLabel: string | undefined;
      if (student.categoryId) {
        const category = await ctx.db.get(student.categoryId);
        categoryLabel = category?.name;
      }

      const { paymentState, referenceMonth, amount } = await resolvePortalLookupPaymentState(
        ctx,
        student,
        plan,
      );

      matches.push({
        studentId: student._id,
        displayName: student.name,
        categoryId: student.categoryId,
        categoryLabel,
        phoneMasked: maskPhone(student.phone),
        studentStatus: student.studentStatus,
        paymentState,
        referenceMonth,
        amount,
      });

      if (matches.length >= MAX_LOOKUP_RESULTS) break;
    }

    return { error: null, matches };
  },
});

export const prepareDayPass = internalMutation({
  args: {
    ctId: v.id("cts"),
    planId: v.id("plans"),
    categoryId: v.id("categories"),
    name: v.string(),
    phone: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ct = await ctx.db.get(args.ctId);
    if (!ct) throw new Error("Academia não encontrada.");

    await assertActiveCategoryForCt(ctx, args.ctId, args.categoryId);

    const plan = await ctx.db.get(args.planId);
    if (!plan || plan.ctId !== args.ctId || !plan.active) {
      throw new Error("Plano indisponível.");
    }
    if (plan.type !== "daily") {
      throw new Error("Plano inválido para diária.");
    }
    if (plan.amount < 0) throw new Error("Plano com valor inválido.");

    const trimmedName = args.name.trim();
    if (trimmedName.length < 2) {
      throw new Error("Informe seu nome completo.");
    }

    const now = Date.now();
    const referenceMonth = getTodayReferenceDay();
    const finalAmount = plan.amount;

    const { studentId } = await findOrCreateDayPassStudent(ctx, {
      ctId: args.ctId,
      planId: args.planId,
      categoryId: args.categoryId,
      name: trimmedName,
      phone: args.phone,
      unitAmount: plan.amount,
    });

    // Evita múltiplos pagamentos pendentes para a mesma data (e garante que o Pix novo aponte pro payment atual).
    const existingToday = await ctx.db
      .query("payments")
      .withIndex("by_student_reference_month", (q) =>
        q.eq("studentId", studentId).eq("referenceMonth", referenceMonth),
      )
      .collect();
    for (const p of existingToday) {
      if (p.type === "daily" && p.status === "pending") {
        await ctx.db.delete(p._id);
      }
    }

    const paymentId = await ctx.db.insert("payments", {
      ctId: args.ctId,
      studentId,
      memberId: studentId,
      referenceMonth,
      type: "daily",
      expectedAmount: finalAmount,
      paidAmount: 0,
      dueDate: referenceMonth,
      status: "pending",
      notes: "Portal público - diária",
      createdAt: now,
      updatedAt: now,
    });

    return {
      studentId,
      paymentId,
      planId: args.planId,
      amount: finalAmount,
      studentName: trimmedName,
      studentPhone: args.phone,
    };
  },
});

export const prepareDayPassForStudent = internalMutation({
  args: {
    ctId: v.id("cts"),
    studentId: v.id("members"),
  },
  handler: async (ctx, args) => {
    const ct = await ctx.db.get(args.ctId);
    if (!ct) throw new Error("Academia não encontrada.");

    const { student, plan } = await assertStudentEligibleForDayPass(ctx, {
      ctId: args.ctId,
      studentId: args.studentId,
    });

    if (!plan || plan.ctId !== args.ctId || !plan.active || plan.type !== "daily") {
      throw new Error("Plano de diária indisponível no momento.");
    }

    if (!student.categoryId) {
      throw new Error("Turma não encontrada no cadastro. Fale com a recepção da academia.");
    }
    await assertActiveCategoryForCt(ctx, args.ctId, student.categoryId);

    const referenceMonth = getTodayReferenceDay();
    const now = Date.now();

    const existingToday = await ctx.db
      .query("payments")
      .withIndex("by_student_reference_month", (q) =>
        q.eq("studentId", student._id).eq("referenceMonth", referenceMonth),
      )
      .collect();
    for (const p of existingToday) {
      if (p.type === "daily" && p.status === "pending") {
        await ctx.db.delete(p._id);
      }
    }

    const paymentId = await ctx.db.insert("payments", {
      ctId: args.ctId,
      studentId: student._id,
      referenceMonth,
      type: "daily",
      expectedAmount: plan.amount,
      paidAmount: 0,
      dueDate: referenceMonth,
      status: "pending",
      notes: "Portal público - diária (cadastro existente)",
      createdAt: now,
      updatedAt: now,
    });

    return {
      studentId: student._id,
      paymentId,
      planId: plan._id,
      amount: plan.amount,
      studentName: student.name,
      studentPhone: student.phone,
    };
  },
});

export const prepareDayPassPackForStudent = internalMutation({
  args: {
    ctId: v.id("cts"),
    studentId: v.id("members"),
    sessionDates: v.array(v.string()),
  },
  handler: async (ctx, args) => {
    const ct = await ctx.db.get(args.ctId);
    if (!ct) throw new Error("Academia não encontrada.");

    const { student, plan } = await assertStudentEligibleForDayPass(ctx, {
      ctId: args.ctId,
      studentId: args.studentId,
    });

    if (!plan || plan.ctId !== args.ctId || !plan.active || plan.type !== "daily") {
      throw new Error("Plano de diária indisponível no momento.");
    }

    if (!student.categoryId) {
      throw new Error("Turma não encontrada no cadastro. Fale com a recepção da academia.");
    }
    await assertActiveCategoryForCt(ctx, args.ctId, student.categoryId);

    const sessionDates = validatePackSessionDates(args.sessionDates);
    const totalAmount = sessionDates.length * plan.amount;
    const packId = crypto.randomUUID();
    const now = Date.now();
    const datesLabel = sessionDates.join(", ");

    const existingPayments = await ctx.db
      .query("payments")
      .withIndex("by_student", (q) => q.eq("studentId", student._id))
      .collect();
    for (const payment of existingPayments) {
      if (payment.type === "daily" && payment.status === "pending") {
        await ctx.db.delete(payment._id);
      }
    }

    for (const date of sessionDates) {
      const existing = await ctx.db
        .query("payments")
        .withIndex("by_student_reference_month", (q) =>
          q.eq("studentId", student._id).eq("referenceMonth", date),
        )
        .first();
      if (existing?.status === "paid") {
        throw new Error(`Já existe cobrança paga para a data ${date}. Escolha outra data.`);
      }
    }

    await ctx.db.patch(student._id, {
      finalAmount: totalAmount,
      monthlyAmount: plan.amount,
      paymentStatus: "pending",
      updatedAt: now,
    });

    const leadDate = sessionDates[0];
    let leadPaymentId: Id<"payments"> | null = null;
    const paymentIds: Id<"payments">[] = [];

    for (const date of sessionDates) {
      const isLead = date === leadDate;
      const paymentId = await ctx.db.insert("payments", {
        ctId: args.ctId,
        studentId: student._id,
        referenceMonth: date,
        type: "daily",
        expectedAmount: isLead ? totalAmount : 0,
        paidAmount: 0,
        dueDate: date,
        status: "pending",
        packId,
        packRole: isLead ? "lead" : "session",
        notes: isLead
          ? `Portal público - pacote diárias (cadastro existente, ${sessionDates.length} aulas): ${datesLabel}`
          : `Portal público - pacote diárias (cadastro existente, aula ${date})`,
        createdAt: now,
        updatedAt: now,
      });
      paymentIds.push(paymentId);
      if (isLead) leadPaymentId = paymentId;
    }

    if (!leadPaymentId) {
      throw new Error("Falha ao criar cobrança do pacote.");
    }

    return {
      studentId: student._id,
      leadPaymentId,
      paymentIds,
      packId,
      planId: plan._id,
      amount: totalAmount,
      sessionDates,
      quantity: sessionDates.length,
      studentName: student.name,
      studentPhone: student.phone,
    };
  },
});

export const rollbackDayPass = internalMutation({
  args: {
    studentId: v.id("members"),
    paymentId: v.id("payments"),
    ctId: v.id("cts"),
  },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.paymentId);
    const student = await ctx.db.get(args.studentId);
    if (!payment || payment.ctId !== args.ctId || payment.studentId !== args.studentId) {
      return;
    }
    if (payment.status === "paid") return;

    if (payment.packId) {
      await rollbackDayPassPackHandler(ctx, {
        packId: payment.packId,
        ctId: args.ctId,
        studentId: args.studentId,
        deleteStudentIfDayPass: student?.notes === "public_day_pass",
      });
      return;
    }

    await ctx.db.delete(args.paymentId);
    if (student && student.notes === "public_day_pass") {
      const remaining = await ctx.db
        .query("payments")
        .withIndex("by_student", (q) => q.eq("studentId", args.studentId))
        .first();
      if (!remaining) {
        await ctx.db.delete(args.studentId);
      }
    }
  },
});

async function rollbackDayPassPackHandler(
  ctx: MutationCtx,
  args: {
    packId: string;
    ctId: Id<"cts">;
    studentId: Id<"members">;
    deleteStudentIfDayPass: boolean;
  },
) {
  const packPayments = await ctx.db
    .query("payments")
    .withIndex("by_student", (q) => q.eq("studentId", args.studentId))
    .collect();

  const inPack = packPayments.filter((p) => p.packId === args.packId && p.ctId === args.ctId);

  const lead = inPack.find((p) => p.packRole === "lead");
  if (!lead || lead.status === "paid") return;

  for (const payment of inPack) {
    if (payment.status !== "paid") {
      await ctx.db.delete(payment._id);
    }
  }

  if (args.deleteStudentIfDayPass) {
    const remaining = await ctx.db
      .query("payments")
      .withIndex("by_student", (q) => q.eq("studentId", args.studentId))
      .first();
    if (!remaining) {
      await ctx.db.delete(args.studentId);
    }
  }
}

export const rollbackDayPassPack = internalMutation({
  args: {
    packId: v.string(),
    ctId: v.id("cts"),
    studentId: v.id("members"),
    createdStudent: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const student = await ctx.db.get(args.studentId);
    await rollbackDayPassPackHandler(ctx, {
      packId: args.packId,
      ctId: args.ctId,
      studentId: args.studentId,
      deleteStudentIfDayPass:
        args.createdStudent === true ||
        (student?.notes === "public_day_pass" && args.createdStudent !== false),
    });
  },
});

export const prepareDayPassPack = internalMutation({
  args: {
    ctId: v.id("cts"),
    planId: v.id("plans"),
    categoryId: v.id("categories"),
    name: v.string(),
    phone: v.optional(v.string()),
    sessionDates: v.array(v.string()),
  },
  handler: async (ctx, args) => {
    const ct = await ctx.db.get(args.ctId);
    if (!ct) throw new Error("Academia não encontrada.");

    await assertActiveCategoryForCt(ctx, args.ctId, args.categoryId);

    const plan = await ctx.db.get(args.planId);
    if (!plan || plan.ctId !== args.ctId || !plan.active) {
      throw new Error("Plano indisponível.");
    }
    if (plan.type !== "daily") {
      throw new Error("Plano inválido para diária.");
    }
    if (plan.amount < 0) throw new Error("Plano com valor inválido.");

    const trimmedName = args.name.trim();
    if (trimmedName.length < 2) {
      throw new Error("Informe seu nome completo.");
    }

    const sessionDates = validatePackSessionDates(args.sessionDates);
    const totalAmount = sessionDates.length * plan.amount;
    const packId = crypto.randomUUID();
    const now = Date.now();
    const datesLabel = sessionDates.join(", ");

    const { studentId, createdStudent } = await findOrCreateDayPassStudent(ctx, {
      ctId: args.ctId,
      planId: args.planId,
      categoryId: args.categoryId,
      name: trimmedName,
      phone: args.phone,
      unitAmount: plan.amount,
    });

    const existingPayments = await ctx.db
      .query("payments")
      .withIndex("by_student", (q) => q.eq("studentId", studentId))
      .collect();

    for (const payment of existingPayments) {
      if (payment.type === "daily" && payment.status === "pending") {
        await ctx.db.delete(payment._id);
      }
    }

    for (const date of sessionDates) {
      const existing = await ctx.db
        .query("payments")
        .withIndex("by_student_reference_month", (q) =>
          q.eq("studentId", studentId).eq("referenceMonth", date),
        )
        .first();

      if (existing?.status === "paid") {
        throw new Error(`Já existe cobrança paga para a data ${date}. Escolha outra data.`);
      }
    }

    await ctx.db.patch(studentId, {
      finalAmount: totalAmount,
      monthlyAmount: plan.amount,
      paymentStatus: "pending",
      updatedAt: now,
    });

    const leadDate = sessionDates[0];
    let leadPaymentId: Id<"payments"> | null = null;
    const paymentIds: Id<"payments">[] = [];

    for (const date of sessionDates) {
      const isLead = date === leadDate;
      const paymentId = await ctx.db.insert("payments", {
        ctId: args.ctId,
        studentId,
        memberId: studentId,
        referenceMonth: date,
        type: "daily",
        expectedAmount: isLead ? totalAmount : 0,
        paidAmount: 0,
        dueDate: date,
        status: "pending",
        packId,
        packRole: isLead ? "lead" : "session",
        notes: isLead
          ? `Portal público - pacote diárias (${sessionDates.length} aulas): ${datesLabel}`
          : `Portal público - pacote diárias (aula ${date})`,
        createdAt: now,
        updatedAt: now,
      });
      paymentIds.push(paymentId);
      if (isLead) leadPaymentId = paymentId;
    }

    if (!leadPaymentId) {
      throw new Error("Falha ao criar cobrança do pacote.");
    }

    return {
      studentId,
      leadPaymentId,
      paymentIds,
      packId,
      planId: args.planId,
      amount: totalAmount,
      sessionDates,
      quantity: sessionDates.length,
      studentName: trimmedName,
      studentPhone: args.phone,
      createdStudent,
    };
  },
});

export const prepareMonthlyPix = internalMutation({
  args: {
    ctId: v.id("cts"),
    studentId: v.id("members"),
  },
  handler: async (ctx, args) => {
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== args.ctId) {
      throw new Error("Membro não encontrado nesta academia.");
    }

    if (!isEligibleForMonthlyBilling(student)) {
      throw new Error("Sua matrícula não está ativa. Fale com a recepção da academia.");
    }

    const plan = student.planId ? await ctx.db.get(student.planId) : null;
    if (plan?.type === "daily") {
      throw new Error("Seu plano é diário/avulso. Use a opção Pagar diária no portal.");
    }

    const referenceMonth = getCurrentReferenceMonth();
    let payment = await ctx.db
      .query("payments")
      .withIndex("by_student_reference_month", (q) =>
        q.eq("studentId", student._id).eq("referenceMonth", referenceMonth),
      )
      .first();

    const now = Date.now();

    if (!payment) {
      const dueDate = buildMonthlyDueDate(referenceMonth, student.dueDay ?? 1);
      const paymentId = await ctx.db.insert("payments", {
        ctId: args.ctId,
        studentId: student._id,
        referenceMonth,
        type: "monthly",
        expectedAmount: student.finalAmount,
        paidAmount: 0,
        dueDate,
        status: "pending",
        notes: "Portal público - mensalidade",
        createdAt: now,
        updatedAt: now,
      });
      payment = (await ctx.db.get(paymentId))!;
    }

    const displayStatus = getPaymentDisplayStatus(payment);
    if (displayStatus === "paid") {
      throw new Error("Sua mensalidade deste mês já está em dia.");
    }

    const staticPix = resolveStaticPix(plan, await ctx.db.get(args.ctId), payment.expectedAmount, {
      notConfiguredMessage: "Pix ainda não configurado para esta academia. Fale com a recepção.",
    });

    return {
      paymentId: payment._id,
      amount: payment.expectedAmount,
      referenceMonth: payment.referenceMonth,
      displayStatus,
      studentName: student.name,
      studentEmail: student.email,
      studentCpf: student.cpf,
      studentPhone: student.phone,
      ...staticPix,
    };
  },
});

/** Inicia checkout de pacote de diárias (um Pix, várias datas). */
export const initDayPassPackCheckout = action({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    planId: v.id("plans"),
    categoryId: v.id("categories"),
    name: v.string(),
    phone: v.optional(v.string()),
    sessionDates: v.array(v.string()),
  },
  handler: async (ctx, args) => {
    const ct: { _id: Id<"cts"> } | null = await ctx.runQuery(api.members.getCTDataByDomain, {
      subdomain: args.subdomain,
      isCustom: args.isCustom,
    });
    if (!ct) throw new Error("Academia não encontrada.");

    const prepared = await ctx.runMutation(internal.studentPublicPayments.prepareDayPassPack, {
      ctId: ct._id,
      planId: args.planId,
      categoryId: args.categoryId,
      name: args.name,
      phone: args.phone,
      sessionDates: args.sessionDates,
    });

    const pix = await ctx.runQuery(internal.studentPublicPayments.resolvePixCheckout, {
      ctId: ct._id,
      planId: args.planId,
      amount: prepared.amount,
    });

    return {
      studentId: prepared.studentId,
      paymentId: prepared.leadPaymentId,
      ctId: ct._id,
      amount: prepared.amount,
      studentName: prepared.studentName,
      studentPhone: prepared.studentPhone,
      packId: prepared.packId,
      sessionDates: prepared.sessionDates,
      quantity: prepared.quantity,
      createdStudent: prepared.createdStudent,
      pixQrCode: pix.pixQrCode,
      pixKey: pix.pixKey,
      pixRecipientName: pix.pixRecipientName,
      pixRecipientCpf: pix.pixRecipientCpf,
      pixBank: pix.pixBank,
      pixIdentifier: pix.pixIdentifier,
      pixError: pix.pixError,
      hasStaticPix: pix.hasStaticPix,
      isDynamicPix: pix.isDynamicPix,
    };
  },
});

/** Inicia checkout da diária (igual cadastro: persiste cobrança e tenta Pix sem bloquear). */
export const initDayPassCheckout = action({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    planId: v.id("plans"),
    categoryId: v.id("categories"),
    name: v.string(),
    phone: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ct: { _id: Id<"cts"> } | null = await ctx.runQuery(api.members.getCTDataByDomain, {
      subdomain: args.subdomain,
      isCustom: args.isCustom,
    });
    if (!ct) throw new Error("Academia não encontrada.");

    const prepared = await ctx.runMutation(internal.studentPublicPayments.prepareDayPass, {
      ctId: ct._id,
      planId: args.planId,
      categoryId: args.categoryId,
      name: args.name,
      phone: args.phone,
    });

    const pix = await ctx.runQuery(internal.studentPublicPayments.resolvePixCheckout, {
      ctId: ct._id,
      planId: args.planId,
      amount: prepared.amount,
    });

    return {
      studentId: prepared.studentId,
      paymentId: prepared.paymentId,
      ctId: ct._id,
      amount: prepared.amount,
      studentName: prepared.studentName,
      studentPhone: prepared.studentPhone,
      pixQrCode: pix.pixQrCode,
      pixKey: pix.pixKey,
      pixRecipientName: pix.pixRecipientName,
      pixRecipientCpf: pix.pixRecipientCpf,
      pixBank: pix.pixBank,
      pixIdentifier: pix.pixIdentifier,
      pixError: pix.pixError,
      hasStaticPix: pix.hasStaticPix,
      isDynamicPix: pix.isDynamicPix,
    };
  },
});

export const initDayPassCheckoutForStudent = action({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    studentId: v.id("members"),
  },
  handler: async (ctx, args) => {
    const ct: { _id: Id<"cts"> } | null = await ctx.runQuery(api.members.getCTDataByDomain, {
      subdomain: args.subdomain,
      isCustom: args.isCustom,
    });
    if (!ct) throw new Error("Academia não encontrada.");

    const prepared = await ctx.runMutation(
      internal.studentPublicPayments.prepareDayPassForStudent,
      {
        ctId: ct._id,
        studentId: args.studentId,
      },
    );

    const pix = await ctx.runQuery(internal.studentPublicPayments.resolvePixCheckout, {
      ctId: ct._id,
      planId: prepared.planId,
      amount: prepared.amount,
    });

    return {
      studentId: prepared.studentId,
      paymentId: prepared.paymentId,
      ctId: ct._id,
      amount: prepared.amount,
      studentName: prepared.studentName,
      studentPhone: prepared.studentPhone,
      pixQrCode: pix.pixQrCode,
      pixKey: pix.pixKey,
      pixRecipientName: pix.pixRecipientName,
      pixRecipientCpf: pix.pixRecipientCpf,
      pixBank: pix.pixBank,
      pixIdentifier: pix.pixIdentifier,
      pixError: pix.pixError,
      hasStaticPix: pix.hasStaticPix,
      isDynamicPix: pix.isDynamicPix,
    };
  },
});

export const initDayPassPackCheckoutForStudent = action({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    studentId: v.id("members"),
    sessionDates: v.array(v.string()),
  },
  handler: async (ctx, args) => {
    const ct: { _id: Id<"cts"> } | null = await ctx.runQuery(api.members.getCTDataByDomain, {
      subdomain: args.subdomain,
      isCustom: args.isCustom,
    });
    if (!ct) throw new Error("Academia não encontrada.");

    const prepared = await ctx.runMutation(
      internal.studentPublicPayments.prepareDayPassPackForStudent,
      {
        ctId: ct._id,
        studentId: args.studentId,
        sessionDates: args.sessionDates,
      },
    );

    const pix = await ctx.runQuery(internal.studentPublicPayments.resolvePixCheckout, {
      ctId: ct._id,
      planId: prepared.planId,
      amount: prepared.amount,
    });

    return {
      studentId: prepared.studentId,
      paymentId: prepared.leadPaymentId,
      ctId: ct._id,
      amount: prepared.amount,
      studentName: prepared.studentName,
      studentPhone: prepared.studentPhone,
      packId: prepared.packId,
      sessionDates: prepared.sessionDates,
      quantity: prepared.quantity,
      pixQrCode: pix.pixQrCode,
      pixKey: pix.pixKey,
      pixRecipientName: pix.pixRecipientName,
      pixRecipientCpf: pix.pixRecipientCpf,
      pixBank: pix.pixBank,
      pixIdentifier: pix.pixIdentifier,
      pixError: pix.pixError,
      hasStaticPix: pix.hasStaticPix,
      isDynamicPix: pix.isDynamicPix,
    };
  },
});

export const initMonthlyPaymentCheckout = action({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    studentId: v.id("members"),
  },
  handler: async (ctx, args) => {
    const ctData = await ctx.runQuery(api.members.getCTDataByDomain, {
      subdomain: args.subdomain,
      isCustom: args.isCustom,
    });
    if (!ctData) throw new Error("Academia não encontrada.");

    const prepared = await ctx.runMutation(internal.studentPublicPayments.prepareMonthlyPix, {
      ctId: ctData._id,
      studentId: args.studentId,
    });

    return {
      paymentId: prepared.paymentId,
      ctId: ctData._id,
      amount: prepared.amount,
      referenceMonth: prepared.referenceMonth,
      displayStatus: prepared.displayStatus,
      studentName: prepared.studentName,
      studentPhone: prepared.studentPhone,
      studentEmail: prepared.studentEmail,
      pixQrCode: prepared.pixQrCode,
      pixKey: prepared.pixKey,
      pixRecipientName: prepared.pixRecipientName,
      pixRecipientCpf: prepared.pixRecipientCpf,
      pixBank: prepared.pixBank,
      pixIdentifier: prepared.pixIdentifier,
      pixError: prepared.pixError,
      hasStaticPix: prepared.hasStaticPix,
    };
  },
});

/** @deprecated Use initDayPassCheckout — mantido por compatibilidade. */
export const createDayPassWithPix = initDayPassCheckout;

/** @deprecated Use initMonthlyPaymentCheckout — mantido por compatibilidade. */
export const createMonthlyPixForStudent = initMonthlyPaymentCheckout;
