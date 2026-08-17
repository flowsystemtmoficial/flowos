// @ts-nocheck
import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import {
  couponsEnabledFromCt,
  getAuthAdminCTId,
  getAuthCTId,
  getUserId,
  resolveCtByDomain,
} from "./utils";
import type { Doc, Id } from "./_generated/dataModel";
import type { MutationCtx, QueryCtx } from "./_generated/server";

type AnyCtx = QueryCtx | MutationCtx;

export function normalizeCouponCode(code: string): string {
  return code.replace(/\s+/g, "").toUpperCase();
}

/** Compatibilidade com cupons gravados antes da normalização em maiúsculas. */
function legacyCouponCodeLookup(code: string): string {
  return code.toLowerCase();
}

export function assertCouponDiscountValue(
  discountType: "fixed" | "percentage",
  discountValue: number,
): void {
  if (!Number.isFinite(discountValue) || discountValue < 0) {
    throw new Error("O valor do desconto não pode ser negativo.");
  }
  if (discountType === "percentage" && discountValue > 100) {
    throw new Error("Desconto percentual não pode ser maior que 100%.");
  }
}

function couponDiscountIsValid(
  discountType: "fixed" | "percentage",
  discountValue: number,
): boolean {
  if (!Number.isFinite(discountValue) || discountValue < 0) return false;
  if (discountType === "percentage" && discountValue > 100) return false;
  return true;
}

async function getCouponByCtAndNormalizedCode(ctx: AnyCtx, ctId: Id<"cts">, normalized: string) {
  let coupon = await ctx.db
    .query("discountCoupons")
    .withIndex("by_ct_code", (q) => q.eq("ctId", ctId).eq("code", normalized))
    .unique();
  if (!coupon) {
    const legacy = legacyCouponCodeLookup(normalized);
    if (legacy !== normalized) {
      coupon = await ctx.db
        .query("discountCoupons")
        .withIndex("by_ct_code", (q) => q.eq("ctId", ctId).eq("code", legacy))
        .unique();
    }
  }
  return coupon;
}

export function roundCurrencyBR(value: number): number {
  return Math.round(value * 100) / 100;
}

export function computeDiscountAmounts(
  discountType: "fixed" | "percentage",
  discountValue: number,
  originalAmount: number,
): { discountAmount: number; finalAmount: number } {
  const orig = roundCurrencyBR(originalAmount);
  if (orig < 0) {
    return { discountAmount: 0, finalAmount: 0 };
  }
  if (!Number.isFinite(discountValue) || discountValue < 0) {
    return { discountAmount: 0, finalAmount: orig };
  }
  if (discountType === "percentage" && discountValue > 100) {
    discountValue = 100;
  }
  let discountAmount = 0;
  if (discountType === "fixed") {
    discountAmount = roundCurrencyBR(Math.min(Math.max(0, roundCurrencyBR(discountValue)), orig));
  } else {
    discountAmount = roundCurrencyBR(orig * (Math.min(100, discountValue) / 100));
  }
  const finalAmount = roundCurrencyBR(Math.max(0, orig - discountAmount));
  return { discountAmount, finalAmount };
}

export type CouponValidationResult =
  | {
      valid: true;
      couponId: Id<"discountCoupons">;
      discountType: "fixed" | "percentage";
      discountValue: number;
      originalAmount: number;
      discountAmount: number;
      finalAmount: number;
    }
  | {
      valid: false;
      reason: string;
      originalAmount: number;
    };

async function assertCouponsModuleEnabled(ctx: AnyCtx, ctId: Id<"cts">) {
  const ct = await ctx.db.get(ctId);
  if (!couponsEnabledFromCt(ct)) {
    throw new Error("Cupons desativados para esta academia.");
  }
}

