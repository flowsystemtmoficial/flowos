"use client";

import { AnimatePresence, motion, useScroll, useTransform } from "motion/react";
import { useRef, useState } from "react";
import { X } from "lucide-react";
import { Reveal, RevealText } from "@/components/riva/aceternity";
import { galeria } from "@/components/riva/site-data";

export function Galeria() {
  const ref = useRef<HTMLDivElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start end", "end start"] });
  const colA = useTransform(scrollYProgress, [0, 1], [60, -80]);
  const colB = useTransform(scrollYProgress, [0, 1], [-40, 90]);
  const [active, setActive] = useState<number | null>(null);

  const columns = [galeria.slice(0, 3), galeria.slice(3)];

  return (
    <section id="galeria" className="relative overflow-hidden py-24 sm:py-32">
      <div className="mx-auto max-w-6xl px-6">
        <Reveal>
          <span className="font-display text-sm tracking-[0.35em] text-accent uppercase">
            Galeria
          </span>
        </Reveal>
        <RevealText
          text="O ambiente, a mesa e a brasa"
          className="mt-4 font-display text-4xl sm:text-6xl"
        />

        <div ref={ref} className="mt-14 grid grid-cols-1 gap-6 sm:grid-cols-2">
          {columns.map((col, ci) => (
            <motion.div key={ci} style={{ y: ci === 0 ? colA : colB }} className="grid gap-6">
              {col.map((img) => {
                const index = galeria.indexOf(img);
                return (
                  <motion.button
                    key={img.src}
                    layoutId={`foto-${index}`}
                    onClick={() => setActive(index)}
                    whileHover={{ scale: 1.02 }}
                    className="group relative overflow-hidden rounded-2xl border border-border"
                  >
                    <img
                      src={img.src}
                      alt={img.alt}
                      loading="lazy"
                      className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-105"
                    />
                    <span className="absolute inset-0 bg-background/50 opacity-0 transition-opacity group-hover:opacity-100" />
                  </motion.button>
                );
              })}
            </motion.div>
          ))}
        </div>
      </div>

      <AnimatePresence>
        {active !== null && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            onClick={() => setActive(null)}
            className="fixed inset-0 z-50 flex items-center justify-center bg-background/90 p-6 backdrop-blur"
          >
            <motion.img
              layoutId={`foto-${active}`}
              src={galeria[active]!.src}
              alt={galeria[active]!.alt}
              className="max-h-[85vh] w-auto rounded-2xl border border-border"
            />
            <button
              type="button"
              aria-label="Fechar imagem"
              onClick={() => setActive(null)}
              className="absolute top-6 right-6 rounded-full border border-border bg-card p-2"
            >
              <X className="size-5" />
            </button>
          </motion.div>
        )}
      </AnimatePresence>
    </section>
  );
}
