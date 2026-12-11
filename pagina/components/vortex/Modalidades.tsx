import { useRef } from "react";
import { motion, useScroll, useTransform, type MotionValue } from "framer-motion";

type Card = {
  image: string;
  alt: string;
  title: string;
  text: string;
  cta: string;
};

const cards: Card[] = [
  {
    image: "/images/vortex/musculacao.jpg",
    alt: "Mãos com magnésio segurando uma barra carregada de anilhas de ferro",
    title: "Hipertrofia",
    text: "Periodização científica de força conduzida em equipamentos de biomecânica de última geração.",
    cta: "Explorar a força",
  },
  {
    image: "/images/vortex/artes-marciais.jpg",
    alt: "Lutador executando um chute alto em um dojo escuro",
    title: "Artes de Combate",
    text: "Muay Thai e Jiu-Jitsu brasileiro ensinados por faixas-pretas de nível mundial.",
    cta: "Explorar o combate",
  },
];

function ModalidadeCard({ card, index, progress }: { card: Card; index: number; progress: MotionValue<number> }) {
  const y = useTransform(progress, [0, 1], [index === 0 ? 40 : 80, index === 0 ? -40 : -80]);

  return (
    <motion.article
      initial={{ opacity: 0, y: 60 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, amount: 0.3 }}
      transition={{ duration: 1, delay: index * 0.15, ease: [0.16, 1, 0.3, 1] }}
      className="group relative aspect-[4/5] overflow-hidden bg-coal md:aspect-square"
    >
      <motion.img
        style={{ y }}
        src={card.image}
        alt={card.alt}
        loading="lazy"
        width={1008}
        height={1008}
        className="absolute inset-0 -top-[8%] h-[116%] w-full scale-100 object-cover opacity-40 grayscale transition-transform duration-700 group-hover:scale-105 group-hover:opacity-60"
      />
      <div className="absolute inset-0 bg-gradient-to-t from-onyx via-transparent to-transparent" />
      <div className="absolute inset-0 opacity-0 transition-opacity duration-500 group-hover:opacity-100 [background:radial-gradient(600px_circle_at_50%_100%,color-mix(in_oklab,var(--ember)_22%,transparent),transparent_60%)]" />

      <div className="absolute bottom-8 left-8 right-8 md:bottom-10 md:left-10">
        <h3 className="font-display text-5xl uppercase">{card.title}</h3>
        <p className="mt-2 max-w-xs text-muted-foreground">{card.text}</p>
        <div className="mt-6 flex items-center gap-2 transition-colors group-hover:text-ember">
          <span className="text-xs font-bold uppercase tracking-widest">{card.cta}</span>
          <div className="h-px w-8 bg-foreground transition-all duration-300 group-hover:w-14 group-hover:bg-ember" />
        </div>
      </div>
    </motion.article>
  );
}

export function Modalidades() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start end", "end start"] });

  return (
    <section id="modalidades" ref={ref} className="px-6 py-32 md:px-8">
      <div className="mx-auto grid max-w-7xl grid-cols-1 gap-4 md:grid-cols-2">
        {cards.map((card, i) => (
          <ModalidadeCard key={card.title} card={card} index={i} progress={scrollYProgress} />
        ))}
      </div>
    </section>
  );
}