export async function evaluateCouponInContext(
  ctx: AnyCtx,
  args: {
    ctId: Id<"cts">;
    code: string;
    planId: Id<"plans">;
    categoryId: Id<"categories">;
    originalAmount: number;
    studentId?: Id<"members">;
  },
): Promise<CouponValidationResult> {
  const originalAmount = roundCurrencyBR(args.originalAmount);
  if (originalAmount < 0) {
    return { valid: false, reason: "Valor base inválido.", originalAmount: 0 };
  }
  const ct = await ctx.db.get(args.ctId);
  if (!couponsEnabledFromCt(ct)) {
    return {
      valid: false,
      reason: "Cupons desativados para esta academia.",
      originalAmount,
    };
  }
  const normalized = normalizeCouponCode(args.code);
  if (!normalized) {
    return { valid: false, reason: "Informe o código do cupom.", originalAmount };
  }

  const coupon = await getCouponByCtAndNormalizedCode(ctx, args.ctId, normalized);

  if (!coupon) {
    return { valid: false, reason: "Cupom não encontrado.", originalAmount };
  }

  if (coupon.ctId !== args.ctId) {
    return { valid: false, reason: "Cupom não pertence a esta academia.", originalAmount };
  }

  if (!couponDiscountIsValid(coupon.discountType, coupon.discountValue)) {
    return {
      valid: false,
      reason: "Cupom com configuração de desconto inválida. Contate a academia.",
      originalAmount,
    };
  }

  if (!coupon.active) {
    return { valid: false, reason: "Cupom inativo.", originalAmount };
  }

  const now = Date.now();
  if (coupon.startsAt !== undefined && now < coupon.startsAt) {
    return { valid: false, reason: "Cupom ainda não está válido.", originalAmount };
  }
  if (coupon.expiresAt !== undefined && now > coupon.expiresAt) {
    return { valid: false, reason: "Cupom expirado.", originalAmount };
  }

  if (coupon.maxUses !== undefined && coupon.usedCount >= coupon.maxUses) {
    return { valid: false, reason: "Cupom esgotado (limite de usos).", originalAmount };
  }

  const plansFilter = coupon.appliesToPlanIds;
  if (plansFilter && plansFilter.length > 0 && !plansFilter.includes(args.planId)) {
    return {
      valid: false,
      reason: "Este cupom não se aplica ao plano selecionado.",
      originalAmount,
    };
  }

  const catsFilter = coupon.appliesToCategoryIds;
  if (catsFilter && catsFilter.length > 0 && !catsFilter.includes(args.categoryId)) {
    return {
      valid: false,
      reason: "Este cupom não se aplica à turma selecionada.",
      originalAmount,
    };
  }

  if (args.studentId && coupon.maxUsesPerStudent !== undefined) {
    const usesForCoupon = await ctx.db
      .query("discountCouponUses")
      .withIndex("by_coupon", (q) => q.eq("couponId", coupon._id))
      .collect();
    const usesByStudent = usesForCoupon.filter((u) => u.studentId === args.studentId).length;
    if (usesByStudent >= coupon.maxUsesPerStudent) {
      return {
        valid: false,
        reason: "Limite de usos deste cupom para este aluno foi atingido.",
        originalAmount,
      };
    }
  }

  const { discountAmount, finalAmount } = computeDiscountAmounts(
    coupon.discountType,
    coupon.discountValue,
    originalAmount,
  );

  return {
    valid: true,
    couponId: coupon._id,
    discountType: coupon.discountType,
    discountValue: coupon.discountValue,
    originalAmount,
    discountAmount,
    finalAmount,
  };
}

/**
 * Avalia um cupom para uso em um evento específico (não usa plan/category).
 */
