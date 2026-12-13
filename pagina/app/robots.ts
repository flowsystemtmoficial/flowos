import type { MetadataRoute } from "next";

export default function robots(): MetadataRoute.Robots {
  return {
    rules: { userAgent: "*", allow: "/", disallow: ["/api/", "/site-indisponivel"] },
    sitemap: "https://fgaos.com.br/sitemap.xml",
  };
}
