"use client";

import { motion, useScroll, useTransform } from "motion/react";
import { useEffect, useRef, useState } from "react";
import { Check, Instagram, Youtube, Minus, Plus, MapPin, Loader2 } from "lucide-react";
import { evento, faq } from "@/app/(sites)/on-itapipoca/data/event";
import { MagneticButton, Reveal, SpotlightArea } from "@/components/on-itapipoca/motion-ui";
import { useOpemEvent } from "@/hooks/use-opem-event";
import {
  formatLotPeriod,
  formatLotPrice,
  lotCanRegister,
  lotProgressPercent,
  lotStatusLabel,
  type OpemPublicData,
} from "@/lib/opem-event";

function beltLabel(belt: string) {
  if (!belt) return "Atleta";
  return belt.toLowerCase().startsWith("faixa") ? belt : `Faixa ${belt}`;
}

export function Atletas() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start end", "end start"] });
  const { data, loading } = useOpemEvent();
  const atletas = data?.athletes ?? [];

  return (
    <section id="atletas" ref={ref} className="relative bg-ink py-28 sm:py-36">
      <div className="mx-auto max-w-6xl px-6">
        <Reveal>
          <p className="mb-4 text-xs tracking-[0.35em] text-blood uppercase">04 — Destaques</p>
          <h2 className="font-display text-5xl leading-[0.95] sm:text-7xl">Quem sobe no tatame</h2>
        </Reveal>

        {loading ? (
          <div className="mt-16 flex items-center justify-center gap-3 text-muted-foreground">
            <Loader2 className="size-5 animate-spin text-blood" />
            <span className="text-sm">Carregando atletas inscritos...</span>
          </div>
        ) : atletas.length === 0 ? (
          <div className="mt-16 border border-border bg-card/40 p-8 text-center text-sm text-muted-foreground">
            Os primeiros atletas inscritos aparecerão aqui em breve.
          </div>
        ) : (
          <div className={`mt-16 grid gap-6 ${atletas.length >= 3 ? "sm:grid-cols-3" : atletas.length === 2 ? "sm:grid-cols-2" : ""}`}>
            {atletas.map((a, i) => (
              <AtletaCard
                key={`${a.name}-${i}`}
                nome={a.name}
                faixa={beltLabel(a.belt)}
                img={a.photoUrl}
                index={i}
                progress={scrollYProgress}
              />
            ))}
          </div>
        )}
      </div>
    </section>
  );
}

function AtletaCard({
  nome,
  faixa,
  img,
  index,
  progress,
}: {
  nome: string;
  faixa: string;
  img: string;
  index: number;
  progress: ReturnType<typeof useScroll>["scrollYProgress"];
}) {
  const y = useTransform(progress, [0, 1], [index % 2 === 0 ? 60 : -20, index % 2 === 0 ? -60 : 20]);
  return (
    <motion.div style={{ y }}>
      <Reveal delay={index * 0.1}>
        <SpotlightArea className="relative overflow-hidden border border-border" strength={30}>
          <motion.img
            src={img}
            alt={`${nome} — ${faixa}`}
            width={800}
            height={1000}
            loading="lazy"
            whileHover={{ scale: 1.06 }}
            transition={{ duration: 0.9, ease: [0.16, 1, 0.3, 1] }}
            className="aspect-[4/5] w-full object-cover grayscale transition-[filter] duration-700 hover:grayscale-0"
          />
          <div className="pointer-events-none absolute inset-x-0 bottom-0 bg-[image:var(--gradient-fade)] p-6 pt-24">
            <h3 className="font-display text-3xl text-foreground">{nome}</h3>
            <p className="text-xs tracking-[0.2em] text-gold uppercase">{faixa}</p>
          </div>
        </SpotlightArea>
      </Reveal>
    </motion.div>
  );
}

