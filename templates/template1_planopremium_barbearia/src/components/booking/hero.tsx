import { motion } from "motion/react";
import heroVideo from "@/assets/hero-video.mp4.asset.json";
import heroPoster from "@/assets/hero-barbershop.jpg";
import { Spotlight } from "@/components/ui/aceternity/spotlight";
import { TextGenerateEffect } from "@/components/ui/aceternity/text-generate-effect";

export function Hero() {
  return (
    <section id="topo" className="relative flex min-h-[90vh] items-center overflow-hidden">
      <Spotlight />

      {/* Video background with poster fallback */}
      <div className="absolute inset-0 z-0">
        <img
          src={heroPoster}
          alt=""
          className="h-full w-full object-cover object-center"
        />
        <div className="pointer-events-none absolute inset-0 bg-gradient-to-r from-background/70 via-background/30 to-transparent" />
        <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-background via-background/20 to-transparent" />
      </div>

      <div className="relative z-10 mx-auto w-full max-w-6xl px-6 py-32">
        <div className="max-w-2xl">
          <motion.p
            initial={{ opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.6 }}
            className="text-xs tracking-[0.4em] text-primary uppercase"
          >
            Barbearia · Fortaleza
          </motion.p>
          <h1 className="mt-6 text-5xl leading-[1.05] font-semibold md:text-6xl lg:text-7xl">
            <TextGenerateEffect words="Seu horário" className="text-foreground" />
            <span className="block text-primary">
              <TextGenerateEffect words="reservado no detalhe." delay={0.35} />
            </span>
          </h1>
          <motion.p
            initial={{ opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.7, delay: 0.7 }}
            className="mt-6 max-w-md text-base leading-relaxed text-muted-foreground"
          >
            Corte, barba e ritual completo com toalha quente. Escolha o serviço, o barbeiro e o
            horário — leva menos de um minuto.
          </motion.p>
          <motion.a
            href="#agendar"
            initial={{ opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.7, delay: 0.9 }}
            whileHover={{ scale: 1.03 }}
            className="mt-10 inline-flex items-center rounded-sm bg-gradient-gold px-8 py-4 text-sm font-semibold tracking-[0.2em] text-primary-foreground uppercase shadow-gold"
          >
            Agendar horário
          </motion.a>
        </div>

        <motion.div
          initial={{ opacity: 0, x: 20 }}
          animate={{ opacity: 1, x: 0 }}
          transition={{ duration: 0.8, delay: 1.1 }}
          className="absolute bottom-10 right-6 hidden rounded-sm border border-primary/30 bg-card/80 px-6 py-4 backdrop-blur md:block"
        >
          <p className="text-xs tracking-[0.25em] text-muted-foreground uppercase">Hoje</p>
          <p className="mt-1 font-display text-xl text-primary">4 horários livres</p>
        </motion.div>
      </div>
    </section>
  );
}