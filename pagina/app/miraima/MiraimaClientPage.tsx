"use client";

import { motion, useScroll, useTransform } from "motion/react";
import { useCallback, useEffect, useRef, useState } from "react";
import {
  MapPin,
  Phone,
  Clock,
  Instagram,
  Star,
  UtensilsCrossed,
  ShoppingBag,
  Bike,
  ArrowRight,
} from "lucide-react";

import { SmoothScroll } from "@/components/miraima/smooth-scroll";
import { Reveal, WordsReveal, Marquee, TiltCard, Counter, Embers, Spotlight } from "@/components/miraima/motion-primitives";
import { WHATSAPP, MAPS, images, pratos, avaliacoes } from "@/components/miraima/site-data";

export default function MiraimaClientPage() {
  return (
    <div className="theme-miraima min-h-screen bg-background text-foreground font-sans antialiased">
      <SmoothScroll />
      <main className="overflow-x-hidden">
        <Hero />
        <FaixaMarquee />
        <Sobre />
        <Cardapio />
        <Galeria />
        <Ambiente />
        <Avaliacoes />
        <Servicos />
        <Visite />
        <Rodape />
      </main>
    </div>
  );
}

function Hero() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end start"] });
  const y = useTransform(scrollYProgress, [0, 1], [0, 220]);
  const scale = useTransform(scrollYProgress, [0, 1], [1, 1.18]);
  const fade = useTransform(scrollYProgress, [0, 0.8], [1, 0]);

  return (
    <section ref={ref} className="relative flex min-h-[100svh] items-center justify-center overflow-hidden">
      <motion.img
        src={images.fachadaNoite}
        alt="Fachada iluminada da Barraca O Miraíma em Itapipoca"
        className="absolute inset-0 h-full w-full object-cover opacity-35"
        style={{ y, scale }}
      />
      <div className="absolute inset-0 bg-gradient-to-b from-background/70 via-background/60 to-background" />
      <Spotlight />
      <Embers />

      <motion.div style={{ opacity: fade }} className="relative z-10 mx-auto max-w-4xl px-6 text-center">
        <motion.p
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 0.2, duration: 0.7 }}
          className="text-amarelo text-sm font-semibold tracking-[0.35em] uppercase"
        >
          Itapipoca &middot; Ceará &middot; desde 1997
        </motion.p>

        <motion.h1
          initial={{ opacity: 0, scale: 0.94, filter: "blur(14px)" }}
          animate={{ opacity: 1, scale: 1, filter: "blur(0px)" }}
          transition={{ duration: 1.1, ease: [0.16, 1, 0.3, 1] }}
          className="text-glow-miraima mt-6 text-6xl leading-[0.88] uppercase sm:text-7xl md:text-8xl"
        >
          <span className="block">Barraca</span>
          <motion.span
            className="text-amarelo block"
            animate={{ opacity: [0.3, 1, 0.55, 1], textShadow: ["0 0 0px", "0 0 40px", "0 0 8px", "0 0 32px"] }}
            transition={{ duration: 1.6, delay: 0.5, times: [0, 0.3, 0.55, 1] }}
          >
            O Miraíma
          </motion.span>
        </motion.h1>

        <Reveal delay={0.5} className="mt-6">
          <p className="text-muted-foreground mx-auto max-w-xl text-lg">
            +28 anos fazendo história na brasa. Churrasco, carne de sol, baião e cerveja gelada na Praça da Prefeitura.
          </p>
        </Reveal>

        <Reveal delay={0.7} className="mt-6 flex items-center justify-center gap-2">
          <div className="flex">
            {[0, 1, 2, 3, 4].map((i) => (
              <Star key={i} className="fill-amarelo text-amarelo h-5 w-5" />
            ))}
          </div>
          <span className="text-sm font-semibold">4,4 &middot; 797 avaliações no Google</span>
        </Reveal>

        <Reveal delay={0.85} className="mt-10 flex flex-wrap items-center justify-center gap-4">
          <a
            href={WHATSAPP}
            target="_blank"
            rel="noreferrer"
            className="btn-glow-miraima bg-brasa text-primary-foreground inline-flex items-center gap-2 rounded-full px-8 py-4 text-sm font-bold uppercase tracking-wider transition-transform hover:scale-105"
          >
            Pedir no WhatsApp <ArrowRight className="h-4 w-4" />
          </a>
          <a
            href={MAPS}
            target="_blank"
            rel="noreferrer"
            className="border-amarelo/50 text-amarelo hover:bg-amarelo/10 inline-flex items-center gap-2 rounded-full border px-8 py-4 text-sm font-bold uppercase tracking-wider transition-colors"
          >
            <MapPin className="h-4 w-4" /> Como chegar
          </a>
        </Reveal>
      </motion.div>
    </section>
  );
}

