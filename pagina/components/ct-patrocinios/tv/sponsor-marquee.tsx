"use client";

import { motion } from "motion/react";
import { Handshake } from "lucide-react";
import type { TvSponsor } from "@/lib/ct-patrocinios";
import { sponsorImageUrl } from "@/lib/ct-patrocinios";

export function SponsorMarquee({ sponsors }: { sponsors: TvSponsor[] }) {
  if (sponsors.length === 0) return null;

  const items = [...sponsors, ...sponsors];

  return (
    <div className="relative overflow-hidden border-y border-border bg-card/40 py-3">
      <motion.div
        className="flex w-max items-center gap-10 pr-10"
        animate={{ x: ["0%", "-50%"] }}
        transition={{ duration: Math.max(20, sponsors.length * 2.5), repeat: Infinity, ease: "linear" }}
      >
        {items.map((s, i) => {
          const imageUrl = sponsorImageUrl(s);
          return (
            <div key={`${s._id}-${i}`} className="flex items-center gap-3">
              {imageUrl ? (
                <img
                  src={imageUrl}
                  alt={s.name}
                  loading="lazy"
                  decoding="async"
                  className="h-14 w-32 object-contain object-center opacity-90"
                />
              ) : (
                <Handshake className="h-5 w-5 text-gold/70" />
              )}
              <span className="font-display text-2xl tracking-wider text-foreground/80 uppercase">
                {s.name}
              </span>
            </div>
          );
        })}
      </motion.div>
      <div className="pointer-events-none absolute inset-y-0 left-0 w-32 bg-gradient-to-r from-background to-transparent" />
      <div className="pointer-events-none absolute inset-y-0 right-0 w-32 bg-gradient-to-l from-background to-transparent" />
    </div>
  );
}