export async function evaluateCouponForEvent(
  ctx: AnyCtx,
  args: {
    ctId: Id<"cts">;
    eventId: Id<"events">;
    code: string;
    originalAmount: number;
    studentId?: Id<"members">;
  },
): Promise<CouponValidationResult> {
  const originalAmount = roundCurrencyBR(args.originalAmount);
  if (originalAmount < 0) {
    return { valid: false, reason: "Valor base inválido.", originalAmount: 0 };
  }
  const ct = await ctx.db.get(args.ctId);
  if (!couponsEnabledFromCt(ct)) {
    return {
      valid: false,
      reason: "Cupons desativados para esta academia.",
      originalAmount,
    };
  }
  const normalized = normalizeCouponCode(args.code);
  if (!normalized) {
    return { valid: false, reason: "Informe o código do cupom.", originalAmount };
  }

  const coupon = await getCouponByCtAndNormalizedCode(ctx, args.ctId, normalized);
  if (!coupon) {
    return { valid: false, reason: "Cupom não encontrado.", originalAmount };
  }
  if (coupon.ctId !== args.ctId) {
    return { valid: false, reason: "Cupom não pertence a esta academia.", originalAmount };
  }
  if (!couponDiscountIsValid(coupon.discountType, coupon.discountValue)) {
    return {
      valid: false,
      reason: "Cupom com configuração de desconto inválida.",
      originalAmount,
    };
  }
  if (!coupon.active) {
    return { valid: false, reason: "Cupom inativo.", originalAmount };
  }

  const now = Date.now();
  if (coupon.startsAt !== undefined && now < coupon.startsAt) {
    return { valid: false, reason: "Cupom ainda não está válido.", originalAmount };
  }
  if (coupon.expiresAt !== undefined && now > coupon.expiresAt) {
    return { valid: false, reason: "Cupom expirado.", originalAmount };
  }
  if (coupon.maxUses !== undefined && coupon.usedCount >= coupon.maxUses) {
    return { valid: false, reason: "Cupom esgotado.", originalAmount };
  }

  const eventsFilter = coupon.appliesToEventIds;
  if (eventsFilter && eventsFilter.length > 0 && !eventsFilter.includes(args.eventId)) {
    return {
      valid: false,
      reason: "Este cupom não se aplica a este evento.",
      originalAmount,
    };
  }

  if (args.studentId && coupon.maxUsesPerStudent !== undefined) {
    const usesForCoupon = await ctx.db
      .query("discountCouponUses")
      .withIndex("by_coupon", (q) => q.eq("couponId", coupon._id))
      .collect();
    const usesByStudent = usesForCoupon.filter((u) => u.studentId === args.studentId).length;
    if (usesByStudent >= coupon.maxUsesPerStudent) {
      return {
        valid: false,
        reason: "Limite de usos deste cupom para este aluno foi atingido.",
        originalAmount,
      };
    }
  }

  const { discountAmount, finalAmount } = computeDiscountAmounts(
    coupon.discountType,
    coupon.discountValue,
    originalAmount,
  );

  return {
    valid: true,
    couponId: coupon._id,
    discountType: coupon.discountType,
    discountValue: coupon.discountValue,
    originalAmount,
    discountAmount,
    finalAmount,
  };
}

/** Query pública para validar cupom de evento no cadastro público. */
export const validateEventCouponForDomain = query({
  args: {
    subdomain: v.optional(v.string()),
    customDomain: v.optional(v.string()),
    eventId: v.id("events"),
    code: v.string(),
  },
  handler: async (ctx, args): Promise<CouponValidationResult> => {
    let ct = null;
    if (args.customDomain) {
      ct = await resolveCtByDomain(ctx, args.customDomain, true);
    } else if (args.subdomain) {
      ct = await resolveCtByDomain(ctx, args.subdomain, false);
    }
    if (!ct) {
      return { valid: false, reason: "Academia não encontrada.", originalAmount: 0 };
    }
    const event = await ctx.db.get(args.eventId);
    if (!event || event.ctId !== ct._id) {
      return { valid: false, reason: "Evento inválido.", originalAmount: 0 };
    }
    if (!event.priceCents) {
      return { valid: false, reason: "Evento gratuito.", originalAmount: 0 };
    }
    return await evaluateCouponForEvent(ctx, {
      ctId: ct._id,
      eventId: event._id,
      code: args.code,
      originalAmount: event.priceCents / 100,
    });
  },
});