function FaixaMarquee() {
  return (
    <div className="bg-amarelo text-primary-foreground border-y border-black/10 py-4">
      <Marquee
        items={["Churrasco na brasa", "Carne de sol", "Baião de dois", "Cerveja gelada", "Quiosque Sertão", "Delivery"]}
      />
    </div>
  );
}

function Sobre() {
  const ref = useRef<HTMLDivElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start end", "end start"] });
  const y = useTransform(scrollYProgress, [0, 1], ["-12%", "12%"]);

  return (
    <section className="relative mx-auto grid max-w-6xl gap-14 px-6 py-28 md:grid-cols-2 md:items-center">
      <div>
        <Reveal>
          <span className="text-brasa text-xs font-bold tracking-[0.3em] uppercase">Nossa história</span>
        </Reveal>
        <Reveal delay={0.1}>
          <h2 className="mt-4 text-4xl uppercase md:text-5xl">Família Miraíma</h2>
        </Reveal>
        <WordsReveal
          className="text-muted-foreground mt-6 text-lg leading-relaxed"
          text="Há mais de 28 anos a Barraca O Miraíma acende a brasa na Praça da Prefeitura, em Itapipoca. O que começou como uma barraca de família virou ponto de encontro da cidade: mesa cheia, jogo na TV, cerveja gelada e o cheiro da carne no fogo. Aqui também fica o Quiosque Sertão, com o melhor baião da região."
        />
        <Reveal delay={0.2} className="mt-10 grid grid-cols-3 gap-6">
          {[
            { n: <Counter to={28} suffix="+" />, l: "anos de história" },
            { n: <Counter to={4.4} decimals={1} />, l: "nota no Google" },
            { n: <Counter to={797} />, l: "avaliações" },
          ].map((item, i) => (
            <div key={i}>
              <div className="text-amarelo font-display text-3xl md:text-4xl">{item.n}</div>
              <div className="text-muted-foreground mt-1 text-xs uppercase tracking-wider">{item.l}</div>
            </div>
          ))}
        </Reveal>
      </div>

      <div ref={ref} className="relative h-[480px] overflow-hidden rounded-3xl">
        <motion.img
          src={images.equipe}
          alt="Equipe da Barraca O Miraíma em frente à fachada"
          style={{ y }}
          className="h-[125%] w-full object-cover"
        />
        <div className="from-background/70 absolute inset-0 bg-gradient-to-t to-transparent" />
      </div>
    </section>
  );
}

