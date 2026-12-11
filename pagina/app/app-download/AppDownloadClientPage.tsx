"use client";

import { useEffect, useState } from "react";
import Lenis from "lenis";
import { motion, type Variants } from "motion/react";
import { Download, Loader2, Smartphone } from "lucide-react";
import { Sparkles } from "@/components/app-download/sparkles";
import {
  APP_NAME,
  APP_TAGLINE,
  FEATURED_APP_SLUG,
  MANIFEST_URL,
  images,
  type DownloadApp,
  type DownloadsManifest,
} from "@/components/app-download/site-data";
import { getBrandThemeStyle } from "@/components/app-download/brand-theme";

const container: Variants = {
  hidden: {},
  show: { transition: { staggerChildren: 0.08, delayChildren: 0.2 } },
};

const word: Variants = {
  hidden: { opacity: 0, y: 40, filter: "blur(10px)" },
  show: {
    opacity: 1,
    y: 0,
    filter: "blur(0px)",
    transition: { duration: 0.7, ease: [0.22, 1, 0.36, 1] },
  },
};

const fadeUp: Variants = {
  hidden: { opacity: 0, y: 24 },
  show: { opacity: 1, y: 0, transition: { duration: 0.8, ease: "easeOut" } },
};

function formatBytes(bytes: number) {
  if (!bytes) return "—";
  const mb = bytes / (1024 * 1024);
  return `${mb.toFixed(1)} MB`;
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

function sortApps(apps: DownloadApp[]) {
  return [...apps].sort((a, b) => {
    const aFeatured = a.slug === FEATURED_APP_SLUG || a.featured;
    const bFeatured = b.slug === FEATURED_APP_SLUG || b.featured;
    if (aFeatured !== bFeatured) return aFeatured ? -1 : 1;
    return new Date(b.updatedAt).getTime() - new Date(a.updatedAt).getTime();
  });
}

function DownloadButton({ app, primary }: { app: DownloadApp; primary?: boolean }) {
  const label = app.abi ? `${app.name} (${app.abi})` : app.name;
  const version =
    app.versionName || app.buildNumber
      ? `v${app.versionName ?? "?"}${app.buildNumber ? ` · build ${app.buildNumber}` : ""}`
      : null;

  return (
    <motion.a
      href={app.file}
      download
      whileHover={{ scale: 1.04, y: -2 }}
      whileTap={{ scale: 0.97 }}
      transition={{ type: "spring", stiffness: 300, damping: 18 }}
      className={
        primary
          ? "group relative inline-flex w-full items-center justify-between gap-4 overflow-hidden rounded-xl bg-primary px-6 py-4 text-primary-foreground shadow-[0_0_40px_-8px_var(--glow-primary)] sm:w-auto"
          : "group inline-flex w-full items-center justify-between gap-4 rounded-xl border border-border bg-card/60 px-5 py-4 text-foreground backdrop-blur transition-colors hover:border-accent/50 sm:w-auto sm:min-w-[320px]"
      }
    >
      {primary && (
        <span
          aria-hidden
          className="absolute inset-0 -translate-x-full bg-gradient-to-r from-transparent via-white/20 to-transparent transition-transform duration-700 group-hover:translate-x-full"
        />
      )}
      <span className="relative flex items-center gap-3">
        <Download className="h-5 w-5 shrink-0" />
        <span className="text-left leading-tight">
          <span className="block text-[10px] uppercase tracking-widest opacity-70">Baixar APK</span>
          <span className="block text-base font-bold tracking-tight">{label}</span>
          {version && <span className="block text-xs opacity-70">{version}</span>}
        </span>
      </span>
      <span className="relative text-right text-xs text-muted-foreground">
        <span className="block font-semibold text-foreground/80">{formatBytes(app.sizeBytes)}</span>
        <span className="block">{formatDate(app.updatedAt)}</span>
      </span>
    </motion.a>
  );
}

export default function AppDownloadClientPage() {
  const [apps, setApps] = useState<DownloadApp[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

    const lenis = new Lenis({ lerp: 0.08, smoothWheel: true });
    let raf = 0;
    const loop = (time: number) => {
      lenis.raf(time);
      raf = requestAnimationFrame(loop);
    };
    raf = requestAnimationFrame(loop);
    return () => {
      cancelAnimationFrame(raf);
      lenis.destroy();
    };
  }, []);

  useEffect(() => {
    fetch(MANIFEST_URL, { cache: "no-store" })
      .then((res) => (res.ok ? res.json() : { apps: [] }))
      .then((data: DownloadsManifest) => setApps(sortApps(data.apps || [])))
      .catch(() => setApps([]))
      .finally(() => setLoading(false));
  }, []);

  const featuredApps = apps.filter((a) => a.slug === FEATURED_APP_SLUG || a.featured);
  const otherApps = apps.filter((a) => !featuredApps.includes(a));
  const brandStyle = getBrandThemeStyle();

  return (
    <main
      className="theme-app-download relative min-h-screen overflow-hidden bg-background text-foreground"
      style={brandStyle}
    >
      <div
        aria-hidden
        className="absolute inset-0"
        style={{
          background:
            "radial-gradient(ellipse 80% 60% at 50% 110%, color-mix(in oklab, var(--primary) 55%, transparent), transparent 65%), radial-gradient(ellipse 60% 50% at 20% 0%, color-mix(in oklab, var(--accent) 25%, transparent), transparent 60%), radial-gradient(ellipse 100% 80% at 50% 40%, transparent, var(--background) 90%)",
        }}
      />
      <motion.div
        aria-hidden
        className="absolute left-1/2 top-1/2 h-[70vmin] w-[70vmin] -translate-x-1/2 -translate-y-1/2 rounded-full"
        style={{
          background: "radial-gradient(circle, var(--glow-primary), transparent 60%)",
          filter: "blur(40px)",
        }}
        animate={{ opacity: [0.35, 0.65, 0.35], scale: [1, 1.15, 1] }}
        transition={{ duration: 4, repeat: Infinity, ease: "easeInOut" }}
      />
      <motion.span
        aria-hidden
        className="pointer-events-none absolute right-[4%] top-1/2 hidden -translate-y-1/2 select-none font-black leading-none text-primary/10 lg:block"
        style={{ fontSize: "38vmin", writingMode: "vertical-rl" }}
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ duration: 2, delay: 0.5 }}
      >
        武道
      </motion.span>
      <Sparkles count={70} />
      <div
        aria-hidden
        className="absolute inset-0 opacity-[0.04]"
        style={{
          backgroundImage:
            "repeating-linear-gradient(0deg, transparent, transparent 3px, white 3px, white 4px)",
        }}
      />

      <div className="relative z-10 mx-auto flex w-full max-w-3xl flex-col items-center px-6 py-20 text-center">
        <motion.div variants={container} initial="hidden" animate="show">
          <motion.div
            variants={fadeUp}
            className="mb-6 inline-flex items-center gap-3 rounded-full border border-border bg-secondary/50 px-4 py-1.5 text-xs font-semibold uppercase tracking-[0.25em] text-accent backdrop-blur"
          >
            <img src={images.logo} alt="" className="h-6 w-6 rounded-full object-cover" />
            {APP_NAME} · App Oficial
          </motion.div>

          <h1 className="font-display text-5xl font-black uppercase leading-[0.95] tracking-tight sm:text-7xl xl:text-8xl">
            {["Treine", "como um"].map((line) => (
              <span key={line} className="block overflow-hidden">
                <motion.span variants={word} className="block">
                  {line}
                </motion.span>
              </span>
            ))}
            <span className="block overflow-hidden">
              <motion.span
                variants={word}
                className="block bg-gradient-to-r from-primary via-accent to-[var(--brand-highlight)] bg-clip-text text-transparent drop-shadow-[0_0_25px_var(--glow-primary)]"
              >
                Guerreiro
              </motion.span>
            </span>
          </h1>

          <motion.p variants={fadeUp} className="mx-auto mt-6 max-w-md text-lg text-muted-foreground">
            {APP_TAGLINE}. Aulas, treinos, graduações e a comunidade do seu CT — tudo na palma da mão.
            Instale o APK oficial abaixo.
          </motion.p>

          <motion.div variants={fadeUp} className="mt-10 space-y-4">
            {loading ? (
              <div className="flex items-center justify-center gap-2 text-sm text-muted-foreground">
                <Loader2 className="h-4 w-4 animate-spin" />
                Carregando builds disponíveis...
              </div>
            ) : apps.length === 0 ? (
              <div className="rounded-xl border border-dashed border-border bg-card/40 px-5 py-4 text-sm text-muted-foreground">
                Nenhum APK publicado ainda. Gere um build pelo <strong className="text-foreground">run.sh</strong>{" "}
                e ele aparecerá aqui automaticamente.
              </div>
            ) : (
              <>
                <div className="flex flex-col items-center gap-3">
                  {featuredApps.map((app) => (
                    <DownloadButton key={app.id} app={app} primary />
                  ))}
                </div>
                {otherApps.length > 0 && (
                  <div className="pt-2">
                    <p className="mb-3 text-xs font-semibold uppercase tracking-[0.25em] text-muted-foreground">
                      Outros apps do ecossistema
                    </p>
                    <div className="flex flex-col items-center gap-3">
                      {otherApps.map((app) => (
                        <DownloadButton key={app.id} app={app} />
                      ))}
                    </div>
                  </div>
                )}
              </>
            )}
          </motion.div>

          <motion.div
            variants={fadeUp}
            className="mt-10 flex flex-wrap items-center justify-center gap-x-8 gap-y-3 text-sm text-muted-foreground"
          >
            <span className="flex items-center gap-2">
              <Smartphone className="h-4 w-4 text-accent" />
              Android · APK direto
            </span>
            <span className="hidden h-4 w-px bg-border sm:block" aria-hidden />
            <span>
              <strong className="text-foreground">Grátis</strong> para alunos
            </span>
            <span className="hidden h-4 w-px bg-border sm:block" aria-hidden />
            <span>Atualizado a cada build</span>
          </motion.div>
        </motion.div>
      </div>
    </main>
  );
}
