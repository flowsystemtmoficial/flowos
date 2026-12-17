"use client";

import { motion } from "motion/react";
import { Clock, MapPin, Navigation } from "lucide-react";
import { Reveal } from "@/components/on-itapipoca/motion-ui";
import { evento, horarios, mapa } from "@/app/(sites)/on-itapipoca/data/event";

export function Local() {
  return (
    <section id="local" className="mx-auto max-w-6xl px-6 py-28 sm:py-36">
      <Reveal>
        <p className="mb-4 text-xs tracking-[0.35em] text-blood uppercase">08 — Local</p>
        <h2 className="font-display text-5xl leading-[0.95] sm:text-7xl">Onde a guerra acontece</h2>
      </Reveal>

      <div className="mt-16 grid gap-8 lg:grid-cols-[1.15fr_1fr]">
        <motion.div
          initial={{ opacity: 0, scale: 0.96, filter: "blur(12px)" }}
          whileInView={{ opacity: 1, scale: 1, filter: "blur(0px)" }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 1, ease: [0.16, 1, 0.3, 1] }}
          className="relative overflow-hidden border border-border"
        >
          <iframe
            title={`Mapa do ${evento.local}`}
            src={mapa.embed}
            loading="lazy"
            referrerPolicy="no-referrer-when-downgrade"
            className="h-[320px] w-full grayscale contrast-125 transition-[filter] duration-700 hover:grayscale-0 sm:h-[460px]"
          />
          <div className="pointer-events-none absolute inset-0 border border-blood/20" />
        </motion.div>

        <div className="flex flex-col gap-6">
          <Reveal delay={0.1}>
            <div className="border border-border bg-card/40 p-8">
              <MapPin className="size-6 text-gold" />
              <h3 className="font-display mt-4 text-3xl text-foreground">{evento.local}</h3>
              <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
                {evento.endereco}
                <br />
                {evento.cidade}
              </p>
              <a
                href={mapa.rotas}
                target="_blank"
                rel="noopener noreferrer"
                className="font-display mt-6 inline-flex items-center gap-2 bg-blood px-6 py-3 text-lg tracking-widest text-primary-foreground uppercase transition-colors hover:bg-blood-glow"
              >
                <Navigation className="size-5" />
                Traçar rota no Google Maps
              </a>
            </div>
          </Reveal>

          <Reveal delay={0.2}>
            <div className="border border-border bg-card/40 p-8">
              <Clock className="size-6 text-gold" />
              <h3 className="font-display mt-4 text-3xl text-foreground">Horários</h3>
              <ul className="mt-5 divide-y divide-border">
                {horarios.map((h, i) => (
                  <motion.li
                    key={h.dia}
                    initial={{ opacity: 0, x: -16 }}
                    whileInView={{ opacity: 1, x: 0 }}
                    viewport={{ once: true }}
                    transition={{ duration: 0.6, delay: i * 0.08, ease: [0.16, 1, 0.3, 1] }}
                    className="grid grid-cols-[minmax(0,1fr)_auto] items-baseline gap-3 py-3"
                  >
                    <div className="min-w-0">
                      <p className="truncate text-sm text-foreground">{h.dia}</p>
                      <p className="truncate text-xs text-muted-foreground">{h.nota}</p>
                    </div>
                    <span className="shrink-0 text-xs tracking-[0.2em] text-gold uppercase">
                      {h.horario}
                    </span>
                  </motion.li>
                ))}
              </ul>
            </div>
          </Reveal>
        </div>
      </div>
    </section>
  );
}
