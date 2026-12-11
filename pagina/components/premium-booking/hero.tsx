"use client";

import { motion } from "framer-motion";
import { Spotlight } from "@/components/ui/spotlight";
import { MaskedWords } from "@/components/ui/reveal";

interface HeroProps {
  organizationName: string;
  businessType: 'barber' | 'tattoo';
}

export function Hero({ organizationName, businessType }: HeroProps) {
  const isBarber = businessType === "barber";
  const heroImage = isBarber 
    ? "/assets/barbearia/hero-barbershop.jpg" 
    : "/assets/tatuagem/hero-studio.jpg";

  const handleScrollToBooking = () => {
    const el = document.getElementById("agendar");
    if (el) el.scrollIntoView({ behavior: "smooth" });
  };

  return (
    <section className="relative flex min-h-svh items-end overflow-hidden">
      {isBarber ? (
        <img
          src={heroImage}
          alt={`Interior da barbearia ${organizationName}`}
          width={1920}
          height={1088}
          className="absolute inset-0 h-full w-full object-cover opacity-55"
        />
      ) : (
        <video
          autoPlay
          muted
          loop
          playsInline
          className="absolute inset-0 h-full w-full object-cover opacity-35"
        >
          <source src="/assets/tatuagem/hero-video.mp4" type="video/mp4" />
          <img
            src={heroImage}
            alt={`Interior do estúdio de tatuagem ${organizationName}`}
            className="absolute inset-0 h-full w-full object-cover"
          />
        </video>
      )}
      <div className="absolute inset-0 bg-gradient-to-t from-background via-background/80 to-background/40" />
      <Spotlight className="-top-40 left-0 text-primary md:-top-20 md:left-60" />

      <div className="relative z-10 mx-auto w-full max-w-6xl px-6 pb-24 pt-40">
        <motion.p
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          transition={{ duration: 0.8 }}
          className="mb-6 font-mono text-xs uppercase tracking-[0.4em] text-primary"
        >
          {organizationName} — {isBarber ? "Barbearia Premium" : "Estúdio de Tatuagem"}
        </motion.p>

        <h1 className="max-w-4xl text-5xl font-bold leading-[0.92] sm:text-7xl lg:text-8xl text-white">
          <MaskedWords text={isBarber ? "Estilo único," : "Sua pele,"} />
          <br />
          <span className="text-primary">
            <MaskedWords text={isBarber ? "sua melhor versão." : "nossa assinatura."} />
          </span>
        </h1>

        <motion.p
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.8, delay: 0.6 }}
          className="mt-8 max-w-xl text-base leading-relaxed text-muted-foreground"
        >
          {isBarber 
            ? "Corte de cabelo, barba alinhada com toalha quente e tratamentos de alta performance. Agende seu horário com nossos profissionais."
            : "Sessões privadas, agulha estéril e projeto autoral. Escolha o estilo, o artista e o horário — a gente cuida do resto."
          }
        </motion.p>

        <motion.div
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.8, delay: 0.75 }}
          className="mt-10"
        >
          <button
            onClick={handleScrollToBooking}
            className="group relative inline-flex items-center gap-3 bg-primary px-8 py-4 text-sm font-semibold uppercase tracking-[0.2em] text-primary-foreground transition-transform duration-300 hover:-translate-y-0.5 cursor-pointer"
            style={{ boxShadow: "var(--shadow-blood)" }}
          >
            {isBarber ? "Agendar Horário" : "Agendar Sessão"}
            <span className="transition-transform duration-300 group-hover:translate-x-1">
              →
            </span>
          </button>
        </motion.div>
      </div>
    </section>
  );
}
