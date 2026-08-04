import { mutation, query, internalMutation, action } from "./_generated/server";
import { v } from "convex/values";

// === Mutações de Organização ===
export const createOrganization = mutation({
  args: {
    name: v.string(),
    slug: v.string(),
    stripeCustomerId: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    // 1. Valida quem está criando a organização
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    let user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();
      
    if (!user) {
      // Se não passou pelo Webhook ainda, cria o usuário sob demanda (Lazy Creation)
      const userId = await ctx.db.insert("users", {
        tokenIdentifier: identity.tokenIdentifier,
        name: identity.name ?? "Membro da Equipe",
        email: (identity.email as string | undefined) ?? "",
        role: "Employee",
      });
      user = await ctx.db.get(userId);
      if (!user) throw new Error("Falha ao criar o usuário automaticamente.");
    }

    // 2. Valida o slug da organização
    const existingOrg = await ctx.db
      .query("organizations")
      .withIndex("by_slug", (q) => q.eq("slug", args.slug))
      .unique();

    if (existingOrg) {
      throw new Error("Uma organização com este slug já existe.");
    }

    // 3. Cria a nova organização
    const orgId = await ctx.db.insert("organizations", {
      name: args.name,
      slug: args.slug,
      stripeCustomerId: args.stripeCustomerId,
      createdAt: Date.now(),
    });

    // 4. Vincula a organização ao usuário e lhe concede permissão de Admin
    await ctx.db.patch(user._id, { 
      organizationId: orgId,
      role: "Admin" 
    });

    return orgId;
  },
});

// === Mutações Internas/Públicas (Integração Auth) ===
export const storeUser = mutation({
  args: {
    name: v.string(),
    email: v.string(),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) {
      throw new Error("Não autorizado");
    }

    const tokenIdentifier = identity.tokenIdentifier;

    const existingUser = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", tokenIdentifier))
      .unique();

    if (existingUser) {
      // Atualiza usuário existente
      await ctx.db.patch(existingUser._id, {
        name: args.name,
        email: args.email,
      });
      return existingUser._id;
    }

    // Insere novo usuário com role default e sem org (será preenchido no onboarding)
    const userId = await ctx.db.insert("users", {
      tokenIdentifier: tokenIdentifier,
      name: args.name,
      email: args.email,
      role: "Employee",
    });
    return userId;
  },
});

// === Consultas Autenticadas ===
export const getUserContext = query({
  args: {},
  handler: async (ctx) => {
    // Exige autenticação via JWT validada pelo Convex
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) {
      throw new Error("Usuário não autenticado");
    }

    let user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();

    if (!user && identity.email) {
      // Tenta achar por email se não achar por token (auto-fix)
      const userByEmail = await ctx.db
        .query("users")
        .filter((q) => q.eq(q.field("email"), identity.email))
        .first();

      if (userByEmail) {
        console.log("[getUserContext] Auto-fixing user token for:", userByEmail.name);
        await ctx.db.patch(userByEmail._id, { tokenIdentifier: identity.tokenIdentifier });
        user = userByEmail;
      }
    }

    if (!user) {
      return null;
    }

    let organization = null;
    let member = null;

    if (user.organizationId) {
      organization = await ctx.db.get(user.organizationId);
      
      member = await ctx.db
        .query("members")
        .withIndex("by_organizationId", (q) => q.eq("organizationId", user.organizationId!))
        .filter((q) => q.eq(q.field("email"), user.email))
        .first();
    }

    let gtClient = await ctx.db
      .query("gt_clients")
      .filter((q) => q.eq(q.field("email"), user.email))
      .first();

    return {
      user,
      organization,
      member,
      gtClient,
    };
  },
});

// === Mutações de Agendamentos ===
export const createAppointment = mutation({
  args: {
    customerName: v.string(),
    service: v.string(),
    time: v.string(),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();
      
    if (!user || !user.organizationId) throw new Error("Usuário não vinculado a uma organização.");

    const appointmentId = await ctx.db.insert("appointments", {
      organizationId: user.organizationId,
      customerName: args.customerName,
      service: args.service,
      time: args.time,
      createdAt: Date.now(),
    });

    return appointmentId;
  },
});

export const getAppointments = query({
  args: {},
  handler: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();
      
    if (!user || !user.organizationId) {
      return []; // Retorna lista vazia se não tiver org
    }

    const appointments = await ctx.db
      .query("appointments")
      .withIndex("by_organizationId", (q) => q.eq("organizationId", user.organizationId!))
      .order("asc")
      .collect();

    return appointments;
  },
});

// === Mutações de Membros ===
export const createMember = mutation({
  args: {
    name: v.string(),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    role: v.string(),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();

    if (!user || !user.organizationId) {
      throw new Error("Usuário não pertence a nenhuma organização.");
    }

    const memberId = await ctx.db.insert("members", {
      organizationId: user.organizationId,
      name: args.name,
      email: args.email,
      phone: args.phone,
      role: args.role,
      createdAt: Date.now(),
    });

    return memberId;
  },
});

