// @ts-nocheck
import { v } from "convex/values";
import { mutation, query, internalAction } from "./_generated/server";
import { api, internal } from "./_generated/api";
import { getInvitationTemplate, getWelcomeTemplate } from "./emails";
import { assertAdminAccess, isSuperAdminPassword } from "./utils";
import { hashPassword, generateSecureToken } from "./cryptoUtils";
import { getAppUrl, PLATFORM_NAME } from "./lib/platform";

// Helper to send invitation email
async function sendInviteEmail(ctx: any, email: string, token: string) {
  const baseUrl = getAppUrl();
  const inviteLink = `${baseUrl}/primeiro-acesso?token=${token}&email=${encodeURIComponent(email)}`;
  const html = getInvitationTemplate(inviteLink);

  await ctx.runAction(internal.emails.sendEmail, {
    to: email,
    subject: `Você foi convidado para o ${PLATFORM_NAME}!`,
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
      subject: `Bem-vindo ao ${PLATFORM_NAME}, ${args.name}!`,
      html,
      text,
      identifier: "welcome_system",
      tags: [{ name: "category", value: "welcome" }],
    });
  },
});

export const listUsers = query({
  args: { 
    adminPassword: v.string(),
    token: v.optional(v.string()) 
  },
  handler: async (ctx, args) => {
    let users;
    if (isSuperAdminPassword(args.adminPassword)) {
      users = await ctx.db.query("users").order("desc").collect();
    } else if (args.token) {
      const session = await ctx.db.query("sessions").withIndex("by_token", q => q.eq("token", args.token!)).unique();
      if (session) {
        const user = await ctx.db.get(session.userId);
        if (user && user.role === "admin" && user.ctId) {
          users = await ctx.db
            .query("users")
            .withIndex("by_ct", q => q.eq("ctId", user.ctId))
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
      })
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

export const validateInvitationToken = mutation({
  args: { email: v.string(), token: v.string() },
  handler: async (ctx, args) => {
    const invitation = await ctx.db
      .query("invitations")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!invitation) return { valid: false, message: "Token inválido." };
    if (invitation.email !== args.email) return { valid: false, message: "E-mail não corresponde ao convite." };
    if (invitation.status !== "pending") return { valid: false, message: "Este convite já foi utilizado ou revogado." };
    if (invitation.expiresAt < Date.now()) return { valid: false, message: "Este convite expirou." };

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

    if (!invitation || invitation.email !== args.email || invitation.status !== "pending" || invitation.expiresAt < Date.now()) {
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

    // 10. Trigger Welcome Email
    console.log(`[Invitations] Agendando e-mail de boas-vindas para ${args.email}...`);
    await ctx.scheduler.runAfter(0, internal.invitations.sendWelcomeAction, {
      email: args.email,
      name: args.name,
    });

    return { success: true, token: sessionToken, userId, subdomain: finalSubdomain };
  },
});