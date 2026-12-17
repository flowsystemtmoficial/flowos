"use client";

import { motion, type HTMLMotionProps } from "framer-motion";

import { useReducedMotion } from "../hooks/use-reduced-motion";

const EASE = [0.22, 1, 0.36, 1] as const;

type StaggerChildrenProps = HTMLMotionProps<"div"> & {
  stagger?: number;
  delay?: number;
};

export function StaggerChildren({
  children,
  stagger = 0.08,
  delay = 0,
  className,
  ...props
}: StaggerChildrenProps) {
  const reduced = useReducedMotion();

  return (
    <motion.div
      className={className}
      initial="hidden"
      animate="visible"
      variants={{
        hidden: {},
        visible: {
          transition: {
            staggerChildren: reduced ? 0 : stagger,
            delayChildren: reduced ? 0 : delay,
          },
        },
      }}
      {...props}
    >
      {children}
    </motion.div>
  );
}

type StaggerItemProps = HTMLMotionProps<"div">;

export function StaggerItem({ children, className, ...props }: StaggerItemProps) {
  const reduced = useReducedMotion();

  return (
    <motion.div
      className={className}
      variants={{
        hidden: { opacity: reduced ? 1 : 0, y: reduced ? 0 : 24 },
        visible: {
          opacity: 1,
          y: 0,
          transition: { duration: reduced ? 0 : 0.6, ease: EASE },
        },
      }}
      {...props}
    >
      {children}
    </motion.div>
  );
}
