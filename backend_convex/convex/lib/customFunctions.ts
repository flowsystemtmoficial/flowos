import { customMutation, customQuery } from "convex-helpers/server/customFunctions";
import { v } from "convex/values";
import { mutation, query } from "../_generated/server";
import { getAuthAdminCTId, getUserId } from "../utils";
import type { Id } from "../_generated/dataModel";

/** Query autenticada — exige token de sessão válido. */
export const authedQuery = customQuery(query, {
  args: { token: v.string() },
  input: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    return { ctx: { ...ctx, user }, args };
  },
});

/** Mutation autenticada — exige token de sessão válido. */
export const authedMutation = customMutation(mutation, {
  args: { token: v.string() },
  input: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    return { ctx: { ...ctx, user }, args };
  },
});

/** Query admin do CT — valida token e retorna ctId. */
export const adminQuery = customQuery(query, {
  args: { token: v.string() },
  input: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    return { ctx: { ...ctx, ctId }, args: { ...args, ctId } };
  },
});

/** Mutation admin do CT — valida token e retorna ctId. */
export const adminMutation = customMutation(mutation, {
  args: { token: v.string() },
  input: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    return { ctx: { ...ctx, ctId }, args: { ...args, ctId } };
  },
});

export type AdminCtx = { ctId: Id<"cts"> };
