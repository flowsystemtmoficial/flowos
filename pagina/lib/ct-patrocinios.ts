import { fitflowQuery } from "@/lib/fitflow-api";
import { categoriesToDisplaySessions, type ClassSession } from "@/lib/ct-schedule";

export interface TvSponsor {
  _id: string;
  name: string;
  logoUrl?: string | null;
  tvLogoUrl?: string | null;
  website?: string | null;
}

export interface TvCategory {
  _id: string;
  name: string;
  schedule?: string | null;
  time?: string | null;
  startTime?: string | null;
  endTime?: string | null;
  days?: number[] | null;
  teacher?: string | null;
  instructorPhotoUrl?: string | null;
  iconType?: string | null;
  modalities?: string[] | null;
}

export interface CtTvProfile {
  _id: string;
  name: string;
  subdomain?: string | null;
  logoUrl?: string | null;
  instagram?: string | null;
  primaryColor?: string | null;
  secondaryColor?: string | null;
  modalities?: string[] | null;
  address?: string | null;
}

export interface CtPatrociniosPayload {
  ct: CtTvProfile;
  sponsors: TvSponsor[];
  displaySessions: ClassSession[];
  scheduleLabel: string;
}

export const DEFAULT_CT_PATROCINIOS_SLUG =
  process.env.CT_PATROCINIOS_SLUG?.trim() || "ctjhowntopteam";

const MEDIA_HOST_RE = /^https?:\/\/167\.172\.136\.42/i;

export function normalizeMediaUrl(url?: string | null): string | null {
  if (!url?.trim()) return null;
  const trimmed = url.trim();
  if (MEDIA_HOST_RE.test(trimmed)) {
    return trimmed.replace(MEDIA_HOST_RE, "https://api.fgaos.com.br");
  }
  return trimmed;
}

export function sponsorImageUrl(sponsor: TvSponsor): string | null {
  return normalizeMediaUrl(sponsor.tvLogoUrl || sponsor.logoUrl || null);
}

export function ctLogoUrl(ct?: CtTvProfile | null): string | null {
  return normalizeMediaUrl(ct?.logoUrl ?? null);
}

export function instagramUrl(handle?: string | null): string | null {
  if (!handle?.trim()) return null;
  const value = handle.trim();
  if (value.startsWith("http://") || value.startsWith("https://")) return value;
  const user = value.replace(/^@/, "");
  return `https://instagram.com/${user}`;
}

export function formatInstagramHandle(handle?: string | null): string | null {
  if (!handle?.trim()) return null;
  const value = handle.trim();
  if (value.startsWith("http://") || value.startsWith("https://")) {
    const match = value.match(/instagram\.com\/([^/?#]+)/i);
    return match?.[1] ? `@${match[1]}` : null;
  }
  return value.startsWith("@") ? value : `@${value}`;
}

export function resolveCtInstagram(
  handle?: string | null,
  slug = DEFAULT_CT_PATROCINIOS_SLUG,
): string | null {
  if (handle?.trim()) return handle.trim();
  const fromEnv = process.env.CT_PATROCINIOS_INSTAGRAM?.trim();
  if (fromEnv) return fromEnv;
  const normalized = slug.trim().toLowerCase();
  if (normalized.startsWith("ct") && normalized.length > 2) {
    return normalized.slice(2);
  }
  return null;
}

export async function fetchCtPatrocinios(slug = DEFAULT_CT_PATROCINIOS_SLUG): Promise<CtPatrociniosPayload> {
  const ct = await fitflowQuery<CtTvProfile | null>("unidades:getCtBySlug", { slug });
  if (!ct?._id) {
    throw new Error(`CT não encontrado para o slug "${slug}".`);
  }

  try {
    const publicCt = await fitflowQuery<CtTvProfile | null>("cts:getPublicById", { ctId: ct._id });
    if (publicCt) {
      ct.logoUrl = ct.logoUrl || publicCt.logoUrl;
      ct.instagram = ct.instagram || publicCt.instagram;
      ct.primaryColor = ct.primaryColor || publicCt.primaryColor;
      ct.secondaryColor = ct.secondaryColor || publicCt.secondaryColor;
    }
  } catch {
    // endpoint pode não existir em versões antigas da API
  }

  const [sponsors, categories] = await Promise.all([
    fitflowQuery<TvSponsor[]>("sponsors:listForTv", { ctId: ct._id }),
    fitflowQuery<TvCategory[]>("categories:listActivePublic", { ctId: ct._id }),
  ]);

  const normalizedCategories = (categories ?? []).map((category) => ({
    ...category,
    instructorPhotoUrl: normalizeMediaUrl(category.instructorPhotoUrl),
  }));

  const { sessions: displaySessions, periodLabel: scheduleLabel } =
    categoriesToDisplaySessions(normalizedCategories);
  const instagramHandle = resolveCtInstagram(ct.instagram, slug);

  return {
    ct: {
      ...ct,
      logoUrl: normalizeMediaUrl(ct.logoUrl),
      instagram: instagramHandle,
    },
    sponsors: (sponsors ?? []).map((s) => ({
      ...s,
      logoUrl: normalizeMediaUrl(s.logoUrl),
      tvLogoUrl: normalizeMediaUrl(s.tvLogoUrl),
    })),
    displaySessions,
    scheduleLabel,
  };
}