export const getMembers = query({
  args: {},
  handler: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();
      
    if (!user || !user.organizationId) {
      return []; 
    }

    const members = await ctx.db
      .query("members")
      .withIndex("by_organizationId", (q) => q.eq("organizationId", user.organizationId!))
      .order("desc")
      .collect();

    return members;
  },
});

// === Mutações de Serviços ===
export const createService = mutation({
  args: {
    name: v.string(),
    description: v.optional(v.string()),
    priceCents: v.number(),
    durationMinutes: v.optional(v.number()),
    active: v.boolean(),
    categoryId: v.optional(v.id("categories")),
    assignedBarbers: v.optional(v.array(v.id("members"))),
    photoUrl: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();

    if (!user || !user.organizationId) {
      throw new Error("Usuário não pertence a nenhuma organização.");
    }

    const serviceId = await ctx.db.insert("services", {
      organizationId: user.organizationId,
      name: args.name,
      description: args.description,
      priceCents: args.priceCents,
      durationMinutes: args.durationMinutes,
      active: args.active,
      categoryId: args.categoryId,
      assignedBarbers: args.assignedBarbers,
      photoUrl: args.photoUrl,
      createdAt: Date.now(),
    });

    return serviceId;
  },
});

export const getServices = query({
  args: {},
  handler: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();
      
    if (!user || !user.organizationId) {
      return []; 
    }

    const services = await ctx.db
      .query("services")
      .withIndex("by_organizationId", (q) => q.eq("organizationId", user.organizationId!))
      .order("desc")
      .collect();

    return services;
  },
});

// === Mutações de Transações Financeiras ===
export const createTransaction = mutation({
  args: {
    title: v.string(),
    type: v.union(v.literal("income"), v.literal("expense")),
    amountCents: v.number(),
    date: v.number(),
    memberId: v.optional(v.id("members")),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();

    if (!user || !user.organizationId) {
      throw new Error("Usuário não pertence a nenhuma organização.");
    }

    const transactionId = await ctx.db.insert("transactions", {
      organizationId: user.organizationId,
      title: args.title,
      type: args.type,
      amountCents: args.amountCents,
      date: args.date,
      memberId: args.memberId,
      createdAt: Date.now(),
    });

    return transactionId;
  },
});

export const getTransactions = query({
  args: {},
  handler: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();
      
    if (!user || !user.organizationId) {
      return []; 
    }

    const transactions = await ctx.db
      .query("transactions")
      .withIndex("by_organizationId", (q) => q.eq("organizationId", user.organizationId!))
      .order("desc")
      .collect();

    return transactions;
  },
});

// === Token Gen ===
// Essa action contorna a limitação do FAPI no Flutter buscando o JWT via BAPI
export const getConvexToken = action({
  args: { sessionId: v.string() },
  handler: async (ctx, args) => {
    const clerkSecret = process.env.CLERK_SECRET_KEY;
    if (!clerkSecret) {
      throw new Error("CLERK_SECRET_KEY não está definida nas variáveis de ambiente do Convex.");
    }
    
    const res = await fetch(`https://api.clerk.com/v1/sessions/${args.sessionId}/tokens/convex`, {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${clerkSecret}`,
        "Content-Type": "application/json"
      }
    });
    
    if (!res.ok) {
      const errorText = await res.text();
      throw new Error(`Falha na BAPI do Clerk: ${res.status} - ${errorText}`);
    }
    
    const data = await res.json();
    return data.jwt as string;
  }
});

// === Mutações de Categorias ===
export const createCategory = mutation({
  args: {
    name: v.string(),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();

    if (!user || !user.organizationId) {
      throw new Error("Usuário não pertence a nenhuma organização.");
    }

    const categoryId = await ctx.db.insert("categories", {
      organizationId: user.organizationId,
      name: args.name,
    });

    return categoryId;
  },
});

export const getCategories = query({
  args: {},
  handler: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();
      
    if (!user || !user.organizationId) {
      return []; 
    }

    const categories = await ctx.db
      .query("categories")
      .withIndex("by_organizationId", (q) => q.eq("organizationId", user.organizationId!))
      .collect();

    return categories;
  },
});

// === Mutação de Despesa ===
export const createExpense = mutation({
  args: {
    title: v.string(),
    amountCents: v.number(),
    category: v.optional(v.string()),
    referenceMonth: v.optional(v.string()),
    paymentDate: v.optional(v.number()),
    observations: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Usuário não autenticado.");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();

    if (!user || !user.organizationId) {
      throw new Error("Usuário não pertence a nenhuma organização.");
    }

    const transactionId = await ctx.db.insert("transactions", {
      organizationId: user.organizationId,
      title: args.title,
      type: "expense",
      amountCents: args.amountCents,
      date: Date.now(), 
      category: args.category,
      referenceMonth: args.referenceMonth,
      paymentDate: args.paymentDate,
      observations: args.observations,
      createdAt: Date.now(),
    });

    return transactionId;
  },
});

// === Arquivos (Storage) ===
export const generateUploadUrl = mutation(async (ctx) => {
  return await ctx.storage.generateUploadUrl();
});

export const getImageUrl = query({
  args: { storageId: v.id("_storage") },
  handler: async (ctx, args) => {
    return await ctx.storage.getUrl(args.storageId);
  },
});
