import { action, mutation } from "./_generated/server";
import { v } from "convex/values";
import { internal } from "./_generated/api";

function getSecretKey() {
  const key = process.env.CLERK_SECRET_KEY;
  if (!key) {
    throw new Error(
      "A variável de ambiente CLERK_SECRET_KEY não está configurada no Convex. Não é possível usar a API de Backend do Clerk."
    );
  }
  return key;
}

export const createEmployeeAccount = action({
  args: {
    name: v.string(),
    username: v.string(),
    password: v.string(),
    role: v.union(v.literal("Admin"), v.literal("Manager"), v.literal("Employee")),
  },
  handler: async (ctx, args) => {
    // Check se o admin atual está logado
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) {
      throw new Error("Usuário não autenticado.");
    }
    
    // A ser implementado utilizando o SDK de Admin do Firebase (exige cloud functions ou Node)
    // No momento retorna um UID mockado para evitar quebrar a UI
    const tokenIdentifier = "mock_uid_" + Math.random().toString(36).substring(7);

    // Chama mutation interna para salvar no banco do Convex
    try {
      await ctx.runMutation(internal.adminAuth.storeEmployeeInDb, {
        tokenIdentifier,
        name: args.name,
        username: args.username,
        role: args.role,
      });
    } catch (error) {
      console.error("Erro no storeEmployeeInDb:", error);
      throw new Error(`Erro ao salvar no banco: ${error instanceof Error ? error.message : error}`);
    }

    return { success: true, uid: tokenIdentifier, username: args.username, password: args.password };
  },
});

export const storeEmployeeInDb = mutation({
  args: {
    tokenIdentifier: v.string(),
    name: v.string(),
    username: v.string(),
    role: v.union(v.literal("Admin"), v.literal("Manager"), v.literal("Employee")),
  },
  handler: async (ctx, args) => {
    // Pega o usuário admin atual para vincular à mesma organização
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const admin = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();

    if (!admin || !admin.organizationId) {
      throw new Error("Administrador não encontrado ou sem organização.");
    }

    // Cria o usuário
    await ctx.db.insert("users", {
      tokenIdentifier: args.tokenIdentifier,
      name: args.name,
      email: "",
      username: args.username,
      needsPasswordChange: true,
      role: args.role,
      organizationId: admin.organizationId,
    });

    // Cria o membro na organização
    await ctx.db.insert("members", {
      organizationId: admin.organizationId,
      name: args.name,
      username: args.username,
      needsPasswordChange: true,
      role: args.role,
      createdAt: Date.now(),
    });
  },
});

export const changeEmployeePassword = action({
  args: {
    newPassword: v.string(),
  },
  handler: async (ctx, args) => {
    // A ser implementado utilizando o SDK de Admin do Firebase (exige cloud functions ou Node)
    // No momento retorna sucesso mockado para evitar quebrar a UI
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) {
      throw new Error("Usuário não autenticado.");
    }
    
    // Limpa a flag de alterar senha
    await ctx.runMutation(internal.adminAuth.clearPasswordChangeFlag, {
      tokenIdentifier: identity.tokenIdentifier,
    });

    return { success: true };
  }
});

export const clearPasswordChangeFlag = mutation({
  args: {
    tokenIdentifier: v.string(),
  },
  handler: async (ctx, args) => {
    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", args.tokenIdentifier))
      .unique();
      
    if (user) {
      await ctx.db.patch(user._id, { needsPasswordChange: false });
      
      // Update in members table too
      if (user.organizationId) {
        const members = await ctx.db
          .query("members")
          .withIndex("by_organizationId", (q) => q.eq("organizationId", user.organizationId!))
          .collect();
          
        const member = members.find(m => m.name === user.name && m.role === user.role);
        if (member) {
          await ctx.db.patch(member._id, { needsPasswordChange: false });
        }
      }
    }
  },
});
