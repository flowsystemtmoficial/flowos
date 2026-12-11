import { v } from "convex/values";
import {
  mutation,
  query,
  type QueryCtx,
} from "./_generated/server";
import { hashPassword, generateSecureToken, verifyPassword } from "./cryptoUtils";
import type { Id } from "./_generated/dataModel";
import { isSuperAdminPassword, assertPlatformAdminAccess } from "./utils";
import { canAccessStorage } from "./lib/storageAccess";

export const login = mutation({
  args: {
    email: v.string(),
    password: v.string(),
    subdomain: v.optional(v.string()),
    slug: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const tenantSlug = args.slug ?? args.subdomain;
    let user;

    if (tenantSlug) {
      const ct = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", tenantSlug))
        .unique();
      
      if (ct) {
        user = await ctx.db
          .query("users")
          .withIndex("by_ct_email", (q) => q.eq("ctId", ct._id).eq("email", args.email))
          .unique();
      }
    }

    if (!user) {
      // Fallback para busca global se não houver subdomain ou se não encontrou no CT específico
      // Mas se houver múltiplos usuários com o mesmo e-mail, .unique() vai falhar.
      // Então pegamos o primeiro (geralmente o admin ou o usuário legado).
      user = await ctx.db
        .query("users")
        .withIndex("by_email", (q) => q.eq("email", args.email))
        .first();
    }

    if (!user) {
      throw new Error("Usuário não encontrado.");
    }

    if (user.lockUntil && user.lockUntil > Date.now()) {
      const remainingMinutes = Math.ceil((user.lockUntil - Date.now()) / (1000 * 60));
      throw new Error(`Conta bloqueada temporariamente. Tente novamente em ${remainingMinutes} minutos.`);
    }

    if (!user.isVerified) {
      throw new Error("Sua conta ainda não foi ativada. Verifique seu e-mail ou conclua o primeiro acesso.");
    }

    if (!user.password) {
      throw new Error(
        "Você ainda não definiu uma senha. Acesse pelo /login informando seu e-mail para concluir o primeiro acesso.",
      );
    }

    const passwordCheck = await verifyPassword(args.password, user.password);
    if (!passwordCheck.valid) {
      const attempts = (user.failedLoginAttempts || 0) + 1;
      const updates: { failedLoginAttempts: number; lockUntil?: number } = {
        failedLoginAttempts: attempts,
      };

      if (attempts >= 5) {
        updates.lockUntil = Date.now() + 1000 * 60 * 15;
        updates.failedLoginAttempts = 0;
      }

      await ctx.db.patch(user._id, updates);

      if (attempts >= 5) {
        throw new Error("Muitas tentativas falhas. Sua conta foi bloqueada por 15 minutos.");
      }

      throw new Error(`Senha incorreta. Tentativa ${attempts} de 5.`);
    }

    if (passwordCheck.needsRehash) {
      await ctx.db.patch(user._id, {
        password: await hashPassword(args.password),
      });
    }

    // Success - reset failed attempts
    await ctx.db.patch(user._id, { 
      failedLoginAttempts: 0, 
      lockUntil: undefined 
    });

    const token = generateSecureToken();
    await ctx.db.insert("sessions", {
      userId: user._id,
      token,
      expiresAt: Date.now() + 1000 * 60 * 60 * 24 * 7, // 7 days
    });

    return { token, userId: user._id };
  },
});

async function findUserByEmail(
  ctx: QueryCtx,
  email: string,
  subdomain?: string,
) {
  let user;

  if (subdomain) {
    const ct = await ctx.db
      .query("cts")
      .withIndex("by_subdomain", (q) => q.eq("subdomain", subdomain))
      .unique();

    if (ct) {
      user = await ctx.db
        .query("users")
        .withIndex("by_ct_email", (q) => q.eq("ctId", ct._id).eq("email", email))
        .unique();
    }
  }

  if (!user) {
    user = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", email))
      .first();
  }

  return user;
}

