import { v } from "convex/values";
import { mutation } from "./_generated/server";
import { hashPassword } from "./cryptoUtils";

export const createSystemAdmin = mutation({
  args: {
    email: v.string(),
    password: v.string(),
    name: v.string(),
  },
  handler: async (ctx, args) => {
    // Faça a busca sem usar índices específicos para evitar quebras se o schema estiver ausente
    const allUsers = await ctx.db.query("users").collect();
    const existing = allUsers.find(u => u.email === args.email);
    if (existing) {
      return { success: false, message: "E-mail já cadastrado" };
    }

    const hashedPassword = await hashPassword(args.password);
    const userId = await ctx.db.insert("users", {
      name: args.name,
      email: args.email,
      password: hashedPassword,
      role: "admin",
      isVerified: true,
      createdAt: Date.now(),
    });

    return { success: true, userId };
  },
});
