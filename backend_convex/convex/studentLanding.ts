import { v } from "convex/values";
import { query } from "./_generated/server";
import type { QueryCtx } from "./_generated/server";
import type { Doc, Id } from "./_generated/dataModel";
import { compareStudentsByNewestFirst } from "./studentListEnrichment";
import { resolveStorageRefUrl } from "./lib/storageUrl";

type StorageCtx = {
  storage: { getUrl: (id: Id<"_storage">) => Promise<string | null> };
  db: QueryCtx["db"];
};

export type LandingStudentPhoto = {
  avatarUrl: string;
};

const landingStudentPhotoValidator = v.object({
  avatarUrl: v.string(),
});

async function resolveAvatarUrl(
  ctx: StorageCtx,
  user: Doc<"users"> | null,
): Promise<string | undefined> {
  if (!user?.avatarUrl) return undefined;
  return await resolveStorageRefUrl(ctx, user.avatarUrl);
}

export async function buildLandingStudentPhotos(
  ctx: StorageCtx,
  ctId: Id<"cts">,
): Promise<LandingStudentPhoto[]> {
  const students = await ctx.db
    .query("members")
    .withIndex("by_ct_student_status", (q) => q.eq("ctId", ctId).eq("studentStatus", "active"))
    .collect();

  const withUser = students
    .filter((s) => s.userId !== undefined)
    .sort(compareStudentsByNewestFirst);

  const userIds = [
    ...new Set(withUser.map((s) => s.userId).filter((id): id is Id<"users"> => id !== undefined)),
  ];

  const userById = new Map<Id<"users">, Doc<"users"> | null>();
  await Promise.all(
    userIds.map(async (userId) => {
      userById.set(userId, await ctx.db.get(userId));
    }),
  );

  const photos: LandingStudentPhoto[] = [];

  for (const student of withUser) {
    if (!student.userId) continue;
    const user = userById.get(student.userId) ?? null;
    const avatarUrl = await resolveAvatarUrl(ctx, user);
    if (avatarUrl) {
      photos.push({ avatarUrl });
    }
  }

  return photos;
}

export const listWithPhotosPublic = query({
  args: { ctId: v.id("cts") },
  returns: v.array(landingStudentPhotoValidator),
  handler: async (ctx, args) => {
    return await buildLandingStudentPhotos(ctx, args.ctId);
  },
});