function Cardapio() {
  return (
    <section className="relative py-24">
      <Embers count={14} />
      <div className="relative mx-auto max-w-6xl px-6">
        <Reveal className="text-center">
          <span className="text-brasa text-xs font-bold tracking-[0.3em] uppercase">Da brasa pra mesa</span>
          <h2 className="mt-4 text-4xl uppercase md:text-6xl">Destaques do cardápio</h2>
          <p className="text-muted-foreground mt-4">Em média R$ 20 a R$ 40 por pessoa.</p>
        </Reveal>

        <div className="mt-16 grid gap-8 sm:grid-cols-2 lg:grid-cols-4">
          {pratos.map((prato, i) => (
            <Reveal key={prato.nome} delay={i * 0.08}>
              <TiltCard className="group border-border bg-card h-full overflow-hidden rounded-3xl border">
                <div className="relative h-56 overflow-hidden">
                  <img
                    src={prato.img}
                    alt={prato.nome}
                    loading="lazy"
                    className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-110"
                  />
                  <div className="from-card absolute inset-0 bg-gradient-to-t to-transparent opacity-70" />
                </div>
                <div className="p-6">
                  <h3 className="text-amarelo text-xl uppercase">{prato.nome}</h3>
                  <p className="text-muted-foreground mt-2 text-sm">{prato.desc}</p>
                </div>
              </TiltCard>
            </Reveal>
          ))}
        </div>

        <Reveal delay={0.2} className="mt-14 text-center">
          <a
            href={WHATSAPP}
            target="_blank"
            rel="noreferrer"
            className="btn-glow-miraima bg-brasa text-primary-foreground inline-flex items-center gap-2 rounded-full px-8 py-4 text-sm font-bold uppercase tracking-wider transition-transform hover:scale-105"
          >
            Ver cardápio completo no WhatsApp
          </a>
        </Reveal>
      </div>
    </section>
  );
}

