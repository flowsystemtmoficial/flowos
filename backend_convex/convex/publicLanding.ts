import { v } from "convex/values";
import { query } from "./_generated/server";
import { buildPublicLandingBundle } from "./lib/publicLandingBundle";
import { isSiteEnabled } from "./utils";

const publicLandingStatsValidator = v.object({
  activeStudentCount: v.number(),
  visibleInstructorCount: v.number(),
  visibleSponsorCount: v.number(),
});

const emptyPublicLandingBundle = {
  categories: [],
  plans: [],
  testimonials: [],
  sponsors: [],
  studentsWithPhotos: [],
  stats: {
    activeStudentCount: 0,
    visibleInstructorCount: 0,
    visibleSponsorCount: 0,
  },
};

export const getPublicLandingBundle = query({
  args: { ctId: v.id("cts") },
  returns: v.object({
    categories: v.array(v.any()),
    plans: v.array(v.any()),
    testimonials: v.array(v.any()),
    sponsors: v.array(v.any()),
    studentsWithPhotos: v.array(v.object({ avatarUrl: v.string() })),
    stats: publicLandingStatsValidator,
  }),
  handler: async (ctx, args) => {
    const siteEnabled = await isSiteEnabled(ctx, args.ctId);
    if (!siteEnabled) {
      return emptyPublicLandingBundle;
    }
    return await buildPublicLandingBundle(ctx, args.ctId);
  },
});
