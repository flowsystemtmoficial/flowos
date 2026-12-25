import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";

/** robots.txt do imobgrowthos.com.br (o `proxy.ts` serve este arquivo em /robots.txt). */
export function GET() {
  const body = [
    "User-Agent: *",
    "Allow: /",
    "Disallow: /api/",
    "Disallow: /painel",
    "Disallow: /gestao",
    "",
    `Sitemap: ${IMOB_SITE_URL}/sitemap.xml`,
    "",
  ].join("\n");
  return new Response(body, { headers: { "Content-Type": "text/plain; charset=utf-8" } });
}
