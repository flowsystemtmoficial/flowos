import type { MetadataRoute } from "next";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";
import { FEATURES } from "@/components/imobgrowth/landing/features";
import { POSTS } from "@/components/imobgrowth/landing/posts";

/** Sitemap do imobgrowthos.com.br (o `proxy.ts` serve este arquivo em /sitemap.xml). */
export default function sitemap(): MetadataRoute.Sitemap {
  const pages = [
    "", "/produtos", "/produtos/sites", "/produtos/app", "/planos",
    "/solucoes/corretor-autonomo", "/solucoes/imobiliaria", "/comparativo", "/comparativo/portais",
    "/sobre", "/contato", "/contrato", "/blog", "/download",
    ...FEATURES.map((f) => `/recursos/${f.slug}`),
    ...POSTS.map((p) => `/blog/${p.slug}`),
  ];
  return pages.map((path) => ({ url: `${IMOB_SITE_URL}${path}` }));
}
