import { motion } from "motion/react";
import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

/** Aceternity-style card with a golden border sheen that travels on hover. */
export function MovingBorderCard({
  children,
  className,
}: {
  children: ReactNode;
  className?: string;
}) {
  return (
    <motion.div
      whileHover={{ y: -6 }}
      transition={{ type: "spring", stiffness: 260, damping: 22 }}
      className={cn("group relative rounded-md border border-border/70 bg-card/70 p-px", className)}
    >
      <span
        aria-hidden
        className="pointer-events-none absolute inset-0 rounded-md opacity-0 transition-opacity duration-500 group-hover:opacity-100 bg-gradient-gold"
      />
      <div className="relative h-full rounded-[calc(var(--radius)-1px)] bg-card p-6">{children}</div>
    </motion.div>
  );
}