/** Query autenticada para validar cupom de evento (admin/aluno). */
export const validateEventCouponWithToken = query({
  args: {
    token: v.string(),
    eventId: v.id("events"),
    code: v.string(),
  },
  handler: async (ctx, args): Promise<CouponValidationResult> => {
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) {
      return { valid: false, reason: "Usuário sem academia.", originalAmount: 0 };
    }
    const event = await ctx.db.get(args.eventId);
    if (!event || event.ctId !== user.ctId) {
      return { valid: false, reason: "Evento inválido.", originalAmount: 0 };
    }
    if (!event.priceCents) {
      return { valid: false, reason: "Evento gratuito.", originalAmount: 0 };
    }
    let studentId: Id<"members"> | undefined;
    if (user.role === "user") {
      const student = await ctx.db
        .query("members")
        .withIndex("by_userId", (q) => q.eq("userId", user._id))
        .unique();
      studentId = student?._id;
    }
    return await evaluateCouponForEvent(ctx, {
      ctId: user.ctId,
      eventId: event._id,
      code: args.code,
      originalAmount: event.priceCents / 100,
      studentId,
    });
  },
});

export const listByCT = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    return await ctx.db
      .query("discountCoupons")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .order("desc")
      .collect();
  },
});

export const getCoupon = query({
  args: {
    token: v.string(),
    id: v.id("discountCoupons"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const coupon = await ctx.db.get(args.id);
    if (!coupon || coupon.ctId !== ctId) return null;
    return coupon;
  },
});

export const listActiveByCT = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    return await ctx.db
      .query("discountCoupons")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ctId).eq("active", true))
      .collect();
  },
});

export const getByCode = query({
  args: { token: v.string(), code: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const normalized = normalizeCouponCode(args.code);
    return await getCouponByCtAndNormalizedCode(ctx, ctId, normalized);
  },
});

/**
 * Valida cupom no cadastro público por domínio do CT (subdomínio ou domínio customizado).
 */
export const validateCouponForDomain = query({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    code: v.string(),
    planId: v.id("plans"),
    categoryId: v.id("categories"),
  },
  handler: async (ctx, args): Promise<CouponValidationResult> => {
    const ct = await resolveCtByDomain(ctx, args.subdomain, args.isCustom);
    if (!ct) {
      return { valid: false, reason: "Centro de treinamento não encontrado.", originalAmount: 0 };
    }

    const plan = await ctx.db.get(args.planId);
    if (!plan || plan.ctId !== ct._id || !plan.active) {
      return { valid: false, reason: "Plano inválido para este CT.", originalAmount: 0 };
    }

    const category = await ctx.db.get(args.categoryId);
    if (!category || category.ctId !== ct._id || !category.active) {
      return { valid: false, reason: "Turma inválida para este CT.", originalAmount: 0 };
    }

    const originalAmount = roundCurrencyBR(plan.amount);
    return evaluateCouponInContext(ctx, {
      ctId: ct._id,
      code: args.code,
      planId: args.planId,
      categoryId: args.categoryId,
      originalAmount,
    });
  },
});

/**
 * Valida cupom no servidor apenas no contexto de um convite pendente (não aceita ctId arbitrário do cliente).
 */
export const validateCouponForInvite = query({
  args: {
    inviteToken: v.string(),
    code: v.string(),
    planId: v.id("plans"),
    categoryId: v.id("categories"),
  },
  handler: async (ctx, args): Promise<CouponValidationResult> => {
    // 1. Tentar convite individual
    const invite = await ctx.db
      .query("studentInvites")
      .withIndex("by_token", (q) => q.eq("token", args.inviteToken))
      .unique();

    let ctId: Id<"cts"> | undefined;

    if (invite) {
      if (invite.status !== "pending") {
        return { valid: false, reason: "Convite inválido ou já utilizado.", originalAmount: 0 };
      }
      if (invite.expiresAt < Date.now()) {
        return { valid: false, reason: "Convite expirado.", originalAmount: 0 };
      }
      ctId = invite.ctId;
    } else {
      // 2. Tentar convite público da academia
      const ct = await ctx.db
        .query("cts")
        .withIndex("by_public_invite_token", (q) => q.eq("publicInviteToken", args.inviteToken))
        .unique();

      if (!ct) {
        return { valid: false, reason: "Convite não encontrado.", originalAmount: 0 };
      }
      ctId = ct._id;
    }

    const plan = await ctx.db.get(args.planId);
    if (!plan || plan.ctId !== ctId || !plan.active) {
      return { valid: false, reason: "Plano inválido para este convite.", originalAmount: 0 };
    }

    const category = await ctx.db.get(args.categoryId);
    if (!category || category.ctId !== ctId || !category.active) {
      return { valid: false, reason: "Turma inválida para este convite.", originalAmount: 0 };
    }

    const originalAmount = roundCurrencyBR(plan.amount);
    if (originalAmount < 0) {
      return { valid: false, reason: "Valor do plano inválido.", originalAmount: 0 };
    }

    return evaluateCouponInContext(ctx, {
      ctId,
      code: args.code,
      planId: args.planId,
      categoryId: args.categoryId,
      originalAmount,
    });
  },
});

