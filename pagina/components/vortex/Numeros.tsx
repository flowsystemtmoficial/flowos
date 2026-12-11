import { useEffect, useRef, useState } from "react";
import { motion, useInView, animate } from "framer-motion";

type Metric = {
  value: number;
  suffix?: string;
  prefix?: string;
  display?: string;
  label: string;
  ember?: boolean;
  decimals?: number;
};

const metrics: Metric[] = [
  { value: 2.5, suffix: "k", decimals: 1, label: "Alunos ativos", ember: true },
  { value: 50, suffix: "+", label: "Professores de elite" },
  { value: 18, label: "Ringues e tatames", ember: true },
  { value: 24, display: "24/7", label: "Acesso absoluto" },
];

function Counter({ metric }: { metric: Metric }) {
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { once: true, amount: 0.6 });
  const [value, setValue] = useState(0);

  useEffect(() => {
    if (!inView) return;
    const controls = animate(0, metric.value, {
      duration: 1.6,
      ease: [0.16, 1, 0.3, 1],
      onUpdate: (v) => setValue(v),
    });
    return () => controls.stop();
  }, [inView, metric.value]);

  const formatted = metric.display
    ? metric.display
    : `${value.toFixed(metric.decimals ?? 0)}${metric.suffix ?? ""}`;

  return (
    <motion.div
      ref={ref}
      initial={{ opacity: 0, y: 24 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, amount: 0.6 }}
      transition={{ duration: 0.7, ease: [0.16, 1, 0.3, 1] }}
    >
      <div
        className={`font-display text-4xl tabular-nums md:text-5xl ${metric.ember ? "text-ember" : ""}`}
      >
        {formatted}
      </div>
      <div className="mt-1 text-[10px] uppercase tracking-widest text-muted-foreground">
        {metric.label}
      </div>
    </motion.div>
  );
}

export function Numeros() {
  return (
    <section id="metodo" className="border-y border-border bg-onyx py-24">
      <div className="mx-auto grid max-w-7xl grid-cols-2 gap-12 px-6 md:grid-cols-4 md:px-8">
        {metrics.map((metric) => (
          <Counter key={metric.label} metric={metric} />
        ))}
      </div>
    </section>
  );
}
