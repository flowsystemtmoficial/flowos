"use client";

import { motion } from "motion/react";
import { ArrowUpRight } from "lucide-react";
import { Reveal, TiltCard, SpotlightArea } from "@/components/on-itapipoca/motion-ui";
import { patrocinadores, contato } from "@/app/(sites)/on-itapipoca/data/event";

export function Patrocinadores() {
  if (patrocinadores.length === 0) return null;

  return (
    <section id="patrocinadores" className="relative bg-ink py-28 sm:py-36">
      <div className="mx-auto max-w-6xl px-6">
        <Reveal>
          <p className="mb-4 text-xs tracking-[0.35em] text-blood uppercase">09 — Patrocínio</p>
          <h2 className="font-display text-5xl leading-[0.95] sm:text-7xl">Quem banca o tatame</h2>
          <p className="mt-5 max-w-xl text-sm leading-relaxed text-muted-foreground">
            Marcas que sustentam a competição, os atletas e a estrutura do evento.
          </p>
        </Reveal>

        <div className="mt-16 grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-3">
          {patrocinadores.map((p, i) => (
            <Reveal key={p.nome} delay={i * 0.07}>
              <TiltCard className="h-full [transform-style:preserve-3d]">
                <SpotlightArea
                  className="h-full border border-border bg-card/50"
                  color={p.cor === "gold" ? "var(--gold)" : "var(--blood)"}
                  strength={26}
                >
                  <a
                    href={p.url}
                    target="_blank"
                    rel="noopener noreferrer sponsored"
                    className="flex h-full flex-col justify-between gap-10 p-8"
                  >
                    <div className="flex items-start justify-between gap-4">
                      <motion.div
                        style={{ transform: "translateZ(60px)" }}
                        className={`font-display grid size-20 shrink-0 place-items-center border text-3xl tracking-widest ${
                          p.cor === "gold"
                            ? "border-gold/40 text-gold"
                            : "border-blood/50 text-blood"
                        }`}
                      >
                        {p.sigla}
                      </motion.div>
                      <ArrowUpRight className="size-5 shrink-0 text-muted-foreground transition-colors group-hover:text-foreground" />
                    </div>
                    <div style={{ transform: "translateZ(35px)" }} className="min-w-0">
                      <p className="text-[0.65rem] tracking-[0.25em] text-muted-foreground uppercase">
                        {p.tipo}
                      </p>
                      <h3 className="font-display mt-2 text-3xl leading-none text-foreground">
                        {p.nome}
                      </h3>
                    </div>
                  </a>
                </SpotlightArea>
              </TiltCard>
            </Reveal>
          ))}
        </div>

        <Reveal delay={0.1}>
          <p className="mt-14 text-sm text-muted-foreground">
            Quer patrocinar a próxima edição?{" "}
            <a
              href={`https://wa.me/${contato.whatsapp}?text=${encodeURIComponent("Olá! Tenho interesse em patrocinar o OPEN ITAPIPOCA.")}`}
              target="_blank"
              rel="noopener noreferrer"
              className="story-link text-gold"
            >
              Fale com a organização
            </a>
            .
          </p>
        </Reveal>
      </div>
    </section>
  );
}
