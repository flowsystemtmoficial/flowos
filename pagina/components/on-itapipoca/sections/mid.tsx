"use client";

import { motion, useScroll, useTransform } from "motion/react";
import { useRef } from "react";
import { categorias, numeros, programacao } from "@/app/on-itapipoca/data/event";
import {
  Counter,
  Reveal,
  ScrollHighlightText,
  SpotlightArea,
  TiltCard,
  VelocityMarquee,
} from "@/components/on-itapipoca/motion-ui";

export function Marquee() {
  return (
    <div className="border-y border-border bg-ink py-5">
      <VelocityMarquee baseSpeed={45}>
        {["GI", "NO-GI", "ABSOLUTO", "KIDS", "MASTER", "SUPERLUTAS"].map((t) => (
          <span key={t} className="flex items-center">
            <span className="font-display px-6 text-4xl tracking-[0.15em] text-foreground/85 sm:text-6xl">
              {t}
            </span>
            <span className="size-2 rotate-45 bg-blood" />
          </span>
        ))}
      </VelocityMarquee>
    </div>
  );
}

export function Sobre() {
  return (
    <section id="sobre" className="relative mx-auto max-w-6xl px-6 py-28 sm:py-40">
      <Reveal>
        <p className="mb-8 text-xs tracking-[0.35em] text-blood uppercase">01 — O evento</p>
      </Reveal>
      <ScrollHighlightText
        className="font-display text-3xl leading-[1.15] text-foreground sm:text-5xl lg:text-6xl"
        text="Dois dias. Doze tatames. Uma única pergunta: quem aguenta o ritmo até o último minuto do absoluto? O OPEM Itapipoca reúne academias de todo o Nordeste em uma arena escura, com luz só onde importa — no combate."
      />

      <div className="mt-20 grid grid-cols-2 gap-px border border-border bg-border lg:grid-cols-4">
        {numeros.map((n, i) => (
          <Reveal key={n.label} delay={i * 0.08}>
            <SpotlightArea className="h-full bg-background p-8" color="var(--gold)">
              <div className="font-display text-5xl text-foreground sm:text-6xl">
                <Counter value={n.valor} prefixo={n.prefixo ?? ""} sufixo={n.sufixo} />
              </div>
              <div className="mt-3 text-xs tracking-[0.2em] text-muted-foreground uppercase">
                {n.label}
              </div>
            </SpotlightArea>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

export function Categorias() {
  return (
    <section id="categorias" className="relative bg-ink py-28 sm:py-36">
      <div className="mx-auto max-w-6xl px-6">
        <Reveal>
          <p className="mb-4 text-xs tracking-[0.35em] text-blood uppercase">02 — Categorias</p>
          <h2 className="font-display max-w-3xl text-5xl leading-[0.95] sm:text-7xl">
            Escolha sua guerra
          </h2>
        </Reveal>

        <div className="mt-16 grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
          {categorias.map((c, i) => (
            <Reveal key={c.titulo} delay={i * 0.07}>
              <TiltCard>
                <SpotlightArea className="h-full border border-border bg-card/60 p-8 backdrop-blur-sm transition-colors duration-500 hover:border-blood/60">
                  <span className="font-display text-7xl text-foreground/10 transition-colors duration-500 group-hover:text-blood/25">
                    {String(i + 1).padStart(2, "0")}
                  </span>
                  <h3 className="font-display mt-2 text-4xl tracking-wide text-foreground">
                    {c.titulo}
                  </h3>
                  <p className="mt-1 text-xs tracking-[0.2em] text-gold uppercase">{c.faixa}</p>
                  <p className="mt-4 text-sm leading-relaxed text-muted-foreground">{c.desc}</p>
                </SpotlightArea>
              </TiltCard>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}

export function Programacao() {
  const ref = useRef<HTMLDivElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end end"] });
  const x = useTransform(scrollYProgress, [0, 1], ["2%", "-72%"]);
  const barra = useTransform(scrollYProgress, [0, 1], ["0%", "100%"]);

  return (
    <section id="programacao" ref={ref} className="relative h-[380vh]">
      <div className="sticky top-0 flex h-screen flex-col justify-center overflow-hidden">
        <div className="mx-auto mb-10 w-full max-w-6xl px-6">
          <p className="mb-4 text-xs tracking-[0.35em] text-blood uppercase">03 — Programação</p>
          <h2 className="font-display text-5xl leading-[0.95] sm:text-7xl">Três dias de guerra</h2>
          <div className="mt-8 h-px w-full bg-border">
            <motion.div style={{ width: barra }} className="h-px bg-[image:var(--gradient-blood)]" />
          </div>
        </div>

        <motion.ol style={{ x }} className="flex gap-8 pl-6 sm:pl-[max(1.5rem,calc(50vw-36rem))]">
          {programacao.map((p) => (
            <li
              key={p.data + p.titulo}
              className="w-[85vw] shrink-0 border border-border bg-card/50 p-8 backdrop-blur-sm sm:w-[26rem]"
            >
              <div className="flex items-baseline justify-between">
                <span className="font-display text-3xl text-blood">{p.data}</span>
                <span className="text-xs tracking-[0.25em] text-muted-foreground uppercase">
                  {p.dia}
                </span>
              </div>
              <h3 className="font-display mt-4 text-4xl text-foreground">{p.titulo}</h3>
              <ul className="mt-6 space-y-3">
                {p.itens.map((item) => (
                  <li key={item} className="flex gap-3 text-sm text-muted-foreground">
                    <span className="mt-[0.45rem] size-1.5 shrink-0 rotate-45 bg-gold" />
                    {item}
                  </li>
                ))}
              </ul>
            </li>
          ))}
        </motion.ol>
      </div>
    </section>
  );
}
