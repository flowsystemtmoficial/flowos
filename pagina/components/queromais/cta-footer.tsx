"use client";

import { Instagram, MessageCircle, MapPin } from "lucide-react";
import { EmberParticles, Magnetic, Reveal, RevealText } from "@/components/queromais/aceternity";
import { openWithConfetti } from "@/components/queromais/confetti";
import { info } from "@/components/queromais/site-data";

export function CtaFooter() {
  return (
    <footer id="local" className="relative overflow-hidden border-t border-border">
      <div className="relative px-6 py-24 text-center sm:py-32">
        <EmberParticles count={12} />
        <div className="relative mx-auto max-w-3xl">
          <div className="mx-auto flex size-24 items-center justify-center overflow-hidden rounded-full border border-accent/40 bg-card">
            <img
              src={info.logo}
              alt={`Logo ${info.nome}`}
              className="h-full w-full object-cover"
              onError={(e) => {
                e.currentTarget.style.display = "none";
              }}
            />
          </div>
          <RevealText
            text="Bateu a fome? Quero mais!"
            className="mt-8 font-display text-4xl sm:text-6xl"
            wordClassName="queromais-text-gold-gradient"
          />
          <p className="mt-4 text-lg text-muted-foreground">
            Chame no WhatsApp e garanta o seu pedido.
          </p>
          <div className="mt-10 flex flex-wrap justify-center gap-4">
            <Magnetic>
              <a
                href={info.whatsapp}
                target="_blank"
                rel="noreferrer"
                onClick={(e) => openWithConfetti(e, info.whatsapp)}
                className="inline-flex items-center gap-2 rounded-full bg-[image:var(--gradient-gold)] px-7 py-3.5 font-semibold text-primary-foreground shadow-[var(--shadow-gold)]"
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
                <Instagram className="size-5" /> {info.instagramHandle}
              </a>
            </Magnetic>
          </div>

          <Reveal delay={0.15} className="mt-10">
            <div className="overflow-hidden rounded-2xl border border-border shadow-[var(--shadow-gold)]">
              <iframe
                title={`Mapa de ${info.nome}`}
                src={info.mapsEmbed}
                loading="lazy"
                className="h-64 w-full sm:h-80"
                style={{ border: 0 }}
                referrerPolicy="no-referrer-when-downgrade"
              />
            </div>
          </Reveal>
        </div>
      </div>

      <div className="relative border-t border-border px-6 py-8">
        <div className="mx-auto flex max-w-6xl flex-col items-center justify-between gap-4 text-sm text-muted-foreground sm:flex-row">
          <p>© {new Date().getFullYear()} Quero Mais Salgataria. Todos os direitos reservados.</p>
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
