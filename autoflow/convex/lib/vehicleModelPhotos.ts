import type { Id } from "../_generated/dataModel";
import type { MutationCtx, QueryCtx } from "../_generated/server";

type FipeModelKey = {
  vehicleType: "moto" | "carro";
  fipeBrandCode: string;
  fipeModelCode: string;
};

export async function findModelPhotoByFipe(
  ctx: QueryCtx,
  key: FipeModelKey,
) {
  return await ctx.db
    .query("vehicleModelPhotos")
    .withIndex("by_fipe_model", (q) =>
      q
        .eq("vehicleType", key.vehicleType)
        .eq("fipeBrandCode", key.fipeBrandCode)
        .eq("fipeModelCode", key.fipeModelCode),
    )
    .unique();
}

export async function upsertModelPhoto(
  ctx: MutationCtx,
  args: FipeModelKey & {
    displayName: string;
    photoStorageId: Id<"_storage">;
    uploadedByAgencyId: Id<"cts">;
  },
) {
  const existing = await findModelPhotoByFipe(ctx, args);
  const now = Date.now();

  if (existing) {
    await ctx.db.patch(existing._id, {
      displayName: args.displayName,
      photoStorageId: args.photoStorageId,
      uploadedByAgencyId: args.uploadedByAgencyId,
      updatedAt: now,
    });
    return existing._id;
  }

  return await ctx.db.insert("vehicleModelPhotos", {
    vehicleType: args.vehicleType,
    fipeBrandCode: args.fipeBrandCode,
    fipeModelCode: args.fipeModelCode,
    displayName: args.displayName,
    photoStorageId: args.photoStorageId,
    uploadedByAgencyId: args.uploadedByAgencyId,
    createdAt: now,
    updatedAt: now,
  });
}
