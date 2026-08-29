"use client";

import Link from "next/link";
import { motion, useScroll, useTransform } from "motion/react";
import { useRef } from "react";
import { MapPin, MessageCircle, Star, ChevronDown, BookOpen } from "lucide-react";
import { Embers, Magnetic, RevealText } from "@/components/riva/aceternity";
import { images, info } from "@/components/riva/site-data";

export function Hero() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end start"] });
  const bgY = useTransform(scrollYProgress, [0, 1], ["0%", "22%"]);
  const bgScale = useTransform(scrollYProgress, [0, 1], [1.08, 1.25]);
  const contentY = useTransform(scrollYProgress, [0, 1], [0, 120]);
  const contentOpacity = useTransform(scrollYProgress, [0, 0.7], [1, 0]);

  return (
    <section
      ref={ref}
      className="riva-grain relative flex min-h-[100svh] items-center justify-center overflow-hidden"
    >
      <motion.div style={{ y: bgY, scale: bgScale }} className="absolute inset-0">
        <img
          src={images.salaoFesta}
          alt="Salão da Churrascaria O Riva cheio de clientes em Itapipoca"
          className="h-full w-full scale-105 object-cover blur-[2px]"
        />
      </motion.div>
      <div className="absolute inset-0 bg-background/78" />
      <div className="absolute inset-0 bg-[image:var(--gradient-night)]" />
      <Embers />

      <motion.div
        style={{ y: contentY, opacity: contentOpacity }}
        className="relative z-10 mx-auto max-w-4xl px-6 text-center"
      >
        <motion.div
          initial={{ opacity: 0, y: 12 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.6 }}
          className="mb-6 inline-flex items-center gap-2 rounded-full border border-accent/40 bg-card/60 px-4 py-1.5 text-sm text-cream/90 backdrop-blur"
        >
          <Star className="size-4 fill-accent text-accent" />
          {info.nota.toString().replace(".", ",")} · {info.criticas} avaliações no Google
        </motion.div>

        <RevealText
          as="h1"
          text="Churrascaria O Riva"
          className="font-display text-5xl leading-[0.95] sm:text-7xl lg:text-8xl"
          wordClassName="riva-text-ember-gradient"
        />

        <motion.p
          initial={{ opacity: 0, y: 16 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.8, delay: 0.5 }}
          className="mx-auto mt-6 max-w-xl text-lg text-muted-foreground"
        >
          Carne na brasa, mesa na sombra e o melhor movimento da Praça da Prefeitura, em
          Itapipoca&nbsp;— CE.
        </motion.p>

        <motion.div
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.8, delay: 0.7 }}
          className="mt-10 flex flex-wrap items-center justify-center gap-4"
        >
          <Magnetic>
            <Link
              href="/riva/cardapio"
              className="inline-flex items-center gap-2 rounded-full bg-[image:var(--gradient-ember)] px-7 py-3.5 font-semibold text-ember-foreground shadow-[var(--shadow-ember)] transition-transform hover:scale-[1.03]"
            >
              <BookOpen className="size-5" /> Ver cardápio
            </Link>
          </Magnetic>
          <Magnetic>
            <a
              href={info.whatsapp}
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-2 rounded-full border border-border bg-card/60 px-7 py-3.5 font-semibold text-foreground backdrop-blur transition-colors hover:border-accent/60"
            >
              <MessageCircle className="size-5" /> Fazer pedido no WhatsApp
            </a>
          </Magnetic>
          <Magnetic>
            <a
              href={info.maps}
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-2 rounded-full border border-border bg-card/60 px-7 py-3.5 font-semibold text-foreground backdrop-blur transition-colors hover:border-accent/60"
            >
              <MapPin className="size-5" /> Como chegar
            </a>
          </Magnetic>
        </motion.div>
      </motion.div>

      <motion.div
        aria-hidden
        animate={{ y: [0, 10, 0] }}
        transition={{ duration: 2, repeat: Infinity, ease: "easeInOut" }}
        className="absolute bottom-8 z-10 text-muted-foreground"
      >
        <ChevronDown className="size-7" />
      </motion.div>
    </section>
  );
}
