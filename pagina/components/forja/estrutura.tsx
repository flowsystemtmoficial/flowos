import { motion, useScroll, useTransform } from "motion/react";
import { useRef } from "react";

const estrutura1 = "/images/forja/estrutura-1.jpg";
const estrutura2 = "/images/forja/estrutura-2.jpg";
const heroImg = "/images/forja/hero-gym.jpg";
const cycle = "/images/forja/mod-cycle.jpg";

const slides = [
  { image: estrutura2, title: "Área funcional", text: "Sled track de 20m, grama sintética e ancoragens." },
  { image: heroImg, title: "Sala de força", text: "12 racks, plataformas olímpicas e barras calibradas." },
  { image: cycle, title: "Studio imersivo", text: "Som 360°, luz reativa e bikes com medição de potência." },
  { image: estrutura1, title: "Vestiário premium", text: "Armários biométricos, sauna e toalhas inclusas." },
];

export function Estrutura() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({ target: ref });
  const x = useTransform(scrollYProgress, [0, 1], ["2%", "-72%"]);
  const bgText = useTransform(scrollYProgress, [0, 1], ["10%", "-40%"]);

  return (
    <section id="estrutura" ref={ref} className="relative h-[340vh] bg-surface">
      <div className="sticky top-0 flex h-[100svh] flex-col justify-center overflow-hidden">
        <motion.span
          style={{ x: bgText }}
          className="outline-text pointer-events-none absolute bottom-4 left-0 opacity-70 font-display text-[26vw] leading-none whitespace-nowrap"
          aria-hidden
        >
          Estrutura Estrutura
        </motion.span>

        <div className="relative z-10 mx-auto mb-10 w-full max-w-7xl px-5 lg:px-10">
          <p className="flex items-center gap-3 text-xs font-semibold tracking-[0.35em] text-primary uppercase">
            <span className="h-px w-10 bg-primary" />
            2.400 m² de treino
          </p>
          <h2 className="mt-4 font-display text-4xl sm:text-5xl lg:text-6xl">
            Cada canto pensado <span className="text-primary">para performance</span>
          </h2>
        </div>

        <motion.div style={{ x }} className="relative z-10 flex gap-6 px-5 lg:px-10">
          {slides.map((slide) => (
            <article
              key={slide.title}
              className="group relative h-[46vh] w-[78vw] shrink-0 overflow-hidden border border-border sm:w-[52vw] lg:w-[40vw]"
            >
              <img
                src={slide.image}
                alt={slide.title}
                loading="lazy"
                width={1280}
                height={960}
                className="size-full object-cover transition-transform duration-[1.2s] group-hover:scale-110"
              />
              <div className="absolute inset-0 bg-gradient-to-t from-background/95 to-transparent" />
              <div className="absolute inset-x-0 bottom-0 p-6">
                <h3 className="font-display text-2xl">{slide.title}</h3>
                <p className="mt-1 text-sm text-muted-foreground">{slide.text}</p>
              </div>
            </article>
          ))}
        </motion.div>
      </div>
    </section>
  );
}
