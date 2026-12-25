import { fetchImobPosts, fetchImobSite } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

const escape = (v: string) => v.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

export async function GET(_req: Request, { params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const data = await fetchImobSite(slug);
  if (!data) return new Response("Site não encontrado.", { status: 404 });
  const { tenant, properties } = data;
  const base = tenant.customDomain
    ? `https://${tenant.customDomain}`
    : `https://imobgrowthos.com.br/imoveis/${encodeURIComponent(tenant.slug)}`;
  const posts = await fetchImobPosts(slug);
  const urls: { loc: string; lastmod?: string | null }[] = [
    { loc: base },
    { loc: `${base}/sobre` },
    { loc: `${base}/areas` },
    ...(tenant.teamOnSite ? [{ loc: `${base}/equipe` }] : []),
    ...properties.filter((p) => p.status === "available").map((p) => ({ loc: `${base}/${p.slug}`, lastmod: p.updatedAt })),
    ...(posts.length
      ? [{ loc: `${base}/blog` }, ...posts.map((p) => ({ loc: `${base}/blog/${p.slug}`, lastmod: p.updatedAt }))]
      : []),
  ];
  const xml = `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls
    .map((u) => `<url><loc>${escape(u.loc)}</loc>${u.lastmod ? `<lastmod>${u.lastmod.slice(0, 10)}</lastmod>` : ""}</url>`)
    .join("\n")}\n</urlset>`;
  return new Response(xml, { headers: { "Content-Type": "application/xml; charset=utf-8" } });
}
