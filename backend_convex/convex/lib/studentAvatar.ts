import type { QueryCtx } from "../_generated/server";
import type { Doc } from "../_generated/dataModel";
import { resolveStorageRefUrl } from "./storageUrl";

/** Foto do membro: prioriza `imageStorageId` no registro, depois `users.avatarUrl`. */
export async function resolveMemberAvatarUrl(
  ctx: QueryCtx,
  member: Pick<Doc<"members">, "imageStorageId" | "userId">,
): Promise<string | undefined> {
  if (member.imageStorageId) {
    const url = await ctx.storage.getUrl(member.imageStorageId);
    if (url) return url;
  }

  if (member.userId) {
    const user = await ctx.db.get(member.userId);
    if (user?.avatarUrl) {
      return await resolveStorageRefUrl(ctx, user.avatarUrl);
    }
  }

  return undefined;
}

export async function enrichStudentWithAvatar(ctx: QueryCtx, student: Doc<"members">) {
  const avatarUrl = await resolveMemberAvatarUrl(ctx, student);
  return {
    ...student,
    avatarUrl,
  };
}
