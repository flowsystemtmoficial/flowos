"use client";

import { useEffect, useRef, useState, type ReactNode } from "react";
import { motion, useInView, useMotionValue, useSpring, useTransform } from "motion/react";
import { cn } from "@/lib/utils";

/** WhatsApp glyph (lucide-react has no brand icons). */
export function WhatsappIcon({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 32 32" fill="currentColor" className={className} aria-hidden>
      <path d="M16.004 3C9.096 3 3.5 8.596 3.5 15.504c0 2.66.828 5.13 2.242 7.166L4 29l6.5-1.703a12.44 12.44 0 0 0 5.504 1.293h.005c6.908 0 12.504-5.596 12.504-12.504S22.912 3 16.004 3Zm0 22.79a10.24 10.24 0 0 1-5.223-1.43l-.375-.223-3.86 1.011 1.032-3.766-.245-.387a10.24 10.24 0 0 1-1.572-5.49c0-5.665 4.61-10.274 10.28-10.274 5.665 0 10.273 4.61 10.273 10.274 0 5.665-4.608 10.285-10.31 10.285Zm5.634-7.702c-.31-.155-1.828-.902-2.11-1.005-.283-.104-.489-.155-.695.155-.206.31-.797 1.005-.977 1.211-.18.206-.36.232-.667.078-.309-.155-1.304-.48-2.484-1.534-.918-.818-1.538-1.828-1.718-2.138-.18-.31-.02-.478.16-.633.155-.155.36-.402.541-.603.18-.206.24-.35.36-.583.12-.232.06-.437-.03-.633-.09-.196-.812-1.957-1.113-2.679-.294-.706-.593-.61-.815-.62l-.695-.013c-.232 0-.61.087-.933.437-.322.35-1.232 1.204-1.232 2.937 0 1.734 1.26 3.408 1.44 3.645.18.232 2.475 3.779 6.001 5.148 3.526 1.37 3.526.913 4.164.855.639-.058 2.11-.86 2.408-1.69.297-.83.297-1.541.206-1.69-.09-.147-.335-.232-.644-.387Z" />
    </svg>
  );
}

/** Business hours: Mo-Sa 08:00-22:00, closed Sunday — mirrors the JSON-LD openingHours. */
const OPEN_HOUR = 8;
const CLOSE_HOUR = 22;

type OpenStatus = { open: boolean; label: string };

function computeOpenStatus(now: Date): OpenStatus {
  const day = now.getDay();
  const hour = now.getHours();
  const minute = now.getMinutes();

  if (day === 0) return { open: false, label: "Fechado hoje · abre segunda às 08:00" };
  if (hour < OPEN_HOUR) return { open: false, label: "Fechado agora · abre às 08:00" };
  if (hour >= CLOSE_HOUR) return { open: false, label: "Fechado agora · abre às 08:00" };

  const minutesLeft = (CLOSE_HOUR - hour) * 60 - minute;
  const h = Math.floor(minutesLeft / 60);
  const m = minutesLeft % 60;
  const left = h > 0 ? `${h}h${m ? ` ${m}min` : ""}` : `${m}min`;
  return { open: true, label: `Aberto agora · fecha em ${left}` };
}

/** Live open/closed status, recomputed every minute. Null until mounted (avoids SSR/client clock mismatch). */
function useOpenStatus(): OpenStatus | null {
  const [status, setStatus] = useState<OpenStatus | null>(null);

  useEffect(() => {
    const tick = () => setStatus(computeOpenStatus(new Date()));
    tick();
    const id = setInterval(tick, 60_000);
    return () => clearInterval(id);
  }, []);

  return status;
}

/** Pill badge showing whether the shop is open right now, with a live countdown to close/open. */
export function OpenStatusBadge({ className }: { className?: string }) {
  const status = useOpenStatus();
  if (!status) return null;

  return (
    <span
      className={cn(
        "inline-flex items-center gap-2 rounded-full border px-4 py-2 text-sm",
        status.open ? "border-emerald-500/30 text-emerald-400" : "border-gold/30 text-gold",
        className,
      )}
    >
      <span
        className={cn(
          "h-2 w-2 rounded-full",
          status.open ? "animate-pulse bg-emerald-400" : "bg-muted-foreground/50",
        )}
      />
      {status.label}
    </span>
  );
}

