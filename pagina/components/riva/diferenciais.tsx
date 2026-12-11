"use client";

import { Flame } from "lucide-react";
import { Reveal, RevealText, SpotlightCard } from "@/components/riva/aceternity";
import { diferenciais } from "@/components/riva/site-data";

export function Diferenciais() {
  return (
    <section id="experiencia" className="mx-auto max-w-6xl px-6 py-24 sm:py-32">
      <Reveal>
        <span className="font-display text-sm tracking-[0.35em] text-accent uppercase">
          A experiência
        </span>
      </Reveal>
      <RevealText
        text="Do jeito que você quiser comer"
        className="mt-4 font-display text-4xl sm:text-6xl"
      />

      <div className="mt-14 grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
        {diferenciais.map((d, i) => (
          <Reveal key={d.titulo} delay={i * 0.07}>
            <SpotlightCard className="h-full">
              <Flame className="size-7 text-accent" />
              <h3 className="mt-4 font-display text-2xl">{d.titulo}</h3>
              <p className="mt-2 text-muted-foreground">{d.texto}</p>
            </SpotlightCard>
          </Reveal>
        ))}
      </div>
    </section>
  );
}
