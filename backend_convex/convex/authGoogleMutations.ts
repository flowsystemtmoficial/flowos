import { v } from "convex/values";
import { internalMutation } from "./_generated/server";
import type { Doc } from "./_generated/dataModel";
import {
  assertUserCanLogin,
  authSessionResponseValidator,
  createAuthSession,
  findUserByEmail,
} from "./lib/authHelpers";

export const createGoogleSession = internalMutation({
  args: {
    email: v.string(),
    googleSub: v.string(),
    subdomain: v.optional(v.string()),
  },
  returns: authSessionResponseValidator,
  handler: async (ctx, args) => {
    const user = await findUserByEmail(ctx, args.email, args.subdomain);

    if (!user) {
      throw new Error(
        "Não encontramos uma conta com este e-mail. Faça seu cadastro pela academia.",
      );
    }

    if (user.googleId && user.googleId !== args.googleSub) {
      throw new Error("Este e-mail já está vinculado a outra conta Google.");
    }

    await assertUserCanLogin(ctx, user);

    const updates: {
      googleId?: string;
      isVerified?: boolean;
      failedLoginAttempts: number;
      lockUntil?: undefined;
      mustChangePassword?: undefined;
    } = {
      failedLoginAttempts: 0,
      lockUntil: undefined,
    };

    if (!user.googleId) {
      updates.googleId = args.googleSub;
    }
    if (!user.isVerified) {
      updates.isVerified = true;
    }
    if (user.mustChangePassword) {
      updates.mustChangePassword = undefined;
    }

    await ctx.db.patch(user._id, updates);

    const refreshedUser = (await ctx.db.get(user._id)) as Doc<"users"> | null;
    if (!refreshedUser) {
      throw new Error("Usuário não encontrado.");
    }

    return await createAuthSession(ctx, refreshedUser);
  },
});
