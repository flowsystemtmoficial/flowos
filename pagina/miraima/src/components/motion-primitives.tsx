import { motion, useScroll, useTransform, useSpring, useMotionValue } from "motion/react";
import { useRef, type ReactNode, type MouseEvent } from "react";
import { cn } from "@/lib/utils";

/* ---------- Reveal on scroll ---------- */
export function Reveal({
  children,
  delay = 0,
  className,
  y = 40,
}: {
  children: ReactNode;
  delay?: number;
  className?: string;
  y?: number;
}) {
  return (
    <motion.div
      className={className}
      initial={{ opacity: 0, y, filter: "blur(8px)" }}
      whileInView={{ opacity: 1, y: 0, filter: "blur(0px)" }}
      viewport={{ once: true, margin: "-80px" }}
      transition={{ duration: 0.8, delay, ease: [0.16, 1, 0.3, 1] }}
    >
      {children}
    </motion.div>
  );
}

/* ---------- Word-by-word text reveal tied to scroll ---------- */
export function WordsReveal({ text, className }: { text: string; className?: string }) {
  const ref = useRef<HTMLParagraphElement>(null);
  const { scrollYProgress } = useScroll({
    target: ref,
    offset: ["start 0.85", "end 0.45"],
  });
  const words = text.split(" ");

  return (
    <p ref={ref} className={cn("flex flex-wrap", className)}>
      {words.map((word, i) => (
        <Word key={`${word}-${i}`} progress={scrollYProgress} range={[i / words.length, (i + 1) / words.length]}>
          {word}
        </Word>
      ))}
    </p>
  );
}

function Word({
  children,
  progress,
  range,
}: {
  children: string;
  progress: ReturnType<typeof useScroll>["scrollYProgress"];
  range: [number, number];
}) {
  const opacity = useTransform(progress, range, [0.15, 1]);
  return (
    <span className="mr-[0.3em] inline-block">
      <motion.span style={{ opacity }}>{children}</motion.span>
    </span>
  );
}

/* ---------- Infinite marquee ---------- */
export function Marquee({
  items,
  speed = 28,
  reverse = false,
  className,
}: {
  items: string[];
  speed?: number;
  reverse?: boolean;
  className?: string;
}) {
  const loop = [...items, ...items];
  return (
    <div className={cn("relative flex overflow-hidden", className)}>
      <motion.div
        className="flex shrink-0 items-center gap-10 pr-10"
        animate={{ x: reverse ? ["-50%", "0%"] : ["0%", "-50%"] }}
        transition={{ duration: speed, ease: "linear", repeat: Infinity }}
      >
        {loop.map((item, i) => (
          <span key={i} className="flex items-center gap-10 whitespace-nowrap">
            <span className="font-display text-2xl uppercase tracking-wide md:text-4xl">{item}</span>
            <span className="text-brasa text-2xl md:text-4xl">&bull;</span>
          </span>
        ))}
      </motion.div>
    </div>
  );
}

/* ---------- 3D tilt card ---------- */
export function TiltCard({ children, className }: { children: ReactNode; className?: string }) {
  const x = useMotionValue(0);
  const y = useMotionValue(0);
  const rotateX = useSpring(useTransform(y, [-0.5, 0.5], ["9deg", "-9deg"]), { stiffness: 200, damping: 20 });
  const rotateY = useSpring(useTransform(x, [-0.5, 0.5], ["-9deg", "9deg"]), { stiffness: 200, damping: 20 });

  const onMove = (e: MouseEvent<HTMLDivElement>) => {
    const rect = e.currentTarget.getBoundingClientRect();
    x.set((e.clientX - rect.left) / rect.width - 0.5);
    y.set((e.clientY - rect.top) / rect.height - 0.5);
  };

  return (
    <motion.div
      onMouseMove={onMove}
      onMouseLeave={() => {
        x.set(0);
        y.set(0);
      }}
      style={{ rotateX, rotateY, transformStyle: "preserve-3d", perspective: 900 }}
      className={cn("relative", className)}
    >
      {children}
    </motion.div>
  );
}

/* ---------- Animated counter ---------- */
export function Counter({ to, decimals = 0, suffix = "" }: { to: number; decimals?: number; suffix?: string }) {
  const ref = useRef<HTMLSpanElement>(null);
  const value = useMotionValue(0);
  const rounded = useTransform(value, (v) => v.toFixed(decimals).replace(".", ",") + suffix);

  return (
    <motion.span
      ref={ref}
      onViewportEnter={() => {
        const controls = { current: 0 };
        const start = performance.now();
        const step = (now: number) => {
          const p = Math.min((now - start) / 1400, 1);
          controls.current = to * (1 - Math.pow(1 - p, 3));
          value.set(controls.current);
          if (p < 1) requestAnimationFrame(step);
        };
        requestAnimationFrame(step);
      }}
      viewport={{ once: true }}
    >
      <motion.span>{rounded}</motion.span>
    </motion.span>
  );
}

/* ---------- Ember particles background ---------- */
export function Embers({ count = 26 }: { count?: number }) {
  const seeds = Array.from({ length: count }, (_, i) => i);
  return (
    <div className="pointer-events-none absolute inset-0 overflow-hidden" aria-hidden>
      {seeds.map((i) => {
        const left = (i * 37) % 100;
        const delay = (i % 9) * 0.9;
        const duration = 7 + ((i * 13) % 8);
        const size = 2 + ((i * 7) % 4);
        return (
          <motion.span
            key={i}
            className="bg-amarelo absolute bottom-0 rounded-full"
            style={{ left: `${left}%`, width: size, height: size, opacity: 0.6 }}
            animate={{ y: [0, -520], opacity: [0, 0.9, 0], x: [0, ((i % 5) - 2) * 30] }}
            transition={{ duration, delay, repeat: Infinity, ease: "easeOut" }}
          />
        );
      })}
    </div>
  );
}

/* ---------- Mouse spotlight ---------- */
export function Spotlight() {
  const x = useMotionValue(-500);
  const y = useMotionValue(-500);
  const sx = useSpring(x, { stiffness: 90, damping: 20 });
  const sy = useSpring(y, { stiffness: 90, damping: 20 });

  return (
    <div
      className="pointer-events-auto absolute inset-0 overflow-hidden"
      onMouseMove={(e) => {
        const rect = e.currentTarget.getBoundingClientRect();
        x.set(e.clientX - rect.left);
        y.set(e.clientY - rect.top);
      }}
      aria-hidden
    >
      <motion.div
        className="absolute h-[560px] w-[560px] rounded-full"
        style={{
          left: sx,
          top: sy,
          translateX: "-50%",
          translateY: "-50%",
          background:
            "radial-gradient(circle, color-mix(in oklab, var(--brasa) 34%, transparent) 0%, transparent 65%)",
        }}
      />
    </div>
  );
}
