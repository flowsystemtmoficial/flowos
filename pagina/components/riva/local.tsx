"use client";

import type { ReactNode } from "react";
import { Clock, MapPin, Phone, CreditCard } from "lucide-react";
import { Reveal, RevealText } from "@/components/riva/aceternity";
import { info } from "@/components/riva/site-data";

export function Local() {
  return (
    <section id="local" className="mx-auto max-w-6xl px-6 py-24 sm:py-32">
      <Reveal>
        <span className="font-display text-sm tracking-[0.35em] text-accent uppercase">
          Onde nos encontrar
        </span>
      </Reveal>
      <RevealText
        text="Praça da Prefeitura, Itapipoca — CE"
        className="mt-4 font-display text-4xl sm:text-6xl"
      />

      <div className="mt-14 grid gap-8 lg:grid-cols-[1fr_1.2fr]">
        <div className="grid gap-4">
          <InfoCard icon={<MapPin className="size-5 text-accent" />} title="Endereço">
            {info.endereco}
          </InfoCard>
          <InfoCard icon={<Clock className="size-5 text-accent" />} title="Horário">
            {info.horario}
          </InfoCard>
          <InfoCard icon={<Phone className="size-5 text-accent" />} title="Telefone / WhatsApp">
            <a href={info.telefoneLink} className="hover:text-accent">
              {info.telefone}
            </a>
          </InfoCard>
          <InfoCard icon={<CreditCard className="size-5 text-accent" />} title="Pagamento">
            Pix, cartão de crédito e débito · {info.faixaPreco}
          </InfoCard>
        </div>

        <Reveal delay={0.1}>
          <div className="h-full min-h-80 overflow-hidden rounded-2xl border border-border shadow-[var(--shadow-ember)]">
            <iframe
              title="Mapa da Churrascaria O Riva"
              src={info.mapsEmbed}
              loading="lazy"
              className="h-full min-h-80 w-full"
              referrerPolicy="no-referrer-when-downgrade"
            />
          </div>
        </Reveal>
      </div>
    </section>
  );
}

function InfoCard({
  icon,
  title,
  children,
}: {
  icon: ReactNode;
  title: string;
  children: ReactNode;
}) {
  return (
    <Reveal>
      <div className="flex gap-4 rounded-2xl border border-border bg-card/60 p-5 backdrop-blur">
        <div className="mt-0.5">{icon}</div>
        <div>
          <p className="font-display text-xl">{title}</p>
          <p className="text-muted-foreground">{children}</p>
        </div>
      </div>
    </Reveal>
  );
}