export async function resolveStudentCouponContext(
  ctx: AnyCtx,
  student: Doc<"members">,
): Promise<{
  planId: Id<"plans">;
  categoryId: Id<"categories">;
  originalAmount: number;
}> {
  if (student.partnershipApprovalStatus === "pending") {
    throw new Error("Não é possível aplicar cupom em aluno com parceria pendente.");
  }
  if (student.partnershipApprovalStatus === "approved") {
    throw new Error("Não é possível aplicar cupom em aluno com parceria aprovada.");
  }

  let categoryId = student.categoryId;
  if (!categoryId) {
    const enrollment = await ctx.db
      .query("enrollments")
      .withIndex("by_student", (q) => q.eq("studentId", student._id))
      .filter((q) => q.eq(q.field("status"), "active"))
      .first();
    categoryId = enrollment?.categoryId;
  }

  if (!student.planId) {
    if (!categoryId) {
      throw new Error("Aluno sem plano ou turma definidos para aplicar cupom.");
    }
    const category = await ctx.db.get(categoryId);
    if (!category?.monthlyAmount || category.monthlyAmount <= 0) {
      throw new Error("Aluno sem valor de mensalidade definido para aplicar cupom.");
    }
    throw new Error("Aluno precisa ter um plano mensal cadastrado para aplicar cupom.");
  }

  const plan = await ctx.db.get(student.planId);
  if (!plan || plan.ctId !== student.ctId) {
    throw new Error("Plano do aluno não encontrado.");
  }
  if (!plan.active) {
    throw new Error("Plano do aluno está inativo.");
  }
  if (plan.type === "daily") {
    throw new Error("Cupom não se aplica a plano diário.");
  }

  if (!categoryId) {
    throw new Error("Aluno sem turma definida para aplicar cupom.");
  }

  const category = await ctx.db.get(categoryId);
  if (!category || category.ctId !== student.ctId || !category.active) {
    throw new Error("Turma do aluno inválida ou inativa.");
  }

  const originalAmount = roundCurrencyBR(plan.amount);
  if (originalAmount < 0) {
    throw new Error("Valor do plano inválido.");
  }

  return {
    planId: student.planId,
    categoryId,
    originalAmount,
  };
}

export const previewCoupon = query({
  args: {
    token: v.string(),
    code: v.string(),
    planId: v.id("plans"),
    categoryId: v.id("categories"),
    studentId: v.optional(v.id("members")),
  },
  returns: v.union(
    v.object({
      valid: v.literal(true),
      discountAmount: v.number(),
      finalAmount: v.number(),
    }),
    v.object({
      valid: v.literal(false),
      reason: v.string(),
      discountAmount: v.number(),
    }),
  ),
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const plan = await ctx.db.get(args.planId);
    if (!plan || plan.ctId !== ctId || !plan.active) {
      return { valid: false as const, reason: "Plano inválido.", discountAmount: 0 };
    }
    const category = await ctx.db.get(args.categoryId);
    if (!category || category.ctId !== ctId || !category.active) {
      return { valid: false as const, reason: "Turma inválida.", discountAmount: 0 };
    }
    const result = await evaluateCouponInContext(ctx, {
      ctId,
      code: args.code,
      planId: args.planId,
      categoryId: args.categoryId,
      originalAmount: plan.amount,
      studentId: args.studentId,
    });
    if (!result.valid) {
      return { valid: false as const, reason: result.reason, discountAmount: 0 };
    }
    return {
      valid: true as const,
      discountAmount: result.discountAmount,
      finalAmount: result.finalAmount,
    };
  },
});

