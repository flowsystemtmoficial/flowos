import { v } from "convex/values";

export const clientTypeValidator = v.union(
  v.literal("buyer"),
  v.literal("seller"),
  v.literal("tenant"),
  v.literal("landlord"),
);

export const pipelineStageValidator = v.union(
  v.literal("new"),
  v.literal("contacted"),
  v.literal("visiting"),
  v.literal("proposal"),
  v.literal("closed"),
  v.literal("lost"),
);

export const userRoleValidator = v.union(
  v.literal("admin"),
  v.literal("user"),
  v.literal("instructor"),
  v.literal("broker"),
  v.literal("client"),
);
