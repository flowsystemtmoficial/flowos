"use client";

import type { ReactNode } from "react";
import { Counter, Reveal, RevealText, TiltCard } from "@/components/riva/aceternity";
import { images, info } from "@/components/riva/site-data";

export function Sobre() {
  return (
    <section id="sobre" className="relative mx-auto max-w-6xl px-6 py-24 sm:py-32">
      <div className="grid items-center gap-14 lg:grid-cols-2">
        <div>
          <Reveal>
            <span className="font-display text-sm tracking-[0.35em] text-accent uppercase">
              Sobre a casa
            </span>
          </Reveal>
          <RevealText
            text="Brasa acesa no coração de Itapipoca"
            className="mt-4 font-display text-4xl leading-tight sm:text-6xl"
          />
          <Reveal delay={0.15}>
            <p className="mt-6 text-lg text-muted-foreground">
              A Churrascaria O Riva fica na Praça da Prefeitura, um dos pontos mais movimentados do
              Centro. Salão coberto, bem ventilado e com espaço de sobra para família grande, turma
              de trabalho e comitiva de motoclube.
            </p>
          </Reveal>
          <Reveal delay={0.25}>
            <p className="mt-4 text-lg text-muted-foreground">
              Aqui o prato sai servido no capricho: carne na brasa, acompanhamentos fartos e aquele
              atendimento de cidade pequena. Come no local, leva para viagem ou pede pelo WhatsApp.
            </p>
          </Reveal>

          <div className="mt-10 grid grid-cols-3 gap-6">
            <Stat value={<Counter to={info.nota} decimals={1} />} label="Nota no Google" />
            <Stat value={<Counter to={info.criticas} suffix="+" />} label="Avaliações" />
            <Stat value={<Counter to={40} prefix="R$ " suffix="+" />} label="A partir de" />
          </div>
        </div>

        <Reveal delay={0.1}>
          <TiltCard className="relative">
            <div className="overflow-hidden rounded-3xl border border-border shadow-[var(--shadow-ember)]">
              <img
                src={images.fachadaVerde2}
                alt="Fachada verde da Churrascaria O Riva com mesas ao ar livre"
                loading="lazy"
                className="aspect-4/3 w-full object-cover"
              />
            </div>
            <div className="absolute -bottom-6 -left-6 hidden rounded-2xl border border-accent/40 bg-card/90 px-5 py-4 backdrop-blur sm:block">
              <p className="font-display text-2xl text-accent">{info.faixaPreco}</p>
              <p className="text-sm text-muted-foreground">Comer no local · Take away</p>
            </div>
          </TiltCard>
        </Reveal>
      </div>
    </section>
  );
}

function Stat({ value, label }: { value: ReactNode; label: string }) {
  return (
    <div>
      <p className="font-display text-4xl riva-text-ember-gradient sm:text-5xl">{value}</p>
      <p className="mt-1 text-sm text-muted-foreground">{label}</p>
    </div>
  );
}
