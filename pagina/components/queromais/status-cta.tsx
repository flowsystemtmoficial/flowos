"use client";

import { MessageCircle, Star, Instagram } from "lucide-react";
import { Magnetic, Reveal } from "@/components/queromais/aceternity";
import { openWithConfetti } from "@/components/queromais/confetti";
import { info } from "@/components/queromais/site-data";

export function StatusCta() {
  return (
    <section className="relative mx-auto max-w-2xl px-6 pb-6 pt-16 sm:pb-8 sm:pt-20">
      <Reveal>
        <div className="relative overflow-hidden rounded-3xl border border-accent/30 bg-card/80 p-6 text-center shadow-[var(--shadow-gold)] backdrop-blur-xl sm:p-8">
          <p className="font-display text-2xl text-foreground sm:text-3xl">
            Bateu a vontade? Chama no WhatsApp
          </p>
          <p className="mt-2 text-sm text-muted-foreground">
            Confirme o horário do dia e faça seu pedido de salgados, bolo ou açaí.
          </p>

          <Magnetic className="mt-6 inline-block">
            <a
              href={info.whatsapp}
              target="_blank"
              rel="noreferrer"
              onClick={(e) => openWithConfetti(e, info.whatsapp)}
              className="inline-flex items-center gap-2 rounded-full bg-[image:var(--gradient-gold)] px-7 py-3.5 font-semibold text-primary-foreground shadow-[var(--shadow-gold)] transition-transform hover:scale-[1.03]"
            >
              <MessageCircle className="size-5" />
              Falar no WhatsApp
            </a>
          </Magnetic>

          <div className="mt-5 flex flex-wrap items-center justify-center gap-x-5 gap-y-2 text-xs text-muted-foreground">
            <span className="flex items-center gap-1.5">
              <Star className="size-3.5 fill-accent text-accent" />
              {info.nota.toString().replace(".", ",")} no Google
            </span>
            <span className="flex items-center gap-1.5">
              <Instagram className="size-3.5 text-accent" />
              {info.seguidores.toLocaleString("pt-BR")} seguidores
            </span>
          </div>
        </div>
      </Reveal>
    </section>
  );
}
