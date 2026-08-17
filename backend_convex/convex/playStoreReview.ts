import { v } from "convex/values";
import { internalMutation } from "./_generated/server";
import type { Id } from "./_generated/dataModel";
import { hashPassword } from "./cryptoUtils";
import {
  clearAdminInstructorBilling,
  ensureInstructorBilling,
  getDefaultMonthlyPlanForCt,
} from "./lib/billableMembers";
import { getMemberByCtEmail } from "./lib/memberHelpers";
import { hasMemberRole, mergeRoles } from "./lib/memberTypes";

function assertPasswordStrength(password: string) {
  if (password.length < 8) {
    throw new Error("A senha deve ter pelo menos 8 caracteres.");
  }
  if (!/[A-Z]/.test(password)) {
    throw new Error("A senha deve conter pelo menos uma letra maiúscula.");
  }
  if (!/[a-z]/.test(password)) {
    throw new Error("A senha deve conter pelo menos uma letra minúscula.");
  }
  if (!/\d/.test(password)) {
    throw new Error("A senha deve conter pelo menos um número.");
  }
}

/** Provisiona (ou atualiza) conta admin de revisão Play Store em um CT de dev/staging. */
export const provisionReviewAccount = internalMutation({
  args: {
    email: v.string(),
    password: v.string(),
    subdomain: v.string(),
    name: v.optional(v.string()),
  },
  returns: v.object({
    userId: v.id("users"),
    memberId: v.id("members"),
    ctId: v.id("cts"),
    ctName: v.string(),
    created: v.boolean(),
    promoted: v.boolean(),
    passwordReset: v.boolean(),
  }),
  handler: async (ctx, args) => {
    assertPasswordStrength(args.password);

    const subdomain = args.subdomain.toLowerCase().trim();
    const email = args.email.toLowerCase().trim();
    const name = args.name?.trim() || "Play Store Reviewer";
    const now = Date.now();

    const ct = await ctx.db
      .query("cts")
      .withIndex("by_subdomain", (q) => q.eq("subdomain", subdomain))
      .unique();
    if (!ct) {
      throw new Error(`Academia não encontrada para subdomínio: ${subdomain}`);
    }

    const hashedPassword = await hashPassword(args.password);
    let created = false;
    let promoted = false;
    let passwordReset = false;

    let member = await getMemberByCtEmail(ctx, ct._id, email);
    let userId: Id<"users">;

    if (member?.userId) {
      userId = member.userId;
      await ctx.db.patch(userId, {
        name,
        email,
        password: hashedPassword,
        ctId: ct._id,
        isVerified: true,
        failedLoginAttempts: 0,
        lockUntil: undefined,
        mustChangePassword: false,
      });
      passwordReset = true;
    } else if (member && !member.userId) {
      userId = await ctx.db.insert("users", {
        name,
        email,
        password: hashedPassword,
        ctId: ct._id,
        role: "instructor",
        isVerified: true,
        createdAt: now,
      });
      await ctx.db.patch(member._id, { userId, updatedAt: now });
      passwordReset = true;
    } else {
      userId = await ctx.db.insert("users", {
        name,
        email,
        password: hashedPassword,
        ctId: ct._id,
        role: "instructor",
        isVerified: true,
        createdAt: now,
      });

      const memberId = await ctx.db.insert("members", {
        ctId: ct._id,
        userId,
        name,
        email,
        roles: ["instructor"],
        instructorStatus: "active",
        showOnLanding: false,
        createdAt: now,
        updatedAt: now,
      });
      member = (await ctx.db.get(memberId))!;

      const planId = (await getDefaultMonthlyPlanForCt(ctx, ct._id))?._id;
      if (!planId) {
        throw new Error(
          "Nenhum plano mensal configurado. Crie um plano antes de provisionar a conta de revisão.",
        );
      }
      await ensureInstructorBilling(ctx, memberId, planId);
      created = true;
    }

    if (!hasMemberRole(member.roles, "admin")) {
      await ctx.db.patch(member._id, {
        roles: mergeRoles(member.roles, "admin"),
        instructorStatus: "active",
        updatedAt: now,
      });
      promoted = true;
    }

    await ctx.db.patch(userId, { role: "admin" });
    await clearAdminInstructorBilling(ctx, member._id);

    return {
      userId,
      memberId: member._id,
      ctId: ct._id,
      ctName: ct.name,
      created,
      promoted,
      passwordReset,
    };
  },
});
