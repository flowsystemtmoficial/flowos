import { animate, useInView } from "motion/react";
import { useEffect, useRef, useState } from "react";

import { Marquee } from "@/components/aceternity/marquee";

const words = ["Força", "Disciplina", "Resultado", "Suor", "Constância", "Superação"];

export function MarqueeStrip() {
  return (
    <div className="relative border-y border-border bg-primary py-4">
      <Marquee speed={26}>
        {words.map((word, i) => (
          <span
            key={`${word}-${i}`}
            className="flex items-center gap-8 px-8 font-display text-2xl text-primary-foreground sm:text-3xl"
          >
            {word}
            <span className="size-2 rotate-45 bg-primary-foreground/60" />
          </span>
        ))}
      </Marquee>
    </div>
  );
}

const stats = [
  { value: 4200, suffix: "+", label: "Alunos formados" },
  { value: 180, suffix: "", label: "Aulas por semana" },
  { value: 2400, suffix: "m²", label: "De estrutura" },
  { value: 17, suffix: " anos", label: "Forjando gente" },
];

export function Stats() {
  return (
    <section className="relative border-b border-border py-24 lg:py-32">
      <div className="mx-auto grid max-w-7xl grid-cols-2 gap-px overflow-hidden border border-border bg-border px-0 lg:grid-cols-4">
        {stats.map((stat) => (
          <div
            key={stat.label}
            className="bg-background px-6 py-12 text-center transition-colors duration-500 hover:bg-surface"
          >
            <Counter value={stat.value} suffix={stat.suffix} />
            <p className="mt-3 text-xs tracking-[0.2em] text-muted-foreground uppercase">
              {stat.label}
            </p>
          </div>
        ))}
      </div>
    </section>
  );
}

function Counter({ value, suffix }: { value: number; suffix: string }) {
  const ref = useRef<HTMLSpanElement>(null);
  const inView = useInView(ref, { once: true, margin: "-80px" });
  const [display, setDisplay] = useState(0);

  useEffect(() => {
    if (!inView) return;
    const controls = animate(0, value, {
      duration: 1.8,
      ease: [0.16, 1, 0.3, 1],
      onUpdate: (latest) => setDisplay(Math.round(latest)),
    });
    return () => controls.stop();
  }, [inView, value]);

  return (
    <span
      ref={ref}
      className="font-display text-5xl text-foreground tabular-nums sm:text-6xl"
    >
      {display.toLocaleString("pt-BR")}
      <span className="text-primary">{suffix}</span>
    </span>
  );
}
