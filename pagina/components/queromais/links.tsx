"use client";

import { motion } from "motion/react";
import { Reveal, SpotlightCard } from "@/components/queromais/aceternity";
import { openWithConfetti } from "@/components/queromais/confetti";
import { info } from "@/components/queromais/site-data";

const links = [
  {
    href: info.whatsapp,
    cover: "/images/talentofino/cover-whatsapp.jpg",
    label: "Pedir pelo WhatsApp",
    hint: "Resposta rápida · faça seu pedido",
    confetti: true,
  },
  {
    href: info.instagram,
    cover: "/images/talentofino/cover-instagram.jpg",
    label: info.instagramHandle,
    hint: `${info.seguidores.toLocaleString("pt-BR")} seguidores acompanham a gente`,
  },
  {
    href: info.avaliar,
    cover: "/images/talentofino/cover-google.jpg",
    label: `Nota ${info.nota.toString().replace(".", ",")} no Google`,
    hint: "Deixe sua avaliação em 1 clique",
  },
];

export function Links() {
  return (
    <section id="links" className="mx-auto max-w-2xl px-6 pb-6 pt-6 sm:pb-8 sm:pt-8">
      <div className="space-y-3">
        {links.map((l, i) => (
          <Reveal key={l.label} delay={i * 0.06}>
            <SpotlightCard className="group h-24 overflow-hidden p-0 sm:h-28">
              <a
                href={l.href}
                target="_blank"
                rel="noopener noreferrer"
                onClick={l.confetti ? (e) => openWithConfetti(e, l.href) : undefined}
                className="flex h-24 items-stretch sm:h-28"
              >
                <span className="relative w-24 shrink-0 overflow-hidden sm:w-28">
                  <motion.img
                    src={l.cover}
                    alt=""
                    aria-hidden
                    loading="lazy"
                    width={360}
                    height={360}
                    className="h-full w-full object-cover opacity-90 transition-transform duration-700 group-hover:scale-105"
                  />
                  <span
                    aria-hidden
                    className="absolute inset-0 bg-gradient-to-r from-transparent to-card/25"
                  />
                </span>
                <span className="flex flex-1 items-center gap-3 px-4">
                  <span className="min-w-0 flex-1">
                    <span className="block font-semibold text-foreground">{l.label}</span>
                    <span className="block truncate text-sm text-muted-foreground">{l.hint}</span>
                  </span>
                  <motion.span
                    aria-hidden
                    className="shrink-0 text-accent transition-transform duration-300 group-hover:translate-x-1"
                  >
                    →
                  </motion.span>
                </span>
              </a>
            </SpotlightCard>
          </Reveal>
        ))}
      </div>
    </section>
  );
}
