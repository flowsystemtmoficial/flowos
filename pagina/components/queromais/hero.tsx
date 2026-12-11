"use client";

import { useEffect, useRef, useState } from "react";
import { MessageCircle, Instagram, Star, ChevronDown } from "lucide-react";
import { motion } from "motion/react";
import { EmberParticles, Magnetic, RevealText } from "@/components/queromais/aceternity";
import { openWithConfetti } from "@/components/queromais/confetti";
import { info } from "@/components/queromais/site-data";

type NetworkInformation = { saveData?: boolean; effectiveType?: string };

/**
 * Starts true (matches SSR) and only turns off after mount, for data-saver/slow connections —
 * avoids burning mobile data on an unwanted autoplay video. Mirrors the talentofino hero.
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
    video.muted = true;
    video.play().catch(() => {});
  }, [canPlayVideo]);

  return (
    <section
      id="top"
      className="relative flex min-h-[100svh] items-center justify-center overflow-hidden"
    >
      {canPlayVideo ? (
        <video
          ref={videoRef}
          aria-hidden
          autoPlay
          loop
          muted
          playsInline
          webkit-playsinline="true"
          preload="auto"
          poster={info.capa}
          className="absolute inset-0 h-full w-full object-cover"
        >
          <source src={info.heroVideo} type="video/mp4" />
        </video>
      ) : (
        // eslint-disable-next-line @next/next/no-img-element
        <img
          src={info.capa}
          alt=""
          aria-hidden
          className="absolute inset-0 h-full w-full object-cover"
          onError={(e) => {
            e.currentTarget.style.display = "none";
          }}
        />
      )}
      <div className="absolute inset-0 bg-black/75" />
      <div className="absolute inset-0 bg-[radial-gradient(80%_60%_at_50%_45%,rgba(0,0,0,0.55),transparent_70%)]" />
      <div className="absolute inset-0 bg-[image:var(--gradient-night)]" />
      <div className="absolute inset-0 bg-gradient-to-b from-transparent via-transparent to-background" />
      <EmberParticles />

      <div className="relative z-10 mx-auto max-w-4xl px-6 text-center">
        <motion.div
          initial={{ opacity: 0, scale: 0.6, rotate: -8 }}
          animate={{ opacity: 1, scale: 1, rotate: 0 }}
          transition={{ duration: 0.9, ease: [0.22, 1, 0.36, 1] }}
          className="relative mx-auto mb-6 flex size-24 items-center justify-center overflow-hidden rounded-full border-2 border-accent/70 bg-card shadow-[var(--shadow-gold)]"
        >
          <img
            src={info.logo}
            alt={`Logo ${info.nome}`}
            className="h-full w-full object-cover"
            onError={(e) => {
              e.currentTarget.style.display = "none";
            }}
          />
        </motion.div>

        <motion.div
          initial={{ opacity: 0, y: 12 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.6, delay: 0.3 }}
          className="mb-6 inline-flex items-center gap-2 rounded-full border border-accent/40 bg-card/60 px-4 py-1.5 text-sm text-cream/90 backdrop-blur"
        >
          <Star className="size-4 fill-accent text-accent" />
          {info.nota.toString().replace(".", ",")} no Google · {info.seguidores.toLocaleString("pt-BR")} seguidores
        </motion.div>

        <RevealText
          as="h1"
          text="Quero Mais Salgataria"
          className="font-display text-5xl leading-[0.95] sm:text-7xl"
          wordClassName="queromais-text-gold-gradient"
        />

        <motion.p
          initial={{ opacity: 0, y: 16 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.8, delay: 0.5 }}
          className="mx-auto mt-6 max-w-xl text-lg text-muted-foreground"
        >
          Salgados, bolos e açaí feitos com carinho.
          <br />
          Salgateria em {info.enderecoCurto}.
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
              onClick={(e) => openWithConfetti(e, info.whatsapp)}
              className="inline-flex items-center gap-2 rounded-full bg-[image:var(--gradient-gold)] px-7 py-3.5 font-semibold text-primary-foreground shadow-[var(--shadow-gold)] transition-transform hover:scale-[1.03]"
            >
              <MessageCircle className="size-5" /> Pedir pelo WhatsApp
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
