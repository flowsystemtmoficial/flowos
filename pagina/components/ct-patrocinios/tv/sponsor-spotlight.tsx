"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { Handshake } from "lucide-react";
import type { TvSponsor } from "@/lib/ct-patrocinios";
import { sponsorImageUrl } from "@/lib/ct-patrocinios";

const ROTATE_MS = 7000;

function preloadImage(url: string): Promise<void> {
  return new Promise((resolve) => {
    const img = new Image();
    img.onload = () => resolve();
    img.onerror = () => resolve();
    img.src = url;
  });
}

export function SponsorSpotlight({ sponsors }: { sponsors: TvSponsor[] }) {
  const [index, setIndex] = useState(0);
  const [imageReady, setImageReady] = useState(false);
  const [fadeIn, setFadeIn] = useState(true);
  const advanceTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const fadeTimer = useRef<ReturnType<typeof setTimeout> | null>(null);

  const urlsKey = sponsors
    .map((s) => `${s._id}:${sponsorImageUrl(s) ?? ""}`)
    .join("|");

  useEffect(() => {
    const urls = sponsors
      .map((s) => sponsorImageUrl(s))
      .filter((u): u is string => Boolean(u));
    void Promise.all(urls.map(preloadImage));
  }, [urlsKey, sponsors]);

  const sponsor = sponsors.length
    ? sponsors[index % sponsors.length]
    : undefined;
  const imageUrl = sponsor ? sponsorImageUrl(sponsor) : null;

  const markReady = useCallback(() => setImageReady(true), []);

  const imgRef = useCallback(
    (node: HTMLImageElement | null) => {
      if (!node) return;
      if (node.complete && node.naturalWidth > 0) {
        markReady();
      }
    },
    [markReady],
  );

  useEffect(() => {
    setImageReady(!imageUrl);
    setFadeIn(true);
  }, [imageUrl, index]);

  // Fallback: nunca trava a rotação se onLoad falhar
  useEffect(() => {
    if (!imageUrl || imageReady) return;
    const t = setTimeout(() => setImageReady(true), 2500);
    return () => clearTimeout(t);
  }, [imageUrl, imageReady, index]);

  useEffect(() => {
    if (sponsors.length <= 1) return;
    if (imageUrl && !imageReady) return;

    if (advanceTimer.current) clearTimeout(advanceTimer.current);
    if (fadeTimer.current) clearTimeout(fadeTimer.current);

    advanceTimer.current = setTimeout(() => {
      setFadeIn(false);
      fadeTimer.current = setTimeout(() => {
        setIndex((i) => (i + 1) % sponsors.length);
      }, 200);
    }, ROTATE_MS);

    return () => {
      if (advanceTimer.current) clearTimeout(advanceTimer.current);
      if (fadeTimer.current) clearTimeout(fadeTimer.current);
    };
  }, [index, imageReady, imageUrl, sponsors.length]);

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
      <div
        className={`flex h-full min-h-0 w-full flex-col items-center text-center transition-opacity duration-200 ease-out ${
          fadeIn ? "opacity-100" : "opacity-0"
        }`}
      >
        <div className="flex shrink-0 items-center gap-2 text-gold">
          <Handshake className="h-4 w-4" />
          <span className="text-xs font-semibold tracking-[0.4em] uppercase">
            Patrocinador
          </span>
        </div>

        {imageUrl ? (
          <div className="relative mt-3 flex min-h-0 w-full flex-1 items-center justify-center overflow-hidden rounded-2xl border border-gold/20 bg-black/30 shadow-[0_0_40px_-16px_var(--gold-dim)]">
            {!imageReady && (
              <div className="absolute inset-0 animate-pulse bg-gradient-to-br from-gold/10 via-card/40 to-background" />
            )}
            <img
              key={sponsor._id}
              ref={imgRef}
              src={imageUrl}
              alt={sponsor.name}
              loading="eager"
              decoding="async"
              fetchPriority="high"
              onLoad={markReady}
              onError={markReady}
              className={`relative z-10 h-full w-full object-contain p-4 transition-opacity duration-300 ${
                imageReady ? "opacity-100" : "opacity-0"
              }`}
            />
          </div>
        ) : (
          <div className="flex flex-1 items-center justify-center">
            <h2 className="font-display bg-gradient-to-b from-foreground to-muted-foreground bg-clip-text text-[min(8vw,7rem)] leading-none tracking-wide text-transparent uppercase">
              {sponsor.name}
            </h2>
          </div>
        )}

        <p className="font-display mt-3 shrink-0 text-2xl tracking-wider text-foreground uppercase md:text-3xl">
          {sponsor.name}
        </p>
      </div>

      {sponsors.length > 1 && (
        <div className="mt-3 h-1 w-full max-w-md self-center overflow-hidden rounded-full bg-muted">
          <div
            key={`${sponsor._id}-${imageReady}`}
            className="h-full bg-gold"
            style={{
              animation:
                imageReady || !imageUrl
                  ? `ct-patrocinios-progress ${ROTATE_MS}ms linear forwards`
                  : undefined,
              width: imageReady || !imageUrl ? undefined : "0%",
            }}
          />
        </div>
      )}
    </div>
  );
}
