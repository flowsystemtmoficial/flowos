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
    
    const secretKey = getSecretKey();
    
    // Chama a API do Clerk para criar usuário
    const response = await fetch("https://api.clerk.com/v1/users", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${secretKey}`,
      },
      body: JSON.stringify({
        email_address: [`${args.username}@flowos.com`],
        username: args.username,
        password: args.password,
        first_name: args.name.split(" ")[0],
        last_name: args.name.split(" ").slice(1).join(" "),
        public_metadata: { role: args.role },
      }),
    });
    
    const data = await response.json();
    if (!response.ok) {
      if (data.errors && data.errors.length > 0) {
        const errorCode = data.errors[0].code;
        if (errorCode === "form_identifier_exists") {
          throw new Error("O nome de usuário já está em uso.");
        }
        throw new Error(`Erro do Clerk: ${data.errors[0].message} (Código: ${errorCode}) | Resposta completa: ${JSON.stringify(data.errors)}`);
      }
      throw new Error(`Erro desconhecido ao comunicar com o Clerk. Status: ${response.status}`);
    }

    console.log("Clerk create user response:", data);
    const clerkId = data.id;
    if (!clerkId) {
      throw new Error(`O Clerk não retornou um ID de usuário. Resposta: ${JSON.stringify(data)}`);
    }

    // Chama mutation interna para salvar no banco do Convex
    try {
      await ctx.runMutation(internal.adminAuth.storeEmployeeInDb, {
        clerkId,
        name: args.name,
        username: args.username,
        role: args.role,
      });
    } catch (error) {
      console.error("Erro no storeEmployeeInDb:", error);
      throw new Error(`Erro ao salvar no banco: ${error instanceof Error ? error.message : error}`);
    }

    return { success: true, clerkId, username: args.username, password: args.password };
  },
});

export const storeEmployeeInDb = mutation({
  args: {
    clerkId: v.string(),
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
      .withIndex("by_clerkId", (q) => q.eq("clerkId", identity.subject))
      .unique();

    if (!admin || !admin.organizationId) {
      throw new Error("Administrador não encontrado ou sem organização.");
    }

    // Cria o usuário
    await ctx.db.insert("users", {
      clerkId: args.clerkId,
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
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) {
      throw new Error("Usuário não autenticado.");
    }
    
    const secretKey = getSecretKey();
    
    const response = await fetch(`https://api.clerk.com/v1/users/${identity.subject}`, {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${secretKey}`,
      },
      body: JSON.stringify({
        password: args.newPassword,
      }),
    });
    
    const data = await response.json();
    if (!response.ok) {
       if (data.errors && data.errors.length > 0) {
        throw new Error(data.errors[0].message || "Erro ao atualizar senha no Clerk");
      }
      throw new Error("Erro desconhecido ao atualizar senha no Clerk");
    }

    // Limpa a flag de alterar senha
    await ctx.runMutation(internal.adminAuth.clearPasswordChangeFlag, {
      clerkId: identity.subject,
    });

    return { success: true };
  }
});

export const clearPasswordChangeFlag = mutation({
  args: {
    clerkId: v.string(),
  },
  handler: async (ctx, args) => {
    const user = await ctx.db
      .query("users")
      .withIndex("by_clerkId", (q) => q.eq("clerkId", args.clerkId))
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
