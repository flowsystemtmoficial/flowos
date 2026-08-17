import { v } from "convex/values";
import type { MutationCtx, QueryCtx } from "../_generated/server";
import type { Doc } from "../_generated/dataModel";
import { generateSecureToken } from "../cryptoUtils";

export async function getInternalUser(ctx: QueryCtx | MutationCtx, token?: string): Promise<Doc<"users"> | null> {
  const identity = await ctx.auth.getUserIdentity();
  if (identity) {
    const userByClerk = await ctx.db
      .query("users")
      .withIndex("by_clerkId", (q) => q.eq("clerkId", identity.subject))
      .unique();
    
    if (userByClerk) return userByClerk;

    if (identity.email) {
      const userByEmail = await ctx.db
        .query("users")
        .withIndex("by_email", (q) => q.eq("email", identity.email!))
        .first();
      
      if (userByEmail) {
        // Because this function might be called from a QueryCtx, we cannot patch the user here if we are in a query.
        // But for auth:me, we just need to return the user. 
        // We can do the patch elsewhere, or simply return it for now.
        // Wait, if it's a query, `patch` will throw! Let's only patch if ctx is MutationCtx...
        // Actually, just returning the user is enough for authorization.
        return userByEmail;
      }
    }
  }

  if (!token) return null;

  const session = await ctx.db
    .query("sessions")
    .withIndex("by_token", (q) => q.eq("token", token))
    .unique();

  if (!session || session.expiresAt < Date.now()) {
    return null;
  }

  return await ctx.db.get(session.userId);
}

export const loginCtInfoValidator = v.union(
  v.object({
    subdomain: v.string(),
    customDomain: v.optional(v.string()),
    customDomainStatus: v.optional(
      v.union(v.literal("pending"), v.literal("active"), v.literal("none")),
    ),
  }),
  v.null(),
);

export const authSessionResponseValidator = v.object({
  token: v.string(),
  userId: v.id("users"),
  ct: loginCtInfoValidator,
  mustChangePassword: v.optional(v.boolean()),
});

export type AuthSessionResponse = {
  token: string;
  userId: Doc<"users">["_id"];
  ct: {
    subdomain: string;
    customDomain?: string;
    customDomainStatus?: "pending" | "active" | "none";
  } | null;
  mustChangePassword?: boolean;
};

export async function buildLoginCtInfo(ctx: QueryCtx | MutationCtx, user: Doc<"users">) {
  if (!user.ctId) return null;
  const ct = await ctx.db.get(user.ctId);
  if (!ct?.subdomain) return null;
  return {
    subdomain: ct.subdomain,
    customDomain: ct.customDomain,
    customDomainStatus: ct.customDomainStatus,
  };
}

export async function findUserByEmail(
  ctx: QueryCtx | MutationCtx,
  email: string,
  subdomain?: string,
) {
  const normalizedEmail = email.toLowerCase().trim();
  let user;

  if (subdomain) {
    const ct = await ctx.db
      .query("cts")
      .withIndex("by_subdomain", (q) => q.eq("subdomain", subdomain))
      .unique();

    if (ct) {
      user = await ctx.db
        .query("users")
        .withIndex("by_ct_email", (q) => q.eq("ctId", ct._id).eq("email", normalizedEmail))
        .unique();
    }
  }

  if (!user) {
    user = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", normalizedEmail))
      .first();
  }

  return user;
}

export async function assertUserCanLogin(ctx: QueryCtx | MutationCtx, user: Doc<"users">) {
  if (user.lockUntil && user.lockUntil > Date.now()) {
    const remainingMinutes = Math.ceil((user.lockUntil - Date.now()) / (1000 * 60));
    throw new Error(
      `Conta bloqueada temporariamente. Tente novamente em ${remainingMinutes} minutos.`,
    );
  }

  if (!user.isVerified) {
    throw new Error(
      "Sua conta ainda não foi ativada. Verifique seu e-mail ou conclua o primeiro acesso.",
    );
  }

  if (user.role === "instructor") {
    const member = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", user._id))
      .unique();

    if (!member || !member.roles.includes("instructor")) {
      throw new Error("Conta de instrutor incompleta. Entre em contato com a academia.");
    }
    if (member.instructorStatus === "pending") {
      throw new Error(
        "Seu cadastro ainda aguarda aprovação da academia. Tente novamente após a confirmação.",
      );
    }
    if (member.instructorStatus === "inactive") {
      throw new Error("Seu cadastro não está ativo. Entre em contato com a academia.");
    }
  }
}

export async function createAuthSession(
  ctx: MutationCtx,
  user: Doc<"users">,
  options?: { includeMustChangePassword?: boolean },
): Promise<AuthSessionResponse> {
  const token = generateSecureToken();
  await ctx.db.insert("sessions", {
    userId: user._id,
    token,
    expiresAt: Date.now() + 1000 * 60 * 60 * 24 * 7,
  });

  const ct = await buildLoginCtInfo(ctx, user);
  return {
    token,
    userId: user._id,
    ct,
    mustChangePassword:
      options?.includeMustChangePassword && user.mustChangePassword ? true : undefined,
  };
}
