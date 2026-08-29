"use client";

import { useEffect, useId, useState } from "react";
import { motion } from "motion/react";
import { cn } from "@/lib/utils";

type Particle = {
  id: number;
  x: number;
  y: number;
  size: number;
  delay: number;
  duration: number;
  drift: number;
  gold: boolean;
};

export function Sparkles({ className, count = 60 }: { className?: string; count?: number }) {
  const [particles, setParticles] = useState<Particle[]>([]);
  const id = useId();

  useEffect(() => {
    setParticles(
      Array.from({ length: count }, (_, i) => ({
        id: i,
        x: Math.random() * 100,
        y: Math.random() * 100,
        size: Math.random() * 2.2 + 0.6,
        delay: Math.random() * 6,
        duration: Math.random() * 6 + 5,
        drift: (Math.random() - 0.5) * 40,
        gold: Math.random() > 0.75,
      })),
    );
  }, [count]);

  return (
    <div className={cn("pointer-events-none absolute inset-0 overflow-hidden", className)} aria-hidden>
      {particles.map((p) => (
        <motion.span
          key={`${id}-${p.id}`}
          className="absolute rounded-full"
          style={{
            left: `${p.x}%`,
            top: `${p.y}%`,
            width: p.size,
            height: p.size,
            backgroundColor: p.gold ? "var(--accent)" : "var(--primary)",
            boxShadow: p.gold ? "0 0 6px 1px var(--gold-glow)" : "0 0 8px 1px var(--glow-primary)",
          }}
          animate={{
            y: [0, -60, 0],
            x: [0, p.drift, 0],
            opacity: [0, 1, 0],
            scale: [0.4, 1, 0.4],
          }}
          transition={{
            duration: p.duration,
            delay: p.delay,
            repeat: Infinity,
            ease: "easeInOut",
          }}
        />
      ))}
    </div>
  );
}
