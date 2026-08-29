import type { Metadata } from "next";
import CtPatrociniosClientPage from "./CtPatrociniosClientPage";
import { DESCRIPTION } from "@/components/ct-patrocinios/sponsors-data";
import { DEFAULT_CT_PATROCINIOS_SLUG, fetchCtPatrocinios } from "@/lib/ct-patrocinios";

interface PageProps {
  searchParams: Promise<{ slug?: string }>;
}

export async function generateMetadata({ searchParams }: PageProps): Promise<Metadata> {
  const params = await searchParams;
  const slug = params.slug?.trim() || DEFAULT_CT_PATROCINIOS_SLUG;

  try {
    const { ct } = await fetchCtPatrocinios(slug);
    const title = `${ct.name} — Patrocinadores`;
    return {
      title,
      description: DESCRIPTION,
      openGraph: { title, description: DESCRIPTION, type: "website" },
    };
  } catch {
    return {
      title: "CT — Patrocinadores",
      description: DESCRIPTION,
    };
  }
}

export default async function CtPatrociniosPage({ searchParams }: PageProps) {
  const params = await searchParams;
  const slug = params.slug?.trim() || DEFAULT_CT_PATROCINIOS_SLUG;
  return <CtPatrociniosClientPage slug={slug} />;
}
