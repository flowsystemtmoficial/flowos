import { useEffect, useRef } from "react";
import { animate, motion, useInView } from "framer-motion";

function CountUp({ to, suffix = "" }: { to: number; suffix?: string }) {
  const ref = useRef<HTMLSpanElement>(null);
  const inView = useInView(ref, { once: true, margin: "-60px" });

  useEffect(() => {
    if (!inView || !ref.current) return;
    const controls = animate(0, to, {
      duration: 2.2,
      ease: [0.22, 1, 0.36, 1],
      onUpdate: (v) => {
        if (ref.current) {
          ref.current.textContent = Math.round(v).toLocaleString("pt-BR");
        }
      },
    });
    return () => controls.stop();
  }, [inView, to]);

  return (
    <span className="font-display text-5xl tracking-wide text-foreground md:text-6xl">
      <span ref={ref}>0</span>
      <span className="text-primary">{suffix}</span>
    </span>
  );
}

const STATS = [
  { value: 17, suffix: "", label: "Anos de história" },
  { value: 1200, suffix: "+", label: "Alunos formados" },
  { value: 38, suffix: "", label: "Títulos conquistados" },
  { value: 4, suffix: "", label: "Modalidades" },
];

export function Stats() {
  return (
    <section className="relative border-y border-border bg-secondary/40">
      <div className="mx-auto grid max-w-7xl grid-cols-2 lg:grid-cols-4">
        {STATS.map((stat, i) => (
          <motion.div
            key={stat.label}
            initial={{ opacity: 0, y: 32 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true, margin: "-60px" }}
            transition={{ duration: 0.6, delay: i * 0.1 }}
            className="flex flex-col gap-2 border-l border-border px-6 py-10 first:border-l-0 md:px-10 md:py-14"
          >
            <CountUp to={stat.value} suffix={stat.suffix} />
            <span className="text-xs font-semibold tracking-[0.25em] text-muted-foreground uppercase">
              {stat.label}
            </span>
          </motion.div>
        ))}
      </div>
    </section>
  );
}
