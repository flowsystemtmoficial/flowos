import type { MetadataRoute } from "next";

const BASE = "https://fgaos.com.br";

export default function sitemap(): MetadataRoute.Sitemap {
  return ["", "/baixar"].map((path) => ({
    url: `${BASE}${path}`,
    lastModified: new Date(),
  }));
}
