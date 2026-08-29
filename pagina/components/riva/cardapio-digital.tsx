"use client";

import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import { motion } from "motion/react";
import { ArrowLeft, Flame, Clock, MapPin, MessageCircle } from "lucide-react";

import { SmoothScroll } from "@/components/riva/smooth-scroll";
import { Embers } from "@/components/riva/aceternity";
import { info, images } from "@/components/riva/site-data";
import { MENU_CATEGORIES, MENU_FOOTNOTE } from "@/components/riva/menu-data";

function formatPreco(valor: number) {
  return valor.toFixed(2).replace(".", ",");
}

function whatsappItemLink(nome: string) {
  const msg = `Olá! Vi o cardápio digital e gostaria de pedir: *${nome}*. Pode confirmar disponibilidade?`;
  return `${info.whatsapp}?text=${encodeURIComponent(msg)}`;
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
    <div className="theme-riva min-h-screen bg-background text-foreground antialiased">
      <SmoothScroll />
      <div className="pointer-events-none fixed inset-0 overflow-hidden" aria-hidden>
        <Embers count={22} />
        <div className="absolute inset-0 bg-[image:var(--gradient-night)] opacity-60" />
      </div>

      <header className="relative z-40 border-b border-border/50 bg-background/85 backdrop-blur-md">
        <div className="mx-auto flex max-w-6xl items-center justify-between gap-4 px-6 py-4">
          <Link
            href="/riva"
            className="flex items-center gap-2 text-xs font-bold uppercase tracking-wider text-muted-foreground transition-colors hover:text-accent"
          >
            <ArrowLeft className="h-4 w-4" />
            Voltar ao site
          </Link>
          <div className="flex items-center gap-2">
            <Flame className="h-5 w-5 text-accent" />
            <span className="font-display text-lg uppercase tracking-wide">Cardápio</span>
          </div>
          <a
            href={info.whatsapp}
            target="_blank"
            rel="noreferrer"
            className="hidden items-center gap-2 rounded-full bg-[image:var(--gradient-ember)] px-5 py-2.5 text-xs font-semibold text-ember-foreground shadow-[var(--shadow-ember)] transition-transform hover:scale-105 sm:inline-flex"
          >
            <MessageCircle className="h-4 w-4" />
            WhatsApp
          </a>
        </div>
      </header>

      <section className="relative overflow-hidden">
        <div className="absolute inset-0">
          <img
            src={images.fachadaVerde}
            alt="Churrascaria O Riva"
            className="h-full w-full object-cover opacity-30"
          />
          <div className="absolute inset-0 bg-gradient-to-b from-background via-background/80 to-background" />
        </div>
        <div className="relative mx-auto max-w-6xl px-6 py-16 md:py-24">
          <p className="text-xs font-bold uppercase tracking-[0.35em] text-accent">Itapipoca · Ceará</p>
          <h1 className="mt-4 font-display text-5xl uppercase leading-[0.9] md:text-7xl lg:text-8xl">
            Cardápio da <span className="riva-text-ember-gradient">Brasa</span>
          </h1>
          <p className="mt-6 max-w-2xl text-base text-muted-foreground md:text-lg">
            Picanha, costela, self-service e marmita quentinha — tudo na Praça da Prefeitura, no coração de Itapipoca.
          </p>
          <div className="mt-6 flex flex-wrap gap-6 text-xs font-semibold uppercase tracking-wider text-muted-foreground">
            <span className="flex items-center gap-2">
              <Clock className="h-4 w-4 text-accent" /> {info.horario}
            </span>
            <span className="flex items-center gap-2">
              <MapPin className="h-4 w-4 text-accent" /> {info.enderecoCurto}
            </span>
          </div>
        </div>
      </section>

      <div className="sticky top-0 z-30 border-b border-border/50 bg-background/90 backdrop-blur-md lg:hidden">
        <div
          ref={tabRef}
          className="no-scrollbar mx-auto flex max-w-6xl gap-2 overflow-x-auto px-6 py-3"
        >
          {MENU_CATEGORIES.map((cat) => (
            <button
              key={cat.id}
              id={`tab-${cat.id}`}
              type="button"
              onClick={() => scrollToCategory(cat.id)}
              className={`shrink-0 rounded-full px-4 py-2 text-xs font-bold uppercase tracking-wider transition-all ${
                activeCategory === cat.id
                  ? "bg-[image:var(--gradient-ember)] text-ember-foreground shadow-[var(--shadow-ember)]"
                  : "border border-border bg-card text-muted-foreground"
              }`}
            >
              {cat.nome}
            </button>
          ))}
        </div>
      </div>

      <div className="relative mx-auto max-w-6xl px-6 py-12 md:py-16">
        <div className="lg:grid lg:grid-cols-[220px_minmax(0,1fr)] lg:gap-12 xl:grid-cols-[260px_minmax(0,1fr)] xl:gap-16">
          <aside className="hidden lg:block">
            <nav className="sticky top-28 space-y-1">
              <p className="mb-4 text-[10px] font-bold uppercase tracking-[0.3em] text-muted-foreground">
                Categorias
              </p>
              {MENU_CATEGORIES.map((cat, i) => (
                <button
                  key={cat.id}
                  type="button"
                  onClick={() => scrollToCategory(cat.id)}
                  className={`flex w-full items-center gap-3 rounded-xl px-4 py-3 text-left text-sm font-bold uppercase tracking-wide transition-all ${
                    activeCategory === cat.id
                      ? "bg-[image:var(--gradient-ember)] text-ember-foreground shadow-[var(--shadow-ember)]"
                      : "text-muted-foreground hover:bg-card hover:text-foreground"
                  }`}
                >
                  <span className="text-[10px] opacity-60">{String(i + 1).padStart(2, "0")}</span>
                  {cat.nome}
                </button>
              ))}
              <div className="mt-8 border-t border-border pt-6">
                <a
                  href={info.whatsapp}
                  target="_blank"
                  rel="noreferrer"
                  className="flex w-full items-center justify-center gap-2 rounded-xl bg-[image:var(--gradient-ember)] px-4 py-3 text-xs font-bold uppercase tracking-wider text-ember-foreground shadow-[var(--shadow-ember)]"
                >
                  <MessageCircle className="h-4 w-4" />
                  Pedir no WhatsApp
                </a>
              </div>
            </nav>
          </aside>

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
                  <div className="flex flex-wrap items-end justify-between gap-4 border-b border-border/60 pb-5">
                    <div>
                      <span className="text-[10px] font-bold uppercase tracking-[0.3em] text-accent">
                        {String(catIndex + 1).padStart(2, "0")}
                      </span>
                      <h2 className="mt-2 font-display text-3xl uppercase md:text-4xl">{category.nome}</h2>
                      <p className="mt-2 text-sm text-muted-foreground">{category.subtitulo}</p>
                    </div>
                  </div>

                  <div className="mt-8 grid gap-5 sm:grid-cols-2">
                    {category.itens.map((item) => (
                      <article
                        key={item.id}
                        className="group overflow-hidden rounded-2xl border border-border bg-card/60 transition-colors hover:border-accent/30"
                      >
                        {item.img && (
                          <div className="relative h-44 overflow-hidden sm:h-48">
                            <img
                              src={item.img}
                              alt={item.nome}
                              className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-105"
                            />
                            <div className="absolute inset-0 bg-gradient-to-t from-card via-transparent to-transparent" />
                            {item.tag && (
                              <span className="absolute left-4 top-4 rounded-full bg-accent px-3 py-1 text-[10px] font-bold uppercase text-accent-foreground">
                                {item.tag}
                              </span>
                            )}
                          </div>
                        )}

                        <div className="p-5">
                          {!item.img && item.tag && (
                            <span className="mb-3 inline-block rounded-full bg-accent/15 px-2.5 py-0.5 text-[10px] font-bold uppercase text-accent">
                              {item.tag}
                            </span>
                          )}
                          <div className="flex items-start justify-between gap-3">
                            <h3 className="text-lg font-bold uppercase leading-tight tracking-wide">
                              {item.nome}
                            </h3>
                            <span className="shrink-0 text-xl font-bold text-accent">
                              R$ {formatPreco(item.preco)}
                            </span>
                          </div>
                          <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
                            {item.descricao}
                          </p>
                          <a
                            href={whatsappItemLink(item.nome)}
                            target="_blank"
                            rel="noreferrer"
                            className="mt-4 inline-flex items-center gap-1.5 text-xs font-bold uppercase tracking-wider text-accent transition-colors hover:text-gold"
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

            <footer className="space-y-6 border-t border-border pt-10">
              <p className="text-center text-xs uppercase leading-relaxed tracking-wider text-muted-foreground">
                {MENU_FOOTNOTE}
              </p>
              <div className="flex flex-wrap items-center justify-center gap-4">
                <a
                  href={info.whatsapp}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-2 rounded-full bg-[image:var(--gradient-ember)] px-8 py-4 text-sm font-bold uppercase tracking-wider text-ember-foreground shadow-[var(--shadow-ember)] transition-transform hover:scale-105"
                >
                  <MessageCircle className="h-4 w-4" />
                  Falar no WhatsApp
                </a>
                <a
                  href={info.maps}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-2 rounded-full border border-accent/50 px-8 py-4 text-sm font-bold uppercase tracking-wider text-accent transition-colors hover:bg-accent/10"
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
