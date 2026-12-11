import { motion } from "motion/react";
import { Reveal } from "@/components/ui/reveal";
import { gallery } from "./studio-data";

export function GallerySection() {
  return (
    <section id="galeria" className="border-t border-border py-28">
      <div className="mx-auto max-w-6xl px-6">
        <Reveal>
          <p className="font-mono text-xs uppercase tracking-[0.4em] text-primary">
            02 — Portfólio
          </p>
          <h2 className="mt-4 text-4xl font-bold sm:text-5xl">Trabalhos recentes</h2>
        </Reveal>

        <div className="mt-14 grid grid-cols-2 gap-3 md:grid-cols-3">
          {gallery.map((item, i) => (
            <motion.figure
              key={item.alt}
              initial={{ opacity: 0, y: 32 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, margin: "-60px" }}
              transition={{ duration: 0.7, delay: (i % 3) * 0.08, ease: [0.22, 1, 0.36, 1] }}
              className="group relative overflow-hidden border border-border"
            >
              <img
                src={item.src}
                alt={item.alt}
                width={800}
                height={1000}
                loading="lazy"
                className="aspect-[4/5] w-full object-cover grayscale transition-all duration-700 group-hover:scale-105 group-hover:grayscale-0"
              />
              <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-background/90 via-transparent to-transparent opacity-0 transition-opacity duration-500 group-hover:opacity-100" />
            </motion.figure>
          ))}
        </div>
      </div>
    </section>
  );
}