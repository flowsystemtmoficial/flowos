import { v } from "convex/values";
import { mutation, query, type MutationCtx } from "./_generated/server";
import { internal } from "./_generated/api";
import { getAuthAdminCTId, requireAdminRole } from "./utils";
import { generateSecureToken } from "./cryptoUtils";
import type { Doc, Id } from "./_generated/dataModel";
import { hasMemberRole } from "./lib/memberTypes";

const INVITE_TTL_MS = 1000 * 60 * 60 * 24;

function sanitizeUser(user: Doc<"users">) {
  const { password: _password, verificationToken: _vt, ...rest } = user;
  return rest;
}

async function getAdminInvitation(
  ctx: { db: { get: (id: Id<"invitations">) => Promise<Doc<"invitations"> | null> } },
  invitationId: Id<"invitations">,
  ctId: Id<"cts">,
) {
  const invitation = await ctx.db.get(invitationId);
  if (!invitation) {
    throw new Error("Convite não encontrado.");
  }
  if (invitation.ctId !== ctId || invitation.role !== "admin") {
    throw new Error("Convite inválido para esta academia.");
  }
  return invitation;
}

async function deleteUserSessions(ctx: MutationCtx, userId: Id<"users">) {
  const sessions = await ctx.db
    .query("sessions")
    .withIndex("by_user", (q) => q.eq("userId", userId))
    .collect();
  for (const session of sessions) {
    await ctx.db.delete(session._id);
  }
}

async function countCtAdmins(ctx: MutationCtx, ctId: Id<"cts">) {
  const users = await ctx.db
    .query("users")
    .withIndex("by_ct", (q) => q.eq("ctId", ctId))
    .collect();
  return users.filter((u) => u.role === "admin").length;
}

export const list = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const ctUsers = await ctx.db
      .query("users")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    const admins = ctUsers
      .filter((u) => u.role === "admin")
      .map(sanitizeUser)
      .sort((a, b) => b.createdAt - a.createdAt);

    const invitations = await ctx.db
      .query("invitations")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    const pendingInvitations = invitations
      .filter((inv) => inv.role === "admin" && inv.status === "pending")
      .sort((a, b) => b.createdAt - a.createdAt)
      .map(({ token: inviteToken, ...rest }) => ({
        ...rest,
        inviteToken,
      }));

    return { admins, pendingInvitations };
  },
});

export const listPromotableUsers = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const ctUsers = await ctx.db
      .query("users")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    const promotable = ctUsers.filter((u) => u.role === "user" || u.role === "instructor");

    return await Promise.all(
      promotable.map(async (user) => {
        const member = await ctx.db
          .query("members")
          .withIndex("by_userId", (q) => q.eq("userId", user._id))
          .first();

        return {
          _id: user._id,
          name: user.name,
          email: user.email,
          role: user.role,
          createdAt: user.createdAt,
          hasInstructorRecord: member ? hasMemberRole(member.roles, "instructor") : false,
          hasStudentRecord: member ? hasMemberRole(member.roles, "student") : false,
        };
      }),
    );
  },
});

export const invite = mutation({
  args: {
    token: v.string(),
    email: v.string(),
    phone: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const actor = await requireAdminRole(ctx, args.token);
    const ctId = actor.ctId!;

    const normalizedEmail = args.email.trim().toLowerCase();
    if (!normalizedEmail) {
      throw new Error("Informe um e-mail válido.");
    }

    const existingUser = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", normalizedEmail))
      .unique();

    if (existingUser) {
      if (existingUser.ctId === ctId) {
        throw new Error(
          "Este e-mail já pertence a um usuário desta academia. Use a opção de promover.",
        );
      }
      throw new Error("Este e-mail já está cadastrado em outra conta.");
    }

    const pendingForEmail = await ctx.db
      .query("invitations")
      .withIndex("by_email", (q) => q.eq("email", normalizedEmail))
      .filter((q) => q.eq(q.field("status"), "pending"))
      .collect();

    for (const invite of pendingForEmail) {
      await ctx.db.patch(invite._id, { status: "revoked" });
    }

    const inviteToken = generateSecureToken();
    const expiresAt = Date.now() + INVITE_TTL_MS;

    await ctx.db.insert("invitations", {
      email: normalizedEmail,
      phone: args.phone,
      token: inviteToken,
      role: "admin",
      ctId,
      status: "pending",
      expiresAt,
      createdAt: Date.now(),
    });

    await ctx.db.insert("auditLogs", {
      action: "ct_admin_invitation_created",
      details: `Convite de admin criado para ${normalizedEmail} (CT ${ctId})`,
      userId: actor._id,
      createdAt: Date.now(),
    });

    await ctx.scheduler.runAfter(0, internal.invitations.sendInviteAction, {
      email: normalizedEmail,
      token: inviteToken,
    });

    return { success: true, token: inviteToken };
  },
});

