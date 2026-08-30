"use client";

import { useEffect, useState } from "react";
import { AnimatePresence, motion } from "motion/react";
import { Handshake } from "lucide-react";
import type { TvSponsor } from "@/lib/ct-patrocinios";
import { sponsorImageUrl } from "@/lib/ct-patrocinios";

const ROTATE_MS = 6000;

function preloadImage(url: string) {
  const img = new Image();
  img.src = url;
}

export function SponsorSpotlight({ sponsors }: { sponsors: TvSponsor[] }) {
  const [index, setIndex] = useState(0);
  const [imageLoaded, setImageLoaded] = useState(false);

  useEffect(() => {
    if (sponsors.length <= 1) return;
    const id = setInterval(() => setIndex((i) => (i + 1) % sponsors.length), ROTATE_MS);
    return () => clearInterval(id);
  }, [sponsors.length]);

  const sponsor = sponsors[index % sponsors.length];
  const imageUrl = sponsor ? sponsorImageUrl(sponsor) : null;

  useEffect(() => {
    setImageLoaded(false);
  }, [imageUrl]);

  useEffect(() => {
    if (sponsors.length <= 1) return;
    const nextSponsor = sponsors[(index + 1) % sponsors.length];
    const nextUrl = nextSponsor ? sponsorImageUrl(nextSponsor) : null;
    if (nextUrl) preloadImage(nextUrl);
  }, [index, sponsors]);

  if (sponsors.length === 0) {
    return (
      <div className="flex h-full flex-col items-center justify-center text-center">
        <Handshake className="h-12 w-12 text-gold/50" />
        <p className="mt-4 text-sm tracking-[0.35em] text-muted-foreground uppercase">
          Patrocinadores em breve
        </p>
      </div>
    );
  }

  if (!sponsor) return null;

  return (
    <div className="relative flex h-full min-h-0 flex-col">
      <AnimatePresence mode="wait">
        <motion.div
          key={sponsor._id}
          className="flex h-full min-h-0 w-full flex-col items-center text-center"
          initial={{ opacity: 0, y: 24, scale: 0.96, filter: "blur(8px)" }}
          animate={{ opacity: 1, y: 0, scale: 1, filter: "blur(0px)" }}
          exit={{ opacity: 0, y: -24, scale: 1.02, filter: "blur(8px)" }}
          transition={{ duration: 0.7, ease: [0.22, 1, 0.36, 1] }}
        >
          <div className="flex shrink-0 items-center gap-2 text-gold">
            <Handshake className="h-4 w-4" />
            <span className="text-xs font-semibold tracking-[0.4em] uppercase">Patrocinador</span>
          </div>

          {imageUrl ? (
            <div className="relative mt-3 flex min-h-0 w-full flex-1 items-center justify-center overflow-hidden rounded-2xl border border-gold/20 bg-black/20 shadow-[0_0_60px_-12px_var(--gold-dim)]">
              {!imageLoaded && (
                <div className="absolute inset-0 animate-pulse bg-gradient-to-br from-gold/10 via-card/40 to-background" />
              )}
              <div
                aria-hidden
                className={`absolute inset-0 scale-110 bg-cover bg-center opacity-20 blur-3xl transition-opacity duration-500 ${
                  imageLoaded ? "opacity-20" : "opacity-0"
                }`}
                style={{ backgroundImage: `url(${imageUrl})` }}
              />
              <img
                src={imageUrl}
                alt={sponsor.name}
                loading="eager"
                decoding="async"
                fetchPriority="high"
                onLoad={() => setImageLoaded(true)}
                className={`relative z-10 h-full w-full object-contain p-3 drop-shadow-[0_20px_40px_rgba(0,0,0,0.55)] transition-opacity duration-500 ${
                  imageLoaded ? "opacity-100" : "opacity-0"
                }`}
              />
            </div>
          ) : (
            <div className="flex flex-1 items-center justify-center">
              <h2 className="font-display bg-gradient-to-b from-foreground to-muted-foreground bg-clip-text text-[min(8vw,7rem)] leading-none tracking-wide text-transparent uppercase drop-shadow-[0_0_40px_var(--gold-dim)]">
                {sponsor.name}
              </h2>
            </div>
          )}

          <p className="font-display mt-3 shrink-0 text-2xl tracking-wider text-foreground uppercase md:text-3xl">
            {sponsor.name}
          </p>
        </motion.div>
      </AnimatePresence>

      {sponsors.length > 1 && (
        <div className="mt-3 flex shrink-0 justify-center gap-2">
          {sponsors.map((s, i) => (
            <div key={s._id} className="h-1 w-10 overflow-hidden rounded-full bg-muted">
              {i === index && (
                <motion.div
                  key={index}
                  className="h-full bg-gold"
                  initial={{ width: "0%" }}
                  animate={{ width: "100%" }}
                  transition={{ duration: ROTATE_MS / 1000, ease: "linear" }}
                />
              )}
              {i !== index && (
                <div className={`h-full w-full bg-gold ${i < index ? "opacity-40" : "opacity-0"}`} />
              )}
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
