import { v } from "convex/values";

export const memberRoleValidator = v.union(
  v.literal("student"),
  v.literal("instructor"),
  v.literal("admin"),
);

export const memberRolesValidator = v.array(memberRoleValidator);

export type MemberRole = "student" | "instructor" | "admin";

export const studentStatusValidator = v.union(
  v.literal("active"),
  v.literal("paused"),
  v.literal("inactive"),
);

export const paymentStatusValidator = v.union(
  v.literal("paid"),
  v.literal("pending"),
  v.literal("late"),
  v.literal("cancelled_month"),
);

export const instructorStatusValidator = v.union(
  v.literal("pending"),
  v.literal("active"),
  v.literal("inactive"),
);

export const partnershipApprovalStatusValidator = v.optional(
  v.union(v.literal("pending"), v.literal("approved"), v.literal("rejected")),
);

/** FK de aluno — tabela `members`. */
export const legacyStudentIdValidator = v.id("members");

/** FK de instrutor — tabela `members`. */
export const legacyInstructorIdValidator = v.id("members");

export const optionalLegacyStudentIdValidator = v.optional(legacyStudentIdValidator);

export const optionalLegacyInstructorIdValidator = v.optional(legacyInstructorIdValidator);

/** Campos compartilhados de perfil em `members`. */
export const memberProfileFields = {
  ctId: v.id("cts"),
  userId: v.optional(v.id("users")),
  name: v.string(),
  email: v.optional(v.string()),
  cpf: v.optional(v.string()),
  birthDate: v.optional(v.string()),
  guardianName: v.optional(v.string()),
  guardianCpf: v.optional(v.string()),
  guardianPhone: v.optional(v.string()),
  phone: v.optional(v.string()),
  roles: memberRolesValidator,
  categoryId: v.optional(v.id("categories")),
  planId: v.optional(v.id("plans")),
  monthlyAmount: v.optional(v.number()),
  discountAmount: v.optional(v.number()),
  finalAmount: v.optional(v.number()),
  discountCouponId: v.optional(v.id("discountCoupons")),
  activatedByFullCoupon: v.optional(v.boolean()),
  partnershipApprovalStatus: partnershipApprovalStatusValidator,
  dueDay: v.optional(v.number()),
  studentStatus: v.optional(studentStatusValidator),
  paymentStatus: v.optional(paymentStatusValidator),
  stripeSubscriptionId: v.optional(v.string()),
  faceDescriptors: v.optional(v.array(v.array(v.number()))),
  notes: v.optional(v.string()),
  specialty: v.optional(v.string()),
  bio: v.optional(v.string()),
  instagram: v.optional(v.string()),
  imageStorageId: v.optional(v.union(v.id("_storage"), v.null())),
  instructorStatus: v.optional(instructorStatusValidator),
  showOnLanding: v.optional(v.boolean()),
  landingOrder: v.optional(v.number()),
  createdAt: v.number(),
  updatedAt: v.number(),
} as const;

export function hasMemberRole(roles: MemberRole[] | undefined, role: MemberRole): boolean {
  return roles?.includes(role) ?? false;
}

export function userRoleToMemberRole(userRole: "admin" | "user" | "instructor"): MemberRole {
  if (userRole === "user") return "student";
  return userRole;
}

export function memberRoleToUserRole(roles: MemberRole[]): "admin" | "user" | "instructor" {
  if (roles.includes("admin")) return "admin";
  if (roles.includes("instructor")) return "instructor";
  return "user";
}

export function mergeRoles(existing: MemberRole[] | undefined, ...add: MemberRole[]): MemberRole[] {
  const set = new Set<MemberRole>(existing ?? []);
  for (const role of add) {
    set.add(role);
  }
  return Array.from(set);
}