/** Fade + rise on scroll into view. */
export function Reveal({
  children,
  delay = 0,
  className,
}: {
  children: ReactNode;
  delay?: number;
  className?: string;
}) {
  return (
    <motion.div
      className={className}
      initial={{ opacity: 0, y: 28, filter: "blur(6px)" }}
      whileInView={{ opacity: 1, y: 0, filter: "blur(0px)" }}
      viewport={{ once: true, margin: "-80px" }}
      transition={{ duration: 0.7, delay, ease: [0.22, 1, 0.36, 1] }}
    >
      {children}
    </motion.div>
  );
}

/** Title that assembles word by word. */
export function WordsUp({ text, className }: { text: string; className?: string }) {
  const words = text.split(" ");
  return (
    <span className={className}>
      {words.map((word, i) => (
        <span key={`${word}-${i}`}>
          <motion.span
            className="inline-block"
            initial={{ opacity: 0, y: "0.6em", rotateX: -60 }}
            animate={{ opacity: 1, y: 0, rotateX: 0 }}
            transition={{ duration: 0.8, delay: 0.15 + i * 0.09, ease: [0.22, 1, 0.36, 1] }}
          >
            {word}
          </motion.span>
          {i < words.length - 1 ? " " : ""}
        </span>
      ))}
    </span>
  );
}

/** Card that tilts toward the pointer with a travelling gold sheen. */
export function TiltCard({
  children,
  className = "",
}: {
  children: ReactNode;
  className?: string;
}) {
  const ref = useRef<HTMLDivElement>(null);
  const x = useMotionValue(0.5);
  const y = useMotionValue(0.5);
  const rx = useSpring(useTransform(y, [0, 1], [7, -7]), { stiffness: 200, damping: 20 });
  const ry = useSpring(useTransform(x, [0, 1], [-7, 7]), { stiffness: 200, damping: 20 });

  return (
    <motion.div
      ref={ref}
      onPointerMove={(e) => {
        const r = ref.current?.getBoundingClientRect();
        if (!r) return;
        const px = (e.clientX - r.left) / r.width;
        const py = (e.clientY - r.top) / r.height;
        x.set(px);
        y.set(py);
        ref.current?.style.setProperty("--px", `${px * 100}%`);
        ref.current?.style.setProperty("--py", `${py * 100}%`);
      }}
      onPointerLeave={() => {
        x.set(0.5);
        y.set(0.5);
      }}
      style={{ rotateX: rx, rotateY: ry, transformPerspective: 900 }}
      className={`group relative overflow-hidden rounded-2xl border border-gold/20 bg-card/60 backdrop-blur-md transition-colors hover:border-gold/50 ${className}`}
    >
      <span
        aria-hidden
        className="pointer-events-none absolute inset-0 opacity-0 transition-opacity duration-300 group-hover:opacity-100"
        style={{
          background:
            "radial-gradient(220px circle at var(--px, 50%) var(--py, 50%), color-mix(in oklab, var(--gold) 22%, transparent), transparent 70%)",
        }}
      />
      <div className="relative">{children}</div>
    </motion.div>
  );
}

/** Number that counts up once visible. */
export function Counter({
  value,
  decimals = 0,
  suffix = "",
}: {
  value: number;
  decimals?: number;
  suffix?: string;
}) {
  const ref = useRef<HTMLSpanElement>(null);
  const inView = useInView(ref, { once: true, margin: "-40px" });
  const [n, setN] = useState(0);

  useEffect(() => {
    if (!inView) return;
    let frame = 0;
    const total = 55;
    const tick = () => {
      frame += 1;
      const p = 1 - Math.pow(1 - frame / total, 3);
      setN(value * p);
      if (frame < total) requestAnimationFrame(tick);
    };
    requestAnimationFrame(tick);
  }, [inView, value]);

  return (
    <span ref={ref}>
      {n.toLocaleString("pt-BR", {
        minimumFractionDigits: decimals,
        maximumFractionDigits: decimals,
      })}
      {suffix}
    </span>
  );
}
