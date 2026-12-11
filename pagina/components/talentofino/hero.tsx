"use client";

import { useEffect, useRef, useState } from "react";
import { motion } from "motion/react";
import { MessageCircle, Instagram, Star, ChevronDown } from "lucide-react";
import { GoldParticles, Magnetic, RevealText } from "@/components/talentofino/aceternity";
import { info } from "@/components/talentofino/site-data";

type NetworkInformation = { saveData?: boolean; effectiveType?: string };

/**
 * Starts true (matches SSR) and only turns off after mount, for data-saver/slow connections —
 * avoids burning mobile data on an unwanted 3.6MB autoplay video. Not gated on prefers-reduced-motion:
 * a slow ambient background loop isn't the kind of motion that setting is meant to suppress, and many
 * iPhone users enable it purely to save battery — GoldParticles already respects it for the busier UI motion.
 */
function useCanPlayVideo() {
  const [canPlay, setCanPlay] = useState(true);

  useEffect(() => {
    const connection = (navigator as Navigator & { connection?: NetworkInformation }).connection;
    const isSlowOrSaveData = connection?.saveData || /2g/.test(connection?.effectiveType ?? "");
    if (isSlowOrSaveData) setCanPlay(false);
  }, []);

  return canPlay;
}

export function Hero() {
  const canPlayVideo = useCanPlayVideo();
  const videoRef = useRef<HTMLVideoElement>(null);

  useEffect(() => {
    const video = videoRef.current;
    if (!video) return;
    // iOS Safari can ignore the autoplay attribute on hydration-mounted videos; forcing
    // `muted` as a JS property (not just the attribute) and calling play() explicitly is
    // the documented workaround. play() can still legitimately reject (e.g. Low Power Mode) —
    // that's fine, the poster/gradient behind it already covers that case.
    video.muted = true;
    video.play().catch(() => {});
  }, [canPlayVideo]);

  return (
    <section
      id="top"
      className="relative flex min-h-[100svh] items-center justify-center overflow-hidden"
    >
      {canPlayVideo && (
        <video
          ref={videoRef}
          aria-hidden
          autoPlay
          loop
          muted
          playsInline
          webkit-playsinline="true"
          preload="auto"
          className="absolute inset-0 h-full w-full object-cover"
        >
          <source src={info.heroVideo} type="video/mp4" />
        </video>
      )}
      <div className="absolute inset-0 bg-black/45" />
      <div className="absolute inset-0 bg-[image:var(--gradient-night)]" />
      <div className="absolute inset-0 bg-gradient-to-b from-transparent via-transparent to-background" />
      <GoldParticles />

      <div className="relative z-10 mx-auto max-w-4xl px-6 text-center">
        <motion.div
          initial={{ opacity: 0, scale: 0.6, rotate: -8 }}
          animate={{ opacity: 1, scale: 1, rotate: 0 }}
          transition={{ duration: 0.9, ease: [0.22, 1, 0.36, 1] }}
          className="relative mx-auto mb-6 flex size-24 items-center justify-center overflow-hidden rounded-full border-2 border-accent/70 shadow-[var(--shadow-gold)]"
        >
          <img src={info.logo} alt="Logo Talento Fino" className="h-full w-full object-cover" />
        </motion.div>

        <motion.div
          initial={{ opacity: 0, y: 12 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.6, delay: 0.3 }}
          className="mb-6 inline-flex items-center gap-2 rounded-full border border-accent/40 bg-card/60 px-4 py-1.5 text-sm text-cream/90 backdrop-blur"
        >
          <Star className="size-4 fill-accent text-accent" />
          {info.nota.toString().replace(".", ",")} · {info.criticas} avaliações no Google
        </motion.div>

        <RevealText
          as="h1"
          text="Talento Fino"
          className="font-display text-6xl leading-[0.95] sm:text-8xl"
          wordClassName="talentofino-text-gold-gradient"
        />

        <motion.p
          initial={{ opacity: 0, y: 16 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.8, delay: 0.5 }}
          className="mx-auto mt-6 max-w-xl text-lg text-muted-foreground"
        >
          Estilo, cuidado e atenção nos detalhes.
          <br />
          Barbearia no {info.enderecoCurto}.
        </motion.p>

        <motion.div
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.8, delay: 0.7 }}
          className="mt-10 flex flex-wrap items-center justify-center gap-4"
        >
          <Magnetic>
            <a
              href={info.whatsapp}
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-2 rounded-full bg-[image:var(--gradient-gold)] px-7 py-3.5 font-semibold text-primary-foreground shadow-[var(--shadow-gold)] transition-transform hover:scale-[1.03]"
            >
              <MessageCircle className="size-5" /> Agendar pelo WhatsApp
            </a>
          </Magnetic>
          <Magnetic>
            <a
              href={info.instagram}
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-2 rounded-full border border-border bg-card/60 px-7 py-3.5 font-semibold text-foreground backdrop-blur transition-colors hover:border-accent/60"
            >
              <Instagram className="size-5" /> {info.instagramHandle}
            </a>
          </Magnetic>
        </motion.div>
      </div>

      <motion.div
        aria-hidden
        animate={{ y: [0, 10, 0] }}
        transition={{ duration: 2, repeat: Infinity, ease: "easeInOut" }}
        className="absolute bottom-8 z-10 text-muted-foreground"
      >
        <ChevronDown className="size-7" />
      </motion.div>
    </section>
  );
}
