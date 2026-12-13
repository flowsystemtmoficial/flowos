"use client";

import { useEffect, useMemo, useState } from "react";
import { Download, Loader2, Search } from "lucide-react";
import {
  MANIFEST_URL,
  type DownloadApp,
  type DownloadsManifest,
} from "@/components/app-download/site-data";

const ANDROID_BASE = "https://api.fgaos.com.br/downloads/android";
const ANDROID_PUBLIC_URL = "https://api.fgaos.com.br/admin/downloads/android/public";
const KNOWN_ANDROID_SLUGS = [
  "imobgrowth",
  "sentinelagps",
  "triforce",
  "autoflow",
  "bioflow",
  "corretorlink",
  "fitflow",
];
const ANDROID_NAMES: Record<string, string> = {
  imobgrowth: "ImobGrowth",
  sentinelagps: "Sentinela GPS",
  triforce: "Triforce",
  autoflow: "AutoFlow",
  bioflow: "BioFlow",
  corretorlink: "CorretorLink",
  fitflow: "FitFlow",
};

type AndroidLatest = {
  slug: string;
  versionCode?: number;
  versionName?: string;
  apkUrl?: string;
  sizeBytes?: number;
  updatedAt: string;
};

function formatBytes(bytes: number) {
  if (!bytes) return "—";
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

function formatDate(iso: string) {
  return new Date(iso).toLocaleString("pt-BR", {
    day: "2-digit",
    month: "short",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

function logoCandidates(app: DownloadApp) {
  const seen = new Set<string>();
  const out: string[] = [];
  for (const src of [app.logo, `/downloads/icons/${app.slug}.png`]) {
    if (!src || seen.has(src)) continue;
    seen.add(src);
    out.push(src);
  }
  return out;
}

function AppLogo({ app }: { app: DownloadApp }) {
  const candidates = logoCandidates(app);
  const [index, setIndex] = useState(0);
  const src = candidates[index];
  const initial = (app.name || app.slug || "?").trim().charAt(0).toUpperCase();

  if (!src) {
    return (
      <div
        aria-hidden
        className="flex h-14 w-14 shrink-0 items-center justify-center rounded-2xl bg-zinc-800 text-lg font-black text-orange-400"
      >
        {initial}
      </div>
    );
  }

  return (
    <img
      src={src}
      alt=""
      onError={() => setIndex((i) => i + 1)}
      className="h-14 w-14 shrink-0 rounded-2xl bg-zinc-800 object-contain p-0.5"
    />
  );
}

export default function BaixarClientPage() {
  const [apps, setApps] = useState<DownloadApp[]>([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState("");
  const [highlight, setHighlight] = useState<string | null>(null);
  const [datesReady, setDatesReady] = useState(false);

  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    setHighlight(params.get("app"));
    setDatesReady(true);
  }, []);

  useEffect(() => {
    let cancelled = false;

    const getJson = async <T,>(url: string): Promise<T | null> => {
      try {
        const res = await fetch(url, { cache: "no-store" });
        if (!res.ok) return null;
        return (await res.json()) as T;
      } catch {
        return null;
      }
    };

    const toApp = (a: AndroidLatest): DownloadApp => ({
      id: `android:${a.slug}`,
      slug: a.slug,
      name: ANDROID_NAMES[a.slug] || a.slug,
      file: a.apkUrl || `${ANDROID_BASE}/${a.slug}/app.apk`,
      versionName: a.versionName ?? null,
      buildNumber: a.versionCode ? String(a.versionCode) : null,
      abi: null,
      sizeBytes: a.sizeBytes || 0,
      featured: false,
      updatedAt: a.updatedAt,
    });

    (async () => {
      const [manifest, publicList] = await Promise.all([
        getJson<DownloadsManifest>(MANIFEST_URL),
        getJson<{ apps?: AndroidLatest[] }>(ANDROID_PUBLIC_URL),
      ]);

      let android = publicList?.apps ?? null;
      // Fallback: endpoint de listagem ainda não publicado → sonda os slugs conhecidos.
      if (!android) {
        const probes = await Promise.all(
          KNOWN_ANDROID_SLUGS.map((s) => getJson<AndroidLatest>(`${ANDROID_BASE}/${s}/latest.json`)),
        );
        android = probes.filter((p): p is AndroidLatest => !!p && !!p.slug);
      }

      const byFile = new Map<string, DownloadApp>();
      for (const app of [...(manifest?.apps || []), ...android.map(toApp)]) {
        byFile.set(app.file, app);
      }
      const list = [...byFile.values()].sort(
        (a, b) => new Date(b.updatedAt).getTime() - new Date(a.updatedAt).getTime(),
      );
      if (!cancelled) {
        setApps(list);
        setLoading(false);
      }
    })();

    return () => {
      cancelled = true;
    };
  }, []);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    if (!q) return apps;
    return apps.filter((a) =>
      [a.name, a.slug, a.id].some((value) => (value || "").toLowerCase().includes(q)),
    );
  }, [apps, query]);

  return (
    <main className="min-h-screen bg-zinc-950 text-zinc-100">
      <div className="mx-auto max-w-3xl px-4 py-10 sm:py-14">
        <p className="text-xs font-semibold uppercase tracking-[0.2em] text-orange-400">
          FGA OS · Downloads
        </p>
        <h1 className="mt-2 text-3xl font-black tracking-tight sm:text-4xl">
          Baixar APK
        </h1>
        <p className="mt-3 max-w-xl text-sm text-zinc-400">
          Links atualizados na geração do app. Mande este link no WhatsApp —
          o cliente baixa direto no celular.
        </p>

        <div className="relative mt-8">
          <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-zinc-500" />
          <input
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Buscar por nome ou slug (ex: ctfenix, braga)"
            className="w-full rounded-xl border border-zinc-800 bg-zinc-900/80 py-3 pl-10 pr-4 text-sm outline-none ring-orange-500/40 placeholder:text-zinc-600 focus:ring-2"
          />
        </div>

        <div className="mt-6 space-y-3">
          {loading && (
            <div className="flex items-center justify-center gap-2 py-16 text-zinc-400">
              <Loader2 className="h-5 w-5 animate-spin" />
              Carregando apps…
            </div>
          )}

          {!loading && filtered.length === 0 && (
            <div className="rounded-xl border border-zinc-800 bg-zinc-900/50 px-4 py-10 text-center text-sm text-zinc-500">
              Nenhum APK publicado ainda.
            </div>
          )}

          {!loading &&
            filtered.map((app) => {
              const active = highlight === app.slug || highlight === app.id;
              const version =
                app.versionName || app.buildNumber
                  ? `v${app.versionName ?? "?"}${app.buildNumber ? ` · build ${app.buildNumber}` : ""}`
                  : null;

              return (
                <a
                  key={app.id}
                  href={app.file}
                  download
                  className={`flex items-center justify-between gap-4 rounded-xl border px-4 py-4 transition ${
                    active
                      ? "border-orange-500/60 bg-orange-500/10"
                      : "border-zinc-800 bg-zinc-900/60 hover:border-zinc-600"
                  }`}
                >
                  <div className="flex min-w-0 items-center gap-3">
                    <AppLogo app={app} />
                    <div className="min-w-0">
                      <div className="truncate font-semibold">{app.name || app.slug}</div>
                      <div className="mt-0.5 text-xs text-zinc-500">
                        {app.slug}
                        {version ? ` · ${version}` : ""}
                        {app.abi ? ` · ${app.abi}` : ""}
                      </div>
                      <div className="mt-1 text-[11px] text-zinc-600">
                        {datesReady ? `Atualizado ${formatDate(app.updatedAt)}` : "\u00a0"}
                      </div>
                    </div>
                  </div>
                  <div className="flex shrink-0 flex-col items-end gap-1">
                    <span className="inline-flex items-center gap-1.5 rounded-lg bg-orange-500 px-3 py-2 text-xs font-bold text-black">
                      <Download className="h-3.5 w-3.5" />
                      Baixar
                    </span>
                    <span className="text-[11px] text-zinc-500">{formatBytes(app.sizeBytes)}</span>
                  </div>
                </a>
              );
            })}
        </div>
      </div>
    </main>
  );
}
