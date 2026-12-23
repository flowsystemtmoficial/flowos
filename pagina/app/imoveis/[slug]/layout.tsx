import { headers } from "next/headers";
import { ImobTracking } from "@/components/imobgrowth/ImobTracking";
import { catalogBase, fetchImobSite } from "@/lib/imobgrowth";

export default async function ImobSiteLayout({
  children,
  params,
}: {
  children: React.ReactNode;
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;
  const data = await fetchImobSite(slug);
  const base = catalogBase(slug, (await headers()).get("x-imob-base"));
  return (
    <>
      {children}
      {data && <ImobTracking slug={data.tenant.slug} gaId={data.tenant.gaId} pixelId={data.tenant.pixelId} base={base} />}
    </>
  );
}