export function Inscricao() {
  const [user, setUser] = useState<any>(null);
  const { data, currentLot, loading } = useOpemEvent();
  const lots = data?.lots ?? [];

  useEffect(() => {
    fetch("/api/auth/me")
      .then((res) => res.json())
      .then((authData) => {
        if (authData.success && authData.authenticated && authData.user) {
          setUser(authData.user);
        }
      })
      .catch(() => {});
  }, []);

  return (
    <section id="inscricao" className="mx-auto max-w-6xl px-6 py-28 sm:py-36">
      <Reveal>
        <p className="mb-4 text-xs tracking-[0.35em] text-blood uppercase">05 — Inscrição</p>
        <h2 className="font-display text-5xl leading-[0.95] sm:text-7xl">Lotes abertos</h2>
        {currentLot && (
          <p className="mt-4 text-sm text-muted-foreground">
            Lote vigente: <span className="text-foreground font-semibold">{currentLot.name}</span> por{" "}
            <span className="text-gold font-semibold">{formatLotPrice(currentLot.priceCents)}</span>
          </p>
        )}
      </Reveal>

      {loading ? (
        <div className="mt-16 flex items-center justify-center gap-3 text-muted-foreground">
          <Loader2 className="size-5 animate-spin text-blood" />
          <span className="text-sm">Carregando lotes...</span>
        </div>
      ) : lots.length === 0 ? (
        <div className="mt-16 border border-border bg-card/40 p-8 text-center text-sm text-muted-foreground">
          Os lotes de inscrição ainda não foram configurados. Volte em breve.
        </div>
      ) : (
        <div className={`mt-16 grid gap-6 ${lots.length >= 3 ? "lg:grid-cols-3" : lots.length === 2 ? "sm:grid-cols-2" : ""}`}>
          {lots.map((l, i) => {
            const isCurrent = l._id === data?.currentLotId;
            const canRegister = lotCanRegister(l);
            const period = formatLotPeriod(l.opensAt, l.closesAt);
            const progress = lotProgressPercent(l);

            return (
              <Reveal key={l._id} delay={i * 0.09}>
                <div
                  className={`flex h-full flex-col border p-8 ${
                    isCurrent
                      ? "border-blood bg-card shadow-[var(--shadow-blood)]"
                      : "border-border bg-card/40"
                  }`}
                >
                  <div className="flex items-center justify-between">
                    <h3 className="font-display text-3xl text-foreground">{l.name}</h3>
                    {isCurrent && (
                      <span className="bg-blood px-2 py-1 text-[0.6rem] tracking-[0.2em] text-primary-foreground uppercase">
                        Atual
                      </span>
                    )}
                  </div>
                  <div className="font-display mt-6 text-6xl text-foreground">{formatLotPrice(l.priceCents)}</div>
                  <p className="mt-2 text-xs tracking-[0.2em] text-muted-foreground uppercase">
                    {lotStatusLabel(l, isCurrent)}
                  </p>
                  {period && (
                    <p className="mt-2 text-[0.65rem] leading-relaxed text-muted-foreground">{period}</p>
                  )}
                  {l.maxRegistrations != null && (
                    <>
                      <p className="mt-3 text-xs text-muted-foreground">
                        {l.assignedCount}/{l.maxRegistrations} vagas
                      </p>
                      <div className="mt-2 h-1 w-full bg-secondary">
                        <motion.div
                          initial={{ width: 0 }}
                          whileInView={{ width: `${progress}%` }}
                          viewport={{ once: true }}
                          transition={{ duration: 1.4, ease: [0.16, 1, 0.3, 1] }}
                          className={isCurrent ? "h-1 bg-[image:var(--gradient-blood)]" : "h-1 bg-muted-foreground"}
                        />
                      </div>
                    </>
                  )}

                  <ul className="mt-8 flex-1 space-y-3">
                    <li className="flex gap-3 text-sm text-muted-foreground">
                      <Check className="mt-0.5 size-4 shrink-0 text-gold" />
                      Uma categoria
                    </li>
                    <li className="flex gap-3 text-sm text-muted-foreground">
                      <Check className="mt-0.5 size-4 shrink-0 text-gold" />
                      Kit atleta
                    </li>
                  </ul>

                  <MagneticButton
                    href={canRegister ? (user ? "/on-itapipoca/area-atleta" : "/on-itapipoca/cadastro") : "#inscricao"}
                    variant={isCurrent ? "primary" : "ghost"}
                    className="mt-8 w-full text-base"
                  >
                    {canRegister ? "Inscrever-se" : "Indisponível"}
                  </MagneticButton>
                </div>
              </Reveal>
            );
          })}
        </div>
      )}
    </section>
  );
}