/**
 * Verifica o estado do e-mail para decidir como o frontend deve guiar o /login:
 *  - exists=false → e-mail não cadastrado
 *  - exists=true e needsFirstAccess=true → usuário sem senha (primeiro acesso)
 *  - exists=true e needsFirstAccess=false → usuário com senha (login normal)
 */
export const checkLoginStatus = query({
  args: {
    email: v.string(),
    subdomain: v.optional(v.string()),
    slug: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const normalizedEmail = args.email.toLowerCase().trim();
    const tenantSlug = args.slug ?? args.subdomain;

    let user;
    if (tenantSlug) {
      const ct = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", tenantSlug))
        .unique();

      if (ct) {
        user = await ctx.db
          .query("users")
          .withIndex("by_ct_email", (q) =>
            q.eq("ctId", ct._id).eq("email", normalizedEmail),
          )
          .unique();
      }
    }

    if (!user) {
      user = await ctx.db
        .query("users")
        .withIndex("by_email", (q) => q.eq("email", normalizedEmail))
        .first();
    }

    if (!user) {
      return { exists: false as const, needsFirstAccess: false as const };
    }

    return {
      exists: true as const,
      needsFirstAccess: !user.password,
    };
  },
});

/**
 * Define a senha do primeiro acesso. Só funciona quando o usuário existe e ainda
 * não tem senha definida (caso contrário, deve usar o fluxo de login normal ou
 * "esqueci a senha").
 */
export const setInitialPassword = mutation({
  args: {
    email: v.string(),
    password: v.string(),
    subdomain: v.optional(v.string()),
    slug: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const normalizedEmail = args.email.toLowerCase().trim();

    const user = await findUserByEmail(
      ctx,
      normalizedEmail,
      args.slug ?? args.subdomain,
    );

    if (!user) {
      throw new Error("Conta não encontrada para este e-mail.");
    }

    if (user.password) {
      throw new Error(
        "Esta conta já possui uma senha cadastrada. Use a opção 'Esqueci a senha' caso não se lembre.",
      );
    }

    if (args.password.length < 8) {
      throw new Error("A senha deve ter pelo menos 8 caracteres.");
    }
    if (!/[A-Z]/.test(args.password)) {
      throw new Error("A senha deve conter pelo menos uma letra maiúscula.");
    }
    if (!/[a-z]/.test(args.password)) {
      throw new Error("A senha deve conter pelo menos uma letra minúscula.");
    }
    if (!/\d/.test(args.password)) {
      throw new Error("A senha deve conter pelo menos um número.");
    }

    const hashedPassword = await hashPassword(args.password);
    await ctx.db.patch(user._id, {
      password: hashedPassword,
      isVerified: true,
      failedLoginAttempts: 0,
      lockUntil: undefined,
    });

    const token = generateSecureToken();
    await ctx.db.insert("sessions", {
      userId: user._id,
      token,
      expiresAt: Date.now() + 1000 * 60 * 60 * 24 * 7, // 7 dias
    });

    await ctx.db.insert("auditLogs", {
      action: "FIRST_ACCESS_PASSWORD_SET",
      details: `Usuário ${normalizedEmail} definiu a senha do primeiro acesso.`,
      userId: user._id,
      createdAt: Date.now(),
    });

    return { token, userId: user._id };
  },
});

export const logout = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (session) {
      await ctx.db.delete(session._id);
    }
  },
});

export const me = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    const token = args.token;
    if (!token) return null;

    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", token))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      return null;
    }

    const user = await ctx.db.get(session.userId);
    if (!user) return null;

    const { password, ...userWithoutPassword } = user;
    return {
      ...userWithoutPassword,
      sessionExpiresAt: session.expiresAt,
    };
  },
});

export const requestPasswordReset = mutation({
  args: { email: v.string() },
  handler: async (ctx, args) => {
    const user = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", args.email))
      .unique();

    if (!user) {
      // Don't reveal if user exists for security
      return { success: true };
    }

    // In a real app, send an email. For now, we'll just log or return a success.
    return { success: true };
  },
});

