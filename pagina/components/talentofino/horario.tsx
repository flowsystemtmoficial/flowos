"use client";

import { motion } from "motion/react";
import { Reveal, RevealText } from "@/components/talentofino/aceternity";
import { horario } from "@/components/talentofino/site-data";

export function Horario() {
  return (
    <section id="horario" className="pb-6 pt-6 sm:pb-8 sm:pt-8">
      <div className="mx-auto max-w-2xl px-6 text-center">
        <Reveal>
          <span className="font-display text-sm tracking-[0.35em] text-accent uppercase">
            Funcionamento
          </span>
        </Reveal>
        <RevealText
          text="Horário de Atendimento"
          className="mt-4 font-display text-4xl sm:text-6xl"
        />

        <div className="mt-12 divide-y divide-border overflow-hidden rounded-2xl border border-border bg-card/60 backdrop-blur">
          {horario.map((h, i) => (
            <motion.div
              key={h.dia}
              initial={{ opacity: 0, x: -24 }}
              whileInView={{ opacity: 1, x: 0 }}
              viewport={{ once: true, margin: "-40px" }}
              transition={{ duration: 0.5, delay: i * 0.06 }}
              className="flex items-center justify-between px-6 py-4"
            >
              <span className="text-sm font-medium text-foreground/80 sm:text-base">{h.dia}</span>
              <span
                className={
                  h.aberto
                    ? "text-sm font-semibold text-foreground sm:text-base"
                    : "text-sm font-semibold text-muted-foreground/60 sm:text-base"
                }
              >
                {h.hora}
              </span>
            </motion.div>
          ))}
        </div>
      </div>
    </section>
  );
}
