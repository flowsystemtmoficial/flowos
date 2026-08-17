import { v } from "convex/values";









export const eventTypeValidator = v.union(
  v.literal("graduation"),
  v.literal("tournament"),
  v.literal("seminar"),
);

export const eventStatusValidator = v.union(
  v.literal("draft"),
  v.literal("published"),
  v.literal("cancelled"),
  v.literal("completed"),
);

export const eventVisibilityValidator = v.union(v.literal("internal"), v.literal("public"));

export const registrationStatusValidator = v.union(
  v.literal("pending"),
  v.literal("confirmed"),
  v.literal("cancelled"),
  v.literal("waitlist"),
  v.literal("checked_in"),
);