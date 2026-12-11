import { defineConfig, type Plugin } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";
import path from "node:path";
import { VitePWA } from 'vite-plugin-pwa';
import { buildPwaManifestResponse } from "./api/pwa-manifest";
import { buildPwaIconResponse } from "./api/pwa-icon";

const port = Number(process.env.PORT || "3000");
const basePath = process.env.BASE_PATH || "/";

function pwaApiDevPlugin(): Plugin {
  const handlers: Record<string, (request: Request) => Promise<Response>> = {
    "/api/pwa-manifest": buildPwaManifestResponse,
    "/api/pwa-icon": buildPwaIconResponse,
  };

  return {
    name: "pwa-api-dev",
    configureServer(server) {
      server.middlewares.use(async (req, res, next) => {
        const pathname = req.url?.split("?")[0];
        const handler = pathname ? handlers[pathname] : undefined;
        if (!handler) {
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
          const body = await response.arrayBuffer();
          res.end(Buffer.from(body));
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
    pwaApiDevPlugin(),
    VitePWA({
      // ... existing PWA config ...
      registerType: 'autoUpdate',
      includeAssets: [
        'favicon.svg',
        'logo.svg',
        'robots.txt',
        'apple-touch-icon.png',
        'icon-192.png',
        'icon-512.png',
        'offline.html',
      ],
      manifest: false,
      workbox: {
        cleanupOutdatedCaches: true,
        skipWaiting: true,
        clientsClaim: true,
        globPatterns: ['**/*.{js,css,html,ico,png,svg,woff,woff2}'],
        navigateFallback: 'index.html',
        navigateFallbackDenylist: [/^\/api/],
        runtimeCaching: [
          {
            urlPattern: /^https:\/\/.*\.convex\.cloud\/.*$/,
            handler: 'NetworkFirst',
            options: {
              cacheName: 'api-cache',
              expiration: {
                maxEntries: 100,
                maxAgeSeconds: 60 * 5 // 5 minutes
              },
              cacheableResponse: {
                statuses: [0, 200]
              }
            }
          },
          {
            urlPattern: /\.(?:png|jpg|jpeg|svg|gif|webp)$/,
            handler: 'StaleWhileRevalidate',
            options: {
              cacheName: 'image-cache',
              expiration: {
                maxEntries: 50,
                maxAgeSeconds: 60 * 60 * 24 * 30 // 30 days
              }
            }
          }
        ]
      }
    }),
  ],
  resolve: {
    alias: {
      "@": path.resolve(import.meta.dirname, "src"),
      "@convex": path.resolve(import.meta.dirname, "convex"),
    },
  },
  build: {
    outDir: "dist",
    emptyOutDir: true,
    rollupOptions: {
      output: {
        manualChunks(id) {
          if (id.includes("node_modules/recharts")) {
            return "recharts";
          }
          if (
            id.includes("node_modules/pdf-lib") ||
            id.includes("node_modules/qrcode")
          ) {
            return "pdf";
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
