import { useRef } from "react";
import { motion, useScroll, useTransform } from "framer-motion";
import { ArrowDown, MapPin } from "lucide-react";
import { Spotlight } from "@/components/ui/spotlight";
import { TextGenerateEffect } from "@/components/ui/text-generate-effect";
import { MovingBorderButton } from "@/components/ui/moving-border";
import { scrollToId } from "@/lib/lenis";
const heroFighter = "/images/honra/hero-fighter.jpg";

const LINES = ["Disciplina.", "Suor.", "Honra."];

export function Hero() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({
    target: ref,
    offset: ["start start", "end start"],
  });
  const bgY = useTransform(scrollYProgress, [0, 1], ["0%", "22%"]);
  const contentOpacity = useTransform(scrollYProgress, [0, 0.75], [1, 0]);
  const contentY = useTransform(scrollYProgress, [0, 1], ["0%", "38%"]);
  const kanjiY = useTransform(scrollYProgress, [0, 1], ["0%", "-18%"]);

  return (
    <section
      id="inicio"
      ref={ref}
      className="relative flex min-h-svh items-center overflow-hidden"
    >
      {/* Background video with parallax */}
      <motion.div style={{ y: bgY }} className="absolute inset-0 scale-110">
        <video
          autoPlay
          muted
          loop
          playsInline
          poster={heroFighter}
          className="h-full w-full object-cover object-center opacity-55"
        >
          <source src="/assets/honra/hero-video.mp4" type="video/mp4" />
          <img
            src={heroFighter}
            alt="Lutador executando um chute alto no tatame do HONRA CT sob luz vermelha"
            width={1920}
            height={1080}
            className="h-full w-full object-cover object-center"
          />
        </video>
        <div className="absolute inset-0 bg-gradient-to-r from-background via-background/60 to-transparent" />
        <div className="absolute inset-0 bg-gradient-to-t from-background via-transparent to-background/70" />
      </motion.div>

      {/* Kanji watermark */}
      <motion.span
        aria-hidden
        style={{ y: kanjiY }}
        className="text-outline pointer-events-none absolute -right-6 bottom-6 hidden text-[22rem] leading-none font-bold select-none md:block"
      >
        武
      </motion.span>

      <Spotlight
        className="-top-40 left-0 md:-top-20 md:left-56"
        fill="oklch(0.72 0.15 55)"
      />

      {/* Content */}
      <motion.div
        style={{ opacity: contentOpacity, y: contentY }}
        className="relative z-10 mx-auto w-full max-w-7xl px-5 pt-28 pb-20 md:px-8"
      >
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.6, delay: 0.2 }}
          className="inline-flex items-center gap-2 rounded-full border border-border bg-background/60 px-4 py-1.5 backdrop-blur"
        >
          <span className="h-1.5 w-1.5 animate-pulse-slow rounded-full bg-primary" />
          <span className="flex items-center gap-1.5 text-[11px] font-semibold tracking-[0.25em] text-muted-foreground uppercase">
            <MapPin className="h-3 w-3 text-primary" />
            Centro de treinamento — Fortaleza, CE
          </span>
        </motion.div>

        <h1 className="mt-8 font-display text-[clamp(3.5rem,10vw,9rem)] leading-[0.92] tracking-wide uppercase">
          {LINES.map((line, i) => (
            <span key={line} className="block overflow-hidden pb-1">
              <motion.span
                initial={{ y: "115%" }}
                animate={{ y: 0 }}
                transition={{
                  duration: 0.9,
                  delay: 0.35 + i * 0.16,
                  ease: [0.22, 1, 0.36, 1],
                }}
                className={
                  i === LINES.length - 1
                    ? "block text-primary"
                    : "block text-foreground"
                }
              >
                {line}
              </motion.span>
            </span>
          ))}
        </h1>

        <TextGenerateEffect
          words="Jiu-Jitsu, Muay Thai, Boxe e MMA sob o mesmo teto. Aqui não formamos apenas lutadores — forjamos caráter, dentro e fora do tatame."
          className="mt-6 max-w-xl text-base font-normal text-muted-foreground md:text-lg"
          duration={0.5}
          staggerDelay={0.05}
        />

        <motion.div
          initial={{ opacity: 0, y: 24 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.7, delay: 1.5 }}
          className="mt-10 flex flex-wrap items-center gap-6"
        >
          <MovingBorderButton onClick={() => scrollToId("contato")}>
            Agendar aula grátis
          </MovingBorderButton>
          <button
            onClick={() => scrollToId("modalidades")}
            className="group inline-flex items-center gap-2 text-xs font-semibold tracking-[0.25em] text-muted-foreground uppercase transition-colors duration-300 hover:text-foreground"
          >
            Ver modalidades
            <ArrowDown className="h-4 w-4 text-primary transition-transform duration-300 group-hover:translate-y-1" />
          </button>
        </motion.div>
      </motion.div>

      {/* Scroll indicator */}
      <motion.div
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ delay: 2.2, duration: 1 }}
        className="absolute bottom-8 left-1/2 z-10 flex -translate-x-1/2 flex-col items-center gap-3"
      >
        <span className="text-[10px] tracking-[0.4em] text-muted-foreground uppercase">
          Role
        </span>
        <div className="relative h-14 w-px overflow-hidden bg-border">
          <motion.span
            className="absolute left-0 h-5 w-px bg-primary"
            animate={{ y: [-20, 56] }}
            transition={{ duration: 1.4, repeat: Infinity, ease: "easeIn" }}
          />
        </div>
      </motion.div>
    </section>
  );
}
