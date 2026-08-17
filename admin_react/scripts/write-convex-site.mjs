import { writeFileSync } from "node:fs";

const cloud = process.env.VITE_CONVEX_URL || process.env.CONVEX_URL;

let siteUrl = null;
if (cloud) {
  siteUrl = cloud.replace(/\.convex\.cloud\/?$/i, ".convex.site");
}

const content = `// Gerado em build (scripts/write-convex-site.mjs) — não editar
export const CONVEX_SITE_URL: string | null = ${siteUrl ? JSON.stringify(siteUrl) : "null"};
`;

writeFileSync("convex-site-generated.ts", content, "utf8");
writeFileSync(
  "convex-site-generated.js",
  `export const CONVEX_SITE_URL = ${siteUrl ? JSON.stringify(siteUrl) : "null"};\n`,
  "utf8",
);

if (siteUrl) {
  console.log(`[write-convex-site] Convex site: ${siteUrl}`);
} else {
  console.warn(
    "[write-convex-site] VITE_CONVEX_URL ausente — preview social no middleware desativado",
  );
}
