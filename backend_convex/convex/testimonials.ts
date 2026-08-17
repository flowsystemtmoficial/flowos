import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { getUserId, validateCTAccess, assertSiteEnabled, isSiteEnabled } from "./utils";
import { Id } from "./_generated/dataModel";
import { resolveUserAvatarUrl } from "./lib/userAvatar";

export const create = mutation({
  args: {
    token: v.string(),
    title: v.optional(v.string()),
    text: v.string(),
    rating: v.number(),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);

    // Validar limites
    if (args.title && args.title.length > 100) {
      throw new Error("O título não pode exceder 100 caracteres.");
    }
    if (args.text.length < 10) {
      throw new Error("O depoimento deve ter pelo menos 10 caracteres.");
    }
    if (args.text.length > 500) {
      throw new Error("O depoimento não pode exceder 500 caracteres.");
    }
    if (args.rating < 1 || args.rating > 5) {
      throw new Error("A avaliação deve ser entre 1 e 5 estrelas.");
    }

    // Buscar o registro de estudante deste usuário
    const student = await ctx.db
      .query("members")
      .withIndex("by_ct_student_status", (q) => q.eq("ctId", user.ctId!))
      .filter((q) => q.eq(q.field("userId"), user._id))
      .first();

    if (!student) {
      throw new Error("Apenas alunos matriculados podem enviar depoimentos.");
    }

    // Verificar se o aluno já possui um depoimento (limitando a um por aluno para evitar spam)
    const existing = await ctx.db
      .query("studentTestimonials")
      .withIndex("by_student", (q) => q.eq("studentId", student._id))
      .first();

    if (existing) {
      throw new Error("Você já enviou um depoimento. Você pode editá-lo se desejar.");
    }

    const testimonialId = await ctx.db.insert("studentTestimonials", {
      ctId: user.ctId!,
      studentId: student._id,
      userId: user._id,
      title: args.title,
      text: args.text,
      rating: args.rating,
      status: "pending",
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    return testimonialId;
  },
});

export const update = mutation({
  args: {
    token: v.string(),
    id: v.id("studentTestimonials"),
    title: v.optional(v.string()),
    text: v.string(),
    rating: v.number(),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const testimonial = await ctx.db.get(args.id);

    if (!testimonial || testimonial.userId !== user._id) {
      throw new Error("Depoimento não encontrado ou você não tem permissão para editá-lo.");
    }

    // Validar limites
    if (args.title && args.title.length > 100) {
      throw new Error("O título não pode exceder 100 caracteres.");
    }
    if (args.text.length < 10) {
      throw new Error("O depoimento deve ter pelo menos 10 caracteres.");
    }
    if (args.text.length > 500) {
      throw new Error("O depoimento não pode exceder 500 caracteres.");
    }
    if (args.rating < 1 || args.rating > 5) {
      throw new Error("A avaliação deve ser entre 1 e 5 estrelas.");
    }

    await ctx.db.patch(args.id, {
      title: args.title,
      text: args.text,
      rating: args.rating,
      status: "pending", // Volta para pendente ao editar
      updatedAt: Date.now(),
    });

    return args.id;
  },
});

export const remove = mutation({
  args: {
    token: v.string(),
    id: v.id("studentTestimonials"),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const testimonial = await ctx.db.get(args.id);

    if (!testimonial || testimonial.userId !== user._id) {
      throw new Error("Depoimento não encontrado ou você não tem permissão para excluí-lo.");
    }

    await ctx.db.delete(args.id);
    return true;
  },
});

export const getByStudent = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return null;
    const user = await getUserId(ctx, args.token);

    return await ctx.db
      .query("studentTestimonials")
      .filter((q) => q.eq(q.field("userId"), user._id))
      .first();
  },
});

export const listApprovedByCT = query({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => {
    const testimonials = await ctx.db
      .query("studentTestimonials")
      .withIndex("by_ct_status", (q) => q.eq("ctId", args.ctId).eq("status", "approved"))
      .collect();

    // Adicionar informações do aluno (nome e avatar)
    return await Promise.all(
      testimonials.map(async (t) => {
        const student = await ctx.db.get(t.studentId);
        const user = await ctx.db.get(t.userId);
        const studentAvatar = user ? await resolveUserAvatarUrl(ctx, user) : undefined;
        return {
          ...t,
          studentName: student?.name || "Aluno",
          studentRole: "Aluno", // Pode ser dinâmico no futuro
          studentAvatar,
        };
      }),
    );
  },
});

// Admin functions
export const listByCT = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    if (!(await isSiteEnabled(ctx, ctId))) {
      return [];
    }

    const testimonials = await ctx.db
      .query("studentTestimonials")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .order("desc")
      .collect();

    return await Promise.all(
      testimonials.map(async (t) => {
        const student = await ctx.db.get(t.studentId);
        return {
          ...t,
          studentName: student?.name || "Aluno",
        };
      }),
    );
  },
});

export const updateStatus = mutation({
  args: {
    token: v.string(),
    id: v.id("studentTestimonials"),
    status: v.union(v.literal("approved"), v.literal("rejected")),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    await assertSiteEnabled(ctx, ctId);
    const testimonial = await ctx.db.get(args.id);

    if (!testimonial || testimonial.ctId !== ctId) {
      throw new Error("Depoimento não encontrado ou não autorizado.");
    }

    await ctx.db.patch(args.id, {
      status: args.status,
      updatedAt: Date.now(),
    });

    return true;
  },
});
