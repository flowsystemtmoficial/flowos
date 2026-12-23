import { fetchImobSite } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

/** Servido no domínio próprio do corretor (o proxy reescreve /robots.txt para cá). */
export async function GET(_req: Request, { params }: { params: Promise<{ slug: string }> }) {
  const data = await fetchImobSite((await params).slug);
  if (!data?.tenant.customDomain) return new Response("User-agent: *\nAllow: /\n");
  return new Response(`User-agent: *\nAllow: /\nSitemap: https://${data.tenant.customDomain}/sitemap.xml\n`);
}
