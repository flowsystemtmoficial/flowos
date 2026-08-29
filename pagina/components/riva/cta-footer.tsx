"use client";

import { Instagram, MessageCircle, MapPin } from "lucide-react";
import { Embers, Magnetic, RevealText } from "@/components/riva/aceternity";
import { images, info } from "@/components/riva/site-data";

export function CtaFooter() {
  return (
    <footer className="relative overflow-hidden border-t border-border">
      <div className="riva-grain relative px-6 py-24 text-center sm:py-32">
        <div className="absolute inset-0 bg-[image:var(--gradient-night)]" />
        <Embers count={14} />
        <div className="relative mx-auto max-w-3xl">
          <img
            src={images.logo}
            alt="Logotipo da Churrascaria O Riva"
            loading="lazy"
            className="mx-auto size-24 rounded-2xl border border-accent/40 object-cover"
          />
          <RevealText
            text="Bora comer no Riva?"
            className="mt-8 font-display text-5xl sm:text-7xl"
            wordClassName="riva-text-ember-gradient"
          />
          <p className="mt-4 text-lg text-muted-foreground">
            Chame no WhatsApp e garanta a sua mesa — ou peça para viagem.
          </p>
          <div className="mt-10 flex flex-wrap justify-center gap-4">
            <Magnetic>
              <a
                href={info.whatsapp}
                target="_blank"
                rel="noreferrer"
                className="inline-flex items-center gap-2 rounded-full bg-[image:var(--gradient-ember)] px-7 py-3.5 font-semibold text-ember-foreground shadow-[var(--shadow-ember)]"
              >
                <MessageCircle className="size-5" /> {info.telefone}
              </a>
            </Magnetic>
            <Magnetic>
              <a
                href={info.instagram}
                target="_blank"
                rel="noreferrer"
                className="inline-flex items-center gap-2 rounded-full border border-border bg-card/60 px-7 py-3.5 font-semibold backdrop-blur transition-colors hover:border-accent/60"
              >
                <Instagram className="size-5" /> @churrascariaoriva
              </a>
            </Magnetic>
          </div>
        </div>
      </div>

      <div className="relative border-t border-border px-6 py-8">
        <div className="mx-auto flex max-w-6xl flex-col items-center justify-between gap-4 text-sm text-muted-foreground sm:flex-row">
          <p>© {new Date().getFullYear()} Churrascaria O Riva. Todos os direitos reservados.</p>
          <a
            href={info.maps}
            target="_blank"
            rel="noreferrer"
            className="inline-flex items-center gap-2 hover:text-accent"
          >
            <MapPin className="size-4" /> {info.endereco}
          </a>
        </div>
      </div>
    </footer>
  );
}
