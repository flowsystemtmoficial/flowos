"use client";

import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import { motion, AnimatePresence } from "motion/react";
import {
  ArrowLeft,
  Flame,
  Minus,
  Plus,
  ShoppingBag,
  Clock,
  MapPin,
} from "lucide-react";

import { Embers } from "@/components/miraima/motion-primitives";
import { WHATSAPP, images, MAPS } from "@/components/miraima/site-data";
import { MENU_CATEGORIES, MENU_FOOTNOTE, type MenuItem } from "@/components/miraima/menu-data";

type CartLine = { id: string; nome: string; preco: number; quantidade: number };

function formatPreco(valor: number) {
  return valor.toFixed(2).replace(".", ",");
}

export default function CardapioDigital() {
  const [activeCategory, setActiveCategory] = useState(MENU_CATEGORIES[0].id);
  const [cart, setCart] = useState<CartLine[]>([]);
  const tabRef = useRef<HTMLDivElement>(null);
  const categoryRefs = useRef<Record<string, HTMLElement | null>>({});

  const totalItens = cart.reduce((sum, item) => sum + item.quantidade, 0);
  const subtotal = cart.reduce((sum, item) => sum + item.preco * item.quantidade, 0);

  const addItem = (item: MenuItem) => {
    setCart((prev) => {
      const existing = prev.find((line) => line.id === item.id);
      if (existing) {
        return prev.map((line) =>
          line.id === item.id ? { ...line, quantidade: line.quantidade + 1 } : line,
        );
      }
      return [...prev, { id: item.id, nome: item.nome, preco: item.preco, quantidade: 1 }];
    });
  };

  const removeItem = (itemId: string) => {
    setCart((prev) => {
      const existing = prev.find((line) => line.id === itemId);
      if (existing && existing.quantidade > 1) {
        return prev.map((line) =>
          line.id === itemId ? { ...line, quantidade: line.quantidade - 1 } : line,
        );
      }
      return prev.filter((line) => line.id !== itemId);
    });
  };

  const getQty = (itemId: string) => cart.find((line) => line.id === itemId)?.quantidade ?? 0;

  const scrollToCategory = (categoryId: string) => {
    setActiveCategory(categoryId);
    const el = categoryRefs.current[categoryId];
    if (el) {
      const offset = 148;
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
        { rootMargin: "-148px 0px -55% 0px", threshold: 0 },
      );

      observer.observe(el);
      observers.push(observer);
    });

    return () => observers.forEach((o) => o.disconnect());
  }, []);

  const checkoutWhatsApp = () => {
    if (cart.length === 0) return;

    let msg = "🔥 *PEDIDO — BARRACA O MIRAÍMA* 🔥\n\n";
    msg += "Olá! Gostaria de fazer o seguinte pedido:\n";
    msg += "─────────────────────────\n";

    cart.forEach((item) => {
      const total = (item.preco * item.quantidade).toFixed(2).replace(".", ",");
      const unit = item.preco.toFixed(2).replace(".", ",");
      msg += `*${item.quantidade}x* ${item.nome}\n`;
      msg += `└ _(R$ ${unit} cada)_ → *R$ ${total}*\n\n`;
    });

    msg += "─────────────────────────\n";
    msg += `*SUBTOTAL:* R$ ${formatPreco(subtotal)}\n`;
    msg += "*ENTREGA:* A combinar\n";
    msg += `*TOTAL:* R$ ${formatPreco(subtotal)}\n\n`;
    msg += "📍 Av. Anastácio Braga, 200 — Praça da Prefeitura, Itapipoca-CE\n";
    msg += "_Por favor, confirme disponibilidade e tempo de entrega._";

    window.open(`${WHATSAPP}?text=${encodeURIComponent(msg)}`, "_blank");
  };

  return (
    <div className="theme-miraima min-h-screen bg-background text-foreground font-sans antialiased">
      <div className="pointer-events-none fixed inset-0 overflow-hidden" aria-hidden>
        <Embers count={18} />
        <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_top,color-mix(in_oklab,var(--brasa)_18%,transparent),transparent_55%)]" />
      </div>

      <div className="relative mx-auto min-h-screen max-w-lg border-x border-border/40 bg-background/95 shadow-2xl backdrop-blur-sm">
        {/* Header fixo */}
        <header className="border-border/60 bg-background/90 sticky top-0 z-40 border-b backdrop-blur-md">
          <div className="flex items-center justify-between gap-3 px-4 py-3">
            <Link
              href="/miraima"
              className="text-muted-foreground hover:text-amarelo flex items-center gap-1.5 text-xs font-bold uppercase tracking-wider transition-colors"
            >
              <ArrowLeft className="h-4 w-4" />
              Voltar
            </Link>
            <div className="flex items-center gap-2">
              <Flame className="text-brasa h-4 w-4" />
              <span className="font-display text-sm uppercase tracking-wide">Cardápio</span>
            </div>
            <div className="bg-brasa/15 text-brasa flex h-8 w-8 items-center justify-center rounded-full text-xs font-bold">
              {totalItens}
            </div>
          </div>

          {/* Hero compacto */}
          <div className="relative h-36 overflow-hidden">
            <img
              src={images.placa}
              alt="Placa Barraca O Miraíma"
              className="h-full w-full object-cover opacity-90"
            />
            <div className="from-background via-background/40 absolute inset-0 bg-gradient-to-t to-transparent" />
            <div className="absolute inset-x-0 bottom-0 px-5 pb-4">
              <p className="text-amarelo text-[10px] font-bold tracking-[0.35em] uppercase">Itapipoca · CE</p>
              <h1 className="text-glow-miraima mt-1 text-3xl uppercase leading-none">Barraca O Miraíma</h1>
              <div className="text-muted-foreground mt-2 flex flex-wrap gap-3 text-[10px] font-semibold uppercase tracking-wider">
                <span className="flex items-center gap-1">
                  <Clock className="h-3 w-3" /> 10h — 00h
                </span>
                <span className="flex items-center gap-1">
                  <MapPin className="h-3 w-3" /> Praça da Prefeitura
                </span>
              </div>
            </div>
          </div>

          {/* Abas de categoria */}
          <div
            ref={tabRef}
            className="border-border/40 flex gap-2 overflow-x-auto border-t px-4 py-3 no-scrollbar"
          >
            {MENU_CATEGORIES.map((cat) => {
              const active = activeCategory === cat.id;
              return (
                <button
                  key={cat.id}
                  id={`tab-${cat.id}`}
                  type="button"
                  onClick={() => scrollToCategory(cat.id)}
                  className={`shrink-0 rounded-full px-4 py-2 text-xs font-bold uppercase tracking-wider transition-all ${
                    active
                      ? "btn-glow-miraima bg-brasa text-primary-foreground scale-105"
                      : "border-border bg-card text-muted-foreground hover:border-amarelo/40 border"
                  }`}
                >
                  {cat.nome}
                </button>
              );
            })}
          </div>
        </header>

        {/* Lista do cardápio */}
        <main className="space-y-12 px-4 py-8 pb-36">
          {MENU_CATEGORIES.map((category, catIndex) => (
            <section
              key={category.id}
              id={category.id}
              ref={(el) => {
                categoryRefs.current[category.id] = el;
              }}
              className="scroll-mt-36"
            >
              <motion.div
                initial={{ opacity: 0, y: 16 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, margin: "-60px" }}
                transition={{ duration: 0.5, delay: catIndex * 0.04 }}
              >
                <div className="flex items-end justify-between gap-4 border-b border-border/50 pb-3">
                  <div>
                    <h2 className="text-amarelo text-2xl uppercase">{category.nome}</h2>
                    <p className="text-muted-foreground mt-1 text-xs">{category.subtitulo}</p>
                  </div>
                  <span className="text-muted-foreground text-[10px] font-bold uppercase tracking-widest">
                    {String(catIndex + 1).padStart(2, "0")}
                  </span>
                </div>

                <div className="mt-5 space-y-4">
                  {category.itens.map((item) => {
                    const qty = getQty(item.id);
                    return (
                      <article
                        key={item.id}
                        className="border-border bg-card/80 group overflow-hidden rounded-2xl border transition-colors hover:border-amarelo/25"
                      >
                        <div className="flex gap-0">
                          {item.img ? (
                            <div className="relative h-28 w-28 shrink-0 overflow-hidden sm:h-32 sm:w-32">
                              <img
                                src={item.img}
                                alt={item.nome}
                                className="h-full w-full object-cover transition-transform duration-500 group-hover:scale-110"
                              />
                              <div className="from-card absolute inset-0 bg-gradient-to-r to-transparent" />
                            </div>
                          ) : (
                            <div className="bg-brasa/10 text-brasa flex h-28 w-16 shrink-0 items-center justify-center sm:h-32">
                              <Flame className="h-6 w-6 opacity-60" />
                            </div>
                          )}

                          <div className="flex min-w-0 flex-1 flex-col justify-between p-4">
                            <div>
                              <div className="flex flex-wrap items-center gap-2">
                                <h3 className="text-sm font-bold uppercase tracking-wide">{item.nome}</h3>
                                {item.tag && (
                                  <span className="bg-amarelo/15 text-amarelo rounded-md px-1.5 py-0.5 text-[9px] font-bold uppercase">
                                    {item.tag}
                                  </span>
                                )}
                              </div>
                              <p className="text-muted-foreground mt-1 line-clamp-2 text-xs leading-relaxed">
                                {item.descricao}
                              </p>
                            </div>

                            <div className="mt-3 flex items-center justify-between gap-2">
                              <span className="text-amarelo text-lg font-bold">
                                R$ {formatPreco(item.preco)}
                              </span>

                              {qty > 0 ? (
                                <div className="bg-brasa text-primary-foreground flex items-center gap-3 rounded-full px-3 py-1.5 text-sm font-bold">
                                  <button
                                    type="button"
                                    onClick={() => removeItem(item.id)}
                                    className="flex h-6 w-6 items-center justify-center rounded-full hover:bg-black/10"
                                    aria-label="Remover um"
                                  >
                                    <Minus className="h-3.5 w-3.5" />
                                  </button>
                                  <span className="min-w-[1ch] text-center">{qty}</span>
                                  <button
                                    type="button"
                                    onClick={() => addItem(item)}
                                    className="flex h-6 w-6 items-center justify-center rounded-full hover:bg-black/10"
                                    aria-label="Adicionar um"
                                  >
                                    <Plus className="h-3.5 w-3.5" />
                                  </button>
                                </div>
                              ) : (
                                <button
                                  type="button"
                                  onClick={() => addItem(item)}
                                  className="border-amarelo/40 text-amarelo hover:bg-amarelo/10 flex h-9 w-9 items-center justify-center rounded-full border transition-colors"
                                  aria-label={`Adicionar ${item.nome}`}
                                >
                                  <Plus className="h-4 w-4" />
                                </button>
                              )}
                            </div>
                          </div>
                        </div>
                      </article>
                    );
                  })}
                </div>
              </motion.div>
            </section>
          ))}

          <p className="text-muted-foreground border-border border-t pt-6 text-center text-[10px] leading-relaxed uppercase tracking-wider">
            {MENU_FOOTNOTE}
          </p>

          <div className="flex flex-col gap-3 pb-4">
            <a
              href={MAPS}
              target="_blank"
              rel="noreferrer"
              className="border-border text-muted-foreground hover:text-foreground flex items-center justify-center gap-2 rounded-full border py-3 text-xs font-bold uppercase tracking-wider transition-colors"
            >
              <MapPin className="h-4 w-4" /> Como chegar na praça
            </a>
          </div>
        </main>

        {/* Carrinho flutuante */}
        <AnimatePresence>
          {totalItens > 0 && (
            <motion.div
              initial={{ y: 80, opacity: 0 }}
              animate={{ y: 0, opacity: 1 }}
              exit={{ y: 80, opacity: 0 }}
              className="fixed bottom-0 left-1/2 z-50 w-full max-w-lg -translate-x-1/2 px-4 pb-5"
            >
              <div className="border-border bg-card/95 flex items-center justify-between gap-3 rounded-2xl border p-4 shadow-[0_-8px_40px_rgba(0,0,0,0.45)] backdrop-blur-md">
                <div className="flex items-center gap-3">
                  <div className="bg-brasa/20 text-brasa flex h-11 w-11 items-center justify-center rounded-xl">
                    <ShoppingBag className="h-5 w-5" />
                  </div>
                  <div>
                    <p className="text-[10px] font-bold uppercase tracking-widest text-muted-foreground">
                      Seu pedido
                    </p>
                    <p className="text-sm font-bold">
                      {totalItens} {totalItens === 1 ? "item" : "itens"} ·{" "}
                      <span className="text-amarelo">R$ {formatPreco(subtotal)}</span>
                    </p>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={checkoutWhatsApp}
                  className="btn-glow-miraima bg-brasa text-primary-foreground shrink-0 rounded-xl px-5 py-3 text-xs font-bold uppercase tracking-wider transition-transform hover:scale-[1.02] active:scale-95"
                >
                  Pedir
                </button>
              </div>
            </motion.div>
          )}
        </AnimatePresence>
      </div>
    </div>
  );
}
