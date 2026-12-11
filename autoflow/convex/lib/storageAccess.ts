import type { Doc, Id } from "../_generated/dataModel";
import type { MutationCtx, QueryCtx } from "../_generated/server";

function collectCtStorageIds(ct: Doc<"cts">): Set<string> {
  const ids = new Set<string>();
  if (ct.logo) ids.add(ct.logo);
  if (ct.logoUrl && !ct.logoUrl.startsWith("http")) ids.add(ct.logoUrl);
  const banner = ct.dashboardBanner;
  if (banner?.backgroundImage && !banner.backgroundImage.startsWith("http")) {
    ids.add(banner.backgroundImage);
  }
  if (banner?.backgroundImageId) ids.add(banner.backgroundImageId);
  const lp = ct.landingPage;
  const hero = lp?.hero;
  if (hero?.backgroundImage && !hero.backgroundImage.startsWith("http")) {
    ids.add(hero.backgroundImage);
  }
  if (hero?.backgroundImageId) ids.add(hero.backgroundImageId);
  const aboutImage = lp?.about?.image;
  if (aboutImage && !aboutImage.startsWith("http")) ids.add(aboutImage);
  return ids;
}

export async function canAccessStorage(
  ctx: QueryCtx | MutationCtx,
  user: Doc<"users">,
  storageId: string,
): Promise<boolean> {
  if (user.avatarUrl === storageId) return true;

  if (!user.ctId) return false;

  const ct = await ctx.db.get(user.ctId);
  if (!ct) return false;

  if (collectCtStorageIds(ct).has(storageId)) return true;

  const vehicleWithPhoto = await ctx.db
    .query("vehicles")
    .withIndex("by_agency", (q) => q.eq("agencyId", user.ctId!))
    .filter((q) => q.eq(q.field("photoStorageId"), storageId as Id<"_storage">))
    .first();
  if (vehicleWithPhoto) return true;

  const installmentWithProof = await ctx.db
    .query("vehicleInstallments")
    .withIndex("by_agency", (q) => q.eq("agencyId", user.ctId!))
    .filter((q) =>
      q.eq(q.field("paymentProofStorageId"), storageId as Id<"_storage">),
    )
    .first();
  if (installmentWithProof) return true;

  const modelPhoto = await ctx.db
    .query("vehicleModelPhotos")
    .filter((q) =>
      q.and(
        q.eq(q.field("uploadedByAgencyId"), user.ctId!),
        q.eq(q.field("photoStorageId"), storageId as Id<"_storage">),
      ),
    )
    .first();
  return !!modelPhoto;
}
