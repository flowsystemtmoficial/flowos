"use client";

import { useState, useEffect } from "react";
import { motion, useScroll, useTransform } from "motion/react";
import { evento, patrocinadores } from "@/app/(sites)/on-itapipoca/data/event";

const links = [
  { href: "#sobre", label: "Evento" },
  { href: "#categorias", label: "Categorias" },
  { href: "#programacao", label: "Programação" },
  { href: "#atletas", label: "Atletas" },
  { href: "/on-itapipoca/chaves", label: "Chaves", external: true },
  { href: "#local", label: "Local" },
  ...(patrocinadores.length > 0
    ? [{ href: "#patrocinadores", label: "Patrocínio", external: false }]
    : []),
  { href: "#faq", label: "FAQ" },
];

export function SiteNav() {
  const { scrollY } = useScroll();
  const bg = useTransform(scrollY, [0, 200], ["oklch(0 0 0 / 0)", "oklch(0.09 0.006 20 / 0.85)"]);
  const borderOpacity = useTransform(scrollY, [0, 200], [0, 1]);
  const [user, setUser] = useState<any>(null);

  useEffect(() => {
    fetch("/api/auth/me")
      .then((res) => res.json())
      .then((data) => {
        if (data.success && data.authenticated && data.user) {
          setUser(data.user);
        } else {
          setUser(null);
        }
      })
      .catch((err) => console.error("Erro ao buscar sessão no menu:", err));
  }, []);

  return (
    <motion.header
      style={{ backgroundColor: bg }}
      className="fixed inset-x-0 top-0 z-50 pt-[env(safe-area-inset-top,0px)] backdrop-blur-md"
    >
      <motion.div
        style={{ opacity: borderOpacity }}
        className="absolute inset-x-0 bottom-0 h-px bg-border"
      />
      <nav className="mx-auto flex max-w-6xl items-center justify-between px-6 py-4">
        <a href="#topo" className="font-display text-xl tracking-[0.2em] text-foreground">
          {evento.nome}
        </a>
        <ul className="hidden items-center gap-7 md:flex">
          {links.map((l) => (
            <li key={l.href}>
              <a
                href={l.href}
                className="story-link text-xs tracking-[0.2em] text-muted-foreground uppercase transition-colors hover:text-foreground"
              >
                {l.label}
              </a>
            </li>
          ))}
        </ul>
        <div className="flex items-center gap-3">
          {!user ? (
            <>
              <a
                href="/on-itapipoca/login"
                className="font-display border border-blood px-5 py-2 text-base tracking-widest text-foreground uppercase transition-colors hover:bg-blood/10"
              >
                Acessar
              </a>
              <a
                href="/on-itapipoca/cadastro"
                className="font-display bg-blood px-5 py-2 text-base tracking-widest text-primary-foreground uppercase transition-colors hover:bg-blood-glow"
              >
                Inscrever
              </a>
            </>
          ) : (
            <a
              href="/on-itapipoca/area-atleta"
              className="font-display bg-blood px-5 py-2 text-base tracking-widest text-primary-foreground uppercase transition-colors hover:bg-blood-glow"
            >
              Área do Atleta
            </a>
          )}
        </div>
      </nav>
    </motion.header>
  );
}
