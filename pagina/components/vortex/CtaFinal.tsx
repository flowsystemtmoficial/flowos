import { useRef } from "react";
import { motion, useScroll, useTransform } from "framer-motion";
import { getWhatsAppLink } from "@/lib/whatsapp";

export function CtaFinal() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start end", "end start"] });
  const x = useTransform(scrollYProgress, [0, 1], ["-12%", "12%"]);
  const scale = useTransform(scrollYProgress, [0, 1], [0.9, 1.15]);

  return (
    <section id="matricula" ref={ref} className="relative overflow-hidden py-40">
      <div className="absolute inset-0 flex items-center justify-center">
        <motion.div
          style={{ x, scale }}
          className="select-none whitespace-nowrap font-display text-[30vw] leading-none text-foreground/[0.03]"
        >
          VORTEX
        </motion.div>
      </div>

      <div className="relative z-10 px-6 text-center">
        <motion.h2
          initial={{ opacity: 0, y: 40 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, amount: 0.5 }}
          transition={{ duration: 1, ease: [0.16, 1, 0.3, 1] }}
          className="mb-8 font-display text-6xl uppercase leading-[0.85] md:text-8xl"
        >
          Supere seus <br /> limites
        </motion.h2>

        <motion.a
          href={getWhatsAppLink()}
          target="_blank"
          rel="noopener noreferrer"
          initial={{ opacity: 0, y: 24 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, amount: 0.5 }}
          transition={{ duration: 0.8, delay: 0.15, ease: [0.16, 1, 0.3, 1] }}
          className="group relative inline-block overflow-hidden bg-ember px-12 py-5 font-bold uppercase tracking-widest text-foreground"
        >
          <span className="relative z-10">Aula experimental de 7 dias</span>
          <div className="absolute inset-0 translate-y-full bg-foreground transition-transform duration-300 group-hover:translate-y-0" />
          <span className="absolute inset-0 z-20 flex items-center justify-center px-12 text-onyx opacity-0 transition-opacity duration-300 group-hover:opacity-100">
            Aula experimental de 7 dias
          </span>
        </motion.a>
      </div>
    </section>
  );
}
