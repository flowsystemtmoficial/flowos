"use client";

import { Handshake } from "lucide-react";
import type { TvSponsor } from "@/lib/ct-patrocinios";
import { sponsorImageUrl } from "@/lib/ct-patrocinios";

export function SponsorMarquee({ sponsors }: { sponsors: TvSponsor[] }) {
  if (sponsors.length === 0) return null;

  const items = [...sponsors, ...sponsors];
  const durationSec = Math.max(28, sponsors.length * 2.2);

  return (
    <div className="relative z-10 shrink-0 overflow-hidden border-y border-border bg-card/40 py-3">
      <div
        className="ct-patrocinios-marquee-track flex w-max items-center gap-10 pr-10"
        style={{ animationDuration: `${durationSec}s` }}
      >
        {items.map((s, i) => {
          const imageUrl = sponsorImageUrl(s);
          return (
            <div key={`${s._id}-${i}`} className="flex shrink-0 items-center gap-3">
              {imageUrl ? (
                <img
                  src={imageUrl}
                  alt=""
                  loading={i < 8 ? "eager" : "lazy"}
                  decoding="async"
                  width={128}
                  height={56}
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
      </div>
      <div className="pointer-events-none absolute inset-y-0 left-0 w-32 bg-gradient-to-r from-background to-transparent" />
      <div className="pointer-events-none absolute inset-y-0 right-0 w-32 bg-gradient-to-l from-background to-transparent" />
    </div>
  );
}