export const resendInvitation = mutation({
  args: {
    token: v.string(),
    invitationId: v.id("invitations"),
  },
  handler: async (ctx, args) => {
    const actor = await requireAdminRole(ctx, args.token);
    const ctId = actor.ctId!;
    const invitation = await getAdminInvitation(ctx, args.invitationId, ctId);

    const newToken = generateSecureToken();
    const expiresAt = Date.now() + INVITE_TTL_MS;

    await ctx.db.patch(args.invitationId, {
      token: newToken,
      status: "pending",
      expiresAt,
      createdAt: Date.now(),
    });

    await ctx.db.insert("auditLogs", {
      action: "ct_admin_invitation_resent",
      details: `Convite de admin reenviado para ${invitation.email}`,
      userId: actor._id,
      createdAt: Date.now(),
    });

    await ctx.scheduler.runAfter(0, internal.invitations.sendInviteAction, {
      email: invitation.email,
      token: newToken,
    });

    return { success: true, token: newToken };
  },
});

export const revokeInvitation = mutation({
  args: {
    token: v.string(),
    invitationId: v.id("invitations"),
  },
  handler: async (ctx, args) => {
    const actor = await requireAdminRole(ctx, args.token);
    const ctId = actor.ctId!;
    const invitation = await getAdminInvitation(ctx, args.invitationId, ctId);

    await ctx.db.patch(args.invitationId, { status: "revoked" });

    await ctx.db.insert("auditLogs", {
      action: "ct_admin_invitation_revoked",
      details: `Convite de admin revogado para ${invitation.email}`,
      userId: actor._id,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const promote = mutation({
  args: {
    token: v.string(),
    userId: v.id("users"),
  },
  handler: async (ctx, args) => {
    const actor = await requireAdminRole(ctx, args.token);
    const ctId = actor.ctId!;

    const target = await ctx.db.get(args.userId);
    if (!target || target.ctId !== ctId) {
      throw new Error("Usuário não encontrado nesta academia.");
    }
    if (target.role === "admin") {
      throw new Error("Este usuário já é administrador.");
    }
    if (target.role !== "user" && target.role !== "instructor") {
      throw new Error("Este usuário não pode ser promovido a administrador.");
    }

    await ctx.db.patch(args.userId, { role: "admin" });

    const member = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", args.userId))
      .first();
    if (member && !hasMemberRole(member.roles, "admin")) {
      await ctx.db.patch(member._id, {
        roles: [...member.roles, "admin"] as Array<"student" | "instructor" | "admin">,
        updatedAt: Date.now(),
      });
    }

    await deleteUserSessions(ctx, args.userId);

    await ctx.db.insert("auditLogs", {
      action: "ct_admin_promoted",
      details: `Usuário ${target.email} promovido a administrador do CT`,
      userId: actor._id,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const remove = mutation({
  args: {
    token: v.string(),
    userId: v.id("users"),
  },
  handler: async (ctx, args) => {
    const actor = await requireAdminRole(ctx, args.token);
    const ctId = actor.ctId!;

    if (actor._id === args.userId) {
      throw new Error("Você não pode remover seu próprio acesso de administrador.");
    }

    const target = await ctx.db.get(args.userId);
    if (!target || target.ctId !== ctId || target.role !== "admin") {
      throw new Error("Administrador não encontrado nesta academia.");
    }

    const adminCount = await countCtAdmins(ctx, ctId);
    if (adminCount <= 1) {
      throw new Error("Não é possível remover o último administrador da academia.");
    }

    const member = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", args.userId))
      .first();

    await deleteUserSessions(ctx, args.userId);

    if (member) {
      const roles = member.roles.filter((r) => r !== "admin") as Array<
        "student" | "instructor" | "admin"
      >;
      if (roles.length > 0) {
        await ctx.db.patch(member._id, { roles, updatedAt: Date.now() });
      }
      if (hasMemberRole(member.roles, "instructor")) {
        await ctx.db.patch(args.userId, { role: "instructor" });
        await ctx.db.insert("auditLogs", {
          action: "ct_admin_removed",
          details: `Acesso admin removido de ${target.email}; papel restaurado para instrutor`,
          userId: actor._id,
          createdAt: Date.now(),
        });
        return { success: true, outcome: "demoted_instructor" as const };
      }
      if (hasMemberRole(member.roles, "student")) {
        await ctx.db.patch(args.userId, { role: "user" });
        await ctx.db.insert("auditLogs", {
          action: "ct_admin_removed",
          details: `Acesso admin removido de ${target.email}; papel restaurado para aluno`,
          userId: actor._id,
          createdAt: Date.now(),
        });
        return { success: true, outcome: "demoted_user" as const };
      }
    }

    await ctx.db.delete(args.userId);
    await ctx.db.insert("auditLogs", {
      action: "ct_admin_removed",
      details: `Conta de administrador ${target.email} excluída (sem vínculo de aluno/instrutor)`,
      userId: actor._id,
      createdAt: Date.now(),
    });

    return { success: true, outcome: "deleted" as const };
  },
});
