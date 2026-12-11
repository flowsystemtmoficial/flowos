import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { BioSiteClient, BioSiteData } from "@/components/bioflow/BioSiteClient";

const API_URL =
  process.env.FLOWOS_API_URL ||
  process.env.NEXT_PUBLIC_FLOWOS_API_URL ||
  "https://api.fgaos.com.br";

export const dynamic = "force-dynamic";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ slug: string }>;
}): Promise<Metadata> {
  const { slug } = await params;
  try {
    const res = await fetch(`${API_URL}/api/bioflow/public/site/${encodeURIComponent(slug)}`, {
      cache: "no-store",
    });
    if (res.ok) {
      const { site } = await res.json();
      if (site) {
        const avatar =
          typeof site.avatar_url === "string" && site.avatar_url.trim()
            ? site.avatar_url.trim()
            : undefined;
        return {
          title: `${site.title} · BioFlow`,
          description: site.bio || site.subtitle || `BioSite de ${site.title}`,
          ...(avatar
            ? {
                icons: {
                  icon: [{ url: avatar }],
                  shortcut: [avatar],
                  apple: [{ url: avatar }],
                },
              }
            : {}),
        };
      }
    }
  } catch {
    // ignore
  }
  return { title: "BioSite · BioFlow" };
}

export default async function PublicBioSitePage({
  params,
  searchParams,
}: {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ tag?: string; source?: string; utm_source?: string; ref?: string }>;
}) {
  const { slug } = await params;
  const { tag, source, utm_source, ref } = await searchParams;
  const tagParam = tag ? `&tag=${encodeURIComponent(tag)}` : "";
  const rawSource = source || utm_source || ref;
  const sourceParam = rawSource ? `&source=${encodeURIComponent(rawSource)}` : "";

  let site: BioSiteData | null = null;
  try {
    const res = await fetch(
      `${API_URL}/api/bioflow/public/site/${encodeURIComponent(slug)}?track=1${tagParam}${sourceParam}`,
      { cache: "no-store" }
    );
    if (res.ok) {
      const json = await res.json();
      site = json.site || null;
    }
  } catch {
    site = null;
  }

  if (!site) {
    notFound();
  }

  const jsonLd = buildJsonLd(site);

  return (
    <>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }}
      />
      <BioSiteClient site={site} tagCode={tag} apiUrl={API_URL} />
    </>
  );
}

const SCHEMA_DAY_MAP: Array<[RegExp, string]> = [
  [/seg/i, "Monday"],
  [/ter/i, "Tuesday"],
  [/qua/i, "Wednesday"],
  [/qui/i, "Thursday"],
  [/sex/i, "Friday"],
  [/s[aá]b/i, "Saturday"],
  [/dom/i, "Sunday"],
];

function buildJsonLd(site: BioSiteData) {
  const tj = site.theme_json || {};
  const blocks = site.blocks_json || [];
  const waRaw =
    tj.floatingWhatsapp?.replace(/\D/g, "") ||
    blocks.find((b) => b.type === "whatsapp" && b.enabled !== false)?.value?.replace(/\D/g, "") ||
    "";
  const telephone = waRaw ? `+${waRaw.startsWith("55") ? waRaw : `55${waRaw}`}` : undefined;

  const igBlock = blocks.find((b) => b.type === "instagram" && b.enabled !== false);
  const igUrl =
    tj.ctaSecondaryUrl?.includes("instagram.com")
      ? tj.ctaSecondaryUrl
      : igBlock?.url ||
        (igBlock?.value ? `https://instagram.com/${igBlock.value.replace(/^@/, "")}` : undefined);

  const openingHoursSpecification = (tj.hoursRows || [])
    .map((row) => {
      const dayMatch = SCHEMA_DAY_MAP.find(([re]) => re.test(row.day));
      if (!dayMatch || /fechad/i.test(row.time)) return null;
      const times = row.time.match(/\d{1,2}[:h]\d{2}/g);
      if (!times || times.length < 2) return null;
      const norm = (t: string) => {
        const [h, m] = t.replace("h", ":").split(":");
        return `${h.padStart(2, "0")}:${m}`;
      };
      return {
        "@type": "OpeningHoursSpecification",
        dayOfWeek: dayMatch[1],
        opens: norm(times[0]),
        closes: norm(times[1]),
      };
    })
    .filter(Boolean);

  return {
    "@context": "https://schema.org",
    "@type": site.template === "barbearia" ? "HairSalon" : "LocalBusiness",
    name: site.title,
    description: site.bio || site.subtitle || undefined,
    url: `https://sites.fgaos.com.br/bio/${site.slug}`,
    image: site.avatar_url || undefined,
    telephone,
    address: tj.mapAddress
      ? {
          "@type": "PostalAddress",
          streetAddress: tj.mapAddress,
          addressCountry: "BR",
        }
      : undefined,
    openingHoursSpecification:
      openingHoursSpecification.length > 0 ? openingHoursSpecification : undefined,
    sameAs: igUrl ? [igUrl] : undefined,
  };
}
