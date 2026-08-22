import { useRef } from "react";
import { motion, useInView } from "framer-motion";
import { Clock, MapPin, Phone } from "lucide-react";
import { GridBeams } from "@/components/ui/grid-beams";
import { Spotlight } from "@/components/ui/spotlight";
import { MovingBorderButton } from "@/components/ui/moving-border";

const CONTACTS = [
  { icon: MapPin, text: "Av. Bezerra de Menezes, 2450 — Fortaleza/CE" },
  { icon: Phone, text: "(85) 99999-0000" },
  { icon: Clock, text: "Seg a Sáb • 06h às 22h" },
];

export function CtaSection() {
  const titleRef = useRef<HTMLDivElement>(null);
  const titleInView = useInView(titleRef, { once: true, margin: "-80px" });

  return (
    <section
      id="contato"
      className="relative overflow-hidden border-t border-border py-28 md:py-44"
    >
      <GridBeams />
      <Spotlight
        className="-top-52 left-1/2 -translate-x-1/2"
        fill="oklch(0.52 0.2 27)"
      />

      <div className="relative z-10 mx-auto max-w-4xl px-5 text-center md:px-8">
        <motion.p
          initial={{ opacity: 0, y: 16 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 0.5 }}
          className="flex items-center justify-center gap-3 text-xs font-semibold tracking-[0.35em] text-primary uppercase"
        >
          <span className="h-px w-8 bg-primary" />
          O primeiro passo
          <span className="h-px w-8 bg-primary" />
        </motion.p>

        <div
          ref={titleRef}
          className="mt-6 font-display text-[clamp(2.6rem,7vw,6rem)] leading-[0.95] tracking-wide uppercase"
        >
          {["Pronto para o", "primeiro round?"].map((line, i) => (
            <span key={line} className="block overflow-hidden pb-1">
              <motion.span
                initial={{ y: "115%" }}
                animate={titleInView ? { y: "0%" } : { y: "115%" }}
                transition={{
                  duration: 0.85,
                  delay: 0.1 + i * 0.14,
                  ease: [0.22, 1, 0.36, 1],
                }}
                className={
                  i === 1 ? "block text-primary" : "block text-foreground"
                }
              >
                {line}
              </motion.span>
            </span>
          ))}
        </div>

        <motion.p
          initial={{ opacity: 0, y: 24 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 0.6, delay: 0.4 }}
          className="mx-auto mt-6 max-w-xl leading-relaxed text-muted-foreground"
        >
          Agende sua aula experimental gratuita. Sem compromisso, sem
          experiência necessária — só traga a vontade. O resto a gente constrói
          junto.
        </motion.p>

        <motion.div
          initial={{ opacity: 0, y: 24 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 0.6, delay: 0.55 }}
          className="mt-10 flex justify-center"
        >
          <MovingBorderButton
            as="a"
            href="https://wa.me/5585999990000?text=Quero%20agendar%20minha%20aula%20experimental%20gratuita%20no%20HONRA%20CT"
            target="_blank"
            rel="noopener noreferrer"
          >
            Agendar aula gratuita
          </MovingBorderButton>
        </motion.div>

        <motion.div
          initial={{ opacity: 0 }}
          whileInView={{ opacity: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.8, delay: 0.7 }}
          className="mt-14 flex flex-wrap items-center justify-center gap-x-10 gap-y-4"
        >
          {CONTACTS.map((contact) => (
            <span
              key={contact.text}
              className="flex items-center gap-2 text-sm text-muted-foreground"
            >
              <contact.icon className="h-4 w-4 text-primary" />
              {contact.text}
            </span>
          ))}
        </motion.div>
      </div>
    </section>
  );
}
