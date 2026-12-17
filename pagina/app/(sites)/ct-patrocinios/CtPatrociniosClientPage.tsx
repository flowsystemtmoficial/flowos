"use client";

import { useEffect } from "react";
import { Flame, Loader2 } from "lucide-react";
import { AnimatedBackground } from "@/components/ct-patrocinios/tv/animated-background";
import { LiveClock } from "@/components/ct-patrocinios/tv/live-clock";
import { SponsorSpotlight } from "@/components/ct-patrocinios/tv/sponsor-spotlight";
import { SponsorMarquee } from "@/components/ct-patrocinios/tv/sponsor-marquee";
import { ClassSchedule } from "@/components/ct-patrocinios/tv/class-schedule";
import { GYM_SUBTITLE } from "@/components/ct-patrocinios/sponsors-data";
import { useCtPatrocinios } from "@/hooks/use-ct-patrocinios";
import { ctLogoUrl, formatInstagramHandle, instagramUrl, sponsorImageUrl } from "@/lib/ct-patrocinios";
import { getCtThemeStyle } from "@/lib/ct-theme";

interface CtPatrociniosClientPageProps {
  slug?: string;
}

export default function CtPatrociniosClientPage({ slug }: CtPatrociniosClientPageProps) {
  const { data, loading, error } = useCtPatrocinios(slug);

  useEffect(() => {
    const html = document.documentElement;
    const body = document.body;
    html.classList.add("overflow-hidden");
    body.classList.add("overflow-hidden");
    return () => {
      html.classList.remove("overflow-hidden");
      body.classList.remove("overflow-hidden");
    };
  }, []);

  useEffect(() => {
    for (const sponsor of data?.sponsors ?? []) {
      const url = sponsorImageUrl(sponsor);
      if (url) {
        const img = new Image();
        img.src = url;
      }
    }
  }, [data?.sponsors]);

  const ct = data?.ct;
  const sponsors = data?.sponsors ?? [];
  const displaySessions = data?.displaySessions ?? [];
  const scheduleLabel = data?.scheduleLabel ?? "Hoje";
  const gymName = ct?.name?.toUpperCase() || "CENTRO DE TREINAMENTO";
  const gymSubtitle =
    ct?.modalities?.length ? ct.modalities.join(" · ") : GYM_SUBTITLE;
  const logoUrl = ctLogoUrl(ct);
  const instagramHandle = formatInstagramHandle(ct?.instagram);
  const qrUrl = instagramUrl(ct?.instagram);
  const themeStyle = getCtThemeStyle(ct);

  return (
    <main
      className="theme-ct-patrocinios relative flex h-screen flex-col overflow-hidden bg-background text-foreground"
      style={themeStyle}
    >
      <AnimatedBackground />

      <header className="relative z-10 flex shrink-0 items-center justify-between px-12 pt-8">
        <div className="flex items-center gap-5">
          {logoUrl ? (
            <div className="flex h-20 w-20 items-center justify-center rounded-xl border border-gold/40 bg-black/30 p-2 shadow-[0_0_40px_-8px_var(--gold-dim)]">
              <img
                src={logoUrl}
                alt={ct?.name ?? "Logo do CT"}
                className="max-h-full max-w-full object-contain"
              />
            </div>
          ) : (
            <div className="flex h-20 w-20 items-center justify-center rounded-xl border border-gold/40 bg-gold/10 shadow-[0_0_40px_-8px_var(--gold-dim)]">
              <Flame className="h-9 w-9 text-gold" />
            </div>
          )}
          <div>
            <h1 className="font-display text-4xl leading-none tracking-wider uppercase">
              {gymName}
            </h1>
            <p className="text-xs tracking-[0.3em] text-muted-foreground uppercase">
              {gymSubtitle}
            </p>
          </div>
        </div>
        <LiveClock />
      </header>

      <section className="relative z-10 flex min-h-0 flex-1 gap-8 px-12 py-6">
        <aside className="flex min-h-0 w-[min(34vw,420px)] shrink-0 flex-col justify-between border-r border-gold/15 pr-8">
          {loading ? (
            <div className="flex flex-1 items-center justify-center">
              <Loader2 className="h-8 w-8 animate-spin text-gold" />
            </div>
          ) : (
            <ClassSchedule
              classes={displaySessions}
              periodLabel={scheduleLabel}
              instagramUrl={qrUrl}
              instagramHandle={instagramHandle}
            />
          )}
        </aside>

        <div className="flex min-h-0 min-w-0 flex-[3] flex-col">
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
        </div>
      </section>

      {!loading && !error && <SponsorMarquee sponsors={sponsors} />}
    </main>
  );
}
