"use client";

import { useRef } from "react";
import { Cake, Croissant, IceCreamBowl } from "lucide-react";
import { Reveal, RevealText, TiltCard } from "@/components/queromais/aceternity";
import { categorias } from "@/components/queromais/site-data";

const icones = {
  salgados: Croissant,
  bolos: Cake,
  acai: IceCreamBowl,
};

export function Categorias() {
  const scrollerRef = useRef<HTMLDivElement>(null);
  const dragState = useRef({ down: false, startX: 0, startScroll: 0 });

  function onPointerDown(e: React.PointerEvent<HTMLDivElement>) {
    if (e.pointerType !== "mouse") return;
    const el = scrollerRef.current;
    if (!el) return;
    dragState.current = { down: true, startX: e.clientX, startScroll: el.scrollLeft };
    el.setPointerCapture(e.pointerId);
  }

  function onPointerMove(e: React.PointerEvent<HTMLDivElement>) {
    const el = scrollerRef.current;
    if (!el || !dragState.current.down) return;
    el.scrollLeft = dragState.current.startScroll - (e.clientX - dragState.current.startX);
  }

  function onPointerUp(e: React.PointerEvent<HTMLDivElement>) {
    dragState.current.down = false;
    scrollerRef.current?.releasePointerCapture(e.pointerId);
  }

  return (
    <section id="cardapio" className="pb-6 pt-6 sm:pb-8 sm:pt-8">
      <div className="mx-auto max-w-6xl px-6">
        <Reveal>
          <span className="font-display text-sm tracking-[0.35em] text-accent uppercase">
            Cardápio
          </span>
        </Reveal>
        <RevealText
          text="O que você encontra aqui"
          className="mt-4 font-display text-4xl sm:text-6xl"
        />
        <Reveal delay={0.1}>
          <p className="mt-4 max-w-xl text-muted-foreground">
            Salgateria, boleria e açaiteria em um só lugar — arraste para o lado e conheça tudo
            que preparamos pra sua festa, o evento ou aquele lanche da tarde.
          </p>
        </Reveal>
      </div>

      <Reveal delay={0.15}>
        <div
          ref={scrollerRef}
          onPointerDown={onPointerDown}
          onPointerMove={onPointerMove}
          onPointerUp={onPointerUp}
          onPointerLeave={onPointerUp}
          className="no-scrollbar mt-14 flex cursor-grab touch-pan-x gap-6 overflow-x-auto px-6 pb-2 scroll-px-6 active:cursor-grabbing sm:px-[max(1.5rem,calc((100vw-72rem)/2+1.5rem))]"
          style={{ scrollSnapType: "x proximity" }}
        >
          {categorias.map((c) => {
            const Icon = icones[c.slug as keyof typeof icones];
            return (
              <TiltCard
                key={c.slug}
                className="w-[280px] shrink-0 select-none overflow-hidden rounded-2xl border border-border bg-card/70 backdrop-blur sm:w-[320px]"
                style={{ scrollSnapAlign: "start" }}
              >
                <div className="relative aspect-[4/5] w-full overflow-hidden bg-gradient-to-b from-black/20 to-black/70">
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img
                    src={c.capa}
                    alt={c.nome}
                    loading="lazy"
                    draggable={false}
                    className="h-full w-full object-cover"
                    onError={(e) => {
                      e.currentTarget.style.display = "none";
                    }}
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-black/80 via-black/10 to-transparent" />
                  <span className="absolute left-4 top-4 flex size-10 items-center justify-center rounded-xl bg-[image:var(--gradient-gold)] text-primary-foreground shadow-[var(--shadow-gold)]">
                    <Icon className="size-5" />
                  </span>
                  <h3 className="absolute inset-x-0 bottom-0 p-5 font-display text-2xl text-white">
                    {c.nome}
                  </h3>
                </div>
                <p className="p-5 text-sm text-muted-foreground">{c.texto}</p>
              </TiltCard>
            );
          })}
        </div>
      </Reveal>
    </section>
  );
}
