import type { MutationCtx, QueryCtx } from "../_generated/server";
import { internal } from "../_generated/api";
import { generateSecureToken } from "../cryptoUtils";

type DbCtx = QueryCtx | MutationCtx;

export function normalizeLeadEmail(email: string): string {
  return email.toLowerCase().trim();
}

export function buildFirstAccessUrl(email: string, token: string): string {
  const baseUrl = process.env.APP_URL || "https://www.fightflowtm.com.br";
  const normalizedEmail = normalizeLeadEmail(email);
  return `${baseUrl}/primeiro-acesso?token=${token}&email=${encodeURIComponent(normalizedEmail)}`;
}

export async function hasAdminUserWithEmail(ctx: DbCtx, email: string): Promise<boolean> {
  const normalized = normalizeLeadEmail(email);
  const users = await ctx.db
    .query("users")
    .withIndex("by_email", (q) => q.eq("email", normalized))
    .collect();

  const all =
    users.length > 0
      ? users
      : await ctx.db
          .query("users")
          .withIndex("by_email", (q) => q.eq("email", email))
          .collect();

  return all.some((u) => u.role === "admin");
}

export async function createAdminInvitationForEmail(
  ctx: MutationCtx,
  args: {
    email: string;
    phone?: string;
    sendEmail?: boolean;
  },
): Promise<{ token: string; firstAccessUrl: string; email: string }> {
  const normalizedEmail = normalizeLeadEmail(args.email);
  if (!normalizedEmail) {
    throw new Error("E-mail inválido.");
  }

  const existingInvitations = await ctx.db
    .query("invitations")
    .withIndex("by_email", (q) => q.eq("email", normalizedEmail))
    .collect();

  for (const invite of existingInvitations) {
    if (invite.status !== "revoked") {
      await ctx.db.patch("invitations", invite._id, { status: "revoked" });
    }
  }

  const token = generateSecureToken();
  const expiresAt = Date.now() + 1000 * 60 * 60 * 24;

  await ctx.db.insert("invitations", {
    email: normalizedEmail,
    phone: args.phone,
    token,
    role: "admin",
    status: "pending",
    expiresAt,
    createdAt: Date.now(),
  });

  if (args.sendEmail !== false) {
    await ctx.scheduler.runAfter(0, internal.invitations.sendInviteAction, {
      email: normalizedEmail,
      token,
    });
  }

  return {
    token,
    firstAccessUrl: buildFirstAccessUrl(normalizedEmail, token),
    email: normalizedEmail,
  };
}
