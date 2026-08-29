"use client";

import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import { motion } from "motion/react";
import { ArrowLeft, Flame, Clock, MapPin, MessageCircle } from "lucide-react";

import { SmoothScroll } from "@/components/miraima/smooth-scroll";
import { Embers } from "@/components/miraima/motion-primitives";
import { WHATSAPP, images, MAPS } from "@/components/miraima/site-data";
import { MENU_CATEGORIES, MENU_FOOTNOTE } from "@/components/miraima/menu-data";

function formatPreco(valor: number) {
  return valor.toFixed(2).replace(".", ",");
}

function whatsappItemLink(nome: string) {
  const msg = `Olá! Vi o cardápio digital e gostaria de pedir: *${nome}*. Pode confirmar disponibilidade?`;
  return `${WHATSAPP}?text=${encodeURIComponent(msg)}`;
}

export default function CardapioDigital() {
  const [activeCategory, setActiveCategory] = useState(MENU_CATEGORIES[0].id);
  const tabRef = useRef<HTMLDivElement>(null);
  const categoryRefs = useRef<Record<string, HTMLElement | null>>({});

  const scrollToCategory = (categoryId: string) => {
    setActiveCategory(categoryId);
    const el = categoryRefs.current[categoryId];
    if (el) {
      const offset = window.innerWidth >= 1024 ? 120 : 200;
      const top = el.getBoundingClientRect().top + window.scrollY - offset;
      window.scrollTo({ top, behavior: "smooth" });
    }
  };

  useEffect(() => {
    const observers: IntersectionObserver[] = [];

    MENU_CATEGORIES.forEach((cat) => {
      const el = categoryRefs.current[cat.id];
      if (!el) return;

      const observer = new IntersectionObserver(
        ([entry]) => {
          if (entry.isIntersecting) {
            setActiveCategory(cat.id);
            const tab = document.getElementById(`tab-${cat.id}`);
            if (tab && tabRef.current) {
              const container = tabRef.current;
              const left = tab.offsetLeft - container.offsetWidth / 2 + tab.offsetWidth / 2;
              container.scrollTo({ left, behavior: "smooth" });
            }
          }
        },
        {
          rootMargin: window.innerWidth >= 1024 ? "-120px 0px -60% 0px" : "-200px 0px -55% 0px",
          threshold: 0,
        },
      );

      observer.observe(el);
      observers.push(observer);
    });

    return () => observers.forEach((o) => o.disconnect());
  }, []);

  return (
    <div className="theme-miraima min-h-screen bg-background text-foreground font-sans antialiased">
      <SmoothScroll />
      <div className="pointer-events-none fixed inset-0 overflow-hidden" aria-hidden>
        <Embers count={22} />
        <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_top,color-mix(in_oklab,var(--brasa)_16%,transparent),transparent_60%)]" />
      </div>

      {/* Top bar */}
      <header className="border-border/50 bg-background/85 relative z-40 border-b backdrop-blur-md">
        <div className="mx-auto flex max-w-6xl items-center justify-between gap-4 px-6 py-4">
          <Link
            href="/miraima"
            className="text-muted-foreground hover:text-amarelo flex items-center gap-2 text-xs font-bold uppercase tracking-wider transition-colors"
          >
            <ArrowLeft className="h-4 w-4" />
            Voltar ao site
          </Link>
          <div className="flex items-center gap-2">
            <Flame className="text-brasa h-5 w-5" />
            <span className="font-display text-lg uppercase tracking-wide">Cardápio</span>
          </div>
          <a
            href={WHATSAPP}
            target="_blank"
            rel="noreferrer"
            className="btn-glow-miraima bg-brasa text-primary-foreground hidden items-center gap-2 rounded-full px-5 py-2.5 text-xs font-bold uppercase tracking-wider transition-transform hover:scale-105 sm:inline-flex"
          >
            <MessageCircle className="h-4 w-4" />
            WhatsApp
          </a>
        </div>
      </header>

      {/* Hero */}
      <section className="relative overflow-hidden">
        <div className="absolute inset-0">
          <img
            src={images.fachadaNoite}
            alt="Barraca O Miraíma"
            className="h-full w-full object-cover opacity-30"
          />
          <div className="from-background via-background/80 absolute inset-0 bg-gradient-to-b to-background" />
        </div>
        <div className="relative mx-auto max-w-6xl px-6 py-16 md:py-24">
          <p className="text-amarelo text-xs font-bold tracking-[0.35em] uppercase">Itapipoca · Ceará</p>
          <h1 className="text-glow-miraima mt-4 text-5xl uppercase leading-[0.9] md:text-7xl lg:text-8xl">
            Cardápio da <span className="text-amarelo">Brasa</span>
          </h1>
          <p className="text-muted-foreground mt-6 max-w-2xl text-base md:text-lg">
            Churrasco, carne de sol, baião, peixes e cerveja gelada — tudo na Praça da Prefeitura, há mais de 28 anos.
          </p>
          <div className="text-muted-foreground mt-6 flex flex-wrap gap-6 text-xs font-semibold uppercase tracking-wider">
            <span className="flex items-center gap-2">
              <Clock className="text-amarelo h-4 w-4" /> Todos os dias, 10h à meia-noite
            </span>
            <span className="flex items-center gap-2">
              <MapPin className="text-amarelo h-4 w-4" /> Praça da Prefeitura
            </span>
          </div>
        </div>
      </section>

      {/* Abas mobile */}
      <div className="border-border/50 bg-background/90 sticky top-0 z-30 border-b backdrop-blur-md lg:hidden">
        <div
          ref={tabRef}
          className="mx-auto flex max-w-6xl gap-2 overflow-x-auto px-6 py-3 no-scrollbar"
        >
          {MENU_CATEGORIES.map((cat) => (
            <button
              key={cat.id}
              id={`tab-${cat.id}`}
              type="button"
              onClick={() => scrollToCategory(cat.id)}
              className={`shrink-0 rounded-full px-4 py-2 text-xs font-bold uppercase tracking-wider transition-all ${
                activeCategory === cat.id
                  ? "btn-glow-miraima bg-brasa text-primary-foreground"
                  : "border-border bg-card text-muted-foreground border"
              }`}
            >
              {cat.nome}
            </button>
          ))}
        </div>
      </div>

      <div className="relative mx-auto max-w-6xl px-6 py-12 md:py-16">
        <div className="lg:grid lg:grid-cols-[220px_minmax(0,1fr)] lg:gap-12 xl:grid-cols-[260px_minmax(0,1fr)] xl:gap-16">
          {/* Navegação lateral — desktop */}
          <aside className="hidden lg:block">
            <nav className="sticky top-28 space-y-1">
              <p className="text-muted-foreground mb-4 text-[10px] font-bold uppercase tracking-[0.3em]">
                Categorias
              </p>
              {MENU_CATEGORIES.map((cat, i) => (
                <button
                  key={cat.id}
                  type="button"
                  onClick={() => scrollToCategory(cat.id)}
                  className={`flex w-full items-center gap-3 rounded-xl px-4 py-3 text-left text-sm font-bold uppercase tracking-wide transition-all ${
                    activeCategory === cat.id
                      ? "btn-glow-miraima bg-brasa text-primary-foreground"
                      : "text-muted-foreground hover:bg-card hover:text-foreground"
                  }`}
                >
                  <span className="text-[10px] opacity-60">{String(i + 1).padStart(2, "0")}</span>
                  {cat.nome}
                </button>
              ))}
              <div className="border-border mt-8 border-t pt-6">
                <a
                  href={WHATSAPP}
                  target="_blank"
                  rel="noreferrer"
                  className="btn-glow-miraima bg-brasa text-primary-foreground flex w-full items-center justify-center gap-2 rounded-xl px-4 py-3 text-xs font-bold uppercase tracking-wider"
                >
                  <MessageCircle className="h-4 w-4" />
                  Pedir no WhatsApp
                </a>
              </div>
            </nav>
          </aside>

          {/* Conteúdo */}
          <main className="min-w-0 space-y-20">
            {MENU_CATEGORIES.map((category, catIndex) => (
              <section
                key={category.id}
                id={category.id}
                ref={(el) => {
                  categoryRefs.current[category.id] = el;
                }}
                className="scroll-mt-28 lg:scroll-mt-24"
              >
                <motion.div
                  initial={{ opacity: 0, y: 20 }}
                  whileInView={{ opacity: 1, y: 0 }}
                  viewport={{ once: true, margin: "-80px" }}
                  transition={{ duration: 0.6, delay: catIndex * 0.03 }}
                >
                  <div className="border-border/60 flex flex-wrap items-end justify-between gap-4 border-b pb-5">
                    <div>
                      <span className="text-brasa text-[10px] font-bold tracking-[0.3em] uppercase">
                        {String(catIndex + 1).padStart(2, "0")}
                      </span>
                      <h2 className="mt-2 text-3xl uppercase md:text-4xl">{category.nome}</h2>
                      <p className="text-muted-foreground mt-2 text-sm">{category.subtitulo}</p>
                    </div>
                  </div>

                  <div className="mt-8 grid gap-5 sm:grid-cols-2">
                    {category.itens.map((item) => (
                      <article
                        key={item.id}
                        className="border-border bg-card/60 group overflow-hidden rounded-2xl border transition-colors hover:border-amarelo/30"
                      >
                        {item.img && (
                          <div className="relative h-44 overflow-hidden sm:h-48">
                            <img
                              src={item.img}
                              alt={item.nome}
                              className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-105"
                            />
                            <div className="from-card absolute inset-0 bg-gradient-to-t via-transparent to-transparent" />
                            {item.tag && (
                              <span className="bg-amarelo text-primary-foreground absolute left-4 top-4 rounded-full px-3 py-1 text-[10px] font-bold uppercase">
                                {item.tag}
                              </span>
                            )}
                          </div>
                        )}

                        <div className="p-5">
                          {!item.img && item.tag && (
                            <span className="bg-amarelo/15 text-amarelo mb-3 inline-block rounded-full px-2.5 py-0.5 text-[10px] font-bold uppercase">
                              {item.tag}
                            </span>
                          )}
                          <div className="flex items-start justify-between gap-3">
                            <h3 className="text-lg font-bold uppercase leading-tight tracking-wide">
                              {item.nome}
                            </h3>
                            <span className="text-amarelo shrink-0 text-xl font-bold">
                              R$ {formatPreco(item.preco)}
                            </span>
                          </div>
                          <p className="text-muted-foreground mt-2 text-sm leading-relaxed">
                            {item.descricao}
                          </p>
                          <a
                            href={whatsappItemLink(item.nome)}
                            target="_blank"
                            rel="noreferrer"
                            className="text-brasa hover:text-amarelo mt-4 inline-flex items-center gap-1.5 text-xs font-bold uppercase tracking-wider transition-colors"
                          >
                            <MessageCircle className="h-3.5 w-3.5" />
                            Pedir este prato
                          </a>
                        </div>
                      </article>
                    ))}
                  </div>
                </motion.div>
              </section>
            ))}

            <footer className="border-border space-y-6 border-t pt-10">
              <p className="text-muted-foreground text-center text-xs leading-relaxed uppercase tracking-wider">
                {MENU_FOOTNOTE}
              </p>
              <div className="flex flex-wrap items-center justify-center gap-4">
                <a
                  href={WHATSAPP}
                  target="_blank"
                  rel="noreferrer"
                  className="btn-glow-miraima bg-brasa text-primary-foreground inline-flex items-center gap-2 rounded-full px-8 py-4 text-sm font-bold uppercase tracking-wider transition-transform hover:scale-105"
                >
                  <MessageCircle className="h-4 w-4" />
                  Falar no WhatsApp
                </a>
                <a
                  href={MAPS}
                  target="_blank"
                  rel="noreferrer"
                  className="border-amarelo/50 text-amarelo hover:bg-amarelo/10 inline-flex items-center gap-2 rounded-full border px-8 py-4 text-sm font-bold uppercase tracking-wider transition-colors"
                >
                  <MapPin className="h-4 w-4" />
                  Como chegar
                </a>
              </div>
            </footer>
          </main>
        </div>
      </div>
    </div>
  );
}
