"use client";

import { motion } from "motion/react";
import { Star, Quote } from "lucide-react";
import { Reveal, RevealText } from "@/components/riva/aceternity";
import { depoimentos, info } from "@/components/riva/site-data";

export function Depoimentos() {
  return (
    <section id="avaliacoes" className="relative overflow-hidden py-24 sm:py-32">
      <div className="absolute inset-0 bg-[image:var(--gradient-night)] opacity-60" />
      <div className="relative mx-auto max-w-6xl px-6">
        <div className="flex flex-wrap items-end justify-between gap-6">
          <div>
            <Reveal>
              <span className="font-display text-sm tracking-[0.35em] text-accent uppercase">
                Quem vem, volta
              </span>
            </Reveal>
            <RevealText
              text="O que dizem no Google"
              className="mt-4 font-display text-4xl sm:text-6xl"
            />
          </div>
          <Reveal delay={0.15}>
            <div className="flex items-center gap-3 rounded-2xl border border-border bg-card/70 px-5 py-4 backdrop-blur">
              <span className="font-display text-5xl riva-text-ember-gradient">
                {info.nota.toString().replace(".", ",")}
              </span>
              <div>
                <div className="flex gap-0.5">
                  {[0, 1, 2, 3].map((i) => (
                    <Star key={i} className="size-4 fill-accent text-accent" />
                  ))}
                  <Star className="size-4 text-accent" />
                </div>
                <p className="text-sm text-muted-foreground">{info.criticas} avaliações</p>
              </div>
            </div>
          </Reveal>
        </div>

        <div className="mt-14 grid gap-6 lg:grid-cols-3">
          {depoimentos.map((d, i) => (
            <motion.blockquote
              key={d.nome}
              initial={{ opacity: 0, y: 32, rotate: i % 2 ? 1.5 : -1.5 }}
              whileInView={{ opacity: 1, y: 0, rotate: 0 }}
              whileHover={{ y: -6 }}
              viewport={{ once: true, margin: "-60px" }}
              transition={{ duration: 0.65, delay: i * 0.1, ease: [0.22, 1, 0.36, 1] }}
              className="rounded-2xl border border-border bg-card/70 p-6 backdrop-blur"
            >
              <Quote className="size-8 text-accent/60" />
              <p className="mt-4 text-lg text-foreground/90">{d.texto}</p>
              <footer className="mt-6 flex items-center gap-3">
                <div className="flex size-10 items-center justify-center rounded-full bg-[image:var(--gradient-ember)] font-display text-lg text-ember-foreground">
                  {d.nome.charAt(0)}
                </div>
                <div>
                  <p className="font-semibold">{d.nome}</p>
                  <p className="text-sm text-muted-foreground">{d.meta}</p>
                </div>
              </footer>
            </motion.blockquote>
          ))}
        </div>
      </div>
    </section>
  );
}
