import { v } from "convex/values";
import { mutation, query, internalQuery, type MutationCtx } from "./_generated/server";
import { internal } from "./_generated/api";
import {
  hashPassword,
  generateSecureToken,
  verifyPassword,
  isLegacyPasswordHash,
} from "./cryptoUtils";
import type { Doc, Id } from "./_generated/dataModel";
import { isSuperAdminPassword } from "./utils";
import { canAccessStorage } from "./lib/storageAccess";
import { DEFAULT_STUDENT_PASSWORD } from "./constants";
import {
  assertUserCanLogin,
  authSessionResponseValidator,
  createAuthSession,
  findUserByEmail,
  getInternalUser,
} from "./lib/authHelpers";
import { resolveStorageRefUrl } from "./lib/storageUrl";
import {
  assertRegistrationCategoriesAllowed,
  createRegistrationEnrollments,
} from "./lib/planEnrollmentLimits";
import { recordStatusHistory, recomputeLeadDerivedFields } from "./lib/crmLeadDb";

export { authSessionResponseValidator };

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

export const getInternalUserByToken = internalQuery({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getInternalUser(ctx, args.token);
    return user;
  },
});

/** Diagnóstico temporário: lista todos os registros de um email e os CTs associados. */
export const debugUserRecords = query({
  args: { email: v.string() },
  handler: async (ctx, args) => {
    const normalizedEmail = args.email.toLowerCase().trim();
    const users = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", normalizedEmail))
      .collect();

    const result = [];
    for (const u of users) {
      let ctInfo = null;
      if (u.ctId) {
        const ct = await ctx.db.get(u.ctId);
        ctInfo = ct ? { id: ct._id, name: ct.name, subdomain: ct.subdomain } : null;
      }
      result.push({
        userId: u._id,
        email: u.email,
        role: u.role,
        ctId: u.ctId ?? null,
        ctExists: ctInfo !== null,
        ct: ctInfo,
      });
    }
    return result;
  },
});

/** Remove um registro de usuário órfão (CT inexistente) pelo userId. */
export const debugDeleteOrphanUser = mutation({
  args: { userId: v.string() },
  handler: async (ctx, args) => {
    const typedId = args.userId as Id<"users">;
    const user = await ctx.db
      .query("users")
      .filter((q) => q.eq(q.field("_id"), typedId))
      .unique();

    if (!user) return { deleted: false, reason: "Usuário não encontrado." };

    // Safety: só deleta se o CT não existir
    if (user.ctId) {
      const ct = await ctx.db.get(user.ctId);
      if (ct) return { deleted: false, reason: "CT ainda existe. Não é seguro deletar." };
    }

    await ctx.db.delete(user._id);
    return { deleted: true, userId: args.userId };
  },
});

export const login = mutation({
  args: {
    email: v.string(),
    password: v.string(),
    subdomain: v.optional(v.string()), // Opcional para manter compatibilidade, mas recomendado
  },
  returns: authSessionResponseValidator,
  handler: async (ctx, args) => {
    let user;

    if (args.subdomain !== undefined && args.subdomain !== "") {
      const ct = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", args.subdomain!))
        .unique();

      if (ct) {
        user = await ctx.db
          .query("users")
          .withIndex("by_ct_email", (q) => q.eq("ctId", ct._id).eq("email", args.email))
          .unique();
      }
    }

    if (!user) {
      const allUsers = await ctx.db
        .query("users")
        .withIndex("by_email", (q) => q.eq("email", args.email))
        .collect();

      if (args.subdomain === "") {
        user = allUsers.find((u) => !u.ctId);
      } else if (allUsers.length === 1) {
        user = allUsers[0];
      } else if (allUsers.length > 1) {
        // Filter to only users whose CT actually exists
        const validUsers: typeof allUsers = [];
        for (const u of allUsers) {
          if (!u.ctId) {
            validUsers.push(u);
          } else {
            const ct = await ctx.db.get(u.ctId);
            if (ct) validUsers.push(u);
          }
        }
        if (validUsers.length === 1) {
          user = validUsers[0];
        } else if (validUsers.length > 1) {
          throw new Error("Este email está associado a múltiplos CTs. Por favor, selecione qual CT deseja acessar.");
        }
      }
    }

    if (!user) {
      throw new Error("Usuário não encontrado.");
    }

    await assertUserCanLogin(ctx, user);

    if (!user.password) {
      throw new Error(
        "Você ainda não definiu uma senha. Acesse pelo /login informando seu e-mail para concluir o primeiro acesso.",
      );
    }

    const passwordValid = await verifyPassword(args.password, user.password);
    if (!passwordValid) {
      const attempts = (user.failedLoginAttempts || 0) + 1;
      const updates: any = { failedLoginAttempts: attempts };

      if (attempts >= 5) {
        updates.lockUntil = Date.now() + 1000 * 60 * 15; // 15 minutes lock
        updates.failedLoginAttempts = 0; // Reset after lock
      }

      await ctx.db.patch(user._id, updates);

      if (attempts >= 5) {
        throw new Error("Muitas tentativas falhas. Sua conta foi bloqueada por 15 minutos.");
      }

      throw new Error(`Senha incorreta. Tentativa ${attempts} de 5.`);
    }

    // Success - reset failed attempts; re-hash senhas legadas (SHA-256)
    const passwordPatch: Record<string, unknown> = {
      failedLoginAttempts: 0,
      lockUntil: undefined,
    };
    if (isLegacyPasswordHash(user.password)) {
      passwordPatch.password = await hashPassword(args.password);
    }
    await ctx.db.patch(user._id, passwordPatch);

    return await createAuthSession(ctx, user, { includeMustChangePassword: true });
  },
});

