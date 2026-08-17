import type { Doc, Id } from "../_generated/dataModel";
import type { MutationCtx, QueryCtx } from "../_generated/server";
import type { MemberRole } from "./memberTypes";
import { hasMemberRole, mergeRoles } from "./memberTypes";

type DbCtx = QueryCtx | MutationCtx;

/** FK unificada em `members`. */
export type LegacyMemberId = Id<"members">;

/** Prefer `memberId`; senão `studentId` (legado ou já migrado). */
export function resolveMemberFk(row: {
  memberId?: Id<"members">;
  studentId?: LegacyMemberId;
}): Id<"members"> | undefined {
  if (row.memberId) return row.memberId;
  if (!row.studentId) return undefined;
  return row.studentId as Id<"members">;
}

export async function getMemberByUserId(
  ctx: DbCtx,
  userId: Id<"users">,
): Promise<Doc<"members"> | null> {
  return await ctx.db
    .query("members")
    .withIndex("by_userId", (q) => q.eq("userId", userId))
    .first();
}

export async function getMemberByCtEmail(
  ctx: DbCtx,
  ctId: Id<"cts">,
  email: string,
): Promise<Doc<"members"> | null> {
  return await ctx.db
    .query("members")
    .withIndex("by_ct_email", (q) => q.eq("ctId", ctId).eq("email", email.toLowerCase().trim()))
    .first();
}

export async function resolveAuthMember(
  ctx: DbCtx,
  user: Doc<"users">,
): Promise<Doc<"members"> | null> {
  const byUser = await getMemberByUserId(ctx, user._id);
  if (byUser) return byUser;

  if (user.ctId && user.email) {
    return await getMemberByCtEmail(ctx, user.ctId, user.email);
  }

  return null;
}

export async function requireAuthMember(ctx: DbCtx, user: Doc<"users">): Promise<Doc<"members">> {
  const member = await resolveAuthMember(ctx, user);
  if (!member) {
    throw new Error("Registro de membro não encontrado para esta conta.");
  }
  return member;
}

export async function requireMemberWithRole(
  ctx: DbCtx,
  user: Doc<"users">,
  role: MemberRole,
): Promise<Doc<"members">> {
  const member = await requireAuthMember(ctx, user);
  if (!hasMemberRole(member.roles, role)) {
    throw new Error(`Acesso negado: requer papel de ${role}.`);
  }
  return member;
}

export async function requireActiveInstructorMember(
  ctx: DbCtx,
  user: Doc<"users">,
): Promise<Doc<"members">> {
  const member = await requireMemberWithRole(ctx, user, "instructor");
  if (member.instructorStatus !== "active") {
    throw new Error(
      "Seu cadastro ainda aguarda aprovação da academia. Você receberá acesso após a confirmação.",
    );
  }
  return member;
}

export function memberMatchesRoleFilter(member: Doc<"members">, roleFilter?: MemberRole): boolean {
  if (!roleFilter) return true;
  return hasMemberRole(member.roles, roleFilter);
}

export function defaultStudentFinancialFields() {
  return {
    monthlyAmount: 0,
    discountAmount: 0,
    finalAmount: 0,
    studentStatus: "active" as const,
    paymentStatus: "pending" as const,
  };
}

export async function addRoleToMember(
  ctx: MutationCtx,
  memberId: Id<"members">,
  role: MemberRole,
  patch?: Partial<Doc<"members">>,
): Promise<void> {
  const member = await ctx.db.get(memberId);
  if (!member) throw new Error("Membro não encontrado.");
  await ctx.db.patch(memberId, {
    roles: mergeRoles(member.roles, role),
    updatedAt: Date.now(),
    ...patch,
  });
}
