import type { Doc, Id } from "../_generated/dataModel";
import type { QueryCtx } from "../_generated/server";
import {
  countActiveVehicles,
  enrichHeroStats,
  heroStatsNeedActiveCount,
} from "./landingStats";

/** CT público/minimal — sem tokens nem landing completa. */
export async function buildCtByDomainMinimal(
  ctx: QueryCtx,
  ct: Doc<"cts">,
) {
  const logo = await resolveStoredImageUrl(ctx, ct.logo);
  const logoUrl = await resolveStoredImageUrl(ctx, ct.logoUrl);

  let heroBackgroundImage: string | undefined;
  const hero = ct.landingPage?.hero;
  if (hero?.backgroundImageId) {
    heroBackgroundImage =
      (await ctx.storage.getUrl(hero.backgroundImageId)) ||
      hero.backgroundImage;
  } else if (hero?.backgroundImage && !hero.backgroundImage.startsWith("http")) {
    heroBackgroundImage = await resolveStoredImageUrl(ctx, hero.backgroundImage);
  } else {
    heroBackgroundImage = hero?.backgroundImage;
  }

  return {
    _id: ct._id,
    name: ct.name,
    description: ct.description,
    logo,
    logoUrl: logoUrl ?? logo ?? ct.logoUrl,
    primaryColor: ct.primaryColor,
    secondaryColor: ct.secondaryColor,
    subdomain: ct.subdomain,
    landingPage: heroBackgroundImage
      ? {
          hero: {
            backgroundImage: heroBackgroundImage,
            backgroundImageId: hero?.backgroundImageId,
          },
        }
      : undefined,
  };
}

export async function resolveStoredImageUrl(
  ctx: QueryCtx,
  value: string | undefined,
): Promise<string | undefined> {
  if (!value || value.startsWith("http") || value.startsWith("data:")) {
    return value;
  }
  try {
    return (await ctx.storage.getUrl(value as Id<"_storage">)) || value;
  } catch {
    return value;
  }
}

async function resolveDashboardBannerBackgroundUrl(
  ctx: QueryCtx,
  dashboardBanner: Doc<"cts">["dashboardBanner"],
): Promise<string | undefined> {
  if (!dashboardBanner) return undefined;

  const { backgroundImageId, backgroundImage } = dashboardBanner;

  if (backgroundImageId) {
    return (
      (await ctx.storage.getUrl(backgroundImageId)) ||
      backgroundImage ||
      undefined
    );
  }

  if (backgroundImage && !backgroundImage.startsWith("http")) {
    return (await resolveStoredImageUrl(ctx, backgroundImage)) || backgroundImage;
  }

  return backgroundImage;
}

/** Resumo admin (CtProvider): sem landingPage nem tokens resolvidos. */
export async function buildMyCTSummary(
  ctx: QueryCtx,
  ct: Doc<"cts">,
  ownerEmail: string | undefined,
) {
  let logo = ct.logo;
  let logoUrl = ct.logoUrl;
  logo = await resolveStoredImageUrl(ctx, logo);
  logoUrl = await resolveStoredImageUrl(ctx, logoUrl);

  const dashboardBannerBackgroundUrl = await resolveDashboardBannerBackgroundUrl(
    ctx,
    ct.dashboardBanner,
  );

  return {
    _id: ct._id,
    name: ct.name,
    ownerName: ct.ownerName,
    phone: ct.phone,
    subdomain: ct.subdomain,
    description: ct.description,
    logo,
    logoUrl,
    primaryColor: ct.primaryColor,
    secondaryColor: ct.secondaryColor,
    address: ct.address,
    email: ct.email,
    instagram: ct.instagram,
    facebook: ct.facebook,
    youtube: ct.youtube,
    foundedYear: ct.foundedYear,
    creci: ct.creci,
    creciState: ct.creciState,
    whatsapp: ct.whatsapp,
    status: ct.status,
    pilotEnabled: ct.pilotEnabled,
    pilotStartedAt: ct.pilotStartedAt,
    pilotDurationDays: ct.pilotDurationDays,
    pilotEndsAt: ct.pilotEndsAt,
    locationConfigured: ct.locationConfigured,
    googlePlaceId: ct.googlePlaceId,
    googleMapsUrl: ct.googleMapsUrl,
    googleBusinessName: ct.googleBusinessName,
    ownerEmail,
    dashboardBanner: ct.dashboardBanner,
    dashboardBannerBackgroundUrl,
  };
}

/** Landing resolvida (páginas de editor/perfil). */
export async function buildMyCTLandingPage(
  ctx: QueryCtx,
  ct: Doc<"cts">,
) {
  const needsCount = heroStatsNeedActiveCount(ct.landingPage?.hero?.stats);
  const activeCount = needsCount
    ? await countActiveVehicles(ctx, ct._id)
    : 0;

  const landingPage = ct.landingPage
    ? {
        ...ct.landingPage,
        hero: ct.landingPage.hero
          ? {
              ...ct.landingPage.hero,
              stats: enrichHeroStats(ct.landingPage.hero.stats, {
                activeCount,
                foundedYear: ct.foundedYear,
              }),
            }
          : ct.landingPage.hero,
      }
    : ct.landingPage;

  return { landingPage };
}
