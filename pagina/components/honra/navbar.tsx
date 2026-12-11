import { useState } from "react";
import {
  motion,
  AnimatePresence,
  useScroll,
  useMotionValueEvent,
} from "framer-motion";
import { Menu, X } from "lucide-react";
import { cn } from "@/lib/utils";
import { scrollToId } from "@/lib/lenis";

const LINKS = [
  { label: "Início", id: "inicio" },
  { label: "Modalidades", id: "modalidades" },
  { label: "O CT", id: "sobre" },
  { label: "Equipe", id: "equipe" },
  { label: "Horários", id: "horarios" },
];

export function Navbar() {
  const [scrolled, setScrolled] = useState(false);
  const [open, setOpen] = useState(false);
  const { scrollY } = useScroll();

  useMotionValueEvent(scrollY, "change", (v) => setScrolled(v > 40));

  const go = (id: string) => {
    setOpen(false);
    scrollToId(id);
  };

  return (
    <motion.header
      initial={{ y: -80, opacity: 0 }}
      animate={{ y: 0, opacity: 1 }}
      transition={{ duration: 0.8, ease: [0.22, 1, 0.36, 1] }}
      className={cn(
        "fixed inset-x-0 top-0 z-50 transition-all duration-500",
        scrolled
          ? "border-b border-border bg-background/85 backdrop-blur-xl"
          : "border-b border-transparent bg-transparent",
      )}
    >
      <nav className="mx-auto flex h-[72px] max-w-7xl items-center justify-between px-5 md:px-8">
        <button
          onClick={() => go("inicio")}
          className="flex items-baseline gap-1 font-display text-2xl tracking-widest uppercase"
          aria-label="HONRA CT — voltar ao início"
        >
          <span className="text-foreground">Honra</span>
          <span className="text-primary">CT</span>
        </button>

        <ul className="hidden items-center gap-8 lg:flex">
          {LINKS.map((link) => (
            <li key={link.id}>
              <button
                onClick={() => go(link.id)}
                className="group relative text-xs font-semibold tracking-[0.25em] text-muted-foreground uppercase transition-colors duration-300 hover:text-foreground"
              >
                {link.label}
                <span className="absolute -bottom-1.5 left-0 h-px w-0 bg-primary transition-all duration-300 group-hover:w-full" />
              </button>
            </li>
          ))}
        </ul>

        <div className="flex items-center gap-3">
          <button
            onClick={() => go("contato")}
            className="hidden rounded-md bg-primary px-5 py-2.5 font-display text-xs tracking-[0.2em] text-primary-foreground uppercase transition-all duration-300 hover:glow-primary hover:brightness-110 lg:block"
          >
            Aula grátis
          </button>
          <button
            onClick={() => setOpen((v) => !v)}
            className="flex h-10 w-10 items-center justify-center rounded-md border border-border text-foreground lg:hidden"
            aria-label={open ? "Fechar menu" : "Abrir menu"}
          >
            {open ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
          </button>
        </div>
      </nav>

      <AnimatePresence>
        {open && (
          <motion.div
            initial={{ height: 0, opacity: 0 }}
            animate={{ height: "auto", opacity: 1 }}
            exit={{ height: 0, opacity: 0 }}
            transition={{ duration: 0.35, ease: [0.22, 1, 0.36, 1] }}
            className="overflow-hidden border-b border-border bg-background/95 backdrop-blur-xl lg:hidden"
          >
            <ul className="space-y-1 px-5 py-4">
              {LINKS.map((link, i) => (
                <motion.li
                  key={link.id}
                  initial={{ opacity: 0, x: -16 }}
                  animate={{ opacity: 1, x: 0 }}
                  transition={{ delay: 0.05 * i }}
                >
                  <button
                    onClick={() => go(link.id)}
                    className="block w-full py-3 text-left font-display text-lg tracking-widest text-foreground uppercase"
                  >
                    {link.label}
                  </button>
                </motion.li>
              ))}
              <li className="pt-2 pb-2">
                <button
                  onClick={() => go("contato")}
                  className="w-full rounded-md bg-primary px-5 py-3 font-display text-sm tracking-[0.2em] text-primary-foreground uppercase"
                >
                  Agendar aula grátis
                </button>
              </li>
            </ul>
          </motion.div>
        )}
      </AnimatePresence>
    </motion.header>
  );
}
