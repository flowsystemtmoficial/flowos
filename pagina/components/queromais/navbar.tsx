"use client";

import { motion, useMotionValueEvent, useScroll } from "motion/react";
import { useState } from "react";
import { openWithConfetti } from "@/components/queromais/confetti";
import { info } from "@/components/queromais/site-data";

const links = [
  { href: "#links", label: "Links" },
  { href: "#cardapio", label: "Cardápio" },
  { href: "#pedido", label: "Peça já" },
  { href: "#local", label: "Local" },
];

export function Navbar() {
  const { scrollY } = useScroll();
  const [solid, setSolid] = useState(false);
  useMotionValueEvent(scrollY, "change", (v) => setSolid(v > 80));

  return (
    <motion.header
      initial={{ y: -80, opacity: 0 }}
      animate={{ y: 0, opacity: 1 }}
      transition={{ duration: 0.7, delay: 0.2 }}
      className={`fixed inset-x-0 top-0 z-40 transition-colors duration-300 ${
        solid ? "border-b border-border bg-background/80 backdrop-blur-xl" : ""
      }`}
    >
      <nav className="mx-auto flex max-w-6xl items-center justify-between px-6 py-4">
        <a href="#top" className="flex items-center gap-3">
          <span className="flex size-10 items-center justify-center overflow-hidden rounded-full border border-accent/50 bg-card">
            <img
              src={info.logo}
              alt={`Logo ${info.nome}`}
              className="h-full w-full object-cover"
              onError={(e) => {
                e.currentTarget.style.display = "none";
              }}
            />
          </span>
          <span className="font-display text-xl tracking-wide">
            Quero <span className="text-accent">Mais</span>
          </span>
        </a>
        <ul className="hidden items-center gap-7 text-sm text-muted-foreground lg:flex">
          {links.map((l) => (
            <li key={l.href}>
              <a href={l.href} className="transition-colors hover:text-accent">
                {l.label}
              </a>
            </li>
          ))}
        </ul>
        <a
          href={info.whatsapp}
          target="_blank"
          rel="noreferrer"
          onClick={(e) => openWithConfetti(e, info.whatsapp)}
          className="rounded-full bg-[image:var(--gradient-gold)] px-5 py-2 text-sm font-semibold text-primary-foreground transition-transform hover:scale-105"
        >
          Pedir agora
        </a>
      </nav>
    </motion.header>
  );
}
