"use client";

import { motion, useMotionValueEvent, useScroll } from "motion/react";
import { useState } from "react";
import { info } from "@/components/talentofino/site-data";

const links = [
  { href: "#links", label: "Links" },
  { href: "#servicos", label: "Serviços" },
  { href: "#horario", label: "Horário" },
  { href: "#avaliacoes", label: "Avaliações" },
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
          <span className="flex size-10 items-center justify-center overflow-hidden rounded-full border border-accent/50">
            <img src={info.logo} alt="Logo Talento Fino" className="h-full w-full object-cover" />
          </span>
          <span className="font-display text-xl tracking-wide">
            Talento <span className="text-accent">Fino</span>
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
          className="rounded-full bg-[image:var(--gradient-gold)] px-5 py-2 text-sm font-semibold text-primary-foreground transition-transform hover:scale-105"
        >
          Agendar
        </a>
      </nav>
    </motion.header>
  );
}
