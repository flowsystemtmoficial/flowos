import type { Doc, Id } from "../_generated/dataModel";
import type { QueryCtx } from "../_generated/server";
import { countActiveStudents, enrichHeroStats, heroStatsNeedActiveCount } from "./landingStats";

/** CT público/minimal — sem tokens, landing completa nem sponsors. */
export async function buildCtByDomainMinimal(ctx: QueryCtx, ct: Doc<"cts">) {
  const logo = await resolveStoredImageUrl(ctx, ct.logo);
  const logoUrl = await resolveStoredImageUrl(ctx, ct.logoUrl);

  let heroBackgroundImage: string | undefined;
  const hero = ct.landingPage?.hero;
  if (hero?.backgroundImageId) {
    heroBackgroundImage =
      (await ctx.storage.getUrl(hero.backgroundImageId)) || hero.backgroundImage;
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
    address: ct.address,
    ctCode: ct.ctCode,
    customDomain: ct.customDomain,
    customDomainStatus: ct.customDomainStatus,
    eventsEnabled: ct.eventsEnabled !== false,
    storeEnabled: !!ct.storeEnabled,
    siteEnabled: !!ct.siteEnabled,
    sponsorsEnabled: ct.sponsorsEnabled !== false,
    facialAttendanceEnabled: !!ct.facialAttendanceEnabled,
    brandedLauncher: !!ct.brandedLauncher,
    launcherDisplayName: ct.launcherDisplayName,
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

/** Resumo admin (CtProvider): sem landingPage, tokens ou sponsors resolvidos. */
export async function buildMyCTSummary(
  ctx: QueryCtx,
  ct: Doc<"cts">,
  ownerEmail: string | undefined,
) {
  let logo = ct.logo;
  let logoUrl = ct.logoUrl;
  logo = await resolveStoredImageUrl(ctx, logo);
  logoUrl = await resolveStoredImageUrl(ctx, logoUrl);

  return {
    _id: ct._id,
    name: ct.name,
    ownerName: ct.ownerName,
    phone: ct.phone,
    subdomain: ct.subdomain,
    customDomain: ct.customDomain,
    customDomainStatus: ct.customDomainStatus,
    customDomainPaymentStatus: ct.customDomainPaymentStatus,
    customDomainPaymentId: ct.customDomainPaymentId,
    customDomainPaidAt: ct.customDomainPaidAt,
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
    status: ct.status,
    modalities: ct.modalities,
    customTargetAudiences: ct.customTargetAudiences,
    pilotEnabled: ct.pilotEnabled,
    pilotStartedAt: ct.pilotStartedAt,
    pilotDurationDays: ct.pilotDurationDays,
    pilotEndsAt: ct.pilotEndsAt,
    facialAttendanceEnabled: ct.facialAttendanceEnabled,
    eventsEnabled: ct.eventsEnabled !== false,
    storeEnabled: !!ct.storeEnabled,
    siteEnabled: !!ct.siteEnabled,
    sponsorsEnabled: ct.sponsorsEnabled !== false,
    couponsEnabled: ct.couponsEnabled !== false,
    brandedLauncher: !!ct.brandedLauncher,
    launcherDisplayName: ct.launcherDisplayName,
    facialPublicRegistrationEnabled: ct.facialPublicRegistrationEnabled,
    ctCode: ct.ctCode,
    locationConfigured: ct.locationConfigured,
    googlePlaceId: ct.googlePlaceId,
    googleMapsUrl: ct.googleMapsUrl,
    googleBusinessName: ct.googleBusinessName,
    defaultSponsors: ct.defaultSponsors,
    ownerEmail,
  };
}

/** Landing + sponsors resolvidos (páginas de editor/perfil). */
export async function buildMyCTLandingPage(ctx: QueryCtx, ct: Doc<"cts">) {
  const needsCount = heroStatsNeedActiveCount(ct.landingPage?.hero?.stats);
  const activeCount = needsCount ? await countActiveStudents(ctx, ct._id) : 0;

  let landingPage = ct.landingPage;

  if (landingPage?.hero) {
    const hero = landingPage.hero;
    let backgroundImage = hero.backgroundImage;

    if (hero.backgroundImageId) {
      backgroundImage = (await ctx.storage.getUrl(hero.backgroundImageId)) || hero.backgroundImage;
    } else if (hero.backgroundImage && !hero.backgroundImage.startsWith("http")) {
      backgroundImage =
        (await resolveStoredImageUrl(ctx, hero.backgroundImage)) || hero.backgroundImage;
    }

    landingPage = {
      ...landingPage,
      hero: {
        ...hero,
        backgroundImage,
        stats: enrichHeroStats(hero.stats, {
          activeCount,
          foundedYear: ct.foundedYear,
        }),
      },
    };
  } else if (landingPage) {
    landingPage = { ...landingPage };
  }

  const defaultSponsorsResolved = ct.defaultSponsors
    ? await Promise.all(
        ct.defaultSponsors.map(async (s) => ({
          name: s.name,
          storageId: s.storageId,
          url: await ctx.storage.getUrl(s.storageId),
        })),
      )
    : [];

  return { landingPage, defaultSponsorsResolved };
}
