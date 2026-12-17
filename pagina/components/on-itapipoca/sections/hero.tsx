"use client";

import { motion, useScroll, useTransform } from "motion/react";
import { useEffect, useRef, useState } from "react";
import { ChevronDown, MapPin, CalendarDays } from "lucide-react";
import { evento } from "@/app/(sites)/on-itapipoca/data/event";
import { MagneticButton, WordsReveal } from "@/components/on-itapipoca/motion-ui";
import { useOpemEvent } from "@/hooks/use-opem-event";
import { formatLotPrice } from "@/lib/opem-event";

function useCountdown(targetISO: string) {
  const [left, setLeft] = useState<null | { d: number; h: number; m: number; s: number }>(null);
  useEffect(() => {
    const target = new Date(targetISO).getTime();
    const tick = () => {
      const diff = Math.max(0, target - Date.now());
      setLeft({
        d: Math.floor(diff / 86400000),
        h: Math.floor((diff / 3600000) % 24),
        m: Math.floor((diff / 60000) % 60),
        s: Math.floor((diff / 1000) % 60),
      });
    };
    tick();
    const id = setInterval(tick, 1000);
    return () => clearInterval(id);
  }, [targetISO]);
  return left;
}

export function Hero() {
  const ref = useRef<HTMLElement>(null);
  const videoRef = useRef<HTMLVideoElement>(null);
  const [isVideoPlaying, setIsVideoPlaying] = useState(false);
  const [user, setUser] = useState<any>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end start"] });
  const contentY = useTransform(scrollYProgress, [0, 1], ["0%", "-30%"]);
  const contentOpacity = useTransform(scrollYProgress, [0, 0.7], [1, 0]);
  const countdown = useCountdown(evento.dataISO);
  const { currentLot } = useOpemEvent();

  useEffect(() => {
    const video = videoRef.current;
    if (!video) return;

    video.muted = true;
    video.defaultMuted = true;
    video.playsInline = true;
    video.setAttribute("playsinline", "true");
    video.setAttribute("webkit-playsinline", "true");

    const tryPlay = () => {
      const playAttempt = video.play();
      if (playAttempt) playAttempt.catch(() => {});
    };

    const onPlaying = () => setIsVideoPlaying(true);
    video.addEventListener("playing", onPlaying);
    video.addEventListener("canplay", tryPlay);
    document.addEventListener("touchstart", tryPlay, { once: true, passive: true });
    document.addEventListener("click", tryPlay, { once: true });

    const onVisible = () => {
      if (document.visibilityState === "visible") tryPlay();
    };
    document.addEventListener("visibilitychange", onVisible);

    tryPlay();

    return () => {
      video.removeEventListener("playing", onPlaying);
      video.removeEventListener("canplay", tryPlay);
      document.removeEventListener("visibilitychange", onVisible);
    };
  }, []);

  useEffect(() => {
    fetch("/api/auth/me")
      .then((res) => res.json())
      .then((data) => {
        if (data.success && data.authenticated && data.user) {
          setUser(data.user);
        }
      })
      .catch((err) => console.error("Erro ao buscar sessão no hero:", err));
  }, []);

  return (
    <section ref={ref} id="topo" className="relative h-[100svh] overflow-hidden bg-ink">
      <div className="absolute inset-0">
        <video
          ref={videoRef}
          autoPlay
          muted
          loop
          playsInline
          preload="auto"
          poster="/assets/on-itapipoca/hero-tatame.jpg"
          className="h-full w-full object-cover object-[center_30%] opacity-70"
        >
          <source src="/opemitapipoca.mp4?v=baseline" type="video/mp4" />
        </video>
        {!isVideoPlaying && (
          <img
            src="/assets/on-itapipoca/hero-tatame.jpg"
            alt=""
            width={1920}
            height={1088}
            aria-hidden
            className="absolute inset-0 h-full w-full object-cover object-[center_30%] opacity-70"
          />
        )}
      </div>
      <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_50%_35%,transparent,var(--ink)_75%)]" />
      <div className="grain-overlay pointer-events-none absolute inset-0 opacity-[0.07] mix-blend-overlay" />

      <motion.div
        style={{ y: contentY, opacity: contentOpacity }}
        className="relative z-10 flex h-full flex-col items-center justify-start px-6 pt-[calc(8.5rem+env(safe-area-inset-top,0px))] pb-28 text-center sm:pt-28 sm:pb-16"
      >
        <motion.p
          initial={{ opacity: 0, letterSpacing: "0.6em" }}
          animate={{ opacity: 1, letterSpacing: "0.35em" }}
          transition={{ duration: 1.4, ease: [0.16, 1, 0.3, 1] }}
          className="mb-4 text-[0.65rem] tracking-[0.35em] text-gold uppercase sm:mb-6 sm:text-xs"
        >
          {evento.tagline}
        </motion.p>

        <div className="font-display text-[15vw] leading-[0.86] text-foreground sm:text-[15vw] lg:text-[11rem]">
          <WordsReveal text={evento.nome} delay={0.15} stagger={0.12} />
        </div>

        <motion.div
          initial={{ scaleX: 0 }}
          animate={{ scaleX: 1 }}
          transition={{ duration: 1.1, delay: 0.6, ease: [0.16, 1, 0.3, 1] }}
          className="my-5 h-[3px] w-44 origin-center bg-[image:var(--gradient-blood)] sm:my-6 sm:w-56"
        />

        <motion.div
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.9, delay: 0.75 }}
          className="flex flex-col items-center gap-3 text-sm text-muted-foreground sm:flex-row sm:gap-8"
        >
          <span className="font-display text-2xl tracking-widest text-foreground">
            {evento.edicao}
          </span>
          <span className="flex items-center gap-2">
            <CalendarDays className="size-4 text-blood" /> {evento.data}
          </span>
          <span className="flex items-center gap-2">
            <MapPin className="size-4 text-blood" /> {evento.cidade}
          </span>
        </motion.div>

        <motion.div
          initial={{ opacity: 0, y: 24 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.9, delay: 0.9 }}
          className="mt-8 flex gap-2 sm:mt-10 sm:gap-3"
        >
          {(
            [
              ["dias", countdown?.d],
              ["hrs", countdown?.h],
              ["min", countdown?.m],
              ["seg", countdown?.s],
            ] as const
          ).map(([label, v]) => (
            <div
              key={label}
              className="min-w-[3.75rem] border border-border bg-background/40 px-2 py-2 backdrop-blur-sm sm:min-w-[4.5rem] sm:px-3"
            >
              <div className="font-display text-2xl leading-none text-foreground tabular-nums sm:text-3xl">
                {v === undefined || v === null ? "--" : String(v).padStart(2, "0")}
              </div>
              <div className="mt-1 text-[0.55rem] tracking-[0.25em] text-muted-foreground uppercase sm:text-[0.6rem]">
                {label}
              </div>
            </div>
          ))}
        </motion.div>

        <motion.div
          initial={{ opacity: 0, y: 24 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.9, delay: 1.05 }}
          className="mt-8 flex flex-wrap items-center justify-center gap-3 sm:mt-10 sm:gap-4"
        >
          {currentLot && (
            <p className="w-full text-xs tracking-[0.25em] text-gold uppercase">
              {currentLot.name} — {formatLotPrice(currentLot.priceCents)}
            </p>
          )}
          {user ? (
            <MagneticButton href="/on-itapipoca/area-atleta">
              Área do Atleta
            </MagneticButton>
          ) : (
            <>
              <MagneticButton
                href="/on-itapipoca/login"
                variant="ghost"
              >
                Acessar Conta
              </MagneticButton>
              <MagneticButton
                href="/on-itapipoca/cadastro"
              >
                Garantir minha vaga
              </MagneticButton>
            </>
          )}
          <span className="inline-flex">
            <MagneticButton href="/on-itapipoca/chaves" variant="ghost">
              🏆 Chaves de Luta
            </MagneticButton>
          </span>
          <span className="hidden sm:inline-flex">
            <MagneticButton href="#programacao" variant="ghost">
              Ver programação
            </MagneticButton>
          </span>
        </motion.div>
      </motion.div>

      <motion.a
        href="#sobre"
        aria-label="Rolar para o conteúdo"
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ delay: 1.6 }}
        className="absolute bottom-6 left-1/2 z-10 -translate-x-1/2 text-muted-foreground hover:text-foreground"
      >
        <motion.span
          animate={{ y: [0, 8, 0] }}
          transition={{ duration: 2, repeat: Infinity, ease: "easeInOut" }}
          className="block"
        >
          <ChevronDown className="size-7" />
        </motion.span>
      </motion.a>
    </section>
  );
}
