import type { QueryCtx } from "./_generated/server";
import type { Id } from "./_generated/dataModel";
import { hasMemberRole } from "./lib/memberTypes";

type StorageCtx = {
  storage: { getUrl: (id: Id<"_storage">) => Promise<string | null> };
  db: QueryCtx["db"];
};

export type LandingTeacher = {
  name: string;
  specialty: string;
  bio: string;
  image?: string;
  instagram?: string;
};

export async function buildLandingTeachers(
  ctx: StorageCtx,
  ctId: Id<"cts">,
): Promise<LandingTeacher[]> {
  const members = await ctx.db
    .query("members")
    .withIndex("by_ct_instructor_status", (q) =>
      q.eq("ctId", ctId).eq("instructorStatus", "active"),
    )
    .collect();

  const visible = members
    .filter((m) => hasMemberRole(m.roles, "instructor") && m.showOnLanding === true)
    .sort((a, b) => (a.landingOrder ?? a.createdAt) - (b.landingOrder ?? b.createdAt));

  return Promise.all(
    visible.map(async (instructor) => {
      let image: string | undefined;
      if (instructor.imageStorageId) {
        const url = await ctx.storage.getUrl(instructor.imageStorageId);
        if (url) image = url;
      }
      return {
        name: instructor.name,
        specialty: instructor.specialty?.trim() || "Instrutor",
        bio: instructor.bio?.trim() || "",
        image,
        instagram: instructor.instagram?.trim() || undefined,
      };
    }),
  );
}
