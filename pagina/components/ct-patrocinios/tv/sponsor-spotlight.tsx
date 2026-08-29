"use client";

import { useEffect, useState } from "react";
import { AnimatePresence, motion } from "motion/react";
import { Handshake } from "lucide-react";
import type { TvSponsor } from "@/lib/ct-patrocinios";
import { sponsorImageUrl } from "@/lib/ct-patrocinios";

const ROTATE_MS = 6000;

export function SponsorSpotlight({ sponsors }: { sponsors: TvSponsor[] }) {
  const [index, setIndex] = useState(0);

  useEffect(() => {
    if (sponsors.length <= 1) return;
    const id = setInterval(() => setIndex((i) => (i + 1) % sponsors.length), ROTATE_MS);
    return () => clearInterval(id);
  }, [sponsors.length]);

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

  const sponsor = sponsors[index % sponsors.length]!;
  const imageUrl = sponsorImageUrl(sponsor);

  return (
    <div className="relative flex h-full flex-col items-center justify-center">
      <AnimatePresence mode="wait">
        <motion.div
          key={sponsor._id}
          className="flex h-full w-full max-w-6xl flex-col items-center justify-center text-center"
          initial={{ opacity: 0, y: 40, scale: 0.94, filter: "blur(10px)" }}
          animate={{ opacity: 1, y: 0, scale: 1, filter: "blur(0px)" }}
          exit={{ opacity: 0, y: -40, scale: 1.04, filter: "blur(10px)" }}
          transition={{ duration: 0.7, ease: [0.22, 1, 0.36, 1] }}
        >
          <div className="flex items-center gap-2 text-gold">
            <Handshake className="h-5 w-5" />
            <span className="text-sm font-semibold tracking-[0.4em] uppercase">Patrocinador</span>
          </div>

          {imageUrl ? (
            <div className="relative mt-6 flex h-[min(52vh,420px)] w-full items-center justify-center overflow-hidden rounded-2xl border border-gold/20 bg-black/20 shadow-[0_0_60px_-12px_var(--gold-dim)]">
              <img
                src={imageUrl}
                alt={sponsor.name}
                className="absolute inset-0 h-full w-full scale-110 object-cover opacity-20 blur-3xl"
              />
              <img
                src={imageUrl}
                alt={sponsor.name}
                className="relative z-10 max-h-full max-w-full object-contain p-8 drop-shadow-[0_20px_40px_rgba(0,0,0,0.55)]"
              />
            </div>
          ) : (
            <h2 className="font-display mt-6 bg-gradient-to-b from-foreground to-muted-foreground bg-clip-text text-[min(9vw,9rem)] leading-none tracking-wide text-transparent uppercase drop-shadow-[0_0_40px_var(--gold-dim)]">
              {sponsor.name}
            </h2>
          )}

          <p className="font-display mt-5 text-4xl tracking-wider text-foreground uppercase md:text-5xl">
            {sponsor.name}
          </p>
        </motion.div>
      </AnimatePresence>

      {sponsors.length > 1 && (
        <div className="mt-8 flex gap-2">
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
