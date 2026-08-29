"use client";

import { useEffect } from "react";
import Lenis from "lenis";
import { Flame, Loader2 } from "lucide-react";
import { AnimatedBackground } from "@/components/ct-patrocinios/tv/animated-background";
import { LiveClock } from "@/components/ct-patrocinios/tv/live-clock";
import { SponsorSpotlight } from "@/components/ct-patrocinios/tv/sponsor-spotlight";
import { SponsorMarquee } from "@/components/ct-patrocinios/tv/sponsor-marquee";
import { ClassSchedule } from "@/components/ct-patrocinios/tv/class-schedule";
import { QRCard } from "@/components/ct-patrocinios/tv/qr-card";
import { CLASSES_TODAY, GYM_SUBTITLE } from "@/components/ct-patrocinios/sponsors-data";
import { useCtPatrocinios } from "@/hooks/use-ct-patrocinios";
import { instagramUrl } from "@/lib/ct-patrocinios";

interface CtPatrociniosClientPageProps {
  slug?: string;
}

export default function CtPatrociniosClientPage({ slug }: CtPatrociniosClientPageProps) {
  const { data, loading, error } = useCtPatrocinios(slug);

  useEffect(() => {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

    const lenis = new Lenis({ smoothWheel: true });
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

  const ct = data?.ct;
  const sponsors = data?.sponsors ?? [];
  const gymName = ct?.name?.toUpperCase() || "CENTRO DE TREINAMENTO";
  const qrUrl = instagramUrl(ct?.instagram);

  return (
    <main className="theme-ct-patrocinios relative flex h-screen flex-col overflow-hidden bg-background text-foreground">
      <AnimatedBackground />

      <header className="relative z-10 flex items-center justify-between px-12 pt-8">
        <div className="flex items-center gap-4">
          {ct?.logoUrl ? (
            <img
              src={ct.logoUrl}
              alt={ct.name}
              className="h-14 w-14 rounded-lg border border-gold/40 bg-black/20 object-contain p-1"
            />
          ) : (
            <div className="flex h-14 w-14 items-center justify-center rounded-lg border border-gold/40 bg-gold/10 shadow-[0_0_30px_-6px_var(--gold-dim)]">
              <Flame className="h-7 w-7 text-gold" />
            </div>
          )}
          <div>
            <h1 className="font-display text-4xl leading-none tracking-wider uppercase">
              {gymName}
            </h1>
            <p className="text-xs tracking-[0.3em] text-muted-foreground uppercase">
              {GYM_SUBTITLE}
            </p>
          </div>
        </div>
        <LiveClock />
      </header>

      <section className="relative z-10 flex-1 px-12 py-6">
        {loading ? (
          <div className="flex h-full items-center justify-center">
            <Loader2 className="h-10 w-10 animate-spin text-gold" />
          </div>
        ) : error ? (
          <div className="flex h-full flex-col items-center justify-center text-center">
            <p className="text-sm tracking-[0.2em] text-ember uppercase">Erro ao carregar</p>
            <p className="mt-2 max-w-md text-muted-foreground">{error}</p>
          </div>
        ) : (
          <SponsorSpotlight sponsors={sponsors} />
        )}
      </section>

      {!loading && !error && <SponsorMarquee sponsors={sponsors} />}

      <footer className="relative z-10 flex items-end justify-between gap-12 px-12 py-8">
        <div className="w-full max-w-md">
          <ClassSchedule classes={CLASSES_TODAY} />
        </div>
        <QRCard url={qrUrl} handle={ct?.instagram} />
      </footer>
    </main>
  );
}