export function Faq() {
  const [aberto, setAberto] = useState<number | null>(0);
  return (
    <section id="faq" className="bg-ink py-28 sm:py-36">
      <div className="mx-auto max-w-3xl px-6">
        <Reveal>
          <p className="mb-4 text-xs tracking-[0.35em] text-blood uppercase">06 — Dúvidas</p>
          <h2 className="font-display text-5xl leading-[0.95] sm:text-7xl">Perguntas frequentes</h2>
        </Reveal>

        <div className="mt-14 divide-y divide-border border-y border-border">
          {faq.map((f, i) => {
            const open = aberto === i;
            return (
              <div key={f.q}>
                <button
                  onClick={() => setAberto(open ? null : i)}
                  aria-expanded={open}
                  className="flex w-full items-center justify-between gap-6 py-6 text-left"
                >
                  <span className="font-display text-2xl text-foreground">{f.q}</span>
                  {open ? (
                    <Minus className="size-5 shrink-0 text-blood" />
                  ) : (
                    <Plus className="size-5 shrink-0 text-muted-foreground" />
                  )}
                </button>
                <motion.div
                  initial={false}
                  animate={{ height: open ? "auto" : 0, opacity: open ? 1 : 0 }}
                  transition={{ duration: 0.45, ease: [0.16, 1, 0.3, 1] }}
                  className="overflow-hidden"
                >
                  <p className="pb-6 text-sm leading-relaxed text-muted-foreground">{f.a}</p>
                </motion.div>
              </div>
            );
          })}
        </div>
      </div>
    </section>
  );
}

export function CtaFinal() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start end", "end end"] });
  const y = useTransform(scrollYProgress, [0, 1], [120, 0]);
  const opacity = useTransform(scrollYProgress, [0, 0.6], [0.2, 1]);

  const [user, setUser] = useState<any>(null);

  useEffect(() => {
    fetch("/api/auth/me")
      .then((res) => res.json())
      .then((data) => {
        if (data.success && data.authenticated && data.user) {
          setUser(data.user);
        }
      })
      .catch(() => {});
  }, []);

  return (
    <section ref={ref} className="relative overflow-hidden px-6 py-32 text-center sm:py-44">
      <div className="pointer-events-none absolute inset-x-0 top-1/2 h-96 -translate-y-1/2 bg-[radial-gradient(ellipse_at_center,color-mix(in_oklab,var(--blood)_20%,transparent),transparent_70%)]" />
      <motion.h2
        style={{ y, opacity }}
        className="font-display relative text-[16vw] leading-[0.82] text-foreground sm:text-[11rem]"
      >
        NOS VEMOS
        <br />
        <span className="text-stroke">NO TATAME</span>
      </motion.h2>
      <Reveal delay={0.1}>
        <div className="relative mt-12 flex justify-center gap-4 flex-wrap">
          {user ? (
            <MagneticButton href="/on-itapipoca/area-atleta">Acessar Área do Atleta</MagneticButton>
          ) : (
            <>
              <MagneticButton
                href="/on-itapipoca/login"
                variant="ghost"
              >
                Acessar Conta
              </MagneticButton>
              <MagneticButton
                href="/on-itapipoca/cadastro"
              >
                Fazer minha inscrição
              </MagneticButton>
            </>
          )}
        </div>
      </Reveal>
    </section>
  );
}

export function Rodape() {
  return (
    <footer className="border-t border-border bg-ink px-6 py-14">
      <div className="mx-auto flex max-w-6xl flex-col gap-8 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <p className="font-display text-3xl text-foreground">
            {evento.nome} <span className="text-blood">{evento.edicao}</span>
          </p>
          <p className="mt-3 flex items-start gap-2 text-sm text-muted-foreground">
            <MapPin className="mt-0.5 size-4 shrink-0 text-gold" />
            {evento.local} — {evento.endereco}
          </p>
          <p className="mt-1 text-sm text-muted-foreground">{evento.data}</p>
        </div>
        <div className="flex items-center gap-4">
          <a
            href="#topo"
            aria-label="Instagram do evento"
            className="border border-border p-3 text-muted-foreground transition-colors hover:border-blood hover:text-foreground"
          >
            <Instagram className="size-5" />
          </a>
          <a
            href="#topo"
            aria-label="YouTube do evento"
            className="border border-border p-3 text-muted-foreground transition-colors hover:border-blood hover:text-foreground"
          >
            <Youtube className="size-5" />
          </a>
        </div>
      </div>
      <p className="mx-auto mt-10 max-w-6xl text-xs text-muted-foreground">
        © 2026 {evento.nome}. Todos os direitos reservados.
      </p>
    </footer>
  );
}
