import type { Id } from "../_generated/dataModel";
import type { QueryCtx } from "../_generated/server";
import { parseStorageRefId } from "./storageUrl";

function refMatchesStorageId(ref: string | undefined | null, storageId: string): boolean {
  if (!ref) return false;
  const parsed = parseStorageRefId(ref);
  return parsed === storageId || ref.trim() === storageId;
}

function arrayContainsStorageId(
  refs: Id<"_storage">[] | undefined,
  storageId: Id<"_storage">,
): boolean {
  return refs?.some((id) => id === storageId) ?? false;
}

/** Verifica se o arquivo pode ser exibido sem autenticação (landing, loja pública, etc.). */
export async function isPublicStorageRef(
  ctx: QueryCtx,
  storageId: Id<"_storage">,
): Promise<boolean> {
  const cts = await ctx.db.query("cts").collect();
  for (const ct of cts) {
    if (refMatchesStorageId(ct.logoUrl, storageId) || refMatchesStorageId(ct.logo, storageId)) {
      return true;
    }
    if (ct.landingPage?.hero?.backgroundImageId === storageId) return true;
    if (ct.defaultSponsors?.some((s) => s.storageId === storageId)) return true;
  }

  const activeProducts = await ctx.db
    .query("storeProducts")
    .filter((q) => q.neq(q.field("active"), false))
    .collect();
  for (const product of activeProducts) {
    if (
      product.imageStorageId === storageId ||
      arrayContainsStorageId(product.imageStorageIds, storageId)
    ) {
      return true;
    }
  }

  const publicMembers = await ctx.db
    .query("members")
    .filter((q) => q.eq(q.field("showOnLanding"), true))
    .collect();
  for (const member of publicMembers) {
    if (member.imageStorageId === storageId) return true;
  }

  const publicSponsors = await ctx.db
    .query("sponsors")
    .filter((q) => q.eq(q.field("showOnSite"), true))
    .collect();
  for (const sponsor of publicSponsors) {
    if (sponsor.logoStorageId === storageId) return true;
  }

  return false;
}

export async function canAccessStorage(
  ctx: QueryCtx,
  storageId: Id<"_storage">,
  options: {
    hasValidSession: boolean;
    isSuperAdmin: boolean;
  },
): Promise<boolean> {
  if (options.isSuperAdmin || options.hasValidSession) {
    return true;
  }
  return isPublicStorageRef(ctx, storageId);
}
