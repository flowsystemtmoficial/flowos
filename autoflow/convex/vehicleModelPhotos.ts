import { v } from "convex/values";
import { query } from "./_generated/server";
import { findModelPhotoByFipe } from "./lib/vehicleModelPhotos";
import { getAuthCTId } from "./utils";
import { vehicleTypeValidator } from "./lib/vehicleValidators";

const catalogPhotoReturnValidator = v.union(
  v.object({
    photoStorageId: v.id("_storage"),
    displayName: v.string(),
  }),
  v.null(),
);

export const getByFipeModel = query({
  args: {
    token: v.string(),
    vehicleType: vehicleTypeValidator,
    fipeBrandCode: v.string(),
    fipeModelCode: v.string(),
  },
  returns: catalogPhotoReturnValidator,
  handler: async (ctx, args) => {
    await getAuthCTId(ctx, args.token);

    const entry = await findModelPhotoByFipe(ctx, {
      vehicleType: args.vehicleType,
      fipeBrandCode: args.fipeBrandCode,
      fipeModelCode: args.fipeModelCode,
    });

    if (!entry) {
      return null;
    }

    return {
      photoStorageId: entry.photoStorageId,
      displayName: entry.displayName,
    };
  },
});