export const previewCouponForStudent = query({
  args: {
    token: v.string(),
    studentId: v.id("members"),
    code: v.string(),
  },
  returns: v.union(
    v.object({
      valid: v.literal(true),
      discountAmount: v.number(),
      finalAmount: v.number(),
      originalAmount: v.number(),
    }),
    v.object({
      valid: v.literal(false),
      reason: v.string(),
      discountAmount: v.number(),
      originalAmount: v.number(),
    }),
  ),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      return {
        valid: false as const,
        reason: "Aluno não encontrado.",
        discountAmount: 0,
        originalAmount: 0,
      };
    }

    if ((student.discountAmount ?? 0) > 0 || student.discountCouponId) {
      return {
        valid: false as const,
        reason: "Este aluno já possui desconto aplicado.",
        discountAmount: 0,
        originalAmount: student.monthlyAmount ?? 0,
      };
    }

    const trimmedCode = args.code.trim();
    if (!trimmedCode) {
      return {
        valid: false as const,
        reason: "Informe o código do cupom.",
        discountAmount: 0,
        originalAmount: student.monthlyAmount ?? 0,
      };
    }

    let couponContext: {
      planId: Id<"plans">;
      categoryId: Id<"categories">;
      originalAmount: number;
    };
    try {
      couponContext = await resolveStudentCouponContext(ctx, student);
    } catch (error) {
      return {
        valid: false as const,
        reason: error instanceof Error ? error.message : "Não foi possível validar o aluno.",
        discountAmount: 0,
        originalAmount: student.monthlyAmount ?? 0,
      };
    }

    const result = await evaluateCouponInContext(ctx, {
      ctId,
      code: trimmedCode,
      planId: couponContext.planId,
      categoryId: couponContext.categoryId,
      originalAmount: couponContext.originalAmount,
      studentId: args.studentId,
    });

    if (!result.valid) {
      return {
        valid: false as const,
        reason: result.reason,
        discountAmount: 0,
        originalAmount: couponContext.originalAmount,
      };
    }

    return {
      valid: true as const,
      discountAmount: result.discountAmount,
      finalAmount: result.finalAmount,
      originalAmount: couponContext.originalAmount,
    };
  },
});

export const createCoupon = mutation({
  args: {
    token: v.string(),
    code: v.string(),
    name: v.string(),
    description: v.optional(v.string()),
    discountType: v.union(v.literal("fixed"), v.literal("percentage")),
    discountValue: v.number(),
    active: v.optional(v.boolean()),
    startsAt: v.optional(v.number()),
    expiresAt: v.optional(v.number()),
    maxUses: v.optional(v.number()),
    maxUsesPerStudent: v.optional(v.number()),
    appliesToPlanIds: v.optional(v.array(v.id("plans"))),
    appliesToCategoryIds: v.optional(v.array(v.id("categories"))),
    appliesToEventIds: v.optional(v.array(v.id("events"))),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    await assertCouponsModuleEnabled(ctx, ctId);
    const normalized = normalizeCouponCode(args.code);
    if (!normalized) throw new Error("Código do cupom inválido.");
    assertCouponDiscountValue(args.discountType, args.discountValue);

    const existing = await getCouponByCtAndNormalizedCode(ctx, ctId, normalized);
    if (existing) throw new Error("Já existe um cupom com este código.");

    const now = Date.now();
    return await ctx.db.insert("discountCoupons", {
      ctId,
      code: normalized,
      name: args.name,
      description: args.description,
      discountType: args.discountType,
      discountValue: roundCurrencyBR(args.discountValue),
      active: args.active ?? true,
      startsAt: args.startsAt,
      expiresAt: args.expiresAt,
      maxUses: args.maxUses,
      usedCount: 0,
      maxUsesPerStudent: args.maxUsesPerStudent,
      appliesToPlanIds: args.appliesToPlanIds,
      appliesToCategoryIds: args.appliesToCategoryIds,
      appliesToEventIds: args.appliesToEventIds,
      createdAt: now,
      updatedAt: now,
    });
  },
});

