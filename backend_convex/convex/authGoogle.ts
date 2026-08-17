"use node";

import { v } from "convex/values";
import { OAuth2Client } from "google-auth-library";
import { action } from "./_generated/server";
import { internal } from "./_generated/api";
import { authSessionResponseValidator, type AuthSessionResponse } from "./lib/authHelpers";

function getGoogleClientIds(): string[] {
  const raw = process.env.GOOGLE_CLIENT_IDS;
  if (!raw?.trim()) {
    throw new Error("GOOGLE_CLIENT_IDS não configurado no ambiente Convex.");
  }
  return raw
    .split(",")
    .map((id) => id.trim())
    .filter(Boolean);
}

async function verifyGoogleIdToken(idToken: string) {
  const clientIds = getGoogleClientIds();
  const client = new OAuth2Client();
  let lastError: Error | undefined;

  for (const audience of clientIds) {
    try {
      const ticket = await client.verifyIdToken({ idToken, audience });
      const payload = ticket.getPayload();
      if (!payload?.email || !payload.sub) {
        throw new Error("Token Google sem e-mail ou identificador.");
      }
      return {
        email: payload.email.toLowerCase().trim(),
        googleSub: payload.sub,
        name: payload.name,
      };
    } catch (error) {
      lastError = error instanceof Error ? error : new Error(String(error));
    }
  }

  throw lastError ?? new Error("Falha na autenticação com Google. Tente novamente.");
}

export const loginWithGoogle = action({
  args: {
    idToken: v.string(),
    subdomain: v.optional(v.string()),
  },
  returns: authSessionResponseValidator,
  handler: async (ctx, args): Promise<AuthSessionResponse> => {
    const profile = await verifyGoogleIdToken(args.idToken);
    return await ctx.runMutation(internal.authGoogleMutations.createGoogleSession, {
      email: profile.email,
      googleSub: profile.googleSub,
      subdomain: args.subdomain,
    });
  },
});
