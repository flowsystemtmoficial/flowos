import { fitflowQuery } from "@/lib/fitflow-api";

export interface TvSponsor {
  _id: string;
  name: string;
  logoUrl?: string | null;
  tvLogoUrl?: string | null;
  website?: string | null;
}

export interface CtTvProfile {
  _id: string;
  name: string;
  subdomain?: string | null;
  logoUrl?: string | null;
  instagram?: string | null;
}

export interface CtPatrociniosPayload {
  ct: CtTvProfile;
  sponsors: TvSponsor[];
}

export const DEFAULT_CT_PATROCINIOS_SLUG =
  process.env.CT_PATROCINIOS_SLUG?.trim() || "ctjhowntopteam";

export function sponsorImageUrl(sponsor: TvSponsor): string | null {
  return sponsor.tvLogoUrl || sponsor.logoUrl || null;
}

export function instagramUrl(handle?: string | null): string | null {
  if (!handle?.trim()) return null;
  const value = handle.trim();
  if (value.startsWith("http://") || value.startsWith("https://")) return value;
  const user = value.replace(/^@/, "");
  return `https://instagram.com/${user}`;
}

export async function fetchCtPatrocinios(slug = DEFAULT_CT_PATROCINIOS_SLUG): Promise<CtPatrociniosPayload> {
  const ct = await fitflowQuery<CtTvProfile | null>("unidades:getCtBySlug", { slug });
  if (!ct?._id) {
    throw new Error(`CT não encontrado para o slug "${slug}".`);
  }

  const sponsors = await fitflowQuery<TvSponsor[]>("sponsors:listForTv", {
    ctId: ct._id,
  });

  return { ct, sponsors: sponsors ?? [] };
}