function Galeria() {
  const fotos = [
    { src: images.salaoNoite, alt: "Salão cheio à noite na Barraca O Miraíma", span: "md:col-span-2 md:row-span-2" },
    { src: images.peixeAssado, alt: "Peixe assado na brasa com arroz", span: "" },
    { src: images.praca, alt: "Praça da Prefeitura em frente à barraca", span: "" },
    { src: images.mistao, alt: "Mistão de carnes com fritas e baião", span: "md:col-span-2" },
    { src: images.placa, alt: "Placa da Barraca O Miraíma", span: "" },
  ];

  return (
    <section className="mx-auto max-w-6xl px-6 py-24">
      <Reveal>
        <h2 className="text-4xl uppercase md:text-5xl">Um pedaço da barraca</h2>
      </Reveal>
      <div className="mt-10 grid auto-rows-[220px] gap-4 md:grid-cols-4">
        {fotos.map((foto, i) => (
          <Reveal key={i} delay={i * 0.06} className={`overflow-hidden rounded-2xl ${foto.span}`}>
            <div className="h-full w-full overflow-hidden rounded-2xl">
              <img
                src={foto.src}
                alt={foto.alt}
                loading="lazy"
                className="h-full w-full object-cover transition-transform duration-[900ms] hover:scale-110"
              />
            </div>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

function Ambiente() {
  const sectionRef = useRef<HTMLElement>(null);
  const trackRef = useRef<HTMLDivElement>(null);
  const [snapPositions, setSnapPositions] = useState<number[]>([0]);

  const painéis = [
    { img: images.salaoDia, titulo: "De dia", texto: "Almoço tranquilo debaixo do telhado de barro, com brisa e mesa de madeira." },
    { img: images.salaoNoite, titulo: "De noite", texto: "Jogo na telona, mesa cheia, cerveja gelada e churrasco saindo o tempo todo." },
    { img: images.praca, titulo: "Na praça", texto: "Bem na Praça da Prefeitura, no coração de Itapipoca." },
  ];

  const measurePositions = useCallback(() => {
    const track = trackRef.current;
    if (!track) return;

    const cards = Array.from(track.children) as HTMLElement[];
    if (cards.length === 0) return;

    const viewport = window.innerWidth;
    const maxScroll = Math.max(0, track.scrollWidth - viewport);

    const positions = cards.map((card) => {
      const cardCenter = card.offsetLeft + card.offsetWidth / 2;
      const centered = cardCenter - viewport / 2;
      return Math.max(0, Math.min(centered, maxScroll));
    });

    setSnapPositions(positions);
  }, []);

  useEffect(() => {
    const track = trackRef.current;
    if (!track) return;

    measurePositions();

    const observer = new ResizeObserver(measurePositions);
    observer.observe(track);
    window.addEventListener("resize", measurePositions);

    return () => {
      observer.disconnect();
      window.removeEventListener("resize", measurePositions);
    };
  }, [measurePositions]);

  const { scrollYProgress } = useScroll({ target: sectionRef, offset: ["start start", "end end"] });
  const x = useTransform(scrollYProgress, (progress) => {
    const positions = snapPositions;
    const count = positions.length;
    if (count <= 1) return 0;

    const segmentSize = 1 / count;
    const segmentIndex = Math.min(Math.floor(progress / segmentSize), count - 1);
    const localProgress = (progress - segmentIndex * segmentSize) / segmentSize;

    const from = positions[segmentIndex] ?? 0;
    if (segmentIndex >= count - 1) return -from;

    const to = positions[segmentIndex + 1] ?? from;
    const holdRatio = 0.5;
    const moveProgress = localProgress <= holdRatio ? 0 : (localProgress - holdRatio) / (1 - holdRatio);
    const eased = moveProgress * moveProgress * (3 - 2 * moveProgress);

    return -(from + (to - from) * eased);
  });

  return (
    <section ref={sectionRef} className="relative" style={{ height: `${painéis.length * 150}vh` }}>
      <div className="sticky top-0 flex h-screen items-center overflow-hidden">
        <motion.div ref={trackRef} style={{ x }} className="flex gap-8 px-6">
          {painéis.map((p) => (
            <div key={p.titulo} className="relative h-[70vh] w-[85vw] shrink-0 overflow-hidden rounded-3xl md:w-[60vw]">
              <img
                src={p.img}
                alt={p.titulo}
                loading="lazy"
                onLoad={measurePositions}
                className="h-full w-full object-cover"
              />
              <div className="from-background/90 absolute inset-0 bg-gradient-to-t to-transparent" />
              <div className="absolute bottom-0 p-8 md:p-12">
                <h3 className="text-amarelo text-4xl uppercase md:text-6xl">{p.titulo}</h3>
                <p className="text-foreground/85 mt-3 max-w-md">{p.texto}</p>
              </div>
            </div>
          ))}
        </motion.div>
      </div>
    </section>
  );
}

function Avaliacoes() {
  return (
    <section className="border-border overflow-hidden border-y py-24">
      <Reveal className="mx-auto max-w-3xl px-6 text-center">
        <div className="text-amarelo font-display text-7xl">
          <Counter to={4.4} decimals={1} />
        </div>
        <p className="text-muted-foreground mt-2 text-sm uppercase tracking-[0.2em]">797 avaliações no Google</p>
      </Reveal>

      <div className="mt-14 flex gap-6 overflow-hidden">
        <motion.div
          className="flex shrink-0 gap-6"
          animate={{ x: ["0%", "-50%"] }}
          transition={{ duration: 32, ease: "linear", repeat: Infinity }}
        >
          {[...avaliacoes, ...avaliacoes].map((a, i) => (
            <figure key={i} className="border-border bg-card w-[340px] shrink-0 rounded-2xl border p-6">
              <div className="flex gap-1">
                {[0, 1, 2, 3, 4].map((s) => (
                  <Star key={s} className="fill-amarelo text-amarelo h-4 w-4" />
                ))}
              </div>
              <blockquote className="mt-4 text-sm leading-relaxed">&ldquo;{a.texto}&rdquo;</blockquote>
              <figcaption className="text-muted-foreground mt-4 text-xs uppercase tracking-wider">{a.nome}</figcaption>
            </figure>
          ))}
        </motion.div>
      </div>
    </section>
  );
}

function Servicos() {
  const itens = [
    { icon: UtensilsCrossed, titulo: "Comer no local", texto: "Salão coberto, mesas de madeira e TV para o jogo." },
    { icon: ShoppingBag, titulo: "Take away", texto: "Peça, retire e leve a brasa pra casa." },
    { icon: Bike, titulo: "Delivery", texto: "Entregamos em Itapipoca. Chame no WhatsApp." },
  ];

  return (
    <section className="mx-auto max-w-5xl px-6 py-24">
      <div className="grid gap-8 md:grid-cols-3">
        {itens.map((item, i) => (
          <Reveal key={item.titulo} delay={i * 0.1}>
            <motion.div
              whileHover={{ y: -8 }}
              className="border-border bg-card h-full rounded-3xl border p-8 text-center"
            >
              <div className="bg-brasa/15 text-brasa mx-auto flex h-14 w-14 items-center justify-center rounded-2xl">
                <item.icon className="h-6 w-6" />
              </div>
              <h3 className="mt-6 text-xl uppercase">{item.titulo}</h3>
              <p className="text-muted-foreground mt-2 text-sm">{item.texto}</p>
            </motion.div>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

function Visite() {
  return (
    <section className="mx-auto max-w-6xl px-6 py-24">
      <div className="grid gap-12 md:grid-cols-2 md:items-center">
        <div>
          <Reveal>
            <span className="text-brasa text-xs font-bold tracking-[0.3em] uppercase">Visite-nos</span>
            <h2 className="mt-4 text-4xl uppercase md:text-5xl">Te esperamos na praça</h2>
          </Reveal>

          <div className="mt-10 space-y-6">
            {[
              {
                icon: MapPin,
                titulo: "Endereço",
                conteudo: "Av. Anastácio Braga, 200 — São Sebastião, Itapipoca-CE, 62508-175 (Praça da Prefeitura)",
              },
              { icon: Clock, titulo: "Horário", conteudo: "Todos os dias, das 10:00 à meia-noite" },
              { icon: Phone, titulo: "Telefone", conteudo: "(88) 99674-3636" },
              { icon: Instagram, titulo: "Instagram", conteudo: "@barracaomiraima" },
            ].map((info, i) => (
              <Reveal key={info.titulo} delay={i * 0.08} className="flex gap-4">
                <div className="bg-amarelo/15 text-amarelo flex h-10 w-10 shrink-0 items-center justify-center rounded-xl">
                  <info.icon className="h-5 w-5" />
                </div>
                <div>
                  <div className="text-sm font-bold uppercase tracking-wider">{info.titulo}</div>
                  <p className="text-muted-foreground mt-1 text-sm">{info.conteudo}</p>
                </div>
              </Reveal>
            ))}
          </div>
        </div>

        <Reveal delay={0.15}>
          <div className="border-border overflow-hidden rounded-3xl border">
            <iframe
              title="Mapa da Barraca O Miraíma"
              src="https://www.google.com/maps?q=Av.%20Anast%C3%A1cio%20Braga%2C%20200%20-%20S%C3%A3o%20Sebasti%C3%A3o%2C%20Itapipoca%20-%20CE&output=embed"
              className="h-[420px] w-full"
              loading="lazy"
              referrerPolicy="no-referrer-when-downgrade"
            />
          </div>
        </Reveal>
      </div>
    </section>
  );
}

function Rodape() {
  return (
    <footer className="border-border relative overflow-hidden border-t py-20 text-center">
      <Embers count={12} />
      <div className="relative mx-auto max-w-3xl px-6">
        <h2 className="text-glow-miraima text-4xl uppercase md:text-6xl">
          Bora <span className="text-amarelo">acender a brasa?</span>
        </h2>
        <div className="mt-8 flex flex-wrap items-center justify-center gap-4">
          <a
            href={WHATSAPP}
            target="_blank"
            rel="noreferrer"
            className="btn-glow-miraima bg-brasa text-primary-foreground inline-flex items-center gap-2 rounded-full px-8 py-4 text-sm font-bold uppercase tracking-wider transition-transform hover:scale-105"
          >
            Pedir pelo WhatsApp
          </a>
          <a
            href="https://www.instagram.com/barracaomiraima/"
            target="_blank"
            rel="noreferrer"
            className="border-amarelo/50 text-amarelo hover:bg-amarelo/10 inline-flex items-center gap-2 rounded-full border px-8 py-4 text-sm font-bold uppercase tracking-wider transition-colors"
          >
            <Instagram className="h-4 w-4" /> @barracaomiraima
          </a>
        </div>
        <p className="text-muted-foreground mt-12 text-xs uppercase tracking-[0.25em]">
          Barraca O Miraíma &middot; Itapipoca — CE
        </p>
      </div>
    </footer>
  );
}
