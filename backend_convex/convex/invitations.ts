// @ts-nocheck
import { v } from "convex/values";
import { mutation, query, internalAction } from "./_generated/server";
import { api, internal } from "./_generated/api";
import { getInvitationTemplate, getWelcomeTemplate } from "./emails";
import { assertAdminAccess, isSuperAdminPassword } from "./utils";
import { hashPassword, generateSecureToken } from "./cryptoUtils";
import {
  buildMonthlyDueDate,
  getCurrentReferenceMonth,
  resolveFirstMonthlyReferenceMonth,
} from "./lib/referenceMonth";

// Helper to send invitation email
async function sendInviteEmail(ctx: any, email: string, token: string) {
  const baseUrl = process.env.APP_URL || "https://www.fightflowtm.com.br";
  const inviteLink = `${baseUrl}/primeiro-acesso?token=${token}&email=${email}`;
  const html = getInvitationTemplate(inviteLink);

  await ctx.runAction(internal.emails.sendEmail, {
    to: email,
    subject: "Você foi convidado para o FightFlow!",
    html: html,
    identifier: "invitation_system",
  });
}

// Password complexity validation
function validatePassword(password: string) {
  const minLength = 8;
  const hasUpperCase = /[A-Z]/.test(password);
  const hasLowerCase = /[a-z]/.test(password);
  const hasNumbers = /\d/.test(password);
  const hasSpecialChar = /[!@#$%^&*(),.?":{}|<>]/.test(password);

  if (password.length < minLength) return "A senha deve ter pelo menos 8 caracteres.";
  if (!hasUpperCase) return "A senha deve conter pelo menos uma letra maiúscula.";
  if (!hasLowerCase) return "A senha deve conter pelo menos uma letra minúscula.";
  if (!hasNumbers) return "A senha deve conter pelo menos um número.";
  if (!hasSpecialChar) return "A senha deve conter pelo menos um caractere especial.";

  return null;
}

async function checkAdmin(ctx: unknown, password: string) {
  await assertAdminAccess(ctx as any, password);
}

export const createInvitation = mutation({
  args: {
    adminPassword: v.string(),
    email: v.string(),
    phone: v.optional(v.string()),
    role: v.union(v.literal("admin"), v.literal("user")),
    ctId: v.optional(v.id("cts")),
    token: v.optional(v.string()), // Optional token for CT admins to invite their own users
  },
  handler: async (ctx, args) => {
    // If it's a CT admin inviting a user to their own CT
    if (args.token && args.ctId) {
      const session = await ctx.db
        .query("sessions")
        .withIndex("by_token", (q) => q.eq("token", args.token!))
        .unique();
      const user = session ? await ctx.db.get(session.userId) : null;
      if (user && user.role === "admin" && user.ctId === args.ctId) {
        // Authorized
      } else {
        await checkAdmin(ctx, args.adminPassword);
      }
    } else {
      await checkAdmin(ctx, args.adminPassword);
    }

    // Check if user already exists
    const existingUser = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", args.email))
      .unique();

    if (existingUser) {
      throw new Error("Este e-mail já está cadastrado como usuário.");
    }

    // Check for existing pending invitation
    const existingInvitation = await ctx.db
      .query("invitations")
      .withIndex("by_email", (q) => q.eq("email", args.email))
      .filter((q) => q.eq(q.field("status"), "pending"))
      .unique();

    if (existingInvitation) {
      // If exists, we revoke the old one to avoid multiple active tokens
      await ctx.db.patch(existingInvitation._id, { status: "revoked" });
    }

    const token = generateSecureToken();
    const expiresAt = Date.now() + 1000 * 60 * 60 * 24; // 24 hours

    const invitationId = await ctx.db.insert("invitations", {
      email: args.email,
      phone: args.phone,
      token,
      role: args.role,
      ctId: args.ctId,
      status: "pending",
      expiresAt,
      createdAt: Date.now(),
    });

    await ctx.db.insert("auditLogs", {
      action: "invitation_created",
      details: `Convite criado para ${args.email} com papel ${args.role}`,
      createdAt: Date.now(),
    });

    // Trigger email action asynchronously via scheduler
    console.log(`[Invitations] Agendando envio de email para ${args.email}...`);

    await ctx.scheduler.runAfter(0, internal.invitations.sendInviteAction, {
      email: args.email,
      token: token,
    });

    return { success: true, token };
  },
});

export const sendInviteAction = internalAction({
  args: { email: v.string(), token: v.string() },
  handler: async (ctx, args) => {
    await sendInviteEmail(ctx, args.email, args.token);
  },
});

export const sendWelcomeAction = internalAction({
  args: { email: v.string(), name: v.string() },
  handler: async (ctx, args) => {
    const { html, text } = getWelcomeTemplate(args.name);
    await ctx.runAction(internal.emails.sendEmail, {
      to: args.email,
      subject: `Bem-vindo ao FightFlow, ${args.name}!🥊`,
      html,
      text,
      identifier: "welcome_system",
      tags: [{ name: "category", value: "welcome" }],
    });
  },
});

export const listInvitations = query({
  args: {
    adminPassword: v.string(),
    token: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    let invitations;
    if (isSuperAdminPassword(args.adminPassword)) {
      invitations = await ctx.db.query("invitations").order("desc").collect();
    } else if (args.token) {
      const session = await ctx.db
        .query("sessions")
        .withIndex("by_token", (q) => q.eq("token", args.token!))
        .unique();
      if (session) {
        const user = await ctx.db.get(session.userId);
        if (user && user.role === "admin" && user.ctId) {
          invitations = await ctx.db
            .query("invitations")
            .filter((q) => q.eq(q.field("ctId"), user.ctId))
            .order("desc")
            .collect();
        }
      }
    }

    if (!invitations) throw new Error("Não autorizado");

    // Add subdomain to each invitation
    return await Promise.all(
      invitations.map(async (invite) => {
        if (!invite.ctId) return { ...invite, subdomain: null };
        const ct = await ctx.db.get(invite.ctId);
        return { ...invite, subdomain: ct?.subdomain || null };
      }),
    );
  },
});

export const listUsers = query({
  args: {
    adminPassword: v.string(),
    token: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    let users;
    if (isSuperAdminPassword(args.adminPassword)) {
      users = await ctx.db.query("users").order("desc").collect();
    } else if (args.token) {
      const session = await ctx.db
        .query("sessions")
        .withIndex("by_token", (q) => q.eq("token", args.token!))
        .unique();
      if (session) {
        const user = await ctx.db.get(session.userId);
        if (user && user.role === "admin" && user.ctId) {
          users = await ctx.db
            .query("users")
            .withIndex("by_ct", (q) => q.eq("ctId", user.ctId))
            .order("desc")
            .collect();
        }
      }
    }

    if (!users) throw new Error("Não autorizado");

    // Add subdomain to each user
    return await Promise.all(
      users.map(async (user) => {
        if (!user.ctId) return { ...user, subdomain: null };
        const ct = await ctx.db.get(user.ctId);
        return { ...user, subdomain: ct?.subdomain || null };
      }),
    );
  },
});

export const revokeInvitation = mutation({
  args: {
    adminPassword: v.string(),
    invitationId: v.id("invitations"),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    const invitation = await ctx.db.get(args.invitationId);

    if (!invitation) throw new Error("Convite não encontrado.");

    await ctx.db.patch(args.invitationId, { status: "revoked" });

    await ctx.db.insert("auditLogs", {
      action: "invitation_revoked",
      details: `Convite revogado para ${invitation.email}`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const deleteInvitation = mutation({
  args: {
    adminPassword: v.string(),
    invitationId: v.id("invitations"),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    const invitation = await ctx.db.get(args.invitationId);

    if (!invitation) throw new Error("Convite não encontrado.");

    await ctx.db.delete(args.invitationId);

    await ctx.db.insert("auditLogs", {
      action: "invitation_deleted",
      details: `Convite excluído para ${invitation.email}`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const resendInvitation = mutation({
  args: {
    adminPassword: v.string(),
    invitationId: v.id("invitations"),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    const invitation = await ctx.db.get(args.invitationId);

    if (!invitation) throw new Error("Convite não encontrado.");

    // Generate new token and refresh expiration
    const newToken = generateSecureToken();
    const expiresAt = Date.now() + 1000 * 60 * 60 * 24; // 24 hours

    await ctx.db.patch(args.invitationId, {
      token: newToken,
      status: "pending",
      expiresAt,
      createdAt: Date.now(),
    });

    await ctx.db.insert("auditLogs", {
      action: "invitation_resent",
      details: `Convite reajustado/reenviado para ${invitation.email}`,
      createdAt: Date.now(),
    });

    console.log(`[Invitations] Re-agendando envio de email para ${invitation.email}...`);

    await ctx.scheduler.runAfter(0, internal.invitations.sendInviteAction, {
      email: invitation.email,
      token: newToken,
    });

    return { success: true, token: newToken };
  },
});

export const validateInvitationToken = mutation({
  args: { email: v.string(), token: v.string() },
  handler: async (ctx, args) => {
    const invitation = await ctx.db
      .query("invitations")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!invitation) return { valid: false, message: "Token inválido." };
    if (invitation.email !== args.email)
      return { valid: false, message: "E-mail não corresponde ao convite." };
    if (invitation.status !== "pending")
      return { valid: false, message: "Este convite já foi utilizado ou revogado." };
    if (invitation.expiresAt < Date.now())
      return { valid: false, message: "Este convite expirou." };

    return { valid: true, invitation };
  },
});

export const completeFirstAccess = mutation({
  args: {
    email: v.string(),
    token: v.string(),
    password: v.string(),
    name: v.string(),
    ctName: v.optional(v.string()),
    subdomain: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    // 1. Validate invitation
    const invitation = await ctx.db
      .query("invitations")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (
      !invitation ||
      invitation.email !== args.email ||
      invitation.status !== "pending" ||
      invitation.expiresAt < Date.now()
    ) {
      throw new Error("Convite inválido ou expirado.");
    }

    // 2. Validate password
    const passwordError = validatePassword(args.password);
    if (passwordError) throw new Error(passwordError);

    // 3. Hash password
    const hashedPassword = await hashPassword(args.password);

    // 4. Create CT if name provided and invitation has no ctId
    let ctId = invitation.ctId;
    let finalSubdomain = undefined;

    if (!ctId && args.ctName) {
      // Validate subdomain if provided
      if (args.subdomain) {
        const normalizedSubdomain = args.subdomain.toLowerCase().trim();
        const existingSubdomain = await ctx.db
          .query("cts")
          .withIndex("by_subdomain", (q) => q.eq("subdomain", normalizedSubdomain))
          .unique();

        if (existingSubdomain) {
          throw new Error("Este subdomínio já está em uso.");
        }
        finalSubdomain = normalizedSubdomain;
      }

      ctId = await ctx.db.insert("cts", {
        name: args.ctName,
        ownerName: args.name,
        subdomain: finalSubdomain,
        status: "active",
        siteEnabled: false,
        eventsEnabled: false,
        storeEnabled: false,
        createdAt: Date.now(),
      });
    } else if (ctId && args.subdomain) {
      // If CT already exists (e.g. from pre-created invitation), update subdomain
      const normalizedSubdomain = args.subdomain.toLowerCase().trim();
      const existingSubdomain = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", normalizedSubdomain))
        .unique();

      if (existingSubdomain && existingSubdomain._id !== ctId) {
        throw new Error("Este subdomínio já está em uso.");
      }

      await ctx.db.patch(ctId, { subdomain: normalizedSubdomain });
      finalSubdomain = normalizedSubdomain;
    } else if (ctId) {
      // Get existing subdomain if not provided
      const ct = await ctx.db.get(ctId);
      finalSubdomain = ct?.subdomain;
    }

    // 5. Create User
    // If a CT was just created (args.ctName), force the user to be an admin
    const finalRole = args.ctName ? "admin" : invitation.role;

    const userId = await ctx.db.insert("users", {
      name: args.name,
      email: args.email,
      password: hashedPassword,
      role: finalRole,
      ctId: ctId,
      phone: invitation.phone?.trim() || undefined,
      isVerified: true,
      createdAt: Date.now(),
    });

    // 6. Invalidate Invitation
    await ctx.db.patch(invitation._id, { status: "accepted" });

    // 7. Audit Log
    await ctx.db.insert("auditLogs", {
      action: "user_activated",
      details: `Usuário ${args.email} ativado via convite.${ctId ? " CT associado." : ""}${finalSubdomain ? ` Subdomínio: ${finalSubdomain}` : ""}`,
      userId,
      createdAt: Date.now(),
    });

    // 8. Create Session
    const sessionToken = generateSecureToken();

    await ctx.db.insert("sessions", {
      userId,
      token: sessionToken,
      expiresAt: Date.now() + 1000 * 60 * 60 * 24 * 7,
    });

    // 9. Vincular aluno existente e gerar primeira mensalidade pendente
    if (ctId) {
      if (finalRole === "user") {
        let student = await ctx.db
          .query("members")
          .filter((q) => q.and(q.eq(q.field("ctId"), ctId!), q.eq(q.field("userId"), userId)))
          .first();

        if (!student) {
          student = await ctx.db
            .query("members")
            .filter((q) => q.and(q.eq(q.field("ctId"), ctId!), q.eq(q.field("email"), args.email)))
            .first();
        }

        if (student) {
          if (!student.userId) {
            await ctx.db.patch(student._id, {
              userId,
              updatedAt: Date.now(),
            });
          }

          const dueDay = Math.min(31, Math.max(1, Math.floor(student.dueDay ?? 1)));
          const firstBillableMonth = resolveFirstMonthlyReferenceMonth(
            new Date(student.createdAt),
            dueDay,
          );

          const existingMonthlyPayment = await ctx.db
            .query("payments")
            .withIndex("by_student_reference_month", (q) =>
              q.eq("studentId", student!._id).eq("referenceMonth", firstBillableMonth),
            )
            .first();

          if (!existingMonthlyPayment) {
            const expectedAmount =
              student.finalAmount > 0
                ? student.finalAmount
                : Math.max(student.monthlyAmount - student.discountAmount, 0);

            await ctx.db.insert("payments", {
              ctId,
              studentId: student._id,
              referenceMonth: firstBillableMonth,
              type: "monthly",
              expectedAmount,
              paidAmount: 0,
              dueDate: buildMonthlyDueDate(firstBillableMonth, dueDay),
              status: "pending",
              createdAt: Date.now(),
              updatedAt: Date.now(),
            });
          }
        }
      } else if (finalRole === "admin" || finalRole === "instructor") {
        let member = await ctx.db
          .query("members")
          .filter((q) => q.and(q.eq(q.field("ctId"), ctId!), q.eq(q.field("userId"), userId)))
          .first();

        if (!member) {
          member = await ctx.db
            .query("members")
            .filter((q) => q.and(q.eq(q.field("ctId"), ctId!), q.eq(q.field("email"), args.email)))
            .first();
        }

        if (member) {
          if (!member.userId) {
            await ctx.db.patch(member._id, {
              userId,
              updatedAt: Date.now(),
            });
          }
        } else if (finalRole !== "admin") {
          await ctx.db.insert("members", {
            ctId,
            userId,
            name: args.name.trim(),
            email: args.email.toLowerCase().trim(),
            phone: invitation.phone?.trim() || undefined,
            roles: [finalRole],
            createdAt: Date.now(),
            updatedAt: Date.now(),
          });
        }
      }
    }

    // 10. Trigger Welcome Email
    console.log(`[Invitations] Agendando e-mail de boas-vindas para ${args.email}...`);
    await ctx.scheduler.runAfter(0, internal.invitations.sendWelcomeAction, {
      email: args.email,
      name: args.name,
    });

    return { success: true, token: sessionToken, userId, subdomain: finalSubdomain };
  },
});

export const listAuditLogs = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    return await ctx.db.query("auditLogs").order("desc").collect();
  },
});

export const revokeUserAccess = mutation({
  args: {
    adminPassword: v.string(),
    userId: v.id("users"),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);

    const user = await ctx.db.get(args.userId);
    if (!user) throw new Error("Usuário não encontrado.");

    // Delete user and their sessions
    await ctx.db.delete(args.userId);

    const sessions = await ctx.db
      .query("sessions")
      .withIndex("by_user", (q) => q.eq("userId", args.userId))
      .collect();

    for (const session of sessions) {
      await ctx.db.delete(session._id);
    }

    await ctx.db.insert("auditLogs", {
      action: "user_revoked",
      details: `Acesso revogado para o usuário ${user.email}`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});
