import { motion } from "motion/react";
import heroImage from "@/assets/hero-studio.jpg";
import { Spotlight } from "@/components/ui/spotlight";
import { MaskedWords } from "@/components/ui/reveal";
import { scrollToId } from "@/hooks/use-smooth-scroll";

export function Hero() {
  return (
    <section className="relative flex min-h-svh items-end overflow-hidden">
      <img
        src={heroImage}
        alt="Interior do estúdio de tatuagem Corvo Negro à noite"
        width={1920}
        height={1088}
        className="absolute inset-0 h-full w-full object-cover opacity-55"
      />
      <div className="absolute inset-0 bg-gradient-to-t from-background via-background/80 to-background/40" />
      <Spotlight className="-top-40 left-0 text-primary md:-top-20 md:left-60" />

      <div className="relative z-10 mx-auto w-full max-w-6xl px-6 pb-24 pt-40">
        <motion.p
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          transition={{ duration: 0.8 }}
          className="mb-6 font-mono text-xs uppercase tracking-[0.4em] text-primary"
        >
          Corvo Negro — Estúdio de Tatuagem
        </motion.p>

        <h1 className="max-w-4xl text-5xl font-bold leading-[0.92] sm:text-7xl lg:text-8xl">
          <MaskedWords text="Sua pele," />
          <br />
          <span className="text-primary">
            <MaskedWords text="nossa assinatura." />
          </span>
        </h1>

        <motion.p
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.8, delay: 0.6 }}
          className="mt-8 max-w-xl text-base leading-relaxed text-muted-foreground"
        >
          Sessões privadas, agulha estéril e projeto autoral. Escolha o estilo, o
          artista e o horário — a gente cuida do resto.
        </motion.p>

        <motion.div
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.8, delay: 0.75 }}
          className="mt-10"
        >
          <button
            onClick={() => scrollToId("agendar")}
            className="group relative inline-flex items-center gap-3 bg-primary px-8 py-4 text-sm font-semibold uppercase tracking-[0.2em] text-primary-foreground transition-transform duration-300 hover:-translate-y-0.5"
            style={{ boxShadow: "var(--shadow-blood)" }}
          >
            Agendar sessão
            <span className="transition-transform duration-300 group-hover:translate-x-1">
              →
            </span>
          </button>
        </motion.div>
      </div>
    </section>
  );
}