export const syncClerkSession = mutation({
  args: {
    subdomain: v.optional(v.string()),
  },
  returns: authSessionResponseValidator,
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) {
      throw new Error("Não autenticado: Falha na validação do Clerk.");
    }

    if (!identity.email) {
      throw new Error("O token do Clerk não contém o email. Verifique o JWT template.");
    }

    const normalizedEmail = identity.email.toLowerCase().trim();
    let user;

    if (args.subdomain !== undefined && args.subdomain !== "") {
      const ct = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", args.subdomain!))
        .unique();

      if (ct) {
        user = await ctx.db
          .query("users")
          .withIndex("by_ct_email", (q) => q.eq("ctId", ct._id).eq("email", normalizedEmail))
          .unique();
      }
    }

    if (!user) {
      const allUsers = await ctx.db
        .query("users")
        .withIndex("by_email", (q) => q.eq("email", normalizedEmail))
        .collect();

      if (args.subdomain === "") {
        // Explicitly selected "Platform" account (no ctId)
        user = allUsers.find((u) => !u.ctId);
      } else if (allUsers.length === 1) {
        // Only one account exists — use it
        user = allUsers[0];
      } else if (allUsers.length > 1) {
        // Multiple records found — filter to only valid CT accounts (CT must exist)
        const validCtUsers: typeof allUsers = [];
        for (const u of allUsers) {
          if (!u.ctId) {
            // Platform account (no CT) — valid
            validCtUsers.push(u);
          } else {
            const ct = await ctx.db.get(u.ctId);
            if (ct) validCtUsers.push(u);
          }
        }

        if (validCtUsers.length === 1) {
          // Only one valid account — use it automatically
          user = validCtUsers[0];
        } else if (validCtUsers.length > 1) {
          // Truly multiple valid accounts — caller must specify subdomain
          throw new Error("Este email está associado a múltiplos CTs. Por favor, selecione qual CT deseja acessar.");
        }
      }
    }

    if (!user) {
      throw new Error("Usuário não encontrado.");
    }

    await assertUserCanLogin(ctx, user);

    // Salvar o clerkId na conta se ainda não existir
    if (!user.clerkId && identity.subject) {
      await ctx.db.patch(user._id, { clerkId: identity.subject });
    }

    return await createAuthSession(ctx, user, { includeMustChangePassword: true });
  }
});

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
  },
  returns: v.union(
    v.object({
      exists: v.literal(false),
    }),
    v.object({
      exists: v.literal(true),
      needsFirstAccess: v.boolean(),
      pendingInstructor: v.boolean(),
      multiple: v.optional(v.literal(false)),
    }),
    v.object({
      exists: v.literal(true),
      multiple: v.literal(true),
      accounts: v.array(
        v.object({
          ctId: v.string(),
          ctName: v.string(),
          subdomain: v.string(),
          role: v.string(),
          needsFirstAccess: v.boolean(),
          pendingInstructor: v.boolean(),
        }),
      ),
    }),
  ),
  handler: async (ctx, args) => {
    const normalizedEmail = args.email.toLowerCase().trim();

    if (!args.subdomain) {
      const users = await ctx.db
        .query("users")
        .withIndex("by_email", (q) => q.eq("email", normalizedEmail))
        .collect();

      if (users.length > 1) {
        const accounts = [];
        for (const u of users) {
          if (u.ctId) {
            const ct = await ctx.db.get(u.ctId);
            if (ct) {
              let pendingInstructor = false;
              if (u.role === "instructor") {
                const member = await ctx.db
                  .query("members")
                  .withIndex("by_userId", (q) => q.eq("userId", u._id))
                  .unique();
                if (member && member.instructorStatus === "pending") {
                  pendingInstructor = true;
                }
              }
              accounts.push({
                ctId: ct._id,
                ctName: ct.name,
                subdomain: ct.subdomain ?? "",
                role: u.role,
                needsFirstAccess: !u.password,
                pendingInstructor,
              });
            }
          } else {
            // Conta de plataforma (sem CT associado)
            accounts.push({
              ctId: "platform", // Identificador especial
              ctName: "Plataforma FightFlow",
              subdomain: "", // Acessado sem subdomínio
              role: u.role,
              needsFirstAccess: !u.password,
              pendingInstructor: false,
            });
          }
        }

        if (accounts.length > 1) {
          return {
            exists: true as const,
            multiple: true as const,
            accounts,
          };
        }
      }
    }

    let user;
    if (args.subdomain) {
      const ct = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", args.subdomain!))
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

    if (!user) {
      return {
        exists: false as const,
      };
    }

    let pendingInstructor = false;
    if (user.role === "instructor") {
      const member = await ctx.db
        .query("members")
        .withIndex("by_userId", (q) => q.eq("userId", user!._id))
        .unique();
      if (member && member.instructorStatus === "pending") {
        pendingInstructor = true;
      }
    }

    return {
      exists: true as const,
      needsFirstAccess: !user.password,
      pendingInstructor,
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
  },
  returns: authSessionResponseValidator,
  handler: async (ctx, args) => {
    const normalizedEmail = args.email.toLowerCase().trim();

    const user = await findUserByEmail(ctx, normalizedEmail, args.subdomain);

    if (!user) {
      throw new Error("Conta não encontrada para este e-mail.");
    }

    if (user.password) {
      throw new Error(
        "Esta conta já possui uma senha cadastrada. Use a opção 'Esqueci a senha' caso não se lembre.",
      );
    }

    await assertUserCanLogin(ctx, user);

    assertPasswordStrength(args.password);

    const hashedPassword = await hashPassword(args.password);
    await ctx.db.patch(user._id, {
      password: hashedPassword,
      isVerified: true,
      failedLoginAttempts: 0,
      lockUntil: undefined,
    });

    await ctx.db.insert("auditLogs", {
      action: "FIRST_ACCESS_PASSWORD_SET",
      details: `Usuário ${normalizedEmail} definiu a senha do primeiro acesso.`,
      userId: user._id,
      createdAt: Date.now(),
    });

    return await createAuthSession(ctx, user);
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
    const user = await getInternalUser(ctx, args.token);
    if (!user) return null;

    const member = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", user._id))
      .unique();

    const { password, ...userWithoutPassword } = user;
    const avatarStorageId = user.avatarUrl || member?.imageStorageId;
    const resolvedAvatarUrl = avatarStorageId ? await resolveStorageRefUrl(ctx, avatarStorageId) : undefined;
    
    let ctLogoUrl: string | undefined;
    let ctName: string | undefined;
    if (user.ctId) {
      const ct = await ctx.db.get(user.ctId);
      if (ct) {
        ctName = ct.name;
        if (ct.logoUrl) {
          ctLogoUrl = await resolveStorageRefUrl(ctx, ct.logoUrl);
        }
      }
    }

    return {
      ...userWithoutPassword,
      avatarUrl: resolvedAvatarUrl,
      ctLogoUrl,
      ctName,
      sessionExpiresAt: undefined,
      memberId: member?._id,
      memberBirthDate: member?.birthDate,
      memberPlanId: member?.planId,
      memberCategoryId: member?.categoryId,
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

export const register = mutation({
  args: {
    name: v.string(),
    email: v.string(),
    phone: v.string(),
    birthDate: v.optional(v.string()),
    password: v.string(),
    ctCode: v.optional(v.string()),
    subdomain: v.optional(v.string()),
    categoryId: v.optional(v.id("categories")),
    categoryIds: v.optional(v.array(v.id("categories"))),
    planId: v.optional(v.id("plans")),
  },
  returns: authSessionResponseValidator,
  handler: async (ctx, args) => {
    let ct = null;
    if (args.ctCode) {
      ct = await ctx.db
        .query("cts")
        .withIndex("by_ct_code", (q) => q.eq("ctCode", args.ctCode!))
        .unique();
      if (!ct) {
        throw new Error("Código do Centro de Treinamento inválido.");
      }
    } else if (args.subdomain) {
      ct = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", args.subdomain!))
        .unique();
      if (!ct) {
        throw new Error("Centro de Treinamento não encontrado.");
      }
    } else {
      throw new Error("Código do CT ou subdomínio é obrigatório para cadastro.");
    }

    const email = args.email.toLowerCase().trim();
    if (args.password.length < 6) {
      throw new Error("A senha deve ter pelo menos 6 caracteres.");
    }

    const existingUser = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", email))
      .first();
    
    if (existingUser) {
      throw new Error("Este e-mail já está cadastrado.");
    }



    const existingMember = await ctx.db
      .query("members")
      .withIndex("by_ct_email", (q) => q.eq("ctId", ct._id).eq("email", email))
      .first();

    if (existingMember) {
      throw new Error("Este e-mail já está cadastrado nesta academia.");
    }

    const selectedPlan = args.planId ? await ctx.db.get(args.planId) : null;
    if (selectedPlan) {
      if (selectedPlan.ctId !== ct._id || !selectedPlan.active) {
        throw new Error("Plano inválido para este Centro de Treinamento.");
      }
    }

    const inputCategoryIds = args.categoryIds ?? (args.categoryId ? [args.categoryId] : []);
    const primaryCategoryId = inputCategoryIds[0];

    const loadedCategories = [];
    if (inputCategoryIds.length > 0) {
      for (const catId of inputCategoryIds) {
        const category = await ctx.db.get(catId);
        if (!category || category.ctId !== ct._id || !category.active) {
          throw new Error("Turma inválida para este Centro de Treinamento.");
        }
        loadedCategories.push(category);
      }
      if (selectedPlan) {
        assertRegistrationCategoriesAllowed(selectedPlan, loadedCategories, ct._id);
      }
    }

    const now = Date.now();
    const hashedPassword = await hashPassword(args.password);
    const userId = await ctx.db.insert("users", {
      name: args.name.trim(),
      email,
      password: hashedPassword,
      ctId: ct._id,
      role: "user",
      isVerified: true,
      birthDate: args.birthDate,
      clerkId: (await ctx.auth.getUserIdentity())?.subject,
      createdAt: now,
    });

    const studentId = await ctx.db.insert("members", {
      roles: ["student"],
      ctId: ct._id,
      userId,
      name: args.name.trim(),
      email,
      phone: args.phone.trim(),
      birthDate: args.birthDate,
      categoryId: primaryCategoryId,
      planId: args.planId,
      monthlyAmount: selectedPlan?.amount ?? 0,
      discountAmount: 0,
      finalAmount: selectedPlan?.amount ?? 0,
      dueDay: new Date().getDate(),
      studentStatus: "active",
      paymentStatus: "pending",
      createdAt: now,
      updatedAt: now,
    });

    if (loadedCategories.length > 0) {
      await createRegistrationEnrollments(ctx, studentId, ct._id, loadedCategories);
    }

    const userDoc = await ctx.db.get(userId);
    return await createAuthSession(ctx, userDoc!);
  },
});

export const registerStudent = mutation({
  args: {
    name: v.string(),
    email: v.string(),
    phone: v.string(),
    birthDate: v.optional(v.string()),
    categoryId: v.optional(v.id("categories")),
    planId: v.optional(v.id("plans")),
    subdomain: v.string(),
  },
  handler: async (ctx, args) => {
    // 1. Check if user already exists
    const existingUser = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", args.email))
      .unique();

    if (existingUser) {
      throw new Error("Este e-mail já está em uso.");
    }

    // 2. Get CT ID
    const ct = await ctx.db
      .query("cts")
      .withIndex("by_subdomain", (q) => q.eq("subdomain", args.subdomain))
      .unique();

    if (!ct) {
      throw new Error("Centro de Treinamento não encontrado.");
    }

    // Validate optional category/plan ownership and derive monthly amount
    let monthlyAmount = 0;
    if (args.planId) {
      const plan = await ctx.db.get(args.planId);
      if (!plan || plan.ctId !== ct._id || !plan.active) {
        throw new Error("Plano inválido para este CT.");
      }
      monthlyAmount = plan.amount;
    }

    if (args.categoryId) {
      const category = await ctx.db.get(args.categoryId);
      if (!category || category.ctId !== ct._id || !category.active) {
        throw new Error("Turma/modalidade inválida para este CT.");
      }
      if (!args.planId && category.monthlyAmount) {
        monthlyAmount = category.monthlyAmount;
      }
    }

    // 3. Create User (sem senha — usuário define no primeiro acesso via /login)
    const userId = await ctx.db.insert("users", {
      name: args.name,
      email: args.email,
      ctId: ct._id,
      role: "user",
      isVerified: true,
      createdAt: Date.now(),
    });

    // 4. Create Student
    const now = new Date();
    const referenceMonth = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, "0")}`;
    const dueDay = now.getDate();
    const dueDate = `${referenceMonth}-${String(dueDay).padStart(2, "0")}`;

    const studentId = await ctx.db.insert("members", {
      roles: ["student"],
      ctId: ct._id,
      userId,
      name: args.name,
      email: args.email,
      phone: args.phone,
      birthDate: args.birthDate,
      categoryId: args.categoryId,
      planId: args.planId,
      monthlyAmount,
      discountAmount: 0,
      finalAmount: monthlyAmount,
      dueDay,
      studentStatus: "active",
      paymentStatus: "pending",
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    // 4.1 Create first monthly payment automatically
    await ctx.db.insert("payments", {
      ctId: ct._id,
      studentId,
      memberId: studentId,
      referenceMonth,
      type: "monthly",
      expectedAmount: monthlyAmount,
      paidAmount: 0,
      dueDate,
      status: "pending",
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    // 5. Send Welcome Email (instead of verification)
    await ctx.scheduler.runAfter(0, internal.emails.sendWelcomeEmail, {
      studentId,
    });

    // 6. Sem auto-login: o aluno definirá a senha no /login via primeiro acesso.
    return { userId, needsFirstAccess: true as const };
  },
});

async function validateInstructorRegistrationEmail(
  ctx: MutationCtx,
  email: string,
  ctId: Id<"cts">,
) {
  const normalized = email.toLowerCase().trim();

  const instructorInCt = await ctx.db
    .query("members")
    .withIndex("by_ct_email", (q) => q.eq("ctId", ctId).eq("email", normalized))
    .first();
  if (instructorInCt?.roles.includes("instructor")) {
    throw new Error("Este e-mail já está cadastrado nesta academia.");
  }

  const userInCt = await ctx.db
    .query("users")
    .withIndex("by_ct_email", (q) => q.eq("ctId", ctId).eq("email", normalized))
    .unique();
  if (userInCt) {
    throw new Error("Este e-mail já está em uso nesta academia.");
  }

  const usersWithEmail = await ctx.db
    .query("users")
    .withIndex("by_email", (q) => q.eq("email", normalized))
    .collect();

  const distinctCts = new Set(
    usersWithEmail.map((u) => String(u.ctId)).filter((id) => id !== "undefined"),
  );
  if (distinctCts.size >= 2) {
    throw new Error("Este e-mail já atingiu o limite de 2 academias cadastradas no sistema.");
  }
}

export const registerInstructor = mutation({
  args: {
    name: v.string(),
    email: v.string(),
    phone: v.optional(v.string()),
    specialty: v.optional(v.string()),
    bio: v.optional(v.string()),
    instagram: v.optional(v.string()),
    imageStorageId: v.optional(v.id("_storage")),
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const normalizedSubdomain = args.subdomain.toLowerCase().trim();
    let ct;
    if (args.isCustom) {
      ct = await ctx.db
        .query("cts")
        .withIndex("by_custom_domain", (q) => q.eq("customDomain", normalizedSubdomain))
        .unique();
    } else {
      ct = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", normalizedSubdomain))
        .unique();
    }

    if (!ct) {
      throw new Error("Academia não encontrada.");
    }

    const email = args.email.toLowerCase().trim();
    await validateInstructorRegistrationEmail(ctx, email, ct._id);

    const now = Date.now();

    const userId = await ctx.db.insert("users", {
      name: args.name.trim(),
      email,
      ctId: ct._id,
      role: "instructor",
      isVerified: true,
      clerkId: (await ctx.auth.getUserIdentity())?.subject,
      createdAt: now,
    });

    const memberId = await ctx.db.insert("members", {
      ctId: ct._id,
      userId,
      name: args.name.trim(),
      email,
      phone: args.phone?.trim() || undefined,
      specialty: args.specialty?.trim() || undefined,
      bio: args.bio?.trim() || undefined,
      instagram: args.instagram?.trim() || undefined,
      imageStorageId: args.imageStorageId,
      roles: ["instructor"],
      instructorStatus: "pending",
      showOnLanding: false,
      createdAt: now,
      updatedAt: now,
    });

    return { instructorId: memberId, memberId, userId };
  },
});

export const verifyEmail = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await ctx.db
      .query("users")
      .withIndex("by_verification_token", (q) => q.eq("verificationToken", args.token))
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

export const checkEmailAvailability = query({
  args: { email: v.string() },
  handler: async (ctx, args) => {
    const user = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", args.email))
      .unique();
    return { available: !user };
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

export const completeAdminOnboarding = mutation({
  args: {
    token: v.string(),
  },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      throw new Error("Sessão expirada ou inválida.");
    }

    await ctx.db.patch(session.userId, {
      onboardingCompleted: true,
    });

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
      throw new Error("Senha atual não definida para esta conta.");
    }

    const currentValid = await verifyPassword(args.currentPassword, user.password);
    if (!currentValid) {
      throw new Error("Senha atual incorreta.");
    }

    assertPasswordStrength(args.newPassword);

    const hashedNew = await hashPassword(args.newPassword);
    await ctx.db.patch(session.userId, {
      password: hashedNew,
      mustChangePassword: undefined,
    });

    return { success: true };
  },
});

export const completeRequiredPasswordChange = mutation({
  args: {
    token: v.string(),
    newPassword: v.string(),
  },
  returns: v.object({ success: v.literal(true) }),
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

    if (!user.mustChangePassword) {
      throw new Error("Não há troca de senha pendente para esta conta.");
    }

    assertPasswordStrength(args.newPassword);

    if (args.newPassword === DEFAULT_STUDENT_PASSWORD) {
      throw new Error("Escolha uma senha diferente da senha temporária padrão.");
    }

    const newHash = await hashPassword(args.newPassword);

    await ctx.db.patch(session.userId, {
      password: newHash,
      mustChangePassword: undefined,
      failedLoginAttempts: 0,
      lockUntil: undefined,
    });

    await ctx.db.insert("auditLogs", {
      action: "REQUIRED_PASSWORD_CHANGED",
      details: `Usuário ${user.email} concluiu a troca obrigatória de senha.`,
      userId: user._id,
      createdAt: Date.now(),
    });

    return { success: true as const };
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
    const storageId = args.storageId as Id<"_storage">;
    const isSuperAdmin = Boolean(args.adminPassword && isSuperAdminPassword(args.adminPassword));

    let hasValidSession = false;
    if (args.token) {
      const session = await ctx.db
        .query("sessions")
        .withIndex("by_token", (q) => q.eq("token", args.token!))
        .unique();
      hasValidSession = Boolean(session && session.expiresAt >= Date.now());
    }

    const allowed = await canAccessStorage(ctx, storageId, {
      hasValidSession,
      isSuperAdmin,
    });
    if (!allowed) {
      return null;
    }

    try {
      return await ctx.storage.getUrl(storageId);
    } catch {
      return null;
    }
  },
});

export const getFileUrls = query({
  args: {
    token: v.optional(v.string()),
    adminPassword: v.optional(v.string()),
    storageIds: v.array(v.string()),
  },
  returns: v.record(v.string(), v.union(v.string(), v.null())),
  handler: async (ctx, args) => {
    const isSuperAdmin = Boolean(args.adminPassword && isSuperAdminPassword(args.adminPassword));

    let hasValidSession = false;
    if (args.token) {
      const session = await ctx.db
        .query("sessions")
        .withIndex("by_token", (q) => q.eq("token", args.token!))
        .unique();
      hasValidSession = Boolean(session && session.expiresAt >= Date.now());
    }

    const result: Record<string, string | null> = {};
    for (const rawId of args.storageIds) {
      const storageId = rawId as Id<"_storage">;
      const allowed = await canAccessStorage(ctx, storageId, {
        hasValidSession,
        isSuperAdmin,
      });
      if (!allowed) {
        result[rawId] = null;
        continue;
      }
      try {
        result[rawId] = await ctx.storage.getUrl(storageId);
      } catch {
        result[rawId] = null;
      }
    }
    return result;
  },
});

export const registerCtOwner = mutation({
  args: {
    name: v.string(),
    email: v.string(),
    phone: v.string(),
    password: v.string(),
    ctName: v.string(),
    subdomain: v.string(),
  },
  returns: authSessionResponseValidator,
  handler: async (ctx, args) => {
    const email = args.email.toLowerCase().trim();
    if (args.password.length < 6) {
      throw new Error("A senha deve ter pelo menos 6 caracteres.");
    }

    // 1. Validar se usuário existe
    const existingUser = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", email))
      .first();
    
    if (existingUser) {
      throw new Error("Este e-mail já está cadastrado.");
    }

    // 2. Validar se o subdomínio já está em uso
    const normalizedSubdomain = args.subdomain.toLowerCase().trim();
    const existingSubdomain = await ctx.db
      .query("cts")
      .withIndex("by_subdomain", (q) => q.eq("subdomain", normalizedSubdomain))
      .unique();

    if (existingSubdomain) {
      throw new Error("Este subdomínio já está em uso.");
    }

    // 3. Gerar ctCode único
    let ctCode = "";
    while (true) {
      const code = Math.floor(1000 + Math.random() * 9000).toString();
      const existing = await ctx.db
        .query("cts")
        .withIndex("by_ct_code", (q) => q.eq("ctCode", code))
        .unique();
      if (!existing) {
        ctCode = code;
        break;
      }
    }

    // 4. Criar o CT
    const ctId = await ctx.db.insert("cts", {
      name: args.ctName.trim(),
      ownerName: args.name.trim(),
      phone: args.phone.trim(),
      subdomain: normalizedSubdomain,
      ctCode,
      status: "active",
      siteEnabled: false,
      eventsEnabled: false,
      storeEnabled: false,
      createdAt: Date.now(),
    });

    // 5. Criar o Usuário com papel admin
    const hashedPassword = await hashPassword(args.password);
    const userId = await ctx.db.insert("users", {
      name: args.name.trim(),
      email,
      password: hashedPassword,
      role: "admin",
      ctId,
      phone: args.phone.trim(),
      isVerified: true,
      createdAt: Date.now(),
    });

    // 6. Criar auditoria
    await ctx.db.insert("auditLogs", {
      action: "user_registered_as_owner",
      details: `Usuário ${email} registrado como dono do CT ${args.ctName}. Código: ${ctCode}`,
      userId,
      createdAt: Date.now(),
    });

    // 7. Criar/Sincronizar Lead no CRM do FightFlow
    try {
      const normalizedEmail = email.trim().toLowerCase();
      const existingLead = await ctx.db
        .query("crmLeads")
        .withIndex("by_email", (q) => q.eq("email", normalizedEmail))
        .first();

      const leadStatus = "acesso_criado";

      if (existingLead) {
        // Atualizar lead existente
        await ctx.db.patch(existingLead._id, {
          ownerName: args.name.trim(),
          whatsapp: args.phone.trim(),
          subdomain: normalizedSubdomain,
          accessCreated: true,
          status: leadStatus,
          updatedAt: Date.now(),
        });
        await recordStatusHistory(ctx, existingLead._id, existingLead.status, leadStatus);
        await recomputeLeadDerivedFields(ctx, existingLead._id);
      } else {
        // Criar novo lead
        const leadId = await ctx.db.insert("crmLeads", {
          name: args.ctName.trim(),
          ownerName: args.name.trim(),
          email: normalizedEmail,
          whatsapp: args.phone.trim(),
          status: leadStatus,
          accessCreated: true,
          subdomain: normalizedSubdomain,
          modalities: [],
          city: "",
          instagram: "",
          nextAction: "ajudar_configuracao",
          nextActionDate: Date.now(),
          createdAt: Date.now(),
          updatedAt: Date.now(),
        });
        await recordStatusHistory(ctx, leadId, undefined, leadStatus);
        await recomputeLeadDerivedFields(ctx, leadId);
      }
    } catch (e) {
      console.error("Erro ao sincronizar CT com CRM:", e);
    }

    // 8. Retornar sessão
    const userDoc = await ctx.db.get(userId);
    return await createAuthSession(ctx, userDoc!);
  },
});

export const deleteMyAccount = mutation({
  args: { token: v.string() },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q) => q.eq("token", args.token))
      .unique();

    if (!session || session.expiresAt < Date.now()) {
      throw new Error("Sessão expirada ou inválida.");
    }

    const user = await ctx.db.get(session.userId);
    if (!user) {
      throw new Error("Usuário não encontrado.");
    }

    const userId = user._id;
    const ctId = user.ctId;

    if (user.role === "admin" && ctId) {
      // Verificar se há outros administradores ativos para este CT
      const otherAdmins = await ctx.db
        .query("users")
        .withIndex("by_ct_role", (q) => q.eq("ctId", ctId).eq("role", "admin"))
        .collect();

      const isLastAdmin = otherAdmins.filter((u) => u._id !== userId).length === 0;

      if (isLastAdmin) {
        // Deletar itens do pedido da loja antes dos pedidos
        const storeOrders = await ctx.db
          .query("storeOrders")
          .withIndex("by_ct", (q) => q.eq("ctId", ctId))
          .collect();

        for (const order of storeOrders) {
          const items = await ctx.db
            .query("storeOrderItems")
            .withIndex("by_order", (q) => q.eq("orderId", order._id))
            .collect();
          for (const item of items) {
            await ctx.db.delete(item._id);
          }
          await ctx.db.delete(order._id);
        }

        // Deletar inscrições em eventos antes dos eventos
        const events = await ctx.db
          .query("events")
          .withIndex("by_ct", (q) => q.eq("ctId", ctId))
          .collect();

        for (const event of events) {
          const registrations = await ctx.db
            .query("eventRegistrations")
            .withIndex("by_event", (q) => q.eq("eventId", event._id))
            .collect();
          for (const reg of registrations) {
            await ctx.db.delete(reg._id);
          }
          await ctx.db.delete(event._id);
        }

        // Tabelas associadas diretamente com ctId
        const tablesWithCTId = [
          "plans",
          "sponsorPlans",
          "sponsors",
          "categories",
          "members",
          "payments",
          "storeProducts",
          "ctTutorials",
          "domainPayments",
          "discountCoupons",
          "discountCouponUses",
          "charges",
          "invitations",
          "enrollments",
          "attendance",
          "eventGraduations",
          "studentInvites",
          "ctOnboarding",
          "onboardingEvents",
          "users",
        ];

        for (const table of tablesWithCTId) {
          const records = await ctx.db
            .query(table as any)
            .withIndex("by_ct", (q: any) => q.eq("ctId", ctId))
            .collect();

          for (const record of records) {
            // Se for a tabela de usuários, remover também sessões e notificações
            if (table === "users") {
              const userSessions = await ctx.db
                .query("sessions")
                .withIndex("by_user", (q) => q.eq("userId", record._id))
                .collect();
              for (const s of userSessions) {
                await ctx.db.delete(s._id);
              }

              const userNotifications = await ctx.db
                .query("notifications")
                .withIndex("by_user", (q) => q.eq("userId", record._id))
                .collect();
              for (const n of userNotifications) {
                await ctx.db.delete(n._id);
              }
            }
            await ctx.db.delete(record._id);
          }
        }

        // Deletar o CT em si
        await ctx.db.delete(ctId);

        await ctx.db.insert("auditLogs", {
          action: "ct_deleted_by_owner",
          details: `Centro de Treinamento ID ${ctId} e todos os dados relacionados foram excluídos pelo proprietário.`,
          createdAt: Date.now(),
        });

        return { success: true };
      }
    }

    // Caso não seja o último admin ou não seja admin (ex: outro papel)
    const sessions = await ctx.db
      .query("sessions")
      .withIndex("by_user", (q) => q.eq("userId", userId))
      .collect();
    for (const s of sessions) {
      await ctx.db.delete(s._id);
    }

    const notifications = await ctx.db
      .query("notifications")
      .withIndex("by_user", (q) => q.eq("userId", userId))
      .collect();
    for (const n of notifications) {
      await ctx.db.delete(n._id);
    }

    const member = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", userId))
      .unique();
    if (member) {
      await ctx.db.delete(member._id);
    }

    await ctx.db.delete(userId);

    await ctx.db.insert("auditLogs", {
      action: "user_deleted_own_account",
      details: `Usuário ${user.email} excluiu a própria conta.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

