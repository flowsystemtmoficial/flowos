import { customMutation, customQuery } from "convex-helpers/server/customFunctions";
import { v } from "convex/values";
import type { Doc, Id } from "../_generated/dataModel";
import { mutation, query } from "../_generated/server";
import { getAuthAdminCTId, getAuthCTId, getUserId } from "../utils";

export type AgencyQueryCtx = {
  user: Doc<"users">;
  agencyId: Id<"cts">;
};

export type AgencyAdminMutationCtx = AgencyQueryCtx;

export const agencyQuery = customQuery(query, {
  args: { token: v.string() },
  input: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const agencyId = await getAuthCTId(ctx, args.token);
    const { token: _token, ...rest } = args;
    return {
      ctx: { ...ctx, user, agencyId },
      args: rest,
    };
  },
});

export const agencyAdminMutation = customMutation(mutation, {
  args: { token: v.string() },
  input: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const agencyId = await getAuthAdminCTId(ctx, args.token);
    const { token: _token, ...rest } = args;
    return {
      ctx: { ...ctx, user, agencyId },
      args: rest,
    };
  },
});
