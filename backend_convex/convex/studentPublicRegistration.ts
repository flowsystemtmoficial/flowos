import { v } from "convex/values";
import { action } from "./_generated/server";
import { api, internal } from "./_generated/api";

function buildRegistrationResponse(
  result: {
    studentId: string;
    paymentId: string;
    ctId: string;
    finalAmount: number;
    originalAmount: number;
    discountAmount: number;
    paymentStatus: "paid" | "pending";
    activatedByFullCoupon?: boolean;
    couponId?: string;
    paymentMethod?: "pix" | "cash";
    awaitingCashApproval?: boolean;
    awaitingPartnershipApproval?: boolean;
  },
  pix?: {
    pixQrCode?: string;
    pixCopyPaste?: string;
    pixQrCodeBase64?: string;
    pixError?: string;
    pixExpiresAt?: string;
  },
) {
  return {
    studentId: result.studentId,
    paymentId: result.paymentId,
    ctId: result.ctId,
    finalAmount: result.finalAmount,
    originalAmount: result.originalAmount,
    discountAmount: result.discountAmount,
    paymentStatus: result.paymentStatus,
    activatedByFullCoupon: result.activatedByFullCoupon,
    couponId: result.couponId,
    paymentMethod: result.paymentMethod ?? "pix",
    awaitingCashApproval: result.awaitingCashApproval ?? false,
    awaitingPartnershipApproval: result.awaitingPartnershipApproval ?? false,
    pixQrCode: pix?.pixQrCode,
    pixCopyPaste: pix?.pixCopyPaste,
    pixQrCodeBase64: pix?.pixQrCodeBase64,
    pixError: pix?.pixError,
    pixExpiresAt: pix?.pixExpiresAt,
  };
}

/**
 * Cadastro público via convite: persiste aluno + pagamento e, se houver valor em Pix,
 * gera cobrança Pix estática na mesma operação.
 */
export const registerFromInviteWithPix = action({
  args: {
    inviteToken: v.string(),
    name: v.string(),
    email: v.string(),
    phone: v.optional(v.string()),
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
    deviceId: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const paymentMethod = args.paymentMethod ?? "pix";
    const result = await ctx.runMutation(api.members.registerFromInvite, {
      ...args,
      paymentMethod,
      paymentProofStorageId: args.paymentProofStorageId,
      avatarStorageId: args.avatarStorageId,
    });

    await ctx.runMutation(internal.pilotUsageEvents.internalTrack, {
      ctId: result.ctId as any,
      eventType: "public_registration_completed",
      relatedEntityId: result.studentId,
      metadata: {
        mode: "invite",
        paymentMethod,
        finalAmount: result.finalAmount,
        paymentStatus: result.paymentStatus,
        awaitingCashApproval: result.awaitingCashApproval,
        awaitingPartnershipApproval: result.awaitingPartnershipApproval,
        activatedByFullCoupon: result.activatedByFullCoupon,
      },
    });

    return buildRegistrationResponse(result);
  },
});

/**
 * Cadastro público via subdomain: persiste aluno + pagamento e, se houver valor em Pix,
 * gera cobrança Pix estática na mesma operação. Sem necessidade de token.
 */
export const registerFromDomainWithPix = action({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
    name: v.string(),
    email: v.string(),
    phone: v.optional(v.string()),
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
    deviceId: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const paymentMethod = args.paymentMethod ?? "pix";
    const result = await ctx.runMutation(api.members.registerStudentFromDomain, {
      subdomain: args.subdomain,
      isCustom: args.isCustom,
      name: args.name,
      email: args.email,
      phone: args.phone,
      birthDate: args.birthDate,
      categoryIds: args.categoryIds,
      planId: args.planId,
      dueDay: args.dueDay,
      couponCode: args.couponCode,
      guardianName: args.guardianName,
      guardianCpf: args.guardianCpf,
      guardianPhone: args.guardianPhone,
      faceDescriptors: args.faceDescriptors,
      paymentMethod,
      paymentProofStorageId: args.paymentProofStorageId,
      avatarStorageId: args.avatarStorageId,
      isPartnership: args.isPartnership,
    });

    await ctx.runMutation(internal.pilotUsageEvents.internalTrack, {
      ctId: result.ctId as any,
      eventType: "public_registration_completed",
      relatedEntityId: result.studentId,
      metadata: {
        mode: "domain",
        paymentMethod,
        finalAmount: result.finalAmount,
        paymentStatus: result.paymentStatus,
        awaitingCashApproval: result.awaitingCashApproval,
        awaitingPartnershipApproval: result.awaitingPartnershipApproval,
        activatedByFullCoupon: result.activatedByFullCoupon,
      },
    });

    return buildRegistrationResponse(result);
  },
});

/**
 * Cancela matrícula pública pendente: cancela Pix (se houver) e remove aluno/pagamento.
 */
export const cancelPublicStudentRegistration = action({
  args: {
    studentId: v.id("members"),
    paymentId: v.id("payments"),
    email: v.string(),
    subdomain: v.optional(v.string()),
    isCustom: v.optional(v.boolean()),
    inviteToken: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const context = await ctx.runQuery(internal.students.getPublicRegistrationCancelContext, {
      studentId: args.studentId,
      paymentId: args.paymentId,
      email: args.email,
      subdomain: args.subdomain,
      isCustom: args.isCustom,
      inviteToken: args.inviteToken,
    });

    await ctx.runMutation(internal.students.rollbackPublicStudentRegistration, {
      studentId: args.studentId,
      paymentId: args.paymentId,
      email: args.email,
      ctId: context.ctId,
      subdomain: args.subdomain,
      isCustom: args.isCustom,
      inviteToken: args.inviteToken,
    });

    await ctx.runMutation(internal.pilotUsageEvents.internalTrack, {
      ctId: context.ctId,
      eventType: "public_registration_cancelled",
      relatedEntityId: args.paymentId,
      metadata: {},
    });

    return { ok: true as const };
  },
});
