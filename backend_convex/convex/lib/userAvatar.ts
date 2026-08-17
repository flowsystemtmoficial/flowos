import type { QueryCtx } from "../_generated/server";
import type { Doc } from "../_generated/dataModel";
import { resolveStorageRefUrl } from "./storageUrl";

export async function resolveUserAvatarUrl(
  ctx: QueryCtx,
  user: Pick<Doc<"users">, "avatarUrl">,
): Promise<string | undefined> {
  if (!user.avatarUrl) return undefined;
  return await resolveStorageRefUrl(ctx, user.avatarUrl);
}
