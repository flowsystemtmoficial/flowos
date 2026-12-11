"use client";

import { useEffect, useState } from "react";
import { motion } from "motion/react";
import { MessageCircle, Star, Instagram } from "lucide-react";
import { Magnetic, Reveal } from "@/components/talentofino/aceternity";
import { horario, info } from "@/components/talentofino/site-data";

type Status = {
  open: boolean;
  title: string;
  subtitle: string;
  ctaLabel: string;
};

const diaCompleto: Record<string, string> = {
  "Segunda-feira": "segunda-feira",
  "Terça-feira": "terça-feira",
  "Quarta-feira": "quarta-feira",
  "Quinta-feira": "quinta-feira",
  "Sexta-feira": "sexta-feira",
  "Sábado": "sábado",
  "Domingo": "domingo",
};

function toMinutes(hhmm: string) {
  const [h, m] = hhmm.trim().split(":").map(Number);
  return h * 60 + m;
}

/** Reads the real weekly schedule and tells the visitor, live, whether the shop is open right now. */
function computeStatus(now: Date): Status {
  const idx = (now.getDay() + 6) % 7;
  const today = horario[idx];
  const nowMin = now.getHours() * 60 + now.getMinutes();

  if (today.aberto) {
    const [openStr, closeStr] = today.hora.split("–").map((s) => s.trim());
    const openMin = toMinutes(openStr);
    const closeMin = toMinutes(closeStr);

    if (nowMin >= openMin && nowMin < closeMin) {
      const left = closeMin - nowMin;
      const h = Math.floor(left / 60);
      const m = left % 60;
      const leftLabel = h > 0 ? `${h}h${m ? ` ${m}min` : ""}` : `${m}min`;
      return {
        open: true,
        title: "Estamos abertos agora",
        subtitle: `Fecha em ${leftLabel} · hoje até ${closeStr}`,
        ctaLabel: "Chamar agora no WhatsApp",
      };
    }

    if (nowMin < openMin) {
      return {
        open: false,
        title: "Fechado no momento",
        subtitle: `Abre hoje às ${openStr}`,
        ctaLabel: "Reservar meu horário",
      };
    }
  }

  for (let i = 1; i <= 7; i++) {
    const next = horario[(idx + i) % 7];
    if (next.aberto) {
      const [openStr] = next.hora.split("–").map((s) => s.trim());
      const dayLabel = i === 1 ? "amanhã" : diaCompleto[next.dia];
      return {
        open: false,
        title: "Fechado no momento",
        subtitle: `Abre ${dayLabel} às ${openStr}`,
        ctaLabel: "Reservar meu horário",
      };
    }
  }

  return {
    open: false,
    title: "Fechado no momento",
    subtitle: "Confira nossos horários abaixo",
    ctaLabel: "Falar no WhatsApp",
  };
}

/** Null until mounted — avoids an SSR/client clock mismatch. */
function useLiveStatus(): Status | null {
  const [status, setStatus] = useState<Status | null>(null);

  useEffect(() => {
    const tick = () => setStatus(computeStatus(new Date()));
    tick();
    const id = setInterval(tick, 60_000);
    return () => clearInterval(id);
  }, []);

  return status;
}

export function StatusCta() {
  const status = useLiveStatus();

  return (
    <section className="relative mx-auto max-w-2xl px-6 pb-6 pt-16 sm:pb-8 sm:pt-20">
      <Reveal>
        <div className="relative overflow-hidden rounded-3xl border border-accent/30 bg-card/80 p-6 text-center shadow-[var(--shadow-gold)] backdrop-blur-xl sm:p-8">
          <div className="flex items-center justify-center gap-2">
            <span className="relative flex size-2.5">
              {status?.open && (
                <motion.span
                  aria-hidden
                  className="absolute inline-flex h-full w-full rounded-full bg-emerald-400"
                  animate={{ scale: [1, 2.4], opacity: [0.7, 0] }}
                  transition={{ duration: 1.6, repeat: Infinity, ease: "easeOut" }}
                />
              )}
              <span
                className={`relative inline-flex size-2.5 rounded-full ${
                  status === null
                    ? "bg-muted-foreground/40"
                    : status.open
                      ? "bg-emerald-400"
                      : "bg-accent/70"
                }`}
              />
            </span>
            <span className="text-xs font-semibold uppercase tracking-[0.3em] text-muted-foreground">
              {status ? status.title : "Verificando horário"}
            </span>
          </div>

          <p className="mt-3 font-display text-2xl text-foreground sm:text-3xl">
            {status ? status.subtitle : "Cortes, barba e acabamento — hora marcada"}
          </p>

          <Magnetic className="mt-6 inline-block">
            <a
              href={info.whatsapp}
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-2 rounded-full bg-[image:var(--gradient-gold)] px-7 py-3.5 font-semibold text-primary-foreground shadow-[var(--shadow-gold)] transition-transform hover:scale-[1.03]"
            >
              <MessageCircle className="size-5" />
              {status?.ctaLabel ?? "Falar no WhatsApp"}
            </a>
          </Magnetic>

          <div className="mt-5 flex flex-wrap items-center justify-center gap-x-5 gap-y-2 text-xs text-muted-foreground">
            <span className="flex items-center gap-1.5">
              <Star className="size-3.5 fill-accent text-accent" />
              {info.nota.toString().replace(".", ",")} · {info.criticas} avaliações
            </span>
            <span className="flex items-center gap-1.5">
              <Instagram className="size-3.5 text-accent" />
              {info.seguidores} seguidores
            </span>
          </div>
        </div>
      </Reveal>
    </section>
  );
}
