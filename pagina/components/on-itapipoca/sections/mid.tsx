"use client";

import { motion, useScroll, useTransform } from "motion/react";
import { useRef, useState, useEffect } from "react";
import { categorias, numeros } from "@/app/(sites)/on-itapipoca/data/event";
import { useOpemEvent } from "@/hooks/use-opem-event";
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
      <VelocityMarquee baseSpeed={5}>
        {["GI", "NO-GI", "ABSOLUTO", "KIDS"].map((t) => (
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
  const { data } = useOpemEvent();
  const statsNumeros = numeros.map((n) => {
    if (n.label === "Atletas inscritos" && data?.stats?.totalRegistrations != null) {
      return { ...n, valor: data.stats.totalRegistrations };
    }
    if (n.label === "Academias representadas" && data?.stats?.academies != null) {
      return { ...n, valor: data.stats.academies };
    }
    return n;
  });

  return (
    <section id="sobre" className="relative mx-auto max-w-6xl px-6 py-28 sm:py-40">
      <Reveal>
        <p className="mb-8 text-xs tracking-[0.35em] text-blood uppercase">01 — O evento</p>
      </Reveal>
      <ScrollHighlightText
        className="font-display text-3xl leading-[1.15] text-foreground sm:text-5xl lg:text-6xl"
        text="Um dia de competição. O OPEN ITAPIPOCA reúne academias de toda a região na Arena Gaúcho, onde o que importa é o que acontece no tatame."
      />

      <div className="mt-20 grid grid-cols-2 gap-px border border-border bg-border">
        {statsNumeros.map((n, i) => (
          <Reveal key={n.label} delay={i * 0.08}>
            <SpotlightArea className="h-full bg-background p-8" color="var(--gold)">
              <div className="font-display text-5xl text-foreground sm:text-6xl">
                <Counter value={n.valor} sufixo={n.sufixo} />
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

        <div className="mt-16 grid gap-6 sm:grid-cols-2 lg:grid-cols-4">
          {categorias.map((c, i) => (
            <Reveal key={c.titulo} delay={i * 0.07}>
              <TiltCard>
                <SpotlightArea className="relative h-full min-h-[28rem] overflow-hidden border border-border bg-ink p-0 transition-colors duration-500 hover:border-blood/60">
                  <img
                    src={c.imagem}
                    alt={`Categoria ${c.titulo} — OPEN ITAPIPOCA`}
                    width={853}
                    height={1280}
                    loading="lazy"
                    className="absolute inset-0 h-full w-full object-cover transition-transform duration-700 ease-out group-hover:scale-110"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-ink via-ink/55 to-ink/15" />
                  <div className="relative z-10 flex min-h-[28rem] h-full flex-col justify-end p-8">
                    <span className="font-display absolute top-6 left-8 text-7xl text-foreground/15 transition-colors duration-500 group-hover:text-blood/30">
                      {String(i + 1).padStart(2, "0")}
                    </span>
                    <h3 className="font-display text-4xl tracking-wide text-foreground">
                      {c.titulo}
                    </h3>
                    {c.faixa.trim() ? (
                      <p className="mt-1 text-xs tracking-[0.2em] text-gold uppercase">{c.faixa}</p>
                    ) : null}
                  </div>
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
  const listRef = useRef<HTMLOListElement>(null);
  const [scrollRange, setScrollRange] = useState(0);

  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end end"] });
  const x = useTransform(scrollYProgress, [0, 1], [0, -scrollRange]);
  const barra = useTransform(scrollYProgress, [0, 1], ["0%", "100%"]);

  useEffect(() => {
    const calculateScrollRange = () => {
      if (listRef.current) {
        const totalWidth = listRef.current.scrollWidth;
        const viewportWidth = window.innerWidth;
        const leftPadding = parseFloat(getComputedStyle(listRef.current).paddingLeft) || 24;
        const range = totalWidth - viewportWidth + leftPadding;
        setScrollRange(Math.max(0, range));
      }
    };

    calculateScrollRange();
    
    // Use a small timeout to ensure layout has settled and padding style is resolved
    const timer = setTimeout(calculateScrollRange, 100);

    window.addEventListener("resize", calculateScrollRange);
    return () => {
      clearTimeout(timer);
      window.removeEventListener("resize", calculateScrollRange);
    };
  }, []);

  const blocosProgramacao = [
    {
      tipo: "header",
      data: "15 NOV",
      dia: "Domingo",
      titulo: "Cronograma Oficial",
      desc: "As lutas iniciam pontualmente. Certifique-se de estar na área de aquecimento com pelo menos 40 minutos de antecedência.",
    },
    {
      tipo: "card",
      horario: "08h",
      titulo: "LUTA INFANTIL",
      categoria: "De 4 a 15 anos",
      desc: "Início das lutas para a nova geração. Disputas do pré-mirim ao infanto-juvenil.",
      cor: "var(--gold)",
    },
    {
      tipo: "card",
      horario: "10h",
      titulo: "LUTA JUVENIL",
      categoria: "De 16 e 17 anos",
      desc: "O ritmo acelera com as jovens promessas do Jiu-Jitsu. Combates dinâmicos nas faixas azul e roxa juvenil.",
      cor: "var(--blood)",
    },
    {
      tipo: "card",
      horario: "12h",
      titulo: "LUTA ADULTO",
      categoria: "Masculino e Feminino",
      desc: "As chaves principais, categorias de peso e o absoluto. Onde a técnica e o foco determinam quem sobe no pódio.",
      cor: "var(--blood)",
    },
  ];

  return (
    <section id="programacao" ref={ref} className="relative h-[380vh]">
      <div className="sticky top-0 flex h-screen flex-col justify-center overflow-hidden">
        <div className="mx-auto mb-10 w-full max-w-6xl px-6">
          <p className="mb-4 text-xs tracking-[0.35em] text-blood uppercase">03 — Programação</p>
          <h2 className="font-display text-5xl leading-[0.95] sm:text-7xl">Um dia de competição</h2>
          <div className="mt-8 h-px w-full bg-border">
            <motion.div style={{ width: barra }} className="h-px bg-[image:var(--gradient-blood)]" />
          </div>
        </div>

        <motion.ol
          ref={listRef}
          style={{ x }}
          className="flex gap-8 pl-6 sm:pl-[max(1.5rem,calc(50vw-36rem))]"
        >
          {blocosProgramacao.map((b, idx) => (
            <li
              key={idx}
              className="w-[85vw] shrink-0 border border-border bg-card/50 backdrop-blur-sm sm:w-[26rem] flex flex-col justify-between overflow-hidden"
            >
              {b.tipo === "header" ? (
                <div className="p-8 h-full flex flex-col justify-between">
                  <div>
                    <div className="flex items-baseline justify-between">
                      <span className="font-display text-4xl text-blood">{b.data}</span>
                      <span className="text-xs tracking-[0.25em] text-muted-foreground uppercase">
                        {b.dia}
                      </span>
                    </div>
                    <h3 className="font-display mt-6 text-4xl text-foreground uppercase">{b.titulo}</h3>
                  </div>
                  <p className="mt-6 text-sm leading-relaxed text-muted-foreground">{b.desc}</p>
                </div>
              ) : (
                <SpotlightArea className="h-full p-8 flex flex-col justify-between" color={b.cor} strength={40}>
                  <div>
                    <div className="flex items-center justify-between">
                      <span className="font-display text-6xl text-blood tracking-tight">{b.horario}</span>
                      <span className="bg-blood/10 border border-blood/20 px-2 py-0.5 text-[0.65rem] tracking-[0.2em] text-blood uppercase font-medium">
                        Confirmado
                      </span>
                    </div>
                    <div className="mt-6 h-px w-full bg-border" />
                    <h3 className="font-display mt-6 text-3xl text-foreground tracking-wide">{b.titulo}</h3>
                    <p className="text-xs tracking-[0.2em] text-gold uppercase mt-1">{b.categoria}</p>
                  </div>
                  <p className="mt-6 text-sm leading-relaxed text-muted-foreground">{b.desc}</p>
                </SpotlightArea>
              )}
            </li>
          ))}
        </motion.ol>
      </div>
    </section>
  );
}
