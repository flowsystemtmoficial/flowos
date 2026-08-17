import { defineConfig, type Plugin } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";
import path from "node:path";
import { VitePWA } from "vite-plugin-pwa";
import { visualizer } from "rollup-plugin-visualizer";
import { buildCtSplashResponse } from "./api/ct-splash";
import { buildPwaManifestResponse } from "./api/pwa-manifest";

const port = Number(process.env.PORT || "3000");
const basePath = process.env.BASE_PATH || "/";
const isNativeBuild = process.env.VITE_NATIVE_BUILD === "true";
const isAnalyze = process.env.ANALYZE === "true";

function edgeApiDevPlugin(
  name: string,
  pathPrefix: string,
  handler: (request: Request) => Promise<Response>,
): Plugin {
  return {
    name,
    configureServer(server) {
      server.middlewares.use(async (req, res, next) => {
        if (!req.url?.startsWith(pathPrefix)) {
          next();
          return;
        }

        const host = req.headers.host ?? "localhost";
        const protocol = "http";
        const request = new Request(`${protocol}://${host}${req.url}`, {
          headers: { host },
        });

        try {
          const response = await handler(request);
          res.statusCode = response.status;
          response.headers.forEach((value, key) => {
            res.setHeader(key, value);
          });
          res.end(await response.text());
        } catch {
          next();
        }
      });
    },
  };
}

export default defineConfig({
  base: basePath,
  envDir: "./",
  plugins: [
    react(),
    tailwindcss(),
    edgeApiDevPlugin("pwa-manifest-dev", "/api/pwa-manifest", buildPwaManifestResponse),
    edgeApiDevPlugin("unidade-splash-dev", "/api/unidade-splash", buildCtSplashResponse),
    ...(isNativeBuild
      ? []
      : [
          VitePWA({
            registerType: "prompt",
            includeAssets: [
              "favicon.svg",
              "logo.png",
              "logo-transparent.png",
              "robots.txt",
              "apple-touch-icon.png",
              "pwa-192.png",
              "pwa-512.png",
              "maskable-512.png",
              "splash-mark.png",
              "offline.html",
            ],
            manifest: false,
            workbox: {
              cleanupOutdatedCaches: true,
              skipWaiting: true,
              clientsClaim: true,
              globPatterns: ["**/*.{js,css,html,ico,png,svg,woff,woff2}"],
              globIgnores: isAnalyze ? ["**/stats.html"] : [],
              navigateFallback: "index.html",
              navigateFallbackDenylist: [/^\/api/],
              runtimeCaching: [
                {
                  urlPattern: /^https:\/\/.*\.convex\.cloud\/.*$/,
                  handler: "NetworkFirst",
                  options: {
                    cacheName: "api-cache",
                    expiration: {
                      maxEntries: 100,
                      maxAgeSeconds: 60 * 60 * 24,
                    },
                    cacheableResponse: {
                      statuses: [0, 200],
                    },
                  },
                },
                {
                  urlPattern: /\.(?:png|jpg|jpeg|svg|gif|webp)$/,
                  handler: "StaleWhileRevalidate",
                  options: {
                    cacheName: "image-cache",
                    expiration: {
                      maxEntries: 50,
                      maxAgeSeconds: 60 * 60 * 24 * 30,
                    },
                  },
                },
              ],
            },
          }),
        ]),
    ...(isAnalyze
      ? [
          visualizer({
            filename: "dist/stats.html",
            open: false,
            gzipSize: true,
            brotliSize: true,
          }),
        ]
      : []),
  ],
  resolve: {
    alias: {
      "@": path.resolve(import.meta.dirname, "src"),
      "@convex": path.resolve(import.meta.dirname, "../backend_convex/convex"),
      convex: path.resolve(import.meta.dirname, "node_modules/convex"),
      ...(isNativeBuild
        ? {
            "virtual:pwa-register/react": path.resolve(
              import.meta.dirname,
              "src/stubs/pwa-register-react.ts",
            ),
          }
        : {}),
    },
  },
  build: {
    outDir: "dist",
    emptyOutDir: true,
    target: isNativeBuild ? "es2020" : undefined,
    rollupOptions: {
      output: {
        manualChunks(id) {
          if (id.includes("node_modules/react/") || id.includes("node_modules/react-dom/")) {
            return "vendor-react";
          }
          if (id.includes("node_modules/convex/")) {
            return "vendor-convex";
          }
          if (id.includes("node_modules/@radix-ui/")) {
            return "vendor-radix";
          }
          if (id.includes("node_modules/wouter")) {
            return "vendor-router";
          }
          if (id.includes("node_modules/@vladmandic/face-api")) {
            return "face-api";
          }
          if (id.includes("node_modules/recharts")) {
            return "recharts";
          }
          if (id.includes("node_modules/pdf-lib") || id.includes("node_modules/qrcode")) {
            return "pdf";
          }
          if (id.includes("node_modules/konva") || id.includes("node_modules/react-konva")) {
            return "konva";
          }
          if (id.includes("node_modules/jspdf") || id.includes("node_modules/jspdf-autotable")) {
            return "jspdf";
          }
          if (id.includes("node_modules/xlsx")) {
            return "xlsx";
          }
          if (id.includes("node_modules/framer-motion")) {
            return "framer-motion";
          }
        },
      },
    },
  },
  server: {
    port: port,
    host: "0.0.0.0",
    allowedHosts: [".localhost", "localhost"],
  },
});