export const verifyEmail = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await ctx.db
      .query("users")
      .withIndex("by_verification_token", (q) =>
        q.eq("verificationToken", args.token),
      )
      .unique();
    
    if (!user) {
      throw new Error("Token de verificação inválido.");
    }

    await ctx.db.patch(user._id, {
      isVerified: true,
      verificationToken: undefined,
    });

    // Create a session for the user now that they are verified
    const sessionToken = generateSecureToken();
    await ctx.db.insert("sessions", {
      userId: user._id,
      token: sessionToken,
      expiresAt: Date.now() + 1000 * 60 * 60 * 24 * 7, // 7 days
    });

    return { token: sessionToken, userId: user._id };
  },
});

export const updateProfile = mutation({
  args: {
    token: v.string(),
    name: v.optional(v.string()),
    email: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      throw new Error("Sessão expirada ou inválida.");
    }

    const updates: any = {};
    if (args.name !== undefined) updates.name = args.name;
    if (args.email !== undefined) {
      // Check if email is already in use by another user
      const existing = await ctx.db
        .query("users")
        .withIndex("by_email", (q) => q.eq("email", args.email!))
        .unique();
      
      if (existing && existing._id !== session.userId) {
        throw new Error("Este e-mail já está em uso por outro usuário.");
      }
      updates.email = args.email;
    }

    if (Object.keys(updates).length > 0) {
      await ctx.db.patch(session.userId, updates);
    }

    return { success: true };
  },
});

export const updatePassword = mutation({
  args: {
    token: v.string(),
    currentPassword: v.string(),
    newPassword: v.string(),
  },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      throw new Error("Sessão expirada ou inválida.");
    }

    const user = await ctx.db.get(session.userId);
    if (!user) throw new Error("Usuário não encontrado.");
    if (!user.password) {
      throw new Error("Usuário ainda não definiu senha.");
    }

    const passwordCheck = await verifyPassword(args.currentPassword, user.password);
    if (!passwordCheck.valid) {
      throw new Error("Senha atual incorreta.");
    }

    const hashedNew = await hashPassword(args.newPassword);
    await ctx.db.patch(session.userId, { password: hashedNew });

    return { success: true };
  },
});

export const generateUploadUrl = mutation({
  args: { 
    token: v.optional(v.string()),
    adminPassword: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    if (args.adminPassword && isSuperAdminPassword(args.adminPassword)) {
      return await ctx.storage.generateUploadUrl();
    }

    if (!args.token) {
      throw new Error("Não autorizado.");
    }
    const token = args.token;

    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", token))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      throw new Error("Não autorizado.");
    }

    return await ctx.storage.generateUploadUrl();
  },
});

export const updateAvatar = mutation({
  args: {
    token: v.string(),
    storageId: v.string(),
  },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      throw new Error("Não autorizado.");
    }

    const user = await ctx.db.get(session.userId);
    if (!user) throw new Error("Usuário não encontrado.");

    await ctx.db.patch(session.userId, { avatarUrl: args.storageId });

    return { success: true };
  },
});

export const getFileUrl = query({
  args: {
    token: v.optional(v.string()),
    adminPassword: v.optional(v.string()),
    storageId: v.string(),
  },
  returns: v.union(v.string(), v.null()),
  handler: async (ctx, args) => {
    if (args.adminPassword && isSuperAdminPassword(args.adminPassword)) {
      try {
        return await ctx.storage.getUrl(args.storageId as Id<"_storage">);
      } catch {
        return null;
      }
    }

    if (args.adminPassword) {
      try {
        await assertPlatformAdminAccess(ctx, args.adminPassword);
        return await ctx.storage.getUrl(args.storageId as Id<"_storage">);
      } catch {
        return null;
      }
    }

    if (!args.token) {
      return null;
    }

    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token!))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      return null;
    }

    const user = await ctx.db.get(session.userId);
    if (!user) return null;

    const allowed = await canAccessStorage(ctx, user, args.storageId);
    if (!allowed) return null;

    try {
      return await ctx.storage.getUrl(args.storageId as Id<"_storage">);
    } catch {
      return null;
    }
  },
});