export const updateCoupon = mutation({
  args: {
    token: v.string(),
    id: v.id("discountCoupons"),
    name: v.optional(v.string()),
    description: v.optional(v.string()),
    discountType: v.optional(v.union(v.literal("fixed"), v.literal("percentage"))),
    discountValue: v.optional(v.number()),
    active: v.optional(v.boolean()),
    startsAt: v.optional(v.number()),
    expiresAt: v.optional(v.number()),
    maxUses: v.optional(v.number()),
    maxUsesPerStudent: v.optional(v.number()),
    appliesToPlanIds: v.optional(v.array(v.id("plans"))),
    appliesToCategoryIds: v.optional(v.array(v.id("categories"))),
    appliesToEventIds: v.optional(v.array(v.id("events"))),
    code: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    await assertCouponsModuleEnabled(ctx, ctId);
    const coupon = await ctx.db.get(args.id);
    if (!coupon || coupon.ctId !== ctId) throw new Error("Cupom não encontrado.");

    const patch: Record<string, unknown> = { updatedAt: Date.now() };
    if (args.name !== undefined) patch.name = args.name;
    if (args.description !== undefined) patch.description = args.description;
    if (args.discountType !== undefined) patch.discountType = args.discountType;
    if (args.discountValue !== undefined) {
      const dtype = args.discountType ?? coupon.discountType;
      assertCouponDiscountValue(dtype, args.discountValue);
      patch.discountValue = roundCurrencyBR(args.discountValue);
    } else if (args.discountType !== undefined) {
      assertCouponDiscountValue(args.discountType, coupon.discountValue);
    }
    if (args.active !== undefined) patch.active = args.active;
    if (args.startsAt !== undefined) patch.startsAt = args.startsAt;
    if (args.expiresAt !== undefined) patch.expiresAt = args.expiresAt;
    if (args.maxUses !== undefined) patch.maxUses = args.maxUses;
    if (args.maxUsesPerStudent !== undefined) patch.maxUsesPerStudent = args.maxUsesPerStudent;
    if (args.appliesToPlanIds !== undefined) patch.appliesToPlanIds = args.appliesToPlanIds;
    if (args.appliesToCategoryIds !== undefined)
      patch.appliesToCategoryIds = args.appliesToCategoryIds;
    if (args.appliesToEventIds !== undefined) patch.appliesToEventIds = args.appliesToEventIds;

    if (args.code !== undefined) {
      const normalized = normalizeCouponCode(args.code);
      if (!normalized) throw new Error("Código do cupom inválido.");
      const existing = await getCouponByCtAndNormalizedCode(ctx, ctId, normalized);
      if (existing && existing._id !== args.id)
        throw new Error("Já existe um cupom com este código.");
      patch.code = normalized;
    }

    await ctx.db.patch(args.id, patch);
  },
});

export const deactivateCoupon = mutation({
  args: { token: v.string(), id: v.id("discountCoupons") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    await assertCouponsModuleEnabled(ctx, ctId);
    const coupon = await ctx.db.get(args.id);
    if (!coupon || coupon.ctId !== ctId) throw new Error("Cupom não encontrado.");
    await ctx.db.patch(args.id, { active: false, updatedAt: Date.now() });
  },
});

export const deleteCoupon = mutation({
  args: { token: v.string(), id: v.id("discountCoupons") },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    await assertCouponsModuleEnabled(ctx, ctId);
    const coupon = await ctx.db.get(args.id);
    if (!coupon || coupon.ctId !== ctId) throw new Error("Cupom não encontrado.");

    const use = await ctx.db
      .query("discountCouponUses")
      .withIndex("by_coupon", (q) => q.eq("couponId", args.id))
      .first();
    if (use) throw new Error("Não é possível excluir um cupom que já foi utilizado.");

    await ctx.db.delete(args.id);
  },
});
