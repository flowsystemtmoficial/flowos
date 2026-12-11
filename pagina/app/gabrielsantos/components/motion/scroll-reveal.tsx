"use client";

import { motion, type HTMLMotionProps } from "framer-motion";

import { useReducedMotion } from "../hooks/use-reduced-motion";

const EASE = [0.22, 1, 0.36, 1] as const;

type ScrollRevealProps = HTMLMotionProps<"div"> & {
  delay?: number;
  direction?: "up" | "left" | "right";
};

export function ScrollReveal({
  children,
  delay = 0,
  direction = "up",
  className,
  ...props
}: ScrollRevealProps) {
  const reduced = useReducedMotion();

  const offset = reduced ? 0 : direction === "left" ? -40 : direction === "right" ? 40 : 24;
  const axis = direction === "up" ? "y" : "x";

  return (
    <motion.div
      className={className}
      initial={{ opacity: reduced ? 1 : 0, [axis]: offset }}
      whileInView={{ opacity: 1, [axis]: 0 }}
      viewport={{ once: true, margin: "-10%" }}
      transition={{
        duration: reduced ? 0 : 0.6,
        delay: reduced ? 0 : delay,
        ease: EASE,
      }}
      {...props}
    >
      {children}
    </motion.div>
  );
}
