"use client";

import Link from "next/link";
import { BookOpen, MessageCircle } from "lucide-react";
import { Embers, Reveal, TiltCard } from "@/components/riva/aceternity";
import { info } from "@/components/riva/site-data";
import { MENU_DESTAQUES } from "@/components/riva/menu-data";

export function CardapioDestaques() {
  return (
    <section className="relative py-24">
      <Embers count={14} />
      <div className="relative mx-auto max-w-6xl px-6">
        <Reveal className="text-center">
          <span className="text-xs font-bold uppercase tracking-[0.3em] text-accent">Da brasa pra mesa</span>
          <h2 className="mt-4 font-display text-4xl uppercase md:text-6xl">Destaques do cardápio</h2>
          <p className="mt-4 text-muted-foreground">{info.faixaPreco}</p>
        </Reveal>

        <div className="mt-16 grid gap-8 sm:grid-cols-2 lg:grid-cols-4">
          {MENU_DESTAQUES.map((item, i) => (
            <Reveal key={item.id} delay={i * 0.08}>
              <TiltCard className="group h-full overflow-hidden rounded-3xl border border-border bg-card">
                {item.img && (
                  <div className="relative h-56 overflow-hidden">
                    <img
                      src={item.img}
                      alt={item.nome}
                      loading="lazy"
                      className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-110"
                    />
                    <div className="absolute inset-0 bg-gradient-to-t from-card to-transparent opacity-70" />
                  </div>
                )}
                <div className="p-6">
                  <h3 className="text-xl font-display uppercase text-accent">{item.nome}</h3>
                  <p className="mt-2 text-sm text-muted-foreground">{item.descricao}</p>
                </div>
              </TiltCard>
            </Reveal>
          ))}
        </div>

        <Reveal delay={0.2} className="mt-14 flex flex-wrap items-center justify-center gap-4">
          <Link
            href="/riva/cardapio"
            className="inline-flex items-center gap-2 rounded-full bg-[image:var(--gradient-ember)] px-8 py-4 text-sm font-bold uppercase tracking-wider text-ember-foreground shadow-[var(--shadow-ember)] transition-transform hover:scale-105"
          >
            <BookOpen className="h-4 w-4" />
            Abrir cardápio digital
          </Link>
          <a
            href={info.whatsapp}
            target="_blank"
            rel="noreferrer"
            className="inline-flex items-center gap-2 rounded-full border border-accent/50 px-8 py-4 text-sm font-bold uppercase tracking-wider text-accent transition-colors hover:bg-accent/10"
          >
            <MessageCircle className="h-4 w-4" />
            Pedir pelo WhatsApp
          </a>
        </Reveal>
      </div>
    </section>
  );
}
