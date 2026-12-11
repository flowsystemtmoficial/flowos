"use client";

import { motion } from "motion/react";
import { Quote } from "lucide-react";
import { Reveal, RevealText } from "@/components/talentofino/aceternity";
import { depoimentos } from "@/components/talentofino/site-data";

export function Depoimentos() {
  const track = [...depoimentos, ...depoimentos];

  return (
    <section id="avaliacoes" className="pb-24 pt-6 sm:pb-32 sm:pt-8">
      <div className="mx-auto max-w-6xl px-6">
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

      <Reveal delay={0.1} className="relative mt-14">
        <div className="relative overflow-hidden [mask-image:linear-gradient(to_right,transparent,black_8%,black_92%,transparent)]">
          <motion.div
            className="flex w-max gap-6 px-6"
            animate={{ x: ["0%", "-50%"] }}
            transition={{ duration: depoimentos.length * 9, repeat: Infinity, ease: "linear" }}
          >
            {track.map((d, i) => (
              <blockquote
                key={`${d.nome}-${i}`}
                className="w-[320px] shrink-0 rounded-2xl border border-border bg-card/70 p-6 backdrop-blur sm:w-[380px]"
              >
                <Quote className="size-8 text-accent/60" />
                <p className="mt-4 text-lg text-foreground/90">{d.texto}</p>
                <footer className="mt-6 flex items-center gap-3">
                  <div className="flex size-10 shrink-0 items-center justify-center rounded-full bg-[image:var(--gradient-gold)] font-display text-lg text-primary-foreground">
                    {d.nome.charAt(0)}
                  </div>
                  <div>
                    <p className="font-semibold">{d.nome}</p>
                    <p className="text-sm text-muted-foreground">{d.meta}</p>
                  </div>
                </footer>
              </blockquote>
            ))}
          </motion.div>
        </div>
      </Reveal>
    </section>
  );
